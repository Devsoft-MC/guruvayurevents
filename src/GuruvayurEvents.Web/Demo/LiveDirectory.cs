using System.Text.Json;
using Npgsql;

namespace GuruvayurEvents.Web.Demo;

public sealed partial class StaffBookings
{
    public record Entry(long Id, string Name, string Phone, string Details, string Status, string Revision);

    public List<Entry> Directory(string section, string query, int page, long customer)
    {
        var source = section switch
        {
            "customers" => """
                SELECT c.id,c.full_name AS name,coalesce(c.mobile,'') AS phone,
                    (SELECT count(*) FROM public.bookings b WHERE b.customer_id=c.id)::text AS details,
                    '' AS status,coalesce(c.updated_at::text,'new') AS revision
                FROM public.customers c WHERE c.is_active
                """,
            "vendors" => """
                SELECT v.id,v.vendor_name AS name,coalesce((SELECT mobile FROM public.vendor_contacts
                    WHERE vendor_id=v.id AND is_primary LIMIT 1),'') AS phone,
                    string_agg(DISTINCT s.service_name,', ') AS details,
                    CASE WHEN v.registration_status='Approved' AND NOT v.is_active THEN 'Paused'
                         ELSE coalesce(v.registration_status,'Unknown') END AS status,
                    coalesce(v.updated_at::text,'new') AS revision
                FROM public.vendors v JOIN public.vendor_service_offerings o ON o.vendor_id=v.id
                JOIN public.services s ON s.id=o.service_id
                WHERE s.service_name IN ('Accommodation','Wedding halls','Photography','Catering','Bridal makeup')
                GROUP BY v.id
                """,
            "bookings" => """
                SELECT b.id,b.booking_reference || ' · ' || c.full_name AS name,coalesce(c.mobile,'') AS phone,
                    string_agg(i.details->>'Date' || ' · ' || i.item_type || ' · ' || (i.details->>'Provider'),
                        ' / ' ORDER BY i.details->>'Date') AS details,b.status,'' AS revision
                FROM public.bookings b JOIN public.customers c ON c.id=b.customer_id
                JOIN public.booking_items i ON i.booking_id=b.id
                WHERE b.booking_reference LIKE 'BK-GE-%' AND ($4=0 OR b.customer_id=$4)
                GROUP BY b.id,c.id
                """,
            _ => throw new ArgumentOutOfRangeException(nameof(section))
        };
        using var connection = db.OpenConnection();
        using var command = Command(connection, $"""
            SELECT * FROM ({source}) entries
            WHERE $1='' OR strpos(lower(concat_ws(' ',name,phone,details,status)),lower($1))>0
            ORDER BY id DESC LIMIT $2 OFFSET $3
            """, query, 26, (page - 1L)*25);
        if (section == "bookings") command.Parameters.AddWithValue(customer);
        using var reader = command.ExecuteReader();
        List<Entry> rows = [];
        while (reader.Read())
            rows.Add(new(reader.GetInt64(0), reader.GetString(1), reader.GetString(2),
                reader.IsDBNull(3) ? "" : reader.GetString(3), reader.GetString(4), reader.GetString(5)));
        return rows;
    }

    public bool SaveDirectory(string section, IFormCollection form, string actor)
    {
        var action = form["action"].ToString();
        var name = form["name"].ToString().Trim();
        var phone = form["phone"].ToString().Trim();
        var revision = form["revision"].ToString();
        var id = long.TryParse(form["id"], out var key) ? key : 0;
        if (action is "create" or "edit")
        {
            if (name.Length is < 2 or > 160 || name.Any(char.IsControl) || phone.Length > 30 ||
                Digits(phone).Length is < 7 or > 15 || Digits(phone).All(c => c == '0') ||
                phone.Any(c => !char.IsAsciiDigit(c) && !" +()-".Contains(c))) return false;
        }
        using var connection = db.OpenConnection();
        using var tx = connection.BeginTransaction();
        if (section == "customers" && action == "create")
        {
            using var create = Command(connection, """
                INSERT INTO public.customers(full_name,mobile) VALUES ($1,$2) RETURNING id
                """, name, phone);
            id = (long)create.ExecuteScalar()!;
        }
        else if (section == "customers" && action == "edit")
        {
            using var edit = Command(connection, """
                UPDATE public.customers SET full_name=$1,mobile=$2,updated_at=now()
                WHERE id=$3 AND is_active AND coalesce(updated_at::text,'new')=$4
                """, name, phone, id, revision);
            if (edit.ExecuteNonQuery() != 1) return false;
        }
        else if (section == "vendors" && action == "create")
        {
            var category = DemoService.All.FirstOrDefault(s => s.Key == form["service"])?.VendorCategory;
            if (category == null || operations.IsOperator(name)) return false;
            using var vendor = Command(connection, """
                INSERT INTO public.vendors(vendor_name,registration_status,is_active)
                VALUES ($1,'Pending',false) RETURNING id
                """, name);
            id = (long)vendor.ExecuteScalar()!;
            using var offer = Command(connection, """
                INSERT INTO public.vendor_service_offerings(vendor_id,service_id,is_active)
                SELECT $1,id,true FROM public.services WHERE service_name=$2 AND is_active
                """, id, category);
            if (offer.ExecuteNonQuery() != 1) return false;
            using var contact = Command(connection, """
                INSERT INTO public.vendor_contacts(vendor_id,mobile,is_primary) VALUES ($1,$2,true)
                """, id, phone);
            contact.ExecuteNonQuery();
        }
        else if (section == "vendors" && action is "approve" or "pause" or "resume")
        {
            using var change = Command(connection, """
                UPDATE public.vendors SET registration_status='Approved',is_active=($1<>'pause'),updated_at=now()
                WHERE id=$2 AND coalesce(updated_at::text,'new')=$3 AND
                   (($1='approve' AND registration_status='Pending') OR
                    (registration_status='Approved' AND is_active=($1='pause')))
                   AND EXISTS (SELECT FROM public.vendor_service_offerings o JOIN public.services s ON s.id=o.service_id
                     WHERE o.vendor_id=$2 AND s.service_name IN ('Accommodation','Wedding halls','Photography','Catering','Bridal makeup'))
                """, action, id, revision);
            if (change.ExecuteNonQuery() != 1) return false;
        }
        else return false;
        using var audit = Command(connection, """
            INSERT INTO public.audit_logs(entity_type,entity_id,action,new_values) VALUES ($1,$2,$3,$4::jsonb)
            """, section, id, action, JsonSerializer.Serialize(new { actor }));
        audit.ExecuteNonQuery();
        tx.Commit();
        return true;
    }
}
