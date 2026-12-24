using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using MusicBar.Infrastructure;
using MusicBar.Models;

namespace MusicBar.Services;

/// <summary>One thing in the online gallery, as the server lists it (its links already absolute).</summary>
public sealed record GalleryItem(int Id, string Slug, string Type, string Category, string Name, string Description,
    string Author, string Accent, string[] Colors, string Style, int Downloads, string Sha256, long Size,
    string DownloadUrl, string? PreviewUrl, string PageUrl, IReadOnlyList<GalleryAsset>? Assets = null)
{
    public bool IsSkin => Type == "skin";
}

/// <summary>One of a gallery skin's layer files (a Lottie, an SVG, a picture), fetched into the skin's own folder.</summary>
public sealed record GalleryAsset(string Name, string Sha256, long Size, string Url);

/// <summary>A banner for the settings window: its picture and where a click goes (through the server, which counts it).</summary>
public sealed record AdBanner(int Id, string Title, string Alt, string ImageUrl, string ClickUrl, int Width, int Height);

/// <summary>What the gallery said to a look sent to it: when it took it, the page where its sender finishes it in the browser.</summary>
public sealed record SubmitResult(bool Ok, string Message, IReadOnlyList<string> Findings, string? FinishUrl = null);

/// <summary>
/// The online gallery (browse, install) and the banners shown in the settings. In this fork the
/// gallery is a static catalog on the project's GitHub Pages site: the same JSON shape the original
/// server answered, published as plain files, so browsing and one-click install work with no server
/// to run. MUSICBAR_SERVER can still point at a real gallery server instead; sharing needs one.
/// Every file installed from a gallery is checked against the SHA-256 that gallery lists, and a
/// skin must compile before it is kept.
/// </summary>
public sealed class Community(AppSettings settings)
{
    static readonly string? EnvServer = Environment.GetEnvironmentVariable("MUSICBAR_SERVER")?.TrimEnd('/');

    /// <summary>Where the gallery lives: a real server from MUSICBAR_SERVER, else this fork's static catalog.</summary>
    public static string Server { get; } = string.IsNullOrWhiteSpace(EnvServer) ? StaticGallery.TrimEnd('/') : EnvServer;

    /// <summary>True when a gallery answers at <see cref="Server"/> (the static catalog counts).</summary>
    public static bool HasServer => !string.IsNullOrWhiteSpace(Server);

    /// <summary>True for the static catalog: browse and install work, sharing and banners do not.</summary>
    public static bool IsStatic => string.IsNullOrWhiteSpace(EnvServer);

    /// <summary>The fork's skin gallery on the web: the same catalog, browsable in a browser.</summary>
    public const string StaticGallery = "https://tuantao.github.io/music-bar/";

    static string CacheFolder => Path.Combine(AppPaths.DataDir, "Cache", "Community");

    // Previews compiled at once: a quarter of the cores (one on a 4-thread laptop), so a page of skins
    // doesn't take the whole PC the way 30 compiles side by side did (#17).
    static readonly SemaphoreSlim CompileGate = new(Math.Clamp(Environment.ProcessorCount / 4, 1, 3));

    readonly AppSettings _s = settings;

    HttpClient Client(TimeSpan timeout)
    {
        var handler = new HttpClientHandler { AutomaticDecompression = DecompressionMethods.All };
        if (!string.IsNullOrWhiteSpace(_s.ProxyUrl))
        {
            handler.Proxy = new WebProxy(_s.ProxyUrl);
            handler.UseProxy = true;
        }
        var http = new HttpClient(handler) { Timeout = timeout };
        http.DefaultRequestHeaders.UserAgent.ParseAdd($"MusicBar/{UpdateService.Current}");
        return http;
    }

    /// <summary>The device's id for the gallery (random, made once): lets the server tell one person's floods from many people.</summary>
    public string Device
    {
        get
        {
            if (_s.CommunityDevice.Length == 0) _s.CommunityDevice = Guid.NewGuid().ToString("N");
            return _s.CommunityDevice;
        }
    }

    // ------------------------------------------------------------------ gallery

