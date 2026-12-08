using System.Security.Claims;
using Goodhood.Infrastructure;
using Microsoft.EntityFrameworkCore;

namespace Goodhood.Features.Marketplace;

public sealed class MarketplaceService(MarketplaceDb db, AccountsAccess accounts, Catalog catalog,
    GoodhoodIdentity identity, StripePayments payments)
{
    public async Task<Market> GetMarket(ClaimsPrincipal actor, CancellationToken ct)
    {
        var id = GoodhoodIdentity.Subject(actor);
        var dishes = await db.Dishes.Include(dish => dish.Cook)
            .Where(dish => (!dish.Cook.Demo && (!dish.Cook.Sample || identity.DemoEnabled)) || dish.CookId == id)
            .OrderBy(dish => dish.Cook.Sample).ThenByDescending(dish => dish.Created).ThenBy(dish => dish.Id)
            .ToListAsync(ct);
        var listings = dishes.Select(d => new Listing(d.Id, d.Name, d.Category, d.Price, d.Description,
            d.Allergens, d.Image, d.Badge, d.Created, Person.From(d.Cook), d.Cook.Sample,
            payments.Destination(d.Cook) is not null)).ToArray();
        return new(catalog.Districts, catalog.Categories, identity.DemoEnabled, listings);
    }

    public async Task<CreatedResource> Publish(DishInput input, ClaimsPrincipal actor, CancellationToken ct)
    {
        var cook = await accounts.RequireAccount(actor, ct, cook: true);
        if (input.Category is null || !catalog.Categories.Contains(input.Category) || input.Price is < 100 or > 1_000_000)
            throw new RequestError(400, "Choose a category and a price between 1 and 10,000 zł.");
        var dish = new Dish
        {
            Id = Guid.NewGuid(), CookId = cook.Id, Category = input.Category, Price = input.Price,
            Name = Input.Text(input.Name, 90, "a dish name"), Description = Input.Text(input.Description, 1000, "a description"),
            Allergens = Input.Text(input.Allergens, 300, "allergen information"), Image = Input.Photo(input.Image),
            Created = DateTimeOffset.UtcNow
        };
        db.Dishes.Add(dish);
        await db.SaveChangesAsync(ct);
        return new(dish.Id);
    }
}

public sealed record DishInput(string? Name, string? Category, int Price, string? Description, string? Allergens, string? Image);
public sealed record Market(string[] Districts, string[] Categories, bool DemoEnabled, IReadOnlyList<Listing> Listings);
public sealed record Listing(Guid Id, string Name, string Category, int Price, string Description, string Allergens,
    string Image, string Badge, DateTimeOffset Created, Person Cook, bool Sample, bool PaymentsReady);
