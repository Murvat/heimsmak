using System.Security.Claims;
using System.Text.Json.Serialization;
using Goodhood.Infrastructure;
using Microsoft.EntityFrameworkCore;

namespace Goodhood.Features.Orders;

public sealed class OrdersService(MarketplaceDb db, AccountsAccess accounts, StripePayments stripe, GoodhoodIdentity identity)
{
    public bool WebhookEnabled => stripe.Enabled;

    public async Task<IReadOnlyList<OrderSummary>> GetOrders(ClaimsPrincipal actor, CancellationToken ct)
    {
        var me = await accounts.RequireAccount(actor, ct);
        var orders = await db.Orders.Include(o => o.Buyer).Include(o => o.Dish).ThenInclude(d => d.Cook)
            .Where(o => o.BuyerId == me.Id || o.Dish.CookId == me.Id && (o.Status == "paid" || o.Status == "demo_paid"))
            .OrderByDescending(o => o.Created).ToListAsync(ct);
        return orders.Select(o => new OrderSummary(o.Id, o.DishName, o.Quantity, o.UnitPrice, o.Status, o.Created,
            o.Dish.Cook.District, Person.From(o.BuyerId == me.Id ? o.Dish.Cook : o.Buyer))).ToArray();
    }

    public async Task<CheckoutSession> Checkout(CheckoutInput input, ClaimsPrincipal actor, CancellationToken ct)
    {
        var me = await accounts.RequireAccount(actor, ct);
        if (input.Order == Guid.Empty || input.Quantity is < 1 or > 12)
            throw new RequestError(400, "Choose a valid order and quantity.");
        var dish = await db.Dishes.Include(d => d.Cook).SingleOrDefaultAsync(d => d.Id == input.Listing, ct);
        if (dish is null || dish.CookId == me.Id || dish.Cook.Demo ||
            (dish.Cook.Sample && !identity.DemoEnabled) || dish.Cook.Sample != me.Demo)
            throw new RequestError(400, "This dish isn’t eligible for checkout on your account.");
        var destination = stripe.Destination(dish.Cook);
        if (!me.Demo && destination is null) throw new RequestError(503, "Online payments aren’t enabled for this cook.");

        var status = me.Demo ? "demo_paid" : "pending";
        await db.Database.ExecuteSqlInterpolatedAsync(
            $"""INSERT INTO "Orders" ("Id","BuyerId","DishId","DishName","Quantity","UnitPrice","Status","Created") VALUES ({input.Order},{me.Id},{dish.Id},{dish.Name},{input.Quantity},{dish.Price},{status},{DateTimeOffset.UtcNow}) ON CONFLICT ("Id") DO NOTHING""", ct);
        var order = await db.Orders.SingleOrDefaultAsync(o => o.Id == input.Order && o.BuyerId == me.Id, ct);
        if (order is null || order.DishId != dish.Id || order.Quantity != input.Quantity)
            throw new RequestError(409, "Start a new order from the dish menu.");
        if (order.Status is "demo_paid" or "paid") return new(order.Id, order.Status);
        if (order.Status != "pending") throw new RequestError(409, "This payment session has ended. Start a new order.");
        var url = await stripe.Checkout(order, destination!, ct);
        return new(order.Id, order.Status, url);
    }

    public async Task ReceivePayment(string raw, string signature, CancellationToken ct)
    {
        var payment = stripe.VerifyEvent(raw, signature);
        if (payment is { Status: "paid", Total: not null })
            await db.Orders.Where(o => o.Id == payment.OrderId && o.Status == "pending" && o.UnitPrice * o.Quantity == payment.Total.Value)
                .ExecuteUpdateAsync(setters => setters.SetProperty(o => o.Status, "paid"), ct);
        else if (payment is { Status: "failed" })
            await db.Orders.Where(o => o.Id == payment.OrderId && o.Status == "pending")
                .ExecuteUpdateAsync(setters => setters.SetProperty(o => o.Status, "failed"), ct);
    }
}

public sealed record CheckoutInput(Guid Listing, int Quantity, Guid Order);
public sealed record CheckoutSession(Guid Id, string Status, [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] string? Url = null);
public sealed record OrderSummary(Guid Id, string DishName, int Quantity, int UnitPrice, string Status, DateTimeOffset Created,
    string District, Person Partner);
