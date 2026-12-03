using System;
using System.IO;
using System.Net;
using System.Net.Http;
using System.Text.Json;
using System.Threading.Tasks;
using Microsoft.Win32;
using MusicBar.Infrastructure;
using MusicBar.Models;

namespace MusicBar.Services;

/// <summary>
/// Switches MusicBar reads from its gallery server at start and once a day: the Windows builds on which the taskbar helper
/// must stay out of Explorer, when a Windows update broke it, so the fix doesn't wait for a new release (tools that
/// live in Explorer, like StartAllBack, survive by reacting to each Windows build fast). The last answer is kept on
/// disk: with the server down or no connection that one holds, and with none ever read nothing is switched off.
/// Off in this fork: no gallery server is set (see Community.HasServer), so nothing is ever read.
/// </summary>
public static class RemoteFlags
{
    static string Cache => Path.Combine(AppPaths.DataDir, "flags.json");

    /// <summary>This Windows build is listed: the helper stays out of Explorer and the bar tints over the taskbar.</summary>
    public static bool HelperOff { get; private set; }

    public static void LoadCached()
    {
        try
        {
            if (File.Exists(Cache)) Apply(File.ReadAllText(Cache), save: false);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or JsonException)
        {
            Log.Error("Reading the saved switches failed", ex);
        }
    }

    public static async Task RefreshAsync(AppSettings settings)
    {
        if (!Community.HasServer) return;
        try
        {
            using var http = new HttpClient() { Timeout = TimeSpan.FromSeconds(15) };
            var json = await http.GetStringAsync($"{Community.Server}/api/v1/flags");
            Apply(json, save: true);
        }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or JsonException or IOException or UnauthorizedAccessException)
        {
        }
    }

    static void Apply(string json, bool save)
    {
        using var doc = JsonDocument.Parse(json);
        var root = doc.RootElement;
        if (!root.TryGetProperty("explorer_off", out var off) || off.ValueKind != JsonValueKind.Array) return;
        var build = Environment.OSVersion.Version.Build;
        HelperOff = false;
        var range = "";
        foreach (var item in off.EnumerateArray())
        {
            if (item.ValueKind != JsonValueKind.Object) continue;
            if (item.TryGetProperty("from", out var f) && item.TryGetProperty("to", out var t) && f.ValueKind == JsonValueKind.Number && t.ValueKind == JsonValueKind.Number)
            {
                if (build >= f.GetInt32() && build <= t.GetInt32())
                {
                    HelperOff = true;
                    range = $"{f.GetInt32()}-{t.GetInt32()}";
                    break;
                }
            }
            else if (item.TryGetProperty("build", out var b) && b.ValueKind == JsonValueKind.Number && b.GetInt32() == build)
            {
                HelperOff = true;
                range = build.ToString();
                break;
            }
        }

        if (save)
        {
            Directory.CreateDirectory(AppPaths.DataDir);
            File.WriteAllText(Cache, json);
        }

        if (HelperOff) Log.Info($"The gallery server keeps the helper out of Explorer on Windows {build} (range {range})");
        else if (build >= 26100 && Registry.GetValue(@"HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion", "CurrentBuildNumber", null) is string s && s == "26100")
            Log.Info("The gallery server lets this build's helper back into Explorer.");
    }
}
