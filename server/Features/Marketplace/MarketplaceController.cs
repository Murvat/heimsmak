using Goodhood.Infrastructure;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Goodhood.Features.Marketplace;

[ApiController]
[Route("api")]
public sealed class MarketplaceController(MarketplaceService market) : ControllerBase
{
    [HttpGet("market")]
    public Task<Market> GetMarket(CancellationToken ct) => market.GetMarket(User, ct);

    [Authorize]
    [HttpPost("listings")]
    public async Task<ActionResult<CreatedResource>> Publish(DishInput input, CancellationToken ct) =>
        Created("/api/market", await market.Publish(input, User, ct));
}