    public async Task<(IReadOnlyList<GalleryItem> Items, int Total)> GalleryAsync(string category, string sort, int page, CancellationToken ct)
    {
        if (!HasServer) return ([], 0);
        using var http = Client(TimeSpan.FromSeconds(15));
        var url = $"{Server}/api/v1/gallery?category={Uri.EscapeDataString(category)}&sort={Uri.EscapeDataString(sort)}&page={page}&size=30";
        using var response = await http.GetAsync(url, ct);
        response.EnsureSuccessStatusCode();
        using var doc = JsonDocument.Parse(await response.Content.ReadAsStringAsync(ct));
        var items = doc.RootElement.GetProperty("items").EnumerateArray().Select(Item).ToList();
        if (!IsStatic) return (items, doc.RootElement.GetProperty("total").GetInt32());
        // The static catalog is one file with everything in it: filter, sort and page here instead.
        var filtered = items
            .Where(i => category.Length == 0 || i.Category == category)
            .OrderByDescending(i => i.Downloads)
            .ToList();
        return (filtered.Skip((page - 1) * 30).Take(30).ToList(), filtered.Count);
    }

    /// <summary>One item by its slug (a musicbar:// link names it so); null when the gallery has no such item.</summary>
    public async Task<GalleryItem?> ItemAsync(string slug, CancellationToken ct)
    {
        if (!HasServer) return null;
        if (IsStatic)
        {
            var (items, _) = await GalleryAsync("", "popular", 1, ct);
            var all = items.ToList();
            for (int page = 2; all.Count < 1000 && items.Count == 30; page++)
            {
                (items, _) = await GalleryAsync("", "popular", page, ct);
                all.AddRange(items);
            }
            return all.FirstOrDefault(i => i.Slug == slug);
        }
        using var http = Client(TimeSpan.FromSeconds(15));
        using var response = await http.GetAsync($"{Server}/api/v1/items/{Uri.EscapeDataString(slug)}", ct);
        if (response.StatusCode == HttpStatusCode.NotFound) return null;
        response.EnsureSuccessStatusCode();
        using var doc = JsonDocument.Parse(await response.Content.ReadAsStringAsync(ct));
        return Item(doc.RootElement);
    }

    static GalleryItem Item(JsonElement e) => new(
        e.GetProperty("id").GetInt32(), Str(e, "slug"), Str(e, "type"), Str(e, "category"), Str(e, "name"),
        Str(e, "description"), Str(e, "author"), Str(e, "accent"),
        e.TryGetProperty("colors", out var c) && c.ValueKind == JsonValueKind.Array ? c.EnumerateArray().Select(x => x.GetString() ?? "").ToArray() : [],
        Str(e, "style"), e.TryGetProperty("downloads", out var d) ? d.GetInt32() : 0, Str(e, "sha256"),
        e.TryGetProperty("size", out var z) ? z.GetInt64() : 0, Absolute(Str(e, "download_url"))!,
        Absolute(Str(e, "preview_url")), Absolute(Str(e, "page_url"))!,
        e.TryGetProperty("assets", out var a) && a.ValueKind == JsonValueKind.Array
            ? a.EnumerateArray().Where(x => x.ValueKind == JsonValueKind.Object)
                .Select(x => new GalleryAsset(Str(x, "name"), Str(x, "sha256"), x.TryGetProperty("size", out var s) && s.ValueKind == JsonValueKind.Number ? s.GetInt64() : 0,
                    Absolute(Str(x, "url")) ?? ""))
                .ToList()
            : null);

    // What a layer file may be called: the names the gallery takes (letters, digits, . _ -, a known kind; a lyric style's
    // own fonts too since 2.2).
    static readonly System.Text.RegularExpressions.Regex AssetName = new(
        @"^[A-Za-z0-9][A-Za-z0-9_.-]{0,62}\.(json|lottie|svg|png|jpe?g|webp|gif|ttf|otf)$",
        System.Text.RegularExpressions.RegexOptions.IgnoreCase | System.Text.RegularExpressions.RegexOptions.CultureInvariant);

