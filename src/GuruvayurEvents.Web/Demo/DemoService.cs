namespace GuruvayurEvents.Web.Demo;

public record DemoService(string Key, string Title, string? VendorCategory, string Details, string Icon)
{
    public static IReadOnlyList<DemoService> All { get; } =
    [
        new("flowers", "Flowers & Decorations", null, "Flowers, quantity and delivery details",
            "M12 20V12M12 15C2 15 2 7 2 7Q9 7 12 13Q15 7 22 7C22 15 12 15 12 15M8 9Q8 5 12 2Q16 5 16 9M5 17Q6 22 12 21Q12 17 5 17"),
        new("tours", "Tours & Transportation", null, "Pickup, destination, time and passengers",
            "M3 11L6 4H18L21 11V19H3ZM3 11H21M6 15H8M16 15H18M5 19V21M19 19V21"),
        new("halls", "Wedding halls", "Wedding halls", "Venue, time slot and guest count",
            "M2 21H22M4 18H20M5 18V10M10 18V10M14 18V10M19 18V10M2 9L12 3L22 9Z"),
        new("stays", "Accommodation", "Accommodation", "Rooms & rates",
            "M2 5V20M22 20V13H2M2 17H22M10 13V8H18Q22 8 22 13M8 10A2 2 0 1 1 4 10A2 2 0 1 1 8 10"),
        new("makeup", "Bridal makeup", "Bridal makeup", "Package, appointment time and venue",
            "M8 13L3 18Q1 23 6 21L12 15M7 11L13 17L16 14L10 8ZM10 8Q14 2 21 3Q22 10 16 14M15 9L18 6"),
        new("photography", "Photography", "Photography", "Venue, coverage hours and deliverables",
            "M2 7H7L9 4H15L17 7H22V20H2ZM16 13A4 4 0 1 1 8 13A4 4 0 1 1 16 13"),
        new("catering", "Catering", "Catering", "Menu, guest count and dietary needs",
            "M2 18H22M4 21H20M3 16A9 9 0 0 1 21 16ZM12 7V4M10 4H14")
    ];

    public string? Operator(InHouseServices operations) => Key switch
    {
        "flowers" => operations.Flowers,
        "tours" => operations.Transportation,
        _ => null
    };
}

public record ServiceRequest(int Id, string Service, string Customer, DateOnly Day, string Details,
    int Total, string Status = "Pending", int? VendorId = null, bool Paid = false, string? Group = null, FlowerOrder? Flowers = null, Trip? Trip = null, HallReservation? Reservation = null, MakeupAppointment? Makeup = null, PhotoShoot? Shoot = null,
    CateringOrder? Catering = null, string? Quote = null, Cancellation? Review = null);

public record BookingRow(int Id, string Key, string Customer, DateOnly Day, string Details,
    long Total, string Status, bool Paid, int? VendorId, string? Group = null, int Adults = 0, int Children = 0, FlowerOrder? Flowers = null, Trip? Trip = null, HallReservation? Reservation = null, MakeupAppointment? Makeup = null, PhotoShoot? Shoot = null,
    CateringOrder? Catering = null, string? Quote = null, Cancellation? Review = null)
{
    public DemoService Service => DemoService.All.Single(s => s.Key == Key);
    public bool ReviewPending => Review is { Declined: false } && Status != "Cancelled";
    public bool CanRequestCancellation => Status is "Pending" or "Confirmed" && Review == null && !Paid &&
        Day >= DemoData.Today && Catering is not { Stage: not "Scheduled" } && Shoot is not { Stage: not "Scheduled" }
        && Trip is not { Stage: not "Scheduled" } && Flowers?.Stage is not ("Delivered" or "Collected" or "Completed");
    public bool IsStay => Key == "stays";
    public string Reference => IsStay ? $"GE-{Id:0000}" : $"SR-{Id:0000}";
}
