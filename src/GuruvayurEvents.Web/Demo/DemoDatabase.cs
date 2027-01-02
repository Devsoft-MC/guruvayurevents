using System.Text.Json;
using Npgsql;
using NpgsqlTypes;

namespace GuruvayurEvents.Web.Demo;

// Only the local demo can opt in. The SSH forward and development identity are fixed.
public sealed partial class DemoDatabase(string passfile)
{
    internal readonly string ConnectionString = new NpgsqlConnectionStringBuilder
    {
        Host = "127.0.0.1", Port = 15432, Database = "guruvayurevents_dev",
        Username = "ge_local_demo", Passfile = Path.GetFullPath(passfile),
        Timeout = 8, CommandTimeout = 15, ApplicationName = "GuruvayurEvents.LocalDemo"
    }.ConnectionString;

    // DemoStore serializes access. A second process cannot overwrite a newer revision.
    private readonly Dictionary<string, long> revisions = [];

    internal T Load<T>(string section)
    {
        using var connection = new NpgsqlConnection(ConnectionString);
        connection.Open();
        using var command = new NpgsqlCommand(
            "SELECT revision, payload FROM local_demo.state WHERE section = $1", connection);
        command.Parameters.AddWithValue(section);
        using var row = command.ExecuteReader();
        if (!row.Read()) throw new InvalidDataException($"Missing demo section {section}.");
        revisions[section] = row.GetInt64(0);
        return JsonSerializer.Deserialize<T>(row.GetString(1)) ?? throw new InvalidDataException();
    }

    internal void Save<T>(string section, T state)
    {
        using var connection = new NpgsqlConnection(ConnectionString);
        connection.Open();
        revisions[section] = WriteState(connection, section, state);
    }

    private long WriteState<T>(NpgsqlConnection connection, string section, T state)
    {
        using var command = new NpgsqlCommand("""
            UPDATE local_demo.state SET payload = $1, revision = revision + 1
            WHERE section = $2 AND revision = $3 RETURNING revision
            """, connection);
        command.Parameters.AddWithValue(NpgsqlDbType.Jsonb, JsonSerializer.Serialize(state));
        command.Parameters.AddWithValue(section);
        command.Parameters.AddWithValue(revisions[section]);
        if (command.ExecuteScalar() is not long revision)
            throw new InvalidOperationException("Demo data changed elsewhere. Restart the local demo to reload.");
        return revision;
    }
}
