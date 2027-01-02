using System.Security.Claims;
using System.Text.Json;
using Npgsql;

namespace GuruvayurEvents.Web.Demo;

public record VendorAssignment(string Reference, string Status);

public sealed partial class DemoStore
{
    public Vendor[] DirectoryVendors(ClaimsPrincipal actor)
    {
        using var connection = StaffConnection();
        using var command = new NpgsqlCommand("SELECT * FROM local_demo.vendor_list($1)", connection);
        command.Parameters.AddWithValue(StaffStamp(actor));
        using var row = command.ExecuteReader();
        List<Vendor> vendors = [];
        while (row.Read())
        {
            var vendor = new Vendor(checked((int)row.GetInt64(0)), row.GetString(1), row.GetString(2), row.GetBoolean(3))
            {
                Paused = row.GetBoolean(4), Contact = row.GetString(5), Phone = row.GetString(6),
                Email = row.GetString(7), Revision = row.GetString(8),
                History = JsonSerializer.Deserialize<VendorChange[]>(row.GetString(9)) ?? [],
                Assignments = JsonSerializer.Deserialize<VendorAssignment[]>(row.GetString(10)) ?? []
            };
            if (IsExternal(vendor)) vendors.Add(vendor);
        }
        return vendors.ToArray();
    }
}

public sealed partial class DemoDatabase
{
    // Until bookings use relational inventory, publish the same ID and availability to
    // the working copy in the transaction that saves the vendor. Contacts stay private.
    internal (string Result, DemoData? Data) EditVendor(Guid actor, DemoData data, Vendor next,
        VendorChange change, string revision)
    {
        using var connection = new NpgsqlConnection(ConnectionString);
        connection.Open();
        using var transaction = connection.BeginTransaction();
        using var command = new NpgsqlCommand(
            "SELECT local_demo.vendor_edit($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)", connection, transaction);
        command.Parameters.AddWithValue(actor);
        command.Parameters.AddWithValue(change.Action);
        command.Parameters.AddWithValue((long)next.Id);
        command.Parameters.AddWithValue(revision);
        command.Parameters.AddWithValue(next.Name);
        command.Parameters.AddWithValue(next.Service);
        command.Parameters.AddWithValue(next.Contact);
        command.Parameters.AddWithValue(next.Phone);
        command.Parameters.AddWithValue(next.Email);
        command.Parameters.AddWithValue(change.Reason);
        var id = checked((int)(long)command.ExecuteScalar()!);
        if (id <= 0)
            return (id switch { -1 => "forbidden", -3 => "duplicate", -4 => "stale", _ => "invalid" }, null);

        var published = next with { Id = id, Contact = "", Phone = "", Email = "" };
        var create = change.Action == "vendor";
        if (create && data.Vendors.Any(v => v.Id == id)) return ("stale", null);
        var updated = data with { Vendors = create ? [.. data.Vendors, published]
            : data.Vendors.Select(v => v.Id == id ? published : v).ToArray() };
        var version = WriteState(connection, "business", updated);
        transaction.Commit();
        revisions["business"] = version;
        return ("saved", updated);
    }
}
