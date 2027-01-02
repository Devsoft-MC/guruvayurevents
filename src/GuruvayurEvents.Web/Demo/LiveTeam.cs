using System.Security.Claims;
using System.Text.Json;
using System.Text.RegularExpressions;
using Microsoft.AspNetCore.Identity;

namespace GuruvayurEvents.Web.Demo;

// One writer (the single production web container). Environment accounts remain
// independent so a staff change cannot remove or replace the owner's login.
public sealed class LiveTeam
{
    public record Member(string Name, bool Booking, bool Active, Guid Version, string Hash);
    private readonly string file;
    private readonly object gate = new();
    private readonly IReadOnlyDictionary<string,string> fixedAccounts;
    private Member[] members;
    public string Owner { get; }

    public LiveTeam(IConfiguration config, IReadOnlyDictionary<string,string> accounts)
    {
        fixedAccounts = accounts;
        Owner = config["Enquiries:Owner"] ?? "";
        if (!accounts.ContainsKey(Owner)) throw new InvalidOperationException("Configure the existing owner account.");
        file = Path.Combine(config["Enquiries:TeamDirectory"] ?? throw new InvalidOperationException(), "team.json");
        members = File.Exists(file) ? JsonSerializer.Deserialize<Member[]>(File.ReadAllText(file))
            ?? throw new InvalidDataException() : [];
    }

    public Member[] Members { get { lock (gate) return members.ToArray(); } }
    public Member? Find(string name) => Members.FirstOrDefault(m => m.Name == name && m.Active);

    public bool Valid(ClaimsPrincipal user) =>
        user.FindFirst("team-version") is not { } stamp ||
        Find(user.Identity?.Name ?? "")?.Version.ToString() == stamp.Value;

    public bool Save(IFormCollection form)
    {
        var name = form["name"].ToString().Trim();
        var action = form["action"].ToString();
        var password = form["password"].ToString();
        if (!Regex.IsMatch(name, @"\A[a-z0-9][a-z0-9._-]{2,39}\z") ||
            fixedAccounts.Keys.Contains(name, StringComparer.OrdinalIgnoreCase)) return false;
        lock (gate)
        {
            var current = members.SingleOrDefault(m => m.Name == name);
            if (current == null ? action != "create" : current.Version.ToString() != form["revision"]) return false;
            var next = current ?? new Member(name, form["level"] == "booking", true, Guid.NewGuid(), "");
            switch (action)
            {
                case "create" when current == null:
                case "reset":
                    if (password.Length is < 12 or > 256 || string.IsNullOrWhiteSpace(password)) return false;
                    next = next with { Hash = new PasswordHasher<string>().HashPassword(name, password) };
                    break;
                case "disable": next = next with { Active = false }; break;
                case "enable": next = next with { Active = true }; break;
                case "booking": next = next with { Booking = true }; break;
                case "inbox": next = next with { Booking = false }; break;
                default: return false;
            }
            var updated = members.Where(m => m.Name != name).Append(next with { Version = Guid.NewGuid() }).ToArray();
            File.WriteAllText(file + ".tmp", JsonSerializer.Serialize(updated));
            File.Move(file + ".tmp", file, true);
            members = updated;
            return true;
        }
    }
}
