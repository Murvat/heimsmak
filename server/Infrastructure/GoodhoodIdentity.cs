using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.IdentityModel.Tokens;

namespace Goodhood.Infrastructure;

public sealed class GoodhoodIdentity(bool demoEnabled)
{
    internal const string DemoIssuer = "goodhood-local-demo";
    private readonly SymmetricSecurityKey _key = new(RandomNumberGenerator.GetBytes(32));
    public bool DemoEnabled => demoEnabled;

    public TokenValidationParameters Validation => new()
    {
        IssuerSigningKey = _key, ValidIssuer = DemoIssuer, ValidAudience = "goodhood-api",
        ValidateIssuerSigningKey = true, ClockSkew = TimeSpan.Zero
    };

    public string DemoToken(string accountId)
    {
        var token = new JwtSecurityToken(DemoIssuer, "goodhood-api", [new Claim("sub", accountId)],
            expires: DateTime.UtcNow.AddHours(12), signingCredentials: new(_key, SecurityAlgorithms.HmacSha256));
        return new JwtSecurityTokenHandler().WriteToken(token);
    }

    public static string? Subject(ClaimsPrincipal user)
    {
        var subject = user.FindFirstValue("sub");
        var issuer = user.FindFirstValue("iss");
        if (string.IsNullOrEmpty(subject) || string.IsNullOrEmpty(issuer)) return null;
        return issuer == DemoIssuer ? subject :
            "entra-" + Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(issuer + "\n" + subject))).ToLowerInvariant();
    }
}

internal static class IdentityRegistration
{
    internal static void AddGoodhoodIdentity(this IServiceCollection services, IConfiguration config, IWebHostEnvironment env)
    {
        var identity = new GoodhoodIdentity(env.IsDevelopment() && config.GetValue<bool>("Demo:Enabled"));
        services.AddSingleton(identity);
        var auth = services.AddAuthentication("Goodhood");
        var authority = config["Identity:Authority"];
        var audience = config["Identity:Audience"];
        var scope = config["Identity:Scope"];
        var entraEnabled = !string.IsNullOrWhiteSpace(authority) && !string.IsNullOrWhiteSpace(audience) && !string.IsNullOrWhiteSpace(scope);
        if (entraEnabled)
        {
            auth.AddJwtBearer("Entra", options =>
            {
                options.Authority = authority;
                options.Audience = audience;
                options.MapInboundClaims = false;
                options.Events = new JwtBearerEvents
                {
                    OnTokenValidated = context =>
                    {
                        if (context.Principal?.FindFirstValue("scp")?.Split(' ').Contains(scope) != true
                            || context.Principal.FindFirstValue("sub") is null)
                            context.Fail("A delegated Heimsmak API token is required.");
                        return Task.CompletedTask;
                    }
                };
            });
        }
        // A scheme remains registered in unconfigured deployments so protected routes return 401.
        auth.AddJwtBearer("Demo", options =>
        {
            options.MapInboundClaims = false;
            options.TokenValidationParameters = identity.Validation;
        });
        auth.AddPolicyScheme("Goodhood", null, options => options.ForwardDefaultSelector = context =>
        {
            if (!entraEnabled) return "Demo";
            var header = context.Request.Headers.Authorization.ToString();
            if (!header.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)) return "Entra";
            var value = header[7..];
            var reader = new JwtSecurityTokenHandler();
            try
            {
                return reader.CanReadToken(value) && reader.ReadJwtToken(value).Issuer == GoodhoodIdentity.DemoIssuer
                    ? "Demo" : "Entra";
            }
            catch (ArgumentException) { return "Entra"; }
        });
        services.AddAuthorization();
    }

}
