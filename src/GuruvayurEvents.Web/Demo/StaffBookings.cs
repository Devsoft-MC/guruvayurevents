using System.Globalization;
using System.Security.Claims;
using System.Text.Json;
using Npgsql;

namespace GuruvayurEvents.Web.Demo;

public record BookedService(string Key, DateOnly Date, long ServiceId, long? VendorId, string Provider);
public record EnquiryBooking(string Reference, long CustomerId, BookedService[] Items);
public record SupplierOption(long ServiceId, string Service, long? VendorId, string Provider)
{
    public string Value => $"{ServiceId}-{VendorId ?? 0}";
}

public sealed partial class StaffBookings(NpgsqlDataSource db, InHouseServices operations, string[] staff)
{
    public bool Allowed(ClaimsPrincipal actor) => actor.Identity?.AuthenticationType == "EnquiryStaff"
        && actor.Identity.IsAuthenticated && (actor.FindFirst("team-version") != null
            ? actor.HasClaim("team-booking", "yes") : staff.Contains(actor.Identity.Name));

    private static NpgsqlCommand Command(NpgsqlConnection connection, string sql, params object[] values)
    {
        var command = new NpgsqlCommand(sql, connection);
        foreach (var value in values) command.Parameters.AddWithValue(value);
        return command;
    }

    public static string Category(DemoService service) => service.VendorCategory ??
        (service.Key == "flowers" ? "Flowers" : "Tours");

    public List<SupplierOption> Suppliers()
    {
        using var connection = db.OpenConnection();
        return Suppliers(connection);
    }

    private List<SupplierOption> Suppliers(NpgsqlConnection connection)
    {
        using var command = Command(connection, """
            SELECT s.id,s.service_name,v.id,v.vendor_name
            FROM public.services s JOIN public.vendor_service_offerings o ON o.service_id=s.id
            JOIN public.vendors v ON v.id=o.vendor_id
            WHERE s.is_active AND o.is_active AND v.is_active AND v.registration_status='Approved'
              AND s.service_name NOT IN ('Flowers','Tours')
            UNION ALL
            SELECT id,service_name,NULL,NULL FROM public.services
            WHERE is_active AND service_name IN ('Flowers','Tours') ORDER BY 4,1
            """);
        using var reader = command.ExecuteReader();
        List<SupplierOption> options = [];
        while (reader.Read())
        {
            var category = reader.GetString(1);
            options.Add(new(reader.GetInt64(0), category, reader.IsDBNull(2) ? null : reader.GetInt64(2),
                reader.IsDBNull(3) ? category == "Flowers" ? operations.Flowers : operations.Transportation : reader.GetString(3)));
        }
        return options;
    }

    public static string Digits(string phone) => new(phone.Where(char.IsAsciiDigit).ToArray());

    public ILookup<string, (long Id, string Name)> Customers(string[] phones)
    {
        using var command = db.CreateCommand("""
            SELECT id,full_name,mobile FROM public.customers WHERE is_active AND
              regexp_replace(mobile,'[^0-9]','','g')=ANY($1) ORDER BY id
            """);
        command.Parameters.AddWithValue(phones.Select(Digits).Distinct().ToArray());
        using var reader = command.ExecuteReader();
        List<(string Phone, long Id, string Name)> matches = [];
        while (reader.Read()) matches.Add((Digits(reader.GetString(2)), reader.GetInt64(0), reader.GetString(1)));
        return matches.ToLookup(m => m.Phone, m => (m.Id, m.Name));
    }

    public Dictionary<string,(long Received,long Booked)> Today()
    {
        using var command = db.CreateCommand("""
            WITH requests AS (
                SELECT enquiry_text::jsonb AS data, status FROM public.customer_enquiries
                WHERE subject='Web enquiry v1'
                  AND created_at >= date_trunc('day',now(),'Asia/Kolkata')
                  AND created_at < date_trunc('day',now(),'Asia/Kolkata') + interval '24 hours'
            )
            SELECT coalesce(service,''), count(DISTINCT data->>'Reference'),
                count(DISTINCT data->>'Reference') FILTER (
                    WHERE data->'Booking'->>'Reference' IS NOT NULL AND status IN ('Confirmed','Completed'))
            FROM requests CROSS JOIN LATERAL jsonb_array_elements_text(data->'Services') AS services(service)
            GROUP BY GROUPING SETS ((service),())
            """);
        using var reader = command.ExecuteReader();
        Dictionary<string,(long,long)> result = [];
        while (reader.Read()) result.Add(reader.GetString(0), (reader.GetInt64(1), reader.GetInt64(2)));
        return result;
    }

