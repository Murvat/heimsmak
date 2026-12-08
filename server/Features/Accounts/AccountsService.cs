using System.Security.Claims;
using Goodhood.Infrastructure;
using Microsoft.EntityFrameworkCore;

namespace Goodhood.Features.Accounts;

public sealed class AccountsService(MarketplaceDb db, Catalog catalog, GoodhoodIdentity identity)
{
    public async Task<CurrentProfile> GetProfile(ClaimsPrincipal actor, CancellationToken ct)
    {
        var id = GoodhoodIdentity.Subject(actor);
        var account = await db.Accounts.FindAsync([id], ct);
        return new(account is null ? null : Person.From(account));
    }

    public async Task<Person> CreateProfile(ProfileInput input, ClaimsPrincipal actor, CancellationToken ct)
    {
        var id = GoodhoodIdentity.Subject(actor) ?? throw new RequestError(401, "Sign in to continue.");
        if (!id.StartsWith("entra-", StringComparison.Ordinal)) throw new RequestError(403, "Use an account to create a profile.");
        Validate(input);
        var name = Input.Text(input.Name, 60, "your name");
        await db.Database.ExecuteSqlInterpolatedAsync(
            $"""INSERT INTO "Accounts" ("Id","Name","Role","District","Demo","Sample") VALUES ({id},{name},{input.Role},{input.District},FALSE,FALSE) ON CONFLICT ("Id") DO NOTHING""", ct);
        return Person.From((await db.Accounts.FindAsync([id], ct))!);
    }

    public async Task<DemoSession?> StartDemo(ProfileInput input, CancellationToken ct)
    {
        if (!identity.DemoEnabled) return null;
        Validate(input);
        var account = new Account
        {
            Id = "demo-" + Guid.NewGuid().ToString("N"), Role = input.Role!, District = input.District!,
            Name = input.Role == "cook" ? "Demo Cook" : "Demo Neighbor", Demo = true
        };
        db.Accounts.Add(account);
        await db.SaveChangesAsync(ct);
        return new(identity.DemoToken(account.Id), Person.From(account));
    }

    private void Validate(ProfileInput input)
    {
        if (input.Role is not ("buyer" or "cook") || input.District is null || !catalog.Districts.Contains(input.District))
            throw new RequestError(400, "Choose an account type and a Warsaw district.");
    }
}

public sealed record ProfileInput(string? Name, string? Role, string? District);
public sealed record CurrentProfile(Person? User);
public sealed record DemoSession(string Token, Person User);
