using System.Security.Claims;
using Goodhood.Infrastructure;
using Microsoft.EntityFrameworkCore;

namespace Goodhood.Features.Community;

public sealed class CommunityService(MarketplaceDb db, AccountsAccess accounts, GoodhoodIdentity identity)
{
    public async Task<IReadOnlyList<FeedPost>> GetFeed(ClaimsPrincipal actor, CancellationToken ct)
    {
        var id = GoodhoodIdentity.Subject(actor);
        var posts = await db.Posts.Include(x => x.Cook)
            .Where(x => (!x.Cook.Demo && (!x.Cook.Sample || identity.DemoEnabled)) || x.CookId == id)
            .OrderByDescending(x => x.Created).ToListAsync(ct);
        return posts.Select(x => new FeedPost(x.Id, x.Title, x.Kind, x.Body, x.Image, x.Created, Person.From(x.Cook))).ToArray();
    }

    public async Task<CreatedResource> Publish(PostInput input, ClaimsPrincipal actor, CancellationToken ct)
    {
        var cook = await accounts.RequireAccount(actor, ct, cook: true);
        if (input.Kind is not ("Food" or "Equipment")) throw new RequestError(400, "Choose a post type.");
        var post = new Post
        {
            Id = Guid.NewGuid(), CookId = cook.Id, Kind = input.Kind, Title = Input.Text(input.Title, 90, "a title"),
            Body = Input.Text(input.Body, 1200, "a message"), Image = Input.Photo(input.Image), Created = DateTimeOffset.UtcNow
        };
        db.Posts.Add(post);
        await db.SaveChangesAsync(ct);
        return new(post.Id);
    }
}

public sealed record PostInput(string? Kind, string? Title, string? Body, string? Image);
public sealed record FeedPost(Guid Id, string Title, string Kind, string Body, string Image, DateTimeOffset Created, Person Cook);
