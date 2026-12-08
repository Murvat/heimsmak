using System.Text.Json;
using Microsoft.EntityFrameworkCore;

namespace Goodhood.Infrastructure;

public sealed record Catalog(string[] Districts, string[] Categories, Account[] Cooks, Dish[] Dishes, Post[] Posts)
{
    public static Catalog Load() =>
        JsonSerializer.Deserialize<Catalog>(
            File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "Infrastructure", "sample.json")),
            new JsonSerializerOptions(JsonSerializerDefaults.Web))!;

    public async Task SeedAsync(MarketplaceDb db)
    {
        if (await db.Accounts.AnyAsync(x => x.Sample)) return;
        db.AddRange(Cooks);
        db.AddRange(Dishes);
        db.AddRange(Posts);
        await db.SaveChangesAsync();
    }
}

internal sealed class RequestError(int status, string message) : Exception(message)
{
    public int Status { get; } = status;
}

internal static class Input
{
    public static string Text(string? text, int limit, string label)
    {
        text = text?.Trim();
        if (string.IsNullOrEmpty(text) || text.Length > limit)
            throw new RequestError(400, $"Enter {label} ({limit} characters maximum).");
        return text;
    }

    public static string Photo(string? image)
    {
        if (string.IsNullOrEmpty(image)) return "";
        if (image.Length > 2_800_000)
            throw new RequestError(400, "Choose an image under 2 MB.");
        var parts = image.Split(',', 2);
        if (parts.Length != 2 || parts[0] is not ("data:image/jpeg;base64" or "data:image/png;base64" or "data:image/webp;base64"))
            throw new RequestError(400, "Choose a JPEG, PNG or WebP.");
        byte[] bytes;
        try { bytes = Convert.FromBase64String(parts[1]); }
        catch (FormatException) { throw new RequestError(400, "This image could not be decoded."); }
        var valid = parts[0] switch
        {
            "data:image/jpeg;base64" => bytes.AsSpan().StartsWith(new byte[] { 0xff, 0xd8, 0xff }),
            "data:image/png;base64" => bytes.AsSpan().StartsWith(new byte[] { 0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a }),
            _ => bytes.Length >= 12 && bytes.AsSpan().StartsWith("RIFF"u8) && bytes.AsSpan(8).StartsWith("WEBP"u8)
        };
        if (!valid || bytes.Length > 2_000_000) throw new RequestError(400, "Choose a valid image under 2 MB.");
        return parts[0] + "," + Convert.ToBase64String(bytes);
    }
}