    /// <summary>
    /// A gallery skin's layer files, into the folder beside it (Skins\<name>\), each checked against the SHA-256 the
    /// gallery lists. Written before the skin itself, so the skin never shows up without them.
    /// </summary>
    async Task FetchAssetsAsync(GalleryItem item, string skinFile, CancellationToken ct)
    {
        if (item.Assets is not { Count: > 0 } assets) return;
        if (assets.Count > 8) throw new InvalidDataException("too many layer files");
        var folder = SkinLibrary.AssetFolder(skinFile);
        Directory.CreateDirectory(folder);
        using var http = Client(TimeSpan.FromSeconds(60));
        foreach (var asset in assets)
        {
            if (!AssetName.IsMatch(asset.Name) || asset.Sha256.Length != 64 || !asset.Url.StartsWith(Server + "/", StringComparison.Ordinal))
                throw new InvalidDataException($"the gallery lists a layer file MusicBar doesn't take: {asset.Name}");
            var bytes = await http.GetByteArrayAsync(asset.Url, ct);
            if (bytes.Length > 32 * 1024 * 1024) throw new InvalidDataException("layer file too large");
            var sha = Convert.ToHexString(SHA256.HashData(bytes)).ToLowerInvariant();
            if (sha != asset.Sha256) throw new InvalidDataException($"{asset.Name} doesn't match the gallery's checksum");
            await File.WriteAllBytesAsync(Path.Combine(folder, asset.Name), bytes, ct);
        }
        Log.Info($"Gallery skin layers fetched: {assets.Count} file(s) into {Path.GetFileName(folder)}\\");
    }

    /// <summary>
    /// The item's file as text, checked against the SHA-256 the gallery lists. A preview fetch (a skin's code
    /// to draw its tile) says so, and the server doesn't count it as a download.
    /// </summary>
    public async Task<string> FetchAsync(GalleryItem item, CancellationToken ct, bool preview = false)
    {
        if (!HasServer) throw new InvalidDataException("The online gallery is off in this fork.");
        using var http = Client(TimeSpan.FromSeconds(20));
        var bytes = await http.GetByteArrayAsync(preview ? item.DownloadUrl + "?preview=1" : item.DownloadUrl, ct);
        // The gallery takes skins up to 4 MB since 1.8.5 (64 KB before; older apps aren't shown the bigger ones).
        if (bytes.Length > 4 * 1024 * 1024) throw new InvalidDataException("file too large");
        var sha = Convert.ToHexString(SHA256.HashData(bytes)).ToLowerInvariant();
        if (item.Sha256.Length > 0 && sha != item.Sha256) throw new InvalidDataException("the file doesn't match the gallery's checksum");
        return new UTF8Encoding(false, true).GetString(bytes);
    }

    /// <summary>
    /// A gallery skin's shader for its tile: compiled once and kept by the file's checksum (and what the
    /// compiler was given), so the tile starts at once the next time, without downloading it again. Null
    /// when the skin doesn't compile.
    /// </summary>
    /// <summary>Whether this skin's compiled preview is already kept here, so its tile needs no picture while it loads.</summary>
    public static bool PreviewShaderKept(GalleryItem item)
        => item.Sha256.Length == 64 && File.Exists(Path.Combine(CacheFolder, $"{item.Sha256[..32]}-{SkinLibrary.CompilerKey}.cso"));

    /// <summary>
    /// A gallery skin compiled for its tile, with the headroom it draws and the engine features it needs: a tile
    /// that stages it without them shows a bar with its top cut off, or nothing at all for a 2.0 skin.
    /// </summary>
    public async Task<(byte[]? Bytecode, int Headroom, SkinFeatures? Features)> PreviewShaderAsync(GalleryItem item, CancellationToken ct)
    {
        var kept = item.Sha256.Length == 64 ? Path.Combine(CacheFolder, $"{item.Sha256[..32]}-{SkinLibrary.CompilerKey}.cso") : null;
        if (kept != null && File.Exists(kept) && File.Exists(kept + ".head"))
        {
            var noted = await File.ReadAllTextAsync(kept + ".head", ct);
            return (await File.ReadAllBytesAsync(kept, ct), SkinLibrary.HeadroomOf(noted), SkinLibrary.FeaturesOf(noted));
        }
        var text = await FetchAsync(item, ct, preview: true);
        int headroom = SkinLibrary.HeadroomOf(text);
        var features = SkinLibrary.FeaturesOf(text);
        var header = string.Join("\n", text.Split('\n').Take(40).Select(l => l.Trim()).Where(l => l.StartsWith("//!", StringComparison.Ordinal)));
        byte[]? bytecode;
        await CompileGate.WaitAsync(ct);
        try
        {
            bytecode = await Task.Run(() => SkinLibrary.Compile(text, out _), ct);
        }
        finally
        {
            CompileGate.Release();
        }
        if (bytecode != null && kept != null)
        {
            SkinLibrary.Keep(kept, bytecode);
            try
            {
                await File.WriteAllTextAsync(kept + ".head", header, ct);
            }
            catch (IOException)
            {
            }
        }
        return (bytecode, headroom, features);
    }

