using Goodhood.Features.Accounts;
using Goodhood.Features.Community;
using Goodhood.Features.Marketplace;
using Goodhood.Features.Messages;
using Goodhood.Features.Orders;
using Goodhood.Infrastructure;
using Microsoft.EntityFrameworkCore;

var migrate = args.Contains("--migrate");
var builder = WebApplication.CreateBuilder(args.Where(x => x != "--migrate").ToArray());
builder.WebHost.ConfigureKestrel(options => options.Limits.MaxRequestBodySize = 3_000_000);
builder.Services.AddDbContext<MarketplaceDb>(options =>
    options.UseNpgsql(builder.Configuration.GetConnectionString("Goodhood")));
builder.Services.AddSingleton(Catalog.Load());
builder.Services.AddControllers().ConfigureApiBehaviorOptions(options => options.SuppressMapClientErrors = true);
builder.Services.AddOpenApi(options => options.AddDocumentTransformer((document, _, _) =>
{
    document.Info.Title = "Heimsmak API";
    return Task.CompletedTask;
}));
builder.Services.AddHealthChecks().AddCheck<DatabaseHealth>("postgres");
builder.Services.AddHttpClient("stripe", client => client.Timeout = TimeSpan.FromSeconds(15));
builder.Services.AddSingleton<StripePayments>();
builder.Services.AddGoodhoodIdentity(builder.Configuration, builder.Environment);
builder.Services.AddScoped<AccountsAccess>();
builder.Services.AddScoped<AccountsService>();
builder.Services.AddScoped<CommunityService>();
builder.Services.AddScoped<MarketplaceService>();
builder.Services.AddScoped<MessagesService>();
builder.Services.AddScoped<OrdersService>();

var app = builder.Build();
if (migrate)
{
    await using var scope = app.Services.CreateAsyncScope();
    var db = scope.ServiceProvider.GetRequiredService<MarketplaceDb>();
    await db.Database.MigrateAsync();
    if (app.Services.GetRequiredService<GoodhoodIdentity>().DemoEnabled)
        await app.Services.GetRequiredService<Catalog>().SeedAsync(db);
    return;
}

app.Use(async (context, next) =>
{
    if (context.Request.Path.StartsWithSegments("/api"))
        context.Response.Headers.CacheControl = "no-store";
    try { await next(context); }
    catch (RequestError error) when (!context.Response.HasStarted)
    {
        context.Response.StatusCode = error.Status;
        await context.Response.WriteAsJsonAsync(new { error = error.Message }, context.RequestAborted);
    }
});
app.UseAuthentication();
app.UseAuthorization();
app.MapHealthChecks("/health");
if (app.Environment.IsDevelopment()) app.MapOpenApi();
app.MapControllers();
app.Run();
