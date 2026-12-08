using Microsoft.EntityFrameworkCore;

namespace Goodhood.Infrastructure;

public sealed class MarketplaceDb(DbContextOptions<MarketplaceDb> options) : DbContext(options)
{
    public DbSet<Account> Accounts => Set<Account>();
    public DbSet<Dish> Dishes => Set<Dish>();
    public DbSet<Post> Posts => Set<Post>();
    public DbSet<Message> Messages => Set<Message>();
    public DbSet<Order> Orders => Set<Order>();

    protected override void OnModelCreating(ModelBuilder model)
    {
        model.Entity<Account>().HasKey(x => x.Id);
        model.Entity<Dish>().HasOne(x => x.Cook).WithMany().HasForeignKey(x => x.CookId);
        model.Entity<Post>().HasOne(x => x.Cook).WithMany().HasForeignKey(x => x.CookId);
        model.Entity<Message>().HasOne<Account>().WithMany().HasForeignKey(x => x.SenderId);
        model.Entity<Message>().HasOne<Account>().WithMany().HasForeignKey(x => x.RecipientId);
        model.Entity<Message>().HasIndex(x => new { x.SenderId, x.RecipientId, x.Id });
        model.Entity<Message>().HasIndex(x => new { x.RecipientId, x.SenderId, x.Id });
        model.Entity<Order>().HasOne(x => x.Buyer).WithMany().HasForeignKey(x => x.BuyerId);
        model.Entity<Order>().HasOne(x => x.Dish).WithMany().HasForeignKey(x => x.DishId);
    }
}

public sealed class Account
{
    public string Id { get; set; } = "";
    public string Name { get; set; } = "";
    public string Role { get; set; } = "";
    public string District { get; set; } = "";
    public bool Demo { get; set; }
    public bool Sample { get; set; }
}

public sealed class Dish
{
    public Guid Id { get; set; }
    public string Name { get; set; } = "";
    public string CookId { get; set; } = "";
    public Account Cook { get; set; } = null!;
    public string Category { get; set; } = "";
    public int Price { get; set; }
    public string Description { get; set; } = "";
    public string Allergens { get; set; } = "";
    public string Image { get; set; } = "";
    public string Badge { get; set; } = "";
    public DateTimeOffset Created { get; set; }
}

public sealed class Post
{
    public Guid Id { get; set; }
    public string CookId { get; set; } = "";
    public Account Cook { get; set; } = null!;
    public string Kind { get; set; } = "";
    public string Title { get; set; } = "";
    public string Body { get; set; } = "";
    public string Image { get; set; } = "";
    public DateTimeOffset Created { get; set; }
}

public sealed class Message
{
    public long Id { get; set; }
    public string SenderId { get; set; } = "";
    public string RecipientId { get; set; } = "";
    public string Body { get; set; } = "";
    public DateTimeOffset Created { get; set; }
}

public sealed class Order
{
    public Guid Id { get; set; }
    public string BuyerId { get; set; } = "";
    public Account Buyer { get; set; } = null!;
    public Guid DishId { get; set; }
    public Dish Dish { get; set; } = null!;
    public string DishName { get; set; } = "";
    public int Quantity { get; set; }
    public int UnitPrice { get; set; }
    public string Status { get; set; } = "";
    public DateTimeOffset Created { get; set; }
}
