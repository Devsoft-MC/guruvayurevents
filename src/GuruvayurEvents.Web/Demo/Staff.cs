using System.Globalization;
using System.Security.Claims;
using System.Text.Json;
using Microsoft.AspNetCore.Identity;

namespace GuruvayurEvents.Web.Demo;

public static class StaffAccessRules
{
    public const string Owner = "Administrator";
    public const string Manager = "Manager";
    public const string Booking = "Booking Staff";
    public const string Flowers = "Flowers";
    public const string Transport = "Transport";
    public const string Accountant = "Accountant";

    public static readonly IReadOnlyDictionary<string, string> Roles = new Dictionary<string, string>
    {
        [Manager] = "Manage all seven services, bookings, vendors, room rates and fleet.",
        [Booking] = "Enter customer enquiries, quote, confirm and cancel bookings across all seven services.",
        [Accountant] = "Review confirmed bookings and record full payments."
    };

    public static string Description(string role) => role switch
    {
        Owner => "Super Admin · Full access including staff management.",
        Flowers => "Manage only flower orders, quotations and fulfilment.",
        Transport => "Manage only trips, quotations, vehicles and drivers.",
        _ => Roles[role]
    };

    public static bool HasStaffAccount(this ClaimsPrincipal user) =>
        Guid.TryParse(user.FindFirstValue(ClaimTypes.NameIdentifier), out _);

    public static string Role(this ClaimsPrincipal user) => user.FindFirstValue(ClaimTypes.Role) ?? "";
    public static string Home(string role) => role switch
    {
        Flowers => "/admin/flowers", Transport => "/admin/tours", Accountant => "/admin/payments",
        _ => "/admin"
    };
    public static bool ServiceAllowed(string role, string key) => role switch
    {
        Owner or Manager or Booking => true, Flowers => key == "flowers", Transport => key == "tours", _ => false
    };
    public static bool PageAllowed(string role, string section) => section switch
    {
        "" => role is Owner or Manager or Booking,
        "staff" => role == Owner,
        "enquiries" or "customers" => role is Owner or Manager or Booking,
        "account" => role is Owner or Flowers or Transport || Roles.ContainsKey(role),
        "bookings" => role is Owner or Manager or Booking or Flowers or Transport,
        "payments" => role is Owner or Accountant,
        "rooms" or "vendors" => role is Owner or Manager,
        _ => DemoService.All.Any(s => s.Key == section && ServiceAllowed(role, s.Key))
    };

    public static bool CanAct(string role, string operation, string? service) => operation switch
    {
        "reset" or "vendor-login" => role == Owner,
        "listing-approve" or "listing-return" => role is Owner or Manager,
        "paid" or "service-paid" => role is Owner or Accountant,
        "service-quote" or "service-keep" or "service-confirm" or "service-cancel" or "service-request" =>
            service != null && ServiceAllowed(role, service),
        "flower-request" or "flower-stage" => ServiceAllowed(role, "flowers"),
        "trip-request" or "trip-stage" => ServiceAllowed(role, "tours"),
        "fleet-add" or "fleet-pause" or "fleet-resume" => role is Owner or Manager or Transport,
        "vendor" or "profile" or "approve" or "pause" or "resume" or "room" or "rate" => role is Owner or Manager,
        "request" or "confirm" or "keep" or "cancel" or "hall-request" or "makeup-request" or "photo-request" or
        "photo-stage" or "catering-request" or "catering-stage" => role is Owner or Manager or Booking,
        _ => false
    };
}

public record StaffProfile(string Username, string Role, bool Active);
public record StaffEvent(DateTimeOffset At, string Actor, string Action, string Target);

public sealed partial class DemoStore
{
    private sealed record Account(string Username, string Role, string Hash, Guid Version, bool Active);
    private sealed record DirectoryData(Account[] Accounts, StaffEvent[] Events);
    private readonly PasswordHasher<string> hasher = new();
    private readonly string staffPath = Path.ChangeExtension(path, "staff.json");
    private DirectoryData? directory;
    private DirectoryData DirectoryState => directory ??= LoadDirectory();

