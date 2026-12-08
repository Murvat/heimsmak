using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Goodhood.Features.Orders;

[ApiController]
[Route("api")]
public sealed class OrdersController(OrdersService orders) : ControllerBase
{
    [Authorize]
    [HttpGet("orders")]
    public Task<IReadOnlyList<OrderSummary>> GetOrders(CancellationToken ct) => orders.GetOrders(User, ct);

    [Authorize]
    [HttpPost("checkout")]
    public Task<CheckoutSession> Checkout(CheckoutInput input, CancellationToken ct) =>
        orders.Checkout(input, User, ct);

    [HttpPost("stripe/webhook")]
    public async Task<IActionResult> ReceivePayment(CancellationToken ct)
    {
        if (!orders.WebhookEnabled) return NotFound();
        using var reader = new StreamReader(Request.Body);
        await orders.ReceivePayment(await reader.ReadToEndAsync(ct), Request.Headers["Stripe-Signature"].ToString(), ct);
        return Ok(new { received = true });
    }

    [HttpGet("payment/return")]
    public ContentResult PaymentReturn([FromQuery] string? status) => Content(status == "submitted"
        ? "Payment submitted. Return to Heimsmak and refresh Orders to check your payment status."
        : "Checkout closed. Return to Heimsmak and review your order.", "text/plain");
}
