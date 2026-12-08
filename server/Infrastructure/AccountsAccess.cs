using System.Security.Claims;

namespace Goodhood.Infrastructure;

public sealed class AccountsAccess(MarketplaceDb db)
{
    internal async Task<Account> RequireAccount(ClaimsPrincipal actor, CancellationToken ct, bool cook = false)
    {
        var id = GoodhoodIdentity.Subject(actor) ?? throw new RequestError(401, "Sign in to continue.");
        var account = await db.Accounts.FindAsync([id], ct) ?? throw new RequestError(403, "Complete your profile first.");
        if (cook && account.Role != "cook") throw new RequestError(403, "A cook account is required.");
        return account;
    }
}

public sealed record Person(string Id, string Name, string Role, string District, bool Demo)
{
    internal static Person From(Account a) => new(a.Id, a.Name, a.Role, a.District, a.Demo);
}

public sealed record CreatedResource(Guid Id);
