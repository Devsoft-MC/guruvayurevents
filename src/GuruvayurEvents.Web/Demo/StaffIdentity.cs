using System.Security.Claims;
using Npgsql;

namespace GuruvayurEvents.Web.Demo;

public sealed partial class DemoStore
{
    private NpgsqlConnection StaffConnection()
    {
        var connection = new NpgsqlConnection(database!.ConnectionString);
        connection.Open();
        return connection;
    }

    private bool OwnerMissing()
    {
        using var connection = StaffConnection();
        using var command = new NpgsqlCommand(
            "SELECT NOT EXISTS (SELECT 1 FROM local_demo.staff_keys WHERE is_owner)", connection);
        return (bool)command.ExecuteScalar()!;
    }

    // Reject missing, ambiguous or modified grants until the matching application policy is reviewed.
    private Account? FindStaff(string username)
    {
        using var connection = StaffConnection();
        using var command = new NpgsqlCommand("""
            SELECT username,role_name,password_hash,version,is_active,permissions
            FROM local_demo.staff_directory WHERE username=$1
            """, connection);
        command.Parameters.AddWithValue(username);
        using var row = command.ExecuteReader();
        if (!row.Read() || row.IsDBNull(2) || row.IsDBNull(5)) return null;
        var role = row.GetString(1) == "Super Admin" ? StaffAccessRules.Owner : row.GetString(1);
        var permissions = role switch
        {
            StaffAccessRules.Owner => "bookings.manage,catalog.manage,payments.record,staff.manage",
            StaffAccessRules.Manager => "bookings.manage,catalog.manage",
            StaffAccessRules.Booking => "bookings.manage",
            StaffAccessRules.Accountant => "payments.record",
            _ => null
        };
        if (permissions != row.GetString(5)) return null;
        return new(row.GetString(0), role, row.GetString(2), row.GetGuid(3), row.GetBoolean(4));
    }

    private (StaffProfile[], StaffEvent[]) ReadStaff()
    {
        using var connection = StaffConnection();
        using var command = new NpgsqlCommand("""
            SELECT username,role_name,is_active FROM local_demo.staff_directory WHERE NOT is_owner ORDER BY username;
            SELECT created_at,actor,action,target FROM local_demo.staff_activity
            """, connection);
        using var row = command.ExecuteReader();
        List<StaffProfile> profiles = [];
        List<StaffEvent> events = [];
        while (row.Read()) profiles.Add(new(row.GetString(0), row.GetString(1), row.GetBoolean(2)));
        row.NextResult();
        while (row.Read()) events.Add(new(row.GetFieldValue<DateTimeOffset>(0), row.GetString(1),
            row.GetString(2), row.GetString(3)));
        return (profiles.ToArray(), events.ToArray());
    }

    private bool WriteStaff(ClaimsPrincipal actor, Account? previous, Account next, string description)
    {
        using var connection = StaffConnection();
        using var command = new NpgsqlCommand(
            "SELECT local_demo.staff_change($1::uuid,$2,$3::uuid,$4,$5,$6,$7,$8)", connection);
        command.Parameters.AddWithValue(actor.HasStaffAccount() ? actor.FindFirstValue(ClaimTypes.NameIdentifier)! : DBNull.Value);
        command.Parameters.AddWithValue(next.Username);
        command.Parameters.AddWithValue(previous == null ? DBNull.Value : previous.Version);
        command.Parameters.AddWithValue(next.Version);
        command.Parameters.AddWithValue(next.Role == StaffAccessRules.Owner ? "Super Admin" : next.Role);
        command.Parameters.AddWithValue(next.Hash);
        command.Parameters.AddWithValue(next.Active);
        command.Parameters.AddWithValue(description);
        return (bool)command.ExecuteScalar()!;
    }

    private bool StaffEventToDatabase(Guid? version, string action, string target, bool? authenticated = null)
    {
        using var connection = StaffConnection();
        using var command = new NpgsqlCommand("SELECT local_demo.staff_event($1::uuid,$2,$3,$4::boolean)", connection);
        command.Parameters.AddWithValue((object?)version ?? DBNull.Value);
        command.Parameters.AddWithValue(action);
        command.Parameters.AddWithValue(target);
        command.Parameters.AddWithValue((object?)authenticated ?? DBNull.Value);
        return (bool)command.ExecuteScalar()!;
    }
}