    public bool Convert(ClaimsPrincipal actor, IFormCollection form)
    {
        if (!Allowed(actor) || form["checked"] != "yes" || !long.TryParse(form["id"], out var id) ||
            !long.TryParse(form["customer"], out var customer) || customer < 0) return false;
        using var connection = db.OpenConnection();
        using var transaction = connection.BeginTransaction(System.Data.IsolationLevel.Serializable);
        try
        {
            using var read = Command(connection, """
                SELECT enquiry_text FROM public.customer_enquiries WHERE id=$1 AND xmin::text=$2
                AND subject='Web enquiry v1' AND status='Confirmed' AND customer_id IS NULL FOR UPDATE
                """, id, form["revision"].ToString());
            if (read.ExecuteScalar() is not string json ||
                JsonSerializer.Deserialize<Enquiry>(json) is not { Booking: null } enquiry ||
                enquiry.Services.Length == 0) return false;

            var options = Suppliers(connection);
            List<BookedService> items = [];
            foreach (var key in enquiry.Services)
            {
                var service = DemoService.All.FirstOrDefault(s => s.Key == key);
                if (service == null || !DateOnly.TryParseExact(form["date-" + key], "yyyy-MM-dd",
                    CultureInfo.InvariantCulture, DateTimeStyles.None, out var date)) return false;
                var supplier = options.FirstOrDefault(o => o.Service == Category(service) && o.Value == form["provider-" + key]);
                if (supplier == null) return false;
                items.Add(new(key, date, supplier.ServiceId, supplier.VendorId, supplier.Provider));
            }
            if (customer == 0)
            {
                using var create = Command(connection,
                    "INSERT INTO public.customers(full_name,mobile) VALUES ($1,$2) RETURNING id", enquiry.Name, enquiry.Phone);
                customer = (long)create.ExecuteScalar()!;
            }
            else
            {
                using var match = Command(connection, """
                    SELECT id FROM public.customers WHERE id=$1 AND is_active AND
                    regexp_replace(mobile,'[^0-9]','','g')=regexp_replace($2,'[^0-9]','','g')
                    """, customer, enquiry.Phone);
                if (match.ExecuteScalar() == null) return false;
            }
            var reference = "BK-" + enquiry.Reference;
            using var createBooking = Command(connection, """
                INSERT INTO public.bookings(booking_reference,customer_id,status,currency_code)
                VALUES ($1,$2,'Confirmed','INR') RETURNING id
                """, reference, customer);
            var booking = (long)createBooking.ExecuteScalar()!;
            foreach (var item in items)
            {
                using var line = Command(connection, """
                    INSERT INTO public.booking_items(booking_id,service_id,item_type,quantity,details)
                    VALUES ($1,$2,$3,1,$4::jsonb)
                    """, booking, item.ServiceId, item.Key, JsonSerializer.Serialize(item));
                line.ExecuteNonQuery();
            }
            foreach (var vendor in items.Select(i => i.VendorId).OfType<long>().Distinct())
            {
                using var assign = Command(connection, """
                    INSERT INTO public.booking_assignments(booking_id,vendor_id,status) VALUES ($1,$2,'Confirmed')
                    """, booking, vendor);
                assign.ExecuteNonQuery();
            }
            var change = new FollowUp(DateTimeOffset.UtcNow, actor.Identity!.Name!, "Confirmed",
                enquiry.History.LastOrDefault()?.Assigned ?? "", $"Availability checked. Booking {reference} created.");
            var updated = enquiry with { Booking = new(reference, customer, items.ToArray()), History = [..enquiry.History, change] };
            using var save = Command(connection, """
                UPDATE public.customer_enquiries SET customer_id=$1,enquiry_text=$2,updated_at=now() WHERE id=$3
                """, customer, JsonSerializer.Serialize(updated), id);
            if (save.ExecuteNonQuery() != 1) return false;
            transaction.Commit();
            return true;
        }
        catch (PostgresException e) when (e.SqlState is "23505" or "40001" or "40P01") { return false; }
    }

    internal static bool ChangeStatus(NpgsqlConnection connection, string reference, long customer, string stage)
    {
        if (stage is not ("Confirmed" or "Completed" or "Cancelled")) return false;
        using var update = Command(connection, """
            UPDATE public.bookings SET status=$1,updated_at=now()
            WHERE booking_reference=$2 AND customer_id=$3 AND (status='Confirmed' OR status=$1) RETURNING id
            """, stage, reference, customer);
        if (update.ExecuteScalar() is not long id) return false;
        using var assignments = Command(connection, """
            UPDATE public.booking_assignments SET status=$1,updated_at=now() WHERE booking_id=$2
            """, stage, id);
        assignments.ExecuteNonQuery();
        return true;
    }
}
