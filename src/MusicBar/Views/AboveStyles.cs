using System;
using System.Windows.Media;
using MusicBar.Infrastructure;
using MusicBar.Models;
using MusicBar.Services;

namespace MusicBar.Views;

/// <summary>
/// The ways of showing the lyrics, in the order the settings page lists them: on the taskbar only, or one of the
/// styles above it. Each has its name, a line saying what it is, how to make its view (none for the taskbar), and
/// where in the demo song its preview starts. The overlay makes one view of each style to hand the lyrics to; the
/// settings page makes its own for the previews. A new style is one line here. The styles people make come from files
/// (<see cref="Of(SkinInfo)"/>) and are listed after these.
/// </summary>
public static class AboveStyles
{
    /// <param name="Skin">The file's style, for one somebody made (its name and description are its own).</param>
    public sealed record Entry(LyricsAbove Value, string NameKey, string DescriptionKey, Func<IAboveLyrics>? Make, double PreviewFrom, SkinInfo? Skin = null)
    {
        public string Name => Skin?.Name ?? Loc.T(NameKey);

        public string Description => Skin is not { } s ? Loc.T(DescriptionKey)
            : (s.Description.Length > 0 ? s.Description : Loc.T(DescriptionKey)) + (s.Author.Length > 0 ? " · " + s.Author : "");

        /// <summary>It is the one the settings have chosen.</summary>
        public bool IsOn(AppSettings s) => s.LyricsAbove == Value && (Skin == null || Skin.File.Equals(s.LyricsSkin, StringComparison.OrdinalIgnoreCase));

        public void Choose(AppSettings s)
        {
            // The file first: the overlay then makes the right style's view at once.
            if (Skin != null) s.LyricsSkin = Skin.File;
            s.LyricsAbove = Value;
        }
    }

    /// <summary>A style from a file, as an entry like the others; one that can't be shown has no view to make.</summary>
    public static Entry Of(SkinInfo skin) => new(LyricsAbove.Skin, "Opt_LyricsAbove_Skin", "Set_LyrStyle_Skin",
        skin.Works ? () => new LyricsSkinView(skin) : null, 3.6, skin);

    public static readonly Entry[] All =
    [
        new(LyricsAbove.Off, "Opt_LyricsAbove_Off", "Set_LyrStyle_Off", null, 4.4),
        new(LyricsAbove.Chat, "Opt_LyricsAbove_Chat", "Set_LyrStyle_Chat", () => new LyricsChat(), 3.8),
        new(LyricsAbove.Karaoke, "Opt_LyricsAbove_Karaoke", "Set_LyrStyle_Karaoke", () => new LyricsKaraoke(), 0),
        new(LyricsAbove.Danmaku, "Opt_LyricsAbove_Danmaku", "Set_LyrStyle_Danmaku", () => new LyricsDanmaku(), 2.0),
        new(LyricsAbove.Vinyl, "Opt_LyricsAbove_Vinyl", "Set_LyrStyle_Vinyl", () => new LyricsVinyl(), 3.0),
        new(LyricsAbove.Flap, "Opt_LyricsAbove_Flap", "Set_LyrStyle_Flap", () => new LyricsFlap(), 3.0),
        new(LyricsAbove.Tape, "Opt_LyricsAbove_Tape", "Set_LyrStyle_Tape", () => new LyricsTape(), 1.0),
        new(LyricsAbove.Neon, "Opt_LyricsAbove_Neon", "Set_LyrStyle_Neon", () => new LyricsNeon(), 4.2),
        new(LyricsAbove.LedSign, "Opt_LyricsAbove_LedSign", "Set_LyrStyle_LedSign", () => new LyricsLedSign(), 2.5),
    ];

    public static Entry Of(LyricsAbove value) => Array.Find(All, e => e.Value == value) ?? All[0];

    /// <summary>The settings that are some style's own options (Apply passes them on): a change to one re-applies.</summary>
    public static readonly System.Collections.Generic.HashSet<string> OptionSettings =
    [
        nameof(AppSettings.LyricsChatPalette), nameof(AppSettings.LyricsChatMineColor), nameof(AppSettings.LyricsChatTheirsColor),
        nameof(AppSettings.LyricsKaraokeFill), nameof(AppSettings.LyricsKaraokeTitle), nameof(AppSettings.LyricsKaraokeCountdown),
        nameof(AppSettings.LyricsFlapColor), nameof(AppSettings.LyricsNeonColor), nameof(AppSettings.LyricsLedSignColors),
        nameof(AppSettings.LyricsSkinScale), nameof(AppSettings.LyricsSkinPosition), nameof(AppSettings.LyricsSkinHeight),
    ];

    /// <summary>A style's own options from the settings: the chat's colours, the karaoke's fill and cards.</summary>
    /// <param name="accent">The cover's colour, for the chat's "from the cover" palette.</param>
    public static void Apply(IAboveLyrics view, AppSettings s, Color accent)
    {
        switch (view)
        {
            case LyricsChat chat:
                chat.SetPalette(s.LyricsChatPalette, s.LyricsChatMineColor, s.LyricsChatTheirsColor, accent);
                break;
            case LyricsKaraoke karaoke:
                karaoke.SetOptions(s.LyricsKaraokeFill, s.LyricsKaraokeTitle, s.LyricsKaraokeCountdown);
                break;
            case LyricsFlap flap:
                flap.SetOptions(s.LyricsFlapColor);
                break;
            case LyricsNeon neon:
                neon.SetOptions(s.LyricsNeonColor);
                break;
            case LyricsLedSign sign:
                sign.SetOptions(s.LyricsLedSignColors);
                break;
            case LyricsSkinView skin:
                skin.Zoom = s.LyricsSkinScale;
                break;
        }
    }

    /// <summary>Where the demo song loops back to its start.</summary>
    public const double DemoLength = 27;

    /// <summary>
    /// A short made-up song for the previews, in the app's language: a reply in brackets (the chat's "you"), a line
    /// sung twice (the chat's reactions), a gap at the end, and room before the first line for the karaoke's title
    /// card and countdown.
    /// </summary>
    public static SyncedLyrics DemoSong()
    {
        double[] at = [5.0, 8.0, 11.0, 12.8, 15.8, 18.4, 21.0];
        var lrc = new System.Text.StringBuilder();
        for (int i = 0; i < at.Length; i++)
            lrc.Append(Stamp(at[i])).Append(Loc.T("LyrDemo_" + (i + 1))).Append('\n');
        lrc.Append(Stamp(24.4)).Append('\n');
        return LrcParser.Parse(lrc.ToString());

        // Invariant: a Vietnamese culture would write the decimal point as a comma, which LRC doesn't read.
        static string Stamp(double seconds) => FormattableString.Invariant($"[{(int)(seconds / 60):00}:{seconds % 60:00.00}]");
    }
}
