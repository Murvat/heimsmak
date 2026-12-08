using System.Globalization;
using System.Net.Http.Headers;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace Goodhood.Infrastructure;

public sealed partial class StripePayments(IHttpClientFactory clients, IConfiguration config)
{
    private readonly string? _secret = config["Stripe:SecretKey"];
    private readonly string? _webhook = config["Stripe:WebhookSecret"];
    private readonly string? _origin = Uri.TryCreate(config["Stripe:PublicOrigin"], UriKind.Absolute, out var origin)
        && origin.Scheme == "https" && string.IsNullOrEmpty(origin.UserInfo) ? origin.GetLeftPart(UriPartial.Authority) : null;

    public bool Enabled => !string.IsNullOrWhiteSpace(_secret) && !string.IsNullOrWhiteSpace(_webhook) && _origin is not null;

    public string? Destination(Account cook)
    {
        if (!Enabled || cook.Demo || cook.Sample) return null;
        var id = config[$"Stripe:ConnectedAccounts:{cook.Id}"];
        return id is not null && ConnectedAccount().IsMatch(id) ? id : null;
    }

    public async Task<string> Checkout(Order order, string destination, CancellationToken ct)
    {
        var orderId = order.Id.ToString();
        using var request = new HttpRequestMessage(HttpMethod.Post, "https://api.stripe.com/v1/checkout/sessions");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", _secret);
        request.Headers.Add("Idempotency-Key", orderId);
        request.Content = new FormUrlEncodedContent(new Dictionary<string, string>
        {
            ["mode"] = "payment", ["client_reference_id"] = orderId, ["metadata[order_id]"] = orderId,
            ["success_url"] = _origin + "/api/payment/return?status=submitted",
            ["cancel_url"] = _origin + "/api/payment/return?status=cancelled",
            ["payment_intent_data[transfer_data][destination]"] = destination,
            ["line_items[0][price_data][currency]"] = "pln",
            ["line_items[0][price_data][product_data][name]"] = order.DishName,
            ["line_items[0][price_data][unit_amount]"] = order.UnitPrice.ToString(CultureInfo.InvariantCulture),
            ["line_items[0][quantity]"] = order.Quantity.ToString(CultureInfo.InvariantCulture)
        });
        try
        {
            using var response = await clients.CreateClient("stripe").SendAsync(request, ct);
            if (response.IsSuccessStatusCode)
            {
                using var session = JsonDocument.Parse(await response.Content.ReadAsStringAsync(ct));
                if (session.RootElement.TryGetProperty("url", out var url) &&
                    Uri.TryCreate(url.GetString(), UriKind.Absolute, out var checkout) &&
                    checkout.Scheme == "https" && checkout.Host == "checkout.stripe.com" && string.IsNullOrEmpty(checkout.UserInfo))
                    return checkout.AbsoluteUri;
            }
        }
        catch (HttpRequestException) { }
        catch (OperationCanceledException) when (!ct.IsCancellationRequested) { }
        catch (JsonException) { }
        throw new RequestError(502, "Checkout is temporarily unavailable. Try again in a moment.");
    }

    internal PaymentEvent? VerifyEvent(string raw, string header)
    {
        var parts = header.Split(',', StringSplitOptions.TrimEntries | StringSplitOptions.RemoveEmptyEntries);
        var timestamp = parts.FirstOrDefault(x => x.StartsWith("t=", StringComparison.Ordinal))?[2..];
        var now = DateTimeOffset.UtcNow.ToUnixTimeSeconds();
        if (!long.TryParse(timestamp, NumberStyles.None, CultureInfo.InvariantCulture, out var time) ||
            time < now - 300 || time > now + 300) throw new RequestError(400, "Invalid payment signature.");
        var hmac = HMACSHA256.HashData(Encoding.UTF8.GetBytes(_webhook!), Encoding.UTF8.GetBytes(timestamp + "." + raw));
        var match = parts.Where(x => Signature().IsMatch(x))
            .Any(part => CryptographicOperations.FixedTimeEquals(hmac, Convert.FromHexString(part[3..])));
        if (!match) throw new RequestError(400, "Invalid payment signature.");
        try
        {
            using var document = JsonDocument.Parse(raw);
            var root = document.RootElement;
            var type = root.GetProperty("type").GetString();
            if (type is not ("checkout.session.completed" or "checkout.session.async_payment_succeeded"
                or "checkout.session.async_payment_failed" or "checkout.session.expired")) return null;
            var session = root.GetProperty("data").GetProperty("object");
            if (!session.TryGetProperty("metadata", out var metadata) ||
                !metadata.TryGetProperty("order_id", out var id) || !id.TryGetGuid(out var orderId)) return null;
            if (type is "checkout.session.async_payment_failed" or "checkout.session.expired") return new(orderId, "failed", null);
            if (session.GetProperty("payment_status").GetString() == "paid" &&
                session.GetProperty("currency").GetString() == "pln")
                return new(orderId, "paid", session.GetProperty("amount_total").GetInt32());
            return null;
        }
        catch (Exception error) when (error is JsonException or KeyNotFoundException or InvalidOperationException or FormatException)
        {
            throw new RequestError(400, "Invalid payment event.");
        }
    }

    [GeneratedRegex(@"^acct_[a-zA-Z0-9]+$")]
    private static partial Regex ConnectedAccount();

    [GeneratedRegex(@"^v1=[a-fA-F0-9]{64}$")]
    private static partial Regex Signature();
}

internal sealed record PaymentEvent(Guid OrderId, string Status, int? Total);
