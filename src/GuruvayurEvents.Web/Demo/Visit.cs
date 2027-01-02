using Microsoft.AspNetCore.WebUtilities;

namespace GuruvayurEvents.Web.Demo;

public sealed class Visit(HttpContext context)
{
    public bool Malayalam { get; } = context.Request.Query["lang"] == "ml";
    public string Text(string english, string malayalam) => Malayalam ? malayalam : english;
    public string Url(string path) => Malayalam ? QueryHelpers.AddQueryString(path, "lang", "ml") : path;
    public string SwitchUrl()
    {
        var url = context.Request.Path.Value ?? "/";
        if (url == "/enquire")
        {
            foreach (var key in new[] { "service", "choice", "sent" })
                foreach (var value in context.Request.Query[key])
                    if (value != null) url = QueryHelpers.AddQueryString(url, key, value);
        }
        return Malayalam ? url : QueryHelpers.AddQueryString(url, "lang", "ml");
    }

    public string Title(DemoService service) => Text(service.Title, Categories[service.Key].Title);
    public record ServiceChoice(string Code, string English, string Malayalam);
    public record Category(string Title, string Intro, ServiceChoice[] Options);
    public static readonly Dictionary<string, Category> Categories = new()
    {
        ["flowers"] = new("പൂക്കളും അലങ്കാരവും", "അമ്പാടി ഫ്ലവർമാർട്ടിനൊപ്പം വിവാഹമാലകളും വേദിയിലേക്കുള്ള പൂക്കളും തിരഞ്ഞെടുക്കാം.", [
            new("garlands", "Wedding garlands", "വിവാഹമാലകൾ"),
            new("bouquet", "Bouquets and loose flowers", "പൂച്ചെണ്ടും പൂക്കളും"),
            new("decor", "Stage and car decoration", "വേദിയും കാറും അലങ്കരിക്കൽ")]),
        ["tours"] = new("യാത്രയും വാഹനങ്ങളും", "വിനായക ടൂർസിനോട് വാഹന സൗകര്യങ്ങളെക്കുറിച്ച് അന്വേഷിക്കാം.", [
            new("pickup", "Airport or station pickup", "വിമാനത്താവളം അല്ലെങ്കിൽ റെയിൽവേ സ്റ്റേഷൻ പിക്കപ്പ്"),
            new("transfer", "Wedding guest transfers", "വിവാഹ അതിഥികൾക്കുള്ള വാഹനം"),
            new("trip", "Day trips", "ഏകദിന യാത്രകൾ")]),
        ["stays"] = new("താമസം", "ക്ഷേത്രത്തിനോ വിവാഹവേദിക്കോ സമീപം കുടുംബത്തിന് അനുയോജ്യമായ താമസസൗകര്യം അന്വേഷിക്കാം.", [
            new("room", "Hotel rooms", "ഹോട്ടൽ മുറികൾ"),
            new("family", "Family suites or apartments", "കുടുംബത്തിനുള്ള സ്യൂട്ടുകൾ അല്ലെങ്കിൽ അപ്പാർട്ട്മെന്റുകൾ"),
            new("group", "Group accommodation", "സംഘങ്ങൾക്കുള്ള താമസം")]),
        ["halls"] = new("കല്യാണമണ്ഡപങ്ങൾ", "ചടങ്ങിനും സദ്യയ്ക്കും സ്വീകരണത്തിനും യോജിച്ച വേദി കണ്ടെത്താൻ സഹായിക്കാം.", [
            new("ceremony", "Ceremony hall", "വിവാഹമണ്ഡപം"),
            new("dining", "Dining hall", "ഊട്ടുപുര"),
            new("reception", "Reception venue", "സ്വീകരണ വേദി")]),
        ["makeup"] = new("വധുവിന്റെ മേക്കപ്പ്", "ചടങ്ങിന്റെ സമയത്തിന് അനുയോജ്യമായി വധുവിന്റെ ഒരുക്കങ്ങൾ ആസൂത്രണം ചെയ്യാം.", [
            new("bridal", "Bridal makeup", "വധുവിന്റെ മേക്കപ്പ്"),
            new("hair", "Hair and saree styling", "മുടി അലങ്കാരവും സാരി ഉടുപ്പിക്കലും"),
            new("guests", "Family styling", "കുടുംബാംഗങ്ങളുടെ ഒരുക്കം")]),
        ["photography"] = new("ഫോട്ടോഗ്രഫി", "ഒരുങ്ങുന്ന സമയം മുതൽ കുടുംബസംഗമം വരെയുള്ള നിമിഷങ്ങളിൽ ഏതൊക്കെ പകർത്തണമെന്ന് അറിയിക്കൂ.", [
            new("photos", "Wedding photography", "വിവാഹ ഫോട്ടോഗ്രഫി"),
            new("video", "Video and highlights", "വീഡിയോയും ഹൈലൈറ്റുകളും"),
            new("album", "Printed albums", "ഫോട്ടോ ആൽബങ്ങൾ")]),
        ["catering"] = new("ഭക്ഷണം", "അതിഥികൾക്ക് വേണ്ട ഭക്ഷണവും വിളമ്പേണ്ട സമയവും ഒരുമിച്ച് തീരുമാനിക്കാം.", [
            new("breakfast", "Breakfast", "പ്രഭാതഭക്ഷണം"),
            new("sadya", "Kerala sadya", "കേരള സദ്യ"),
            new("dinner", "Reception dinner", "സ്വീകരണ വിരുന്ന്")])
    };
}