    private DirectoryData LoadDirectory()
    {
        DirectoryData state = File.Exists(staffPath)
            ? JsonSerializer.Deserialize<DirectoryData>(File.ReadAllText(staffPath)) ?? throw new InvalidDataException()
            : new([], []);
        // Preserve existing account privileges. Legacy single-service roles stay restricted.
        return state with { Accounts = state.Accounts.Select(a => a.Role switch
        {
            "Operations" => a with { Role = StaffAccessRules.Manager },
            "Finance" => a with { Role = StaffAccessRules.Accountant },
            _ => a
        }).ToArray() };
    }

    public bool UsesPostgres => database != null;

    public bool NeedsOwner
    {
        get { lock (gate) return UsesPostgres ? OwnerMissing() : !DirectoryState.Accounts.Any(a => a.Role == StaffAccessRules.Owner); }
    }

    public (StaffProfile[] People, StaffEvent[] Events) StaffDirectory()
    {
        lock (gate)
            return UsesPostgres ? ReadStaff() : (DirectoryState.Accounts.Where(a => a.Role != StaffAccessRules.Owner).Select(a => new StaffProfile(a.Username, a.Role, a.Active)).ToArray(),
                DirectoryState.Events.Reverse().Take(50).ToArray());
    }

    private void Record(string actor, string action, string target, Account[]? accounts = null)
    {
        var state = new DirectoryData(accounts ?? DirectoryState.Accounts,
            [.. DirectoryState.Events.TakeLast(499), new(DateTimeOffset.UtcNow, actor, action, target)]);
        var temp = staffPath + ".tmp";
        using (var stream = new FileStream(temp, FileMode.Create, FileAccess.Write, FileShare.None))
        {
            if (!OperatingSystem.IsWindows()) File.SetUnixFileMode(temp, UnixFileMode.UserRead | UnixFileMode.UserWrite);
            JsonSerializer.Serialize(stream, state);
        }
        File.Move(temp, staffPath, true);
        directory = state;
    }

    public ClaimsPrincipal? Login(string username, string password)
    {

        lock (gate)
        {
            var account = UsesPostgres ? FindStaff(username.Trim().ToLowerInvariant()) : DirectoryState.Accounts.FirstOrDefault(a => a.Active &&
                a.Username.Equals(username.Trim(), StringComparison.OrdinalIgnoreCase));
            var valid = account is { Active: true } && password.Length is > 0 and <= 256 &&
                hasher.VerifyHashedPassword(account.Username, account.Hash, password) != PasswordVerificationResult.Failed;
            if (UsesPostgres && !StaffEventToDatabase(account?.Version, "Signed in", account?.Role ?? "", valid)) return null;
            if (!valid || account == null) return null;
            if (!UsesPostgres) Record(account.Username, "Signed in", account.Role);
            return new ClaimsPrincipal(new ClaimsIdentity(
                [new Claim(ClaimTypes.NameIdentifier, account.Version.ToString()),
                 new Claim(ClaimTypes.Name, account.Username), new Claim(ClaimTypes.Role, account.Role)], "LocalDemo"));
        }
    }

    public bool CurrentStaff(ClaimsPrincipal user)
    {
        lock (gate)
        {
            var id = user.FindFirstValue(ClaimTypes.NameIdentifier);
            if (id == "local-demo") return user.IsInRole(StaffAccessRules.Owner) && NeedsOwner;
            if (!Guid.TryParse(id, out var version)) return false;
            if (UsesPostgres) return FindStaff(user.Identity?.Name ?? "") is { Active: true } current &&
                current.Version == version && current.Role == user.Role();
            return DirectoryState.Accounts.Any(a =>
                a.Active && a.Version == version && a.Role == user.Role() && a.Username == user.Identity?.Name);
        }
    }

