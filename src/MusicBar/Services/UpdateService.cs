using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Reflection;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Threading;
using System.Threading.Tasks;
using MusicBar.Infrastructure;
using MusicBar.Models;

namespace MusicBar.Services;

/// <summary>A release newer than this copy; <see cref="Setup"/> is the installer's download URL on GitHub Releases.</summary>
public sealed record ReleaseInfo(Version Version, string Tag, string Notes, string Page, Uri? Setup, long SetupSize, string? SetupSha256, Uri? SetupFallback = null);

/// <summary>
/// Looks for a newer MusicBar and installs it: the installed copy downloads the new installer and
/// runs it quietly (it closes MusicBar and opens the new one); a portable copy is pointed at the
/// download page instead. Updates come only from GitHub Releases (tuantao/music-bar); the original
/// author's website is no longer consulted.
/// </summary>
public sealed class UpdateService
{
    const string LatestReleasePage = "https://github.com/tuantao/music-bar/releases/latest";
    const string ChangelogRaw = "https://raw.githubusercontent.com/tuantao/music-bar/main/CHANGELOG.md";

    readonly AppSettings _settings;

    public UpdateService(AppSettings settings) => _settings = settings;

    /// <summary>This copy's version (major.minor.build).</summary>
    public static Version Current
    {
        get
        {
            var v = Assembly.GetExecutingAssembly().GetName().Version ?? new Version(0, 0, 0);
            return new Version(v.Major, v.Minor, Math.Max(0, v.Build));
        }
    }

    /// <summary>Installed by the installer (its uninstaller sits beside the app), rather than unzipped.</summary>
    public static bool IsInstalled => File.Exists(Path.Combine(AppContext.BaseDirectory, "unins000.exe"));

    HttpClient Client(TimeSpan timeout, bool redirect = true)
    {
        var handler = new HttpClientHandler { AutomaticDecompression = DecompressionMethods.All, AllowAutoRedirect = redirect };
        if (!string.IsNullOrWhiteSpace(_settings.ProxyUrl))
        {
            handler.Proxy = new WebProxy(_settings.ProxyUrl);
            handler.UseProxy = true;
        }

        var http = new HttpClient(handler) { Timeout = timeout };
        // GitHub's API turns away requests without a user agent.
        http.DefaultRequestHeaders.UserAgent.ParseAdd($"MusicBar/{Current} (+https://github.com/tuantao/music-bar)");
        http.DefaultRequestHeaders.Accept.ParseAdd("application/vnd.github+json");
        return http;
    }

    /// <summary>The latest release if it is newer than this copy, null when there is none (or GitHub cannot be reached).</summary>
    public async Task<ReleaseInfo?> CheckAsync(CancellationToken ct)
    {
        // GitHub Releases only; the original author's website is no longer consulted.
        return await CheckGitHubAsync(ct);
    }

    async Task<ReleaseInfo?> CheckGitHubAsync(CancellationToken ct)
    {
        try
        {
            // Not api.github.com: its unauthenticated rate limit (60/hour per IP) is easily
            // exhausted on shared-IP networks, and then every check silently finds nothing.
            // github.com itself answers /releases/latest with a redirect to the newest
            // published release's tag, and is not rate-limited that way.
            using var http = Client(TimeSpan.FromSeconds(20), redirect: false);
            using var response = await http.GetAsync(LatestReleasePage, ct);
            string? location = response.Headers.Location?.ToString();
            var match = Regex.Match(location ?? "", @"/releases/tag/(v?[\d.]+)$");
            if (!match.Success)
            {
                Log.Info($"Update check: GitHub answered {(int)response.StatusCode}");
                return null;
            }

            string tag = match.Groups[1].Value;
            if (!Version.TryParse(tag.TrimStart('v', 'V'), out var version)) return null;
            version = new Version(version.Major, version.Minor, Math.Max(0, version.Build));
            if (version <= Current) return null;

            // The installer's name follows the build script's convention. Offer the update
            // only once that file is actually up: a release page can exist before its files do.
            var setup = new Uri($"https://github.com/tuantao/music-bar/releases/download/{tag}/MusicBar-{version.ToString(3)}-Setup.exe");
            using var head = await http.SendAsync(new HttpRequestMessage(HttpMethod.Head, setup), ct);
            if (head.StatusCode == HttpStatusCode.NotFound)
            {
                Log.Info($"Update check: {tag} is out but its installer is not up yet");
                return null;
            }

            string notes = await FetchNotesAsync(version, ct);
            string page = $"https://github.com/tuantao/music-bar/releases/tag/{tag}";
            Log.Info($"Update check: {tag} is out (this is {Current})");
            return new ReleaseInfo(version, tag, notes, page, setup, 0, null);
        }
        catch (OperationCanceledException)
        {
            return null;
        }
        catch (Exception ex)
        {
            Log.Error("Update check failed", ex);
            return null;
        }
    }

