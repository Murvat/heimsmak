using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Goodhood.Features.Messages;

[ApiController]
[Authorize]
[Route("api")]
public sealed class MessagesController(MessagesService messages) : ControllerBase
{
    [HttpGet("inbox")]
    public Task<IReadOnlyList<ThreadSummary>> GetInbox(CancellationToken ct) => messages.GetInbox(User, ct);

    [HttpGet("messages/{partnerId}")]
    public Task<Conversation> GetMessages(string partnerId, [FromQuery] long? after, CancellationToken ct) =>
        messages.GetMessages(partnerId, after, User, ct);

    [HttpPost("messages/{partnerId}")]
    public Task<ChatMessage> SendMessage(string partnerId, MessageInput input, CancellationToken ct) =>
        messages.SendMessage(partnerId, input, User, ct);
}
