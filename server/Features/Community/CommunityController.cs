using Goodhood.Infrastructure;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Goodhood.Features.Community;

[ApiController]
[Route("api/feed")]
public sealed class CommunityController(CommunityService community) : ControllerBase
{
    [HttpGet]
    public Task<IReadOnlyList<FeedPost>> GetFeed(CancellationToken ct) => community.GetFeed(User, ct);

    [Authorize]
    [HttpPost]
    public async Task<ActionResult<CreatedResource>> Publish(PostInput input, CancellationToken ct) =>
        Created("/api/feed", await community.Publish(input, User, ct));
}
