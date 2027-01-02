using System.Globalization;
using System.Net;
using System.Net.Mail;
using Npgsql;

const string cursor = "/state/last-id";
const string addressFile = "/config/address";
var passwordFile = args is ["activate"] ? "/config/password.pending" : "/config/password";
const string link = "https://www.guruvayurevents.com/admin/enquiries";
var address = File.ReadAllText(addressFile).Trim();
using var db = NpgsqlDataSource.Create(File.ReadAllText("/config/database").Trim());

async Task Send(string subject, string message)
{
    using var smtp = new SmtpClient("smtp.gmail.com", 587)
    {
        EnableSsl = true,
        Credentials = new NetworkCredential(address, File.ReadAllText(passwordFile).Trim())
    };
    using var mail = new MailMessage(address, address, subject, message + "\n\nStaff dashboard\n" + link);
    using var timeout = new CancellationTokenSource(TimeSpan.FromSeconds(35));
    await smtp.SendMailAsync(mail, timeout.Token);
}

static void Save(long id)
{
    File.WriteAllText(cursor + ".tmp", id.ToString(CultureInfo.InvariantCulture));
    File.Move(cursor + ".tmp", cursor, true);
}

async Task<long> Latest()
{
    using var command = db.CreateCommand("SELECT coalesce(max(id),0) FROM public.customer_enquiries WHERE subject='Web enquiry v1'");
    return (long)(await command.ExecuteScalarAsync())!;
}

if (args is ["check"])
{
    await Latest();
    Console.WriteLine("Read-only database check passed.");
    return;
}
if (args is ["activate"])
{
    var latest = await Latest();
    await Send("Guruvayur Events | Email test", "This is a test of the new enquiry alerts.");
    if (!File.Exists(cursor)) Save(latest);
    return;
}

while (true)
{
    try
    {
        var last = long.Parse(File.ReadAllText(cursor), CultureInfo.InvariantCulture);
        using var command = db.CreateCommand("""
            SELECT id, enquiry_text::jsonb->>'Reference' FROM public.customer_enquiries
            WHERE subject='Web enquiry v1' AND id > $1 ORDER BY id LIMIT 20
            """);
        command.Parameters.AddWithValue(last);
        using var rows = await command.ExecuteReaderAsync();
        while (await rows.ReadAsync())
        {
            var reference = rows.GetString(1);
            if (reference.Length != 19 || !reference.StartsWith("GE-", StringComparison.Ordinal)
                || !reference.Skip(3).All(char.IsAsciiHexDigit)) reference = "See dashboard";
            await Send("Guruvayur Events | New enquiry", $"A new enquiry is ready for follow-up. Reference: {reference}");
            Save(rows.GetInt64(0));
        }
    }
    catch (Exception ex) when (ex is IOException or NpgsqlException or SmtpException or OperationCanceledException)
    {
        Console.Error.WriteLine($"Enquiry notification failed ({ex.GetType().Name}). Retrying in one minute.");
    }
    await Task.Delay(TimeSpan.FromMinutes(1));
}
