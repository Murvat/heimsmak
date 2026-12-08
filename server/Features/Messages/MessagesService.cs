using System.Security.Claims;
using Goodhood.Infrastructure;
using Microsoft.EntityFrameworkCore;

namespace Goodhood.Features.Messages;

public sealed class MessagesService(MarketplaceDb db, AccountsAccess accounts, GoodhoodIdentity identity)
{
    public async Task<IReadOnlyList<ThreadSummary>> GetInbox(ClaimsPrincipal actor, CancellationToken ct)
    {
        var me = await accounts.RequireAccount(actor, ct);
        var latestIds = db.Messages.Where(m => m.SenderId == me.Id || m.RecipientId == me.Id)
            .GroupBy(m => m.SenderId == me.Id ? m.RecipientId : m.SenderId)
            .Select(g => g.Max(m => m.Id));
        var threads = await (from msg in db.Messages
            where latestIds.Contains(msg.Id)
            join partner in db.Accounts on (msg.SenderId == me.Id ? msg.RecipientId : msg.SenderId) equals partner.Id
            orderby msg.Id descending
            select new { Partner = partner, msg.Body, msg.Created }).ToListAsync(ct);
        return threads.Select(t => new ThreadSummary(Person.From(t.Partner), t.Body, t.Created)).ToArray();
    }

    public async Task<Conversation> GetMessages(string partnerId, long? after, ClaimsPrincipal actor, CancellationToken ct)
    {
        var me = await accounts.RequireAccount(actor, ct);
        var partner = await Partner(partnerId, me, ct);
        var query = db.Messages.Where(m => (m.SenderId == me.Id && m.RecipientId == partner.Id)
            || (m.SenderId == partner.Id && m.RecipientId == me.Id));
        var messages = after is > 0
            ? await query.Where(m => m.Id > after.Value).OrderBy(m => m.Id).Take(100).ToListAsync(ct)
            : await query.OrderByDescending(m => m.Id).Take(100).ToListAsync(ct);
        return new(Person.From(partner), messages.OrderBy(m => m.Id).Select(ChatMessage.From).ToArray());
    }

    public async Task<ChatMessage> SendMessage(string partnerId, MessageInput input, ClaimsPrincipal actor, CancellationToken ct)
    {
        var me = await accounts.RequireAccount(actor, ct);
        var partner = await Partner(partnerId, me, ct);
        var message = new Message
        {
            SenderId = me.Id, RecipientId = partner.Id, Body = Input.Text(input.Body, 1500, "a message"),
            Created = DateTimeOffset.UtcNow
        };
        db.Messages.Add(message);
        await db.SaveChangesAsync(ct);
        return ChatMessage.From(message);
    }

    private async Task<Account> Partner(string id, Account me, CancellationToken ct)
    {
        var other = await db.Accounts.FindAsync([id], ct);
        if (other is null || other.Id == me.Id || (other.Sample || other.Demo) && !identity.DemoEnabled
            || me.Demo != other.Demo && !other.Sample)
            throw new RequestError(404, "Conversation partner unavailable.");
        return other;
    }
}

public sealed record MessageInput(string? Body);
public sealed record ThreadSummary(Person Partner, string Body, DateTimeOffset Created);
public sealed record Conversation(Person Partner, IReadOnlyList<ChatMessage> Messages);
public sealed record ChatMessage(long Id, string SenderId, string RecipientId, string Body, DateTimeOffset Created)
{
    internal static ChatMessage From(Message message) =>
        new(message.Id, message.SenderId, message.RecipientId, message.Body, message.Created);
}