    public string ChangeStaff(ClaimsPrincipal actor, string operation, IFormCollection form)
    {
        lock (gate)
        {
            var own = operation == "change-password";
            if (!CurrentStaff(actor)) return "forbidden";
            var setup = operation == "setup-owner";
            var shortcut = actor.FindFirstValue(ClaimTypes.NameIdentifier) == "local-demo";
            if ((setup && !shortcut) || (own && shortcut)) return "forbidden";
            if (!own && !actor.IsInRole(StaffAccessRules.Owner)) return "forbidden";
            var name = own ? actor.Identity!.Name! : form["username"].ToString().Trim().ToLowerInvariant();
            var role = setup ? StaffAccessRules.Owner : form["role"].ToString();
            var password = form["password"].ToString();
            var existing = UsesPostgres ? FindStaff(name) : DirectoryState.Accounts.FirstOrDefault(a => a.Username == name);
            if (operation is "create" or "role" && !StaffAccessRules.Roles.ContainsKey(role)) return "invalid";
            if (!own && existing?.Role == StaffAccessRules.Owner) return "forbidden";
            if (setup && password != form["confirm"].ToString()) return "mismatch";
            if (operation is "setup-owner" or "create" or "password" or "change-password" &&
                (password.Length is < 12 or > 256 || string.IsNullOrWhiteSpace(password))) return "staff-password";
            Account updated;
            string description;
            if (setup || operation == "create")
            {
                if (name.Length is < 3 or > 40 || name is "admin" or "local-demo" ||
                    !name.All(c => char.IsAsciiLetterOrDigit(c) || c is '.' or '_' or '-')) return "staff-name";
                if (existing != null) return "duplicate";
                updated = new(name, role, hasher.HashPassword(name, password), Guid.NewGuid(), true);
                description = "Created · " + role;
            }
            else
            {
                if (existing == null) return "invalid";
                updated = existing with { Version = Guid.NewGuid() };
                switch (operation)
                {
                    case "role" when existing.Role != role:
                        updated = updated with { Role = role };
                        description = $"Role changed · {existing.Role} → {role}";
                        break;
                    case "suspend" when existing.Active:
                    case "resume" when !existing.Active:
                        updated = updated with { Active = !existing.Active };
                        description = updated.Active ? "Reactivated" : "Suspended";
                        break;
                    case "change-password":
                    case "password":
                        if (own && hasher.VerifyHashedPassword(name, existing.Hash, form["current"].ToString())
                            == PasswordVerificationResult.Failed) return "incorrect";
                        updated = updated with { Hash = hasher.HashPassword(name, password) };
                        description = own ? "Changed password" : "Reset password";
                        break;
                    default: return "invalid";
                }
            }
            if (UsesPostgres) return WriteStaff(actor, existing, updated, description) ? "saved" : "invalid";
            Record(actor.Identity!.Name!, description, name,
                [.. DirectoryState.Accounts.Where(a => a.Username != name).Append(updated).OrderBy(a => a.Username)]);
            return "saved";
        }
    }

    public string StaffAction(ClaimsPrincipal actor, string operation, IFormCollection form, bool hosted)
    {
        lock (gate)
        {
            if (!hosted && !CurrentStaff(actor)) return "forbidden";
            int.TryParse(form["id"].ToString().Trim(), NumberStyles.None, CultureInfo.InvariantCulture, out var id);
            // For changes to a booking, determine scope from the stored record, never the submitted service.
            var service = operation is "service-quote" or "service-keep" or "service-confirm" or "service-cancel" or "service-paid"
                ? data.Requests.FirstOrDefault(r => r.Id == id)?.Service : form["service"].ToString().Trim();
            if (!StaffAccessRules.CanAct(actor.Role(), operation, service)) return "forbidden";
            if (UsesPostgres && operation is ("vendor" or "profile" or "approve" or "pause" or "resume"))
                return ManageVendor(operation, id, key => form[key].ToString().Trim(), staff: StaffStamp(actor));
            if (UsesPostgres && operation is ("reset" or "vendor-login" or "listing-approve" or "listing-return"))
                return "forbidden";
            var result = Apply(operation, form);
            if (!hosted && result == "saved")
            {
                var target = DemoService.All.Any(s => s.Key == service) ? service : "";
                var detail = id > 0 ? $"{target} #{id}".Trim() : target ?? "";
                if (UsesPostgres)
                    StaffEventToDatabase(Guid.Parse(actor.FindFirstValue(ClaimTypes.NameIdentifier)!), operation, detail);
                else Record(actor.Identity!.Name!, operation, detail);
            }
            return result;
        }
    }
}
