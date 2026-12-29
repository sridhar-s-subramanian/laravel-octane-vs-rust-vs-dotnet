using System.Text.Json;
using Bookings.Data;
using Bookings.Http;
using Microsoft.AspNetCore.Authentication;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Caching.Distributed;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddDbContextPool<BookingDb>(options => options
    .UseNpgsql(builder.Configuration.GetConnectionString("Default"))
    .UseSnakeCaseNamingConvention());

builder.Services.AddStackExchangeRedisCache(options =>
    options.Configuration = builder.Configuration.GetConnectionString("Redis"));

builder.Services.AddAuthentication(ApiTokenHandler.SchemeName)
    .AddScheme<AuthenticationSchemeOptions, ApiTokenHandler>(ApiTokenHandler.SchemeName, null);
builder.Services.AddAuthorization();
builder.Services.AddHealthChecks();

// snake_case JSON, like the Laravel apps.
builder.Services.ConfigureHttpJsonOptions(o => o.SerializerOptions.PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower);

var app = builder.Build();

app.UseAuthentication();
app.UseAuthorization();
app.MapHealthChecks("/up");

var api = app.MapGroup("/api/v1");

// GET /api/v1/venues/{venue}: cached in Redis for 60 seconds.
api.MapGet("/venues/{venue:long}", async (long venue, BookingDb db, IDistributedCache cache) =>
{
    var key = $"venue:{venue}";
    var json = await cache.GetStringAsync(key);
    if (json is null)
    {
        var row = await db.Venues.AsNoTracking().FirstOrDefaultAsync(v => v.Id == venue);
        if (row is null)
        {
            return Results.NotFound(new { message = "Not found." });
        }

        json = JsonSerializer.Serialize(row, JsonOptions.Api);
        await cache.SetStringAsync(key, json, new DistributedCacheEntryOptions
        {
            AbsoluteExpirationRelativeToNow = TimeSpan.FromSeconds(60),
        });
    }

    return Results.Text(json, "application/json");
});

// GET /api/v1/venues/{venue}/slots?date=YYYY-MM-DD
api.MapGet("/venues/{venue:long}/slots", async (long venue, string? date, BookingDb db) =>
{
    if (!DateOnly.TryParseExact(date, "yyyy-MM-dd", out var day))
    {
        return Results.ValidationProblem(
            new Dictionary<string, string[]> { ["date"] = ["The date field must match the format Y-m-d."] },
            statusCode: StatusCodes.Status422UnprocessableEntity);
    }

    var start = day.ToDateTime(TimeOnly.MinValue, DateTimeKind.Utc);
    var end = start.AddDays(1);

    var slots = await db.Slots.AsNoTracking()
        .Where(s => s.VenueId == venue && s.StartsAt >= start && s.StartsAt < end)
        .OrderBy(s => s.StartsAt)
        .ToListAsync();

    return Results.Ok(slots);
});

var auth = api.MapGroup("").RequireAuthorization();

// GET /api/v1/me/bookings: the user's bookings, newest first, 20 a page, slot included.
auth.MapGet("/me/bookings", async (HttpContext context, BookingDb db, int? page) =>
{
    const int perPage = 20;
    var user = context.CurrentUser();
    var current = Math.Max(page ?? 1, 1);

    var query = db.Bookings.AsNoTracking().Where(b => b.UserId == user.Id);
    var total = await query.CountAsync();
    var data = await query
        .OrderByDescending(b => b.Id)
        .Skip((current - 1) * perPage)
        .Take(perPage)
        .Include(b => b.Slot)
        .ToListAsync();

    return Results.Ok(Page.Of(data, current, perPage, total, "/api/v1/me/bookings"));
});

// POST /api/v1/bookings: validates, locks the slot, checks capacity, books it.
auth.MapPost("/bookings", async (StoreBooking input, HttpContext context, BookingDb db) =>
{
    var errors = input.Validate();
    if (errors.Count > 0)
    {
        return Results.ValidationProblem(errors, statusCode: StatusCodes.Status422UnprocessableEntity);
    }

    var slotId = input.SlotId!.Value;
    var guests = input.Guests!.Value;

    await using var transaction = await db.Database.BeginTransactionAsync();

    var slot = await db.Slots
        .FromSql($"SELECT * FROM slots WHERE id = {slotId} FOR UPDATE")
        .AsNoTracking()
        .FirstOrDefaultAsync();

    if (slot is null)
    {
        return Results.NotFound(new { message = "Not found." });
    }

    if (slot.Booked + guests > slot.Capacity)
    {
        return Results.Conflict(new { message = "This slot is full." });
    }

    await db.Slots
        .Where(s => s.Id == slot.Id)
        .ExecuteUpdateAsync(s => s.SetProperty(x => x.Booked, x => x.Booked + guests));

    var now = DateTime.UtcNow;
    now = now.AddTicks(-(now.Ticks % TimeSpan.TicksPerSecond));
    var booking = new Booking
    {
        UserId = context.CurrentUser().Id,
        SlotId = slot.Id,
        Guests = guests,
        Status = "confirmed",
        CreatedAt = now,
        UpdatedAt = now,
    };
    db.Bookings.Add(booking);
    await db.SaveChangesAsync();
    await transaction.CommitAsync();

    return Results.Created($"/api/v1/bookings/{booking.Id}", booking);
});

app.Run();

public record StoreBooking(long? SlotId, int? Guests)
{
    public Dictionary<string, string[]> Validate()
    {
        var errors = new Dictionary<string, string[]>();
        if (SlotId is null) errors["slot_id"] = ["The slot id field is required."];
        else if (SlotId < 1) errors["slot_id"] = ["The slot id field must be at least 1."];
        if (Guests is null) errors["guests"] = ["The guests field is required."];
        else if (Guests is < 1 or > 8) errors["guests"] = ["The guests field must be between 1 and 8."];
        return errors;
    }
}

// The same page shape as Laravel's paginate().
public record Page<T>(
    int CurrentPage, List<T> Data, string FirstPageUrl, int? From, int LastPage, string LastPageUrl,
    string? NextPageUrl, string Path, int PerPage, string? PrevPageUrl, int? To, int Total)
{
}

public static class Page
{
    public static Page<T> Of<T>(List<T> data, int current, int perPage, int total, string path)
    {
        var last = Math.Max((int)Math.Ceiling(total / (double)perPage), 1);
        int? from = data.Count > 0 ? (current - 1) * perPage + 1 : null;
        int? to = data.Count > 0 ? from + data.Count - 1 : null;
        return new Page<T>(current, data, $"{path}?page=1", from, last, $"{path}?page={last}",
            current < last ? $"{path}?page={current + 1}" : null, path, perPage,
            current > 1 ? $"{path}?page={current - 1}" : null, to, total);
    }
}

static class JsonOptions
{
    public static readonly JsonSerializerOptions Api = new(JsonSerializerDefaults.Web)
    {
        PropertyNamingPolicy = JsonNamingPolicy.SnakeCaseLower,
    };
}
