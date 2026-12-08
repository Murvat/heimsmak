using Goodhood.Infrastructure;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Goodhood.Features.Accounts;

[ApiController]
[Route("api")]
public sealed class AccountsController(AccountsService accounts) : ControllerBase
{
    [Authorize]
    [HttpGet("me")]
    public Task<CurrentProfile> GetProfile(CancellationToken ct) => accounts.GetProfile(User, ct);

    [Authorize]
    [HttpPost("me")]
    public Task<Person> CreateProfile(ProfileInput input, CancellationToken ct) =>
        accounts.CreateProfile(input, User, ct);

    [HttpPost("demo")]
    public async Task<ActionResult<DemoSession>> StartDemo(ProfileInput input, CancellationToken ct)
    {
        var session = await accounts.StartDemo(input, ct);
        if (session is null) return NotFound();
        return session;
    }
}
