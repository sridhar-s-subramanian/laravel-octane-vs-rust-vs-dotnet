using System.Text.Json.Serialization;

namespace Bookings.Data;

public class User
{
    public long Id { get; set; }
    public string Name { get; set; } = "";
    public string Email { get; set; } = "";
    [JsonIgnore] public string Password { get; set; } = "";
    [JsonIgnore] public string? RememberToken { get; set; }
    [JsonIgnore] public string ApiToken { get; set; } = "";
    public DateTime? CreatedAt { get; set; }
    public DateTime? UpdatedAt { get; set; }
}

public class Venue
{
    public long Id { get; set; }
    public string Name { get; set; } = "";
    public string City { get; set; } = "";
    public string Description { get; set; } = "";
    public DateTime? CreatedAt { get; set; }
    public DateTime? UpdatedAt { get; set; }
}

public class Slot
{
    public long Id { get; set; }
    public long VenueId { get; set; }
    public DateTime StartsAt { get; set; }
    public int Capacity { get; set; }
    public int Booked { get; set; }
    public DateTime? CreatedAt { get; set; }
    public DateTime? UpdatedAt { get; set; }
}

public class Booking
{
    public long Id { get; set; }
    public long UserId { get; set; }
    public long SlotId { get; set; }
    public int Guests { get; set; }
    public string Status { get; set; } = "";
    public DateTime? CreatedAt { get; set; }
    public DateTime? UpdatedAt { get; set; }

    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public Slot? Slot { get; set; }
}
