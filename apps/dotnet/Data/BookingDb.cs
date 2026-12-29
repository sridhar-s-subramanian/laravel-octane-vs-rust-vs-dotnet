using Microsoft.EntityFrameworkCore;

namespace Bookings.Data;

// Same tables as the other apps (shared/db/schema.sql). Names are mapped to snake_case.
public class BookingDb(DbContextOptions<BookingDb> options) : DbContext(options)
{
    public DbSet<User> Users => Set<User>();
    public DbSet<Venue> Venues => Set<Venue>();
    public DbSet<Slot> Slots => Set<Slot>();
    public DbSet<Booking> Bookings => Set<Booking>();

    protected override void OnModelCreating(ModelBuilder model)
    {
        // char(64), so the token lookup is sent as the column's own type and uses its unique index.
        model.Entity<User>().Property(u => u.ApiToken).HasColumnType("character(64)");
    }
}