    /// <summary>Downloads and keeps an item: a skin into the skins folder once it compiles, a preset into the presets folder.</summary>
    public async Task<string> InstallAsync(GalleryItem item, CancellationToken ct)
    {
        var text = await FetchAsync(item, ct);
        var name = LookPresets.SafeName(item.Slug);
        if (item.IsSkin)
        {
            // Kept once compiled, so the skin starts at once when it is put on. (A lyric style may have nothing to compile.)
            var file = name + ".hlsl";
            var info = await Task.Run(() => SkinLibrary.FromSource(file, text), ct);
            if (!info.Works) throw new InvalidDataException(info.Error ?? "the skin doesn't compile");
            Directory.CreateDirectory(SkinLibrary.Folder);
            await FetchAssetsAsync(item, file, ct);
            await File.WriteAllTextAsync(Path.Combine(SkinLibrary.Folder, file), text, new UTF8Encoding(false), ct);
            Log.Info($"Gallery skin installed: {file} ({info.Bytecode?.Length ?? 0} bytes of shader)");
            return file;
        }
        if (LookPresets.Save(name, text) is not { } preset) throw new InvalidDataException("not a MusicBar preset");
        return preset.File;
    }

    /// <summary>A picture from the server (a preview or a banner), cached on disk by its address.</summary>
    public async Task<byte[]?> ImageAsync(string url, CancellationToken ct)
    {
        if (!HasServer) return null;
        try
        {
            Directory.CreateDirectory(CacheFolder);
            var path = Path.Combine(CacheFolder, Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(url)))[..32]);
            if (File.Exists(path) && DateTime.UtcNow - File.GetLastWriteTimeUtc(path) < TimeSpan.FromDays(3))
                return await File.ReadAllBytesAsync(path, ct);
            using var http = Client(TimeSpan.FromSeconds(15));
            var bytes = await http.GetByteArrayAsync(url, ct);
            if (bytes.Length > 4 * 1024 * 1024) return null;
            await File.WriteAllBytesAsync(path, bytes, ct);
            return bytes;
        }
        catch (Exception ex) when (ex is HttpRequestException or IOException or TaskCanceledException)
        {
            return null;
        }
    }

    // ------------------------------------------------------------------ sharing

    /// <summary>
    /// The files a skin's layers draw (its //! layer lines; a lyric style's fonts too), read from the skin's own folder to
    /// go along when it is shared. Missing names the first one that isn't there (nothing is sent then).
    /// </summary>
    public static (List<(string Name, byte[] Data)> Files, string? Missing) LayerFiles(SkinInfo skin)
    {
        var files = new List<(string Name, byte[] Data)>();
        var folder = SkinLibrary.AssetFolder(skin.File);
        foreach (var name in skin.Files)
        {
            var path = Path.Combine(folder, name);
            if (!File.Exists(path)) return (files, name);
            files.Add((Path.GetFileName(name), File.ReadAllBytes(path)));
        }
        return (files, null);
    }

    /// <summary>The gallery's limits for a skin's layer files: how many, and their size together.</summary>
    public const int LayerFilesMax = 8;
    public const long LayerBytesMax = 16L * 1024 * 1024;

    /// <summary>
    /// Uploads a skin or a preset to the gallery as a draft. The server scans it as it always did, keeps it for a day
    /// and answers with a page of its own: the person finishes there in the browser, signed in with their Google account,
    /// and only then does the look wait for review. So nothing is shared under a name typed into the app any more; the
    /// nickname, if one was set before, still goes along for the page to offer while the site has no accounts.
    /// </summary>
    public async Task<SubmitResult> SubmitAsync(string fileName, byte[] file, string name, string description, string category,
        byte[]? previewPng, byte[]? clipMp4, CancellationToken ct, IReadOnlyList<(string Name, byte[] Data)>? layers = null)
    {
        if (!HasServer) return new SubmitResult(false, "refused", ["The online gallery is off in this fork."]);
        using var http = Client(TimeSpan.FromSeconds(layers is { Count: > 0 } ? 180 : 60));
        using var form = new MultipartFormDataContent
        {
            { new StringContent(name), "name" },
            { new StringContent(_s.CommunityNickname), "nickname" },
            { new StringContent(description), "description" },
            { new StringContent(category), "category" },
            { new StringContent(Device), "device" },
            { new ByteArrayContent(file), "file", fileName },
        };
        if (previewPng != null) form.Add(new ByteArrayContent(previewPng), "preview", "preview.png");
        // The animated preview (since 1.8.6): the gallery shows it on the look's card; the server checks and cleans it.
        if (clipMp4 != null) form.Add(new ByteArrayContent(clipMp4), "clip", "clip.mp4");
        // A skin's layer files (since 2.0.3), one part each: the server scans them and checks them against its layer lines.
        foreach (var (layerName, data) in layers ?? []) form.Add(new ByteArrayContent(data), "assets", layerName);
        try
        {
            using var response = await http.PostAsync($"{Server}/api/v1/drafts", form, ct);
            var body = await response.Content.ReadAsStringAsync(ct);
            using var doc = JsonDocument.Parse(body);
            var findings = doc.RootElement.TryGetProperty("findings", out var f) && f.ValueKind == JsonValueKind.Array
                ? f.EnumerateArray().Select(x => Str(x, "message") + (Str(x, "where") is { Length: > 0 } w ? $" ({w})" : "")).ToList()
                : [];
            bool ok = doc.RootElement.TryGetProperty("ok", out var o) && o.ValueKind == JsonValueKind.True;
            var url = ok ? FinishPage(Str(doc.RootElement, "url")) : null;
            Log.Info($"Gallery draft '{name}': {(url != null ? "uploaded" : "refused")} {(int)response.StatusCode}");
            if (url == null)
                return new SubmitResult(false, response.StatusCode == HttpStatusCode.TooManyRequests ? "rate" : "refused", findings);
            return new SubmitResult(true, "", findings, url);
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or JsonException)
        {
            Log.Error("Sending to the gallery failed", ex);
            return new SubmitResult(false, "network", [ex.Message]);
        }
    }

    // ------------------------------------------------------------------ banners

    public async Task<(IReadOnlyList<AdBanner> Ads, double Seconds)> AdsAsync(CancellationToken ct)
    {
        if (!HasServer || IsStatic) return ([], 8);
        try
        {
            using var http = Client(TimeSpan.FromSeconds(10));
            using var doc = JsonDocument.Parse(await http.GetStringAsync($"{Server}/api/v1/ads", ct));
            var ads = doc.RootElement.GetProperty("ads").EnumerateArray()
                .Select(a => new AdBanner(a.GetProperty("id").GetInt32(), Str(a, "title"), Str(a, "alt"), Absolute(Str(a, "image_url"))!,
                    Absolute(Str(a, "click_url"))!, a.GetProperty("width").GetInt32(), a.GetProperty("height").GetInt32()))
                .Where(a => a.ClickUrl.StartsWith(Server, StringComparison.OrdinalIgnoreCase))
                .ToList();
            double seconds = doc.RootElement.TryGetProperty("rotate_seconds", out var s) ? Math.Clamp(s.GetDouble(), 4, 60) : 8;
            return (ads, seconds);
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or JsonException or KeyNotFoundException or InvalidOperationException)
        {
            return ([], 8);
        }
    }

    /// <summary>Tells the server a banner was seen (it counts one a person an hour).</summary>
    public async Task SeenAsync(AdBanner ad)
    {
        if (!HasServer) return;
        try
        {
            using var http = Client(TimeSpan.FromSeconds(10));
            using var _ = await http.PostAsync($"{Server}/api/v1/ads/{ad.Id}/seen", null);
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException)
        {
        }
    }

    static string Str(JsonElement e, string key) =>
        e.TryGetProperty(key, out var v) && v.ValueKind == JsonValueKind.String ? v.GetString() ?? "" : "";

    /// <summary>
    /// The draft's finishing page, on the server this app talks to. The browser is only ever sent to that one kind of
    /// page, whatever else an answer might hold; its path is taken even from a full address, so a test server that
    /// calls itself by another name still works.
    /// </summary>
    static string? FinishPage(string link)
    {
        var path = link.StartsWith('/') ? link
            : Uri.TryCreate(link, UriKind.Absolute, out var uri) && (uri.Scheme == Uri.UriSchemeHttps || uri.Scheme == Uri.UriSchemeHttp) ? uri.AbsolutePath
            : "";
        return System.Text.RegularExpressions.Regex.IsMatch(path, "^/submit/finish/[A-Za-z0-9_-]{20,64}$") ? Server + path : null;
    }

    /// <summary>A link from the server made absolute; only links to the server itself are kept.</summary>
    static string? Absolute(string link)
    {
        if (string.IsNullOrEmpty(link)) return null;
        if (link.StartsWith('/')) return Server + link;
        return link.StartsWith(Server + "/", StringComparison.OrdinalIgnoreCase) ? link : null;
    }
}