    /// <summary>The version's section of CHANGELOG.md, as the release notes; empty when unreachable.</summary>
    async Task<string> FetchNotesAsync(Version version, CancellationToken ct)
    {
        try
        {
            using var http = Client(TimeSpan.FromSeconds(20));
            string changelog = await http.GetStringAsync(ChangelogRaw, ct);
            var section = Regex.Match(changelog.Replace("\r\n", "\n"),
                $@"^## {Regex.Escape(version.ToString(3))}\b.*?(?=^## |\z)",
                RegexOptions.Multiline | RegexOptions.Singleline);
            return section.Success ? section.Value.Trim() : "";
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            Log.Info($"Update check: notes unreachable ({ex.Message})");
            return "";
        }
    }

    /// <summary>Downloads the release's installer to a temporary folder; null when the download failed or didn't match.</summary>
    public async Task<string?> DownloadAsync(ReleaseInfo release, IProgress<double> progress, CancellationToken ct)
    {
        if (release.Setup == null) return null;
        var path = await DownloadAsync(release, release.Setup, progress, ct);
        if (path != null || release.SetupFallback == null || ct.IsCancellationRequested) return path;
        Log.Info($"Update {release.Tag}: downloading from GitHub instead");
        progress.Report(0);
        return await DownloadAsync(release, release.SetupFallback, progress, ct);
    }

    async Task<string?> DownloadAsync(ReleaseInfo release, Uri from, IProgress<double> progress, CancellationToken ct)
    {
        string folder = Path.Combine(Path.GetTempPath(), "MusicBar-update");
        string path = Path.Combine(folder, Uri.UnescapeDataString(Path.GetFileName(from.LocalPath)));
        try
        {
            Directory.CreateDirectory(folder);
            using var http = Client(TimeSpan.FromMinutes(10));
            using var response = await http.GetAsync(from, HttpCompletionOption.ResponseHeadersRead, ct);
            response.EnsureSuccessStatusCode();
            long total = response.Content.Headers.ContentLength ?? release.SetupSize;
            await using (var source = await response.Content.ReadAsStreamAsync(ct))
            await using (var file = File.Create(path))
            {
                var buffer = new byte[81920];
                long done = 0;
                int read;
                while ((read = await source.ReadAsync(buffer, ct)) > 0)
                {
                    await file.WriteAsync(buffer.AsMemory(0, read), ct);
                    done += read;
                    if (total > 0) progress.Report((double)done / total);
                }
            }

            if (release.SetupSha256 is { } expected)
            {
                string actual;
                await using (var check = File.OpenRead(path))
                actual = Convert.ToHexString(await SHA256.HashDataAsync(check, ct));
                if (!actual.Equals(expected, StringComparison.OrdinalIgnoreCase))
                {
                    Log.Info($"Update download of {release.Tag} did not match its published checksum");
                    File.Delete(path);
                    return null;
                }
            }

            Log.Info($"Update {release.Tag} downloaded to {path}");
            return path;
        }
        catch (OperationCanceledException)
        {
            return null;
        }
        catch (Exception ex)
        {
            Log.Error($"Downloading update {release.Tag} failed", ex);
            return null;
        }
    }

    /// <summary>
    /// Runs the installer quietly: it shows its progress, closes MusicBar, installs over this copy
    /// and opens the new one. False if Windows wouldn't start it.
    /// </summary>
    public static bool Install(string installer)
    {
        try
        {
            Process.Start(new ProcessStartInfo(installer, "/SILENT /SP- /SUPPRESSMSGBOXES /NORESTART") { UseShellExecute = true });
            return true;
        }
        catch (Exception ex)
        {
            Log.Error("Starting the update installer failed", ex);
            return false;
        }
    }

    /// <summary>
    /// The part of the release notes worth showing: the "Mới / New" and "Sửa lỗi / Fixed" sections in
    /// Vietnamese, the "In English" paragraph in English, as plain text. Release notes keep that shape.
    /// </summary>
    public static string Summary(string notes, AppLanguage language)
    {
        string text = notes.Replace("\r\n", "\n");
        if (language == AppLanguage.English)
        {
            var english = Regex.Match(text, @"\*\*In English:\*\*\s*(.+?)(\n\n|$)", RegexOptions.Singleline);
            if (english.Success) return Plain(english.Groups[1].Value);
        }

        int start = text.IndexOf("**Mới**", StringComparison.Ordinal);
        if (start < 0) start = text.IndexOf("**Sửa lỗi**", StringComparison.Ordinal);
        int end = text.IndexOf("**In English", StringComparison.Ordinal);
        if (start >= 0) text = end > start ? text[start..end] : text[start..];
        return Plain(text);
    }

    static string Plain(string markdown)
    {
        var lines = markdown.Split('\n')
            .Select(l => l.TrimEnd())
            .Select(l => Regex.Replace(l, @"\[([^\]]+)\]\([^)]+\)", "$1"))
            .Select(l => l.Replace("**", "").Replace("`", ""))
            .Select(l => Regex.Replace(l, @"^(\s*)[-*] ", "$1• "))
            .Select(l => l.TrimStart('#', ' ') is var t && l.StartsWith('#') ? t : l);
        string text = Regex.Replace(string.Join("\n", lines).Trim(), @"\n{3,}", "\n\n");
        return text.Length > 0 ? char.ToUpper(text[0]) + text[1..] : text;
    }
}
