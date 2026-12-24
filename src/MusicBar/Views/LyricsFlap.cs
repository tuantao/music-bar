using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Text;
using System.Windows;
using System.Windows.Media;
using MusicBar.Models;

namespace MusicBar.Views;

/// <summary>
/// The lyrics on an airport departure board above the taskbar (<see cref="LyricsAbove.Flap"/>): one row of black
/// split-flap tiles in a dark bezel, a green status light at its left. When a line comes, the tiles whose letter
/// changes flap through a few letters, left to right, and land on the new one: the top leaf folds down over the split,
/// then the new letter's lower half falls into place. The letters being sung turn amber like a boarding row; the light
/// blinks while a line is sung and goes dark in the gaps, where the board shows a lone ♪. Before the first line the
/// board shows the song's title. The board is as wide as the song's longest line (up to 40 tiles); a longer line is
/// split at words into even pages (two, mostly), each flapping in as the one before is sung, the way real boards page.
/// Everything is worked out from the playback position: which line each tile is on, which flip of its run and how far
/// it has turned (from the time since the line's change and the tile's place in the row), and how lit it is. The one
/// thing carried from frame to frame: paused in the middle of a change, the board finishes it in real time (as a real
/// one would) rather than freezing half-turned, and keeps that on playing until the change is done.
/// Drawn as layers of small visuals, each tile its own, redrawn only when its state changes: a settled board costs
/// nothing, a sung letter redraws one tile, a change the tiles that turn. The bezel and the tiles' faces are drawn once
/// per size and scale; the letters are glyph runs of Be Vietnam Pro Bold (bundled), made once per letter and scale.
/// </summary>
public sealed class LyricsFlap : FrameworkElement, IAboveLyrics
{
    // The board, in DIPs: a tile, the gap between tiles, the bezel round the row (the light sits in its wider left
    // side), the room round the bezel for its shadow, and the letters' size.
    const double TileW = 19, TileH = 30, Gap = 2, Corner = 2.6, PadY = 3, PadLeft = 23, PadRight = 6, BezelCorner = 6.5;
    const double Room = 3, LetterSize = 15, LightR = 3;
    const int MaxTiles = 40, MinTiles = 12;

    // Timing, in seconds: one flip, the delay from one tile to the next, how early a line starts to flap in (so it
    // has landed when it is sung), the least time a page stays, the wait before a long break's ♪, a letter's lighting.
    const double Flip = 0.070, Stagger = 0.020, Lead = 0.32, MinShow = 0.8, GapHold = 1.6, LitFade = 0.12;
    // Before the first line, the title shows when there is at least this long to show it; a gap shorter than ShortGap
    // keeps the last line up rather than flipping to the note and straight back.
    const double IntroMin = 2.2, ShortGap = 2.5;
    // The light's blink while a line is sung: its period, and when in it the lamp is up.
    const double BlinkPeriod = 0.8, BlinkRise = 0.035, BlinkHold = 0.40, BlinkFall = 0.13;

    // Steps the turning leaf is drawn at (its projected height, 0 edge-on to Q flat), the lit colour's steps and the
    // light's.
    const int Q = 20, InkSteps = 8, LightSteps = 6;
    const byte Passing = InkSteps + 1;

    static readonly Uri Assets = new("pack://application:,,,/MusicBar;component/");
    static readonly FontFamily BoardFamily = new(Assets, "./Assets/Fonts/#Be Vietnam Pro");
    static readonly FontFamily FallbackFamily = new(Assets, "./Assets/Fonts/#Be Vietnam Pro, Segoe UI, Segoe UI Symbol, Microsoft YaHei UI, Yu Gothic UI, Malgun Gothic");
    static readonly CultureInfo Vietnamese = CultureInfo.GetCultureInfo("vi-VN");

    // The letters the tiles flap through on their way: Vietnamese capitals, marks and all, and a few digits.
    const string Drum = "ABCDĐEGHIKLMNOPQRSTUVXYĂÂÊÔƠƯÁÀẢÃẠẤẦẨẪẬẮẰẶÉÈẺẼẸẾỀỂỄỆÍÌỊÓÒỎÕỌỐỒỔỖỘỚỜỞỠỢÚÙỦŨỤỨỪỬỮỰÝ0123456789";
    const string Note = "♪";

    // Read through these so a harness can run the board on a clock and at a scale of its own (off screen there is no
    // monitor to ask).
    static Func<long> Clock = () => Environment.TickCount64;
    static double ScaleOverride = 0;

    // ------------------------------------------------------------------ colours

    static readonly Color OffWhite = Color.FromRgb(0xF2, 0xF1, 0xEC);

    static T Frozen<T>(T f) where T : Freezable
    {
        f.Freeze();
        return f;
    }

    static Color Argb(double a, byte r, byte g, byte b) => Color.FromArgb((byte)Math.Round(Math.Clamp(a, 0, 1) * 255), r, g, b);

    static LinearGradientBrush Vertical(Color top, Color bottom) => Frozen(new LinearGradientBrush(top, bottom, new Point(0, 0), new Point(0, 1)));

    // The tiles' faces: the upper flap a touch lighter than the lower, each a little darker toward the split.
    static readonly Brush TopFace = Vertical(Color.FromRgb(0x33, 0x33, 0x39), Color.FromRgb(0x2A, 0x2A, 0x2F));
    static readonly Brush BottomFace = Vertical(Color.FromRgb(0x25, 0x25, 0x2A), Color.FromRgb(0x1D, 0x1D, 0x21));
    // The split: the gap between the flaps, the upper flap's lower edge catching the light above it, and the lower
    // flap in the upper one's shadow just under it.
    static readonly Brush SplitInk = Frozen(new SolidColorBrush(Argb(0.86, 0, 0, 0)));
    static readonly Brush SplitEdge = Frozen(new SolidColorBrush(Argb(0.07, 255, 255, 255)));
    static readonly Brush SplitShadow = Frozen(new SolidColorBrush(Argb(0.28, 0, 0, 0)));
    static readonly Brush SplitShadowSoft = Frozen(new SolidColorBrush(Argb(0.12, 0, 0, 0)));
    static readonly Brush EdgeLight = Frozen(new SolidColorBrush(Argb(0.085, 255, 255, 255)));
    static readonly Brush EdgeDark = Frozen(new SolidColorBrush(Argb(0.30, 0, 0, 0)));
    static readonly Brush Bezel = Vertical(Argb(0.96, 0x1A, 0x1A, 0x1D), Argb(0.96, 0x0C, 0x0C, 0x0E));
    // The bezel's rim: lit along its top, fading down its sides.
    static readonly Brush BezelRim = Frozen(new LinearGradientBrush(new GradientStopCollection
    {
        new(Argb(0.20, 255, 255, 255), 0), new(Argb(0.08, 255, 255, 255), 0.18), new(Argb(0.05, 255, 255, 255), 1),
    }, new Point(0, 0), new Point(0, 1)));
    // The channel the tiles sit in, a little deeper than the bezel (opaque as the bezel is: nothing is drawn under it).
    static readonly Brush Channel = Vertical(Argb(0.975, 0x10, 0x10, 0x12), Argb(0.975, 0x08, 0x08, 0x09));
    static readonly Brush ShadowStep = Frozen(new SolidColorBrush(Argb(0.085, 0, 0, 0)));
    static readonly Brush LightOff = Vertical(Color.FromRgb(0x1A, 0x24, 0x1D), Color.FromRgb(0x29, 0x37, 0x2D));
    static readonly Brush LightGlint = Frozen(new SolidColorBrush(Argb(0.22, 255, 255, 255)));
    static readonly Brush LightSocket = Frozen(new SolidColorBrush(Argb(0.55, 0, 0, 0)));
    static readonly Color LightOn = Color.FromRgb(0x44, 0xE3, 0x7A);

    // Per step of the turning leaf: the shade on the upper leaf as it tips toward you (away from the light), the
    // light on the lower one as it comes down (its face still turned up), and the shadow it throws on the flap below.
    static readonly Brush[] LeafDark = Steps(q => Frozen(new SolidColorBrush(Argb(0.55 * (1 - q / (double)Q), 0, 0, 0))));
    static readonly Brush[] LeafLight = Steps(q => Frozen(new SolidColorBrush(Argb(0.10 * (1 - q / (double)Q), 255, 255, 255))));
    static readonly Brush[] LeafShadow = Steps(q => Vertical(Argb(0.45 * (1 - q / (double)Q), 0, 0, 0), Argb(0.12 * (1 - q / (double)Q), 0, 0, 0)));

    static Brush[] Steps(Func<int, Brush> make)
    {
        var all = new Brush[Q + 1];
        for (int q = 0; q <= Q; q++) all[q] = make(q);
        return all;
    }

    // ------------------------------------------------------------------ the contract

    /// <summary>
    /// The board and the room for its shadow. Before a song (only the settings page's thumbnail asks then) a board of
    /// the size most songs get.
    /// </summary>
    public Size Strip => new(BoardWidth(_plan != null ? _idealTiles : TypicalTiles) + 2 * Room, TileH + 2 * PadY + 2 * Room);

    const int TypicalTiles = 30;

    public bool Centered => true;

    public bool HasLyrics => _lyrics != null;

    SyncedLyrics? _lyrics;
    string _title = "";
    bool _above = true;
    FlapColor _color = FlapColor.Amber;
    Brush[] _ink = Inks(FlapColor.Amber);

    public LyricsFlap()
    {
        IsHitTestVisible = false;
        SnapsToDevicePixels = true;
        _texts.Add(" ");
        _ids[" "] = 0;
        _drum = new int[Drum.Length];
        for (int i = 0; i < Drum.Length; i++) _drum[i] = Id(Drum[i].ToString());
        _note = Id(Note);
    }

    /// <summary>The colour the sung letters turn: amber like a boarding row, green, or white (the rest then dimmer).</summary>
    public void SetOptions(FlapColor color)
    {
        if (color == _color) return;
        _color = color;
        _ink = Inks(color);
        Redraw();
    }

    static Brush[] Inks(FlapColor color)
    {
        var (rest, lit) = color switch
        {
            FlapColor.Green => (OffWhite, Color.FromRgb(0x5C, 0xEE, 0x8E)),
            FlapColor.White => (Color.FromRgb(0x9C, 0x9C, 0xA4), Color.FromRgb(0xFF, 0xFF, 0xFF)),
            _ => (OffWhite, Color.FromRgb(0xFF, 0xC6, 0x4A)),
        };
        var all = new Brush[InkSteps + 2];
        for (int i = 0; i <= InkSteps; i++)
        {
            double k = i / (double)InkSteps;
            all[i] = Frozen(new SolidColorBrush(Color.FromRgb(
                (byte)Math.Round(rest.R + (lit.R - rest.R) * k), (byte)Math.Round(rest.G + (lit.G - rest.G) * k), (byte)Math.Round(rest.B + (lit.B - rest.B) * k))));
        }
        // The letters a tile only passes on its way, a little dimmer (a blur of motion), so the landed ones stand out.
        all[Passing] = Frozen(new SolidColorBrush(Color.FromArgb(190, rest.R, rest.G, rest.B)));
        return all;
    }

    /// <summary>The board hangs from the taskbar's edge; the user's lyrics font isn't used (the board has its own).</summary>
    public void Configure(bool above, FontFamily font)
    {
        if (above == _above) return;
        _above = above;
        _layout = null;
        Redraw();
    }

    public void SetTrack(string title, string artist)
    {
        title = (title ?? "").Trim();
        if (title == _title) return;
        _title = title;
        // The title is the board before the first line.
        if (_lyrics != null) Replan();
    }

    public void ShowLyrics(SyncedLyrics lyrics)
    {
        _lyrics = lyrics;
        // Song after song (Chinese, Japanese) the letters known could grow without end: started afresh now and then.
        if (_texts.Count > 1500) Forget();
        Replan();
    }

    void Forget()
    {
        _texts.RemoveRange(1, _texts.Count - 1);
        _ids.Clear();
        _ids[" "] = 0;
        _art = new GlyphArt?[64];
        for (int i = 0; i < Drum.Length; i++) _drum[i] = Id(Drum[i].ToString());
        _note = Id(Note);
    }

    public void Clear()
    {
        _lyrics = null;
        _plan = null;
        _layout = null;
        Hook(false);
        Unbuild();
    }

    public bool Covers(Point p) => _plan != null && _layout is { } l && l.Board.Contains(p);

    public void Update(TimeSpan position, bool playing, ImageSource? cover)
    {
        _playing = playing;
        Step(position.TotalSeconds, playing);
    }

    // ------------------------------------------------------------------ the plan: the song as board states

    /// <summary>
    /// What the board shows from a moment on: the letters on its tiles (glyph ids, centred) and when each lights; when
    /// each tile starts its run of flips to get there and how many flips it takes; when the light blinks.
    /// </summary>
    sealed class State(double change, int[] glyphs, double[] lit)
    {
        public readonly double Change = change;
        public readonly int[] Glyphs = glyphs;
        public readonly double[] Lit = lit;
        public double[] Start = [];
        public byte[] Flips = [];
        // When its last tile has landed.
        public double Settled;
    }

    sealed class Plan
    {
        public required int Tiles;
        public required State[] States;
        public required double[] Changes;
        // When a line is being sung (the pages of a line joined): the light blinks then, its beat from the start.
        public required double[] SingFrom, SingTo;
    }

    /// <summary>A page of a line (or the title, or a gap's ♪) before it is placed on the board.</summary>
    sealed record Page(double Change, int[] Glyphs, double[] Lit, double SingFrom, double SingTo);

    Plan? _plan;

    // The letters by id (0 is a blank tile): each a grapheme, as shown on a tile.
    readonly List<string> _texts = [];
    readonly Dictionary<string, int> _ids = new(StringComparer.Ordinal);
    readonly int[] _drum;
    int _note;

    int Id(string text)
    {
        if (_ids.TryGetValue(text, out int id)) return id;
        id = _texts.Count;
        _texts.Add(text);
        _ids[text] = id;
        if (_art.Length < _texts.Count) Array.Resize(ref _art, Math.Max(_texts.Count, _art.Length * 2));
        return id;
    }

    // The board the song asks for (what Strip says, so the overlay sizes the window for it whatever the last song
    // was), and the most tiles the plan was made to fit (fewer when the window is narrower, on a small screen).
    int _idealTiles = TypicalTiles, _planFit = MaxTiles;

    void Replan()
    {
        _plan = _lyrics is { } lyrics ? Build(lyrics, MaxTiles) : null;
        _idealTiles = _plan?.Tiles ?? TypicalTiles;
        _planFit = MaxTiles;
        _settle = 0;
        _settleState = -1;
        _lastT = double.NaN;
        _layout = null;
        Redraw();
    }

    /// <summary>How many tiles fit the width the board is given (all of them before it is laid out).</summary>
    int FitTiles()
    {
        if (ActualWidth <= 0) return MaxTiles;
        int fit = (int)Math.Floor((ActualWidth - 2 * Room - PadLeft - PadRight + Gap) / (TileW + Gap));
        return Math.Clamp(fit, MinTiles, MaxTiles);
    }

    static double BoardWidth(int tiles) => PadLeft + tiles * TileW + (tiles - 1) * Gap + PadRight;

    Plan Build(SyncedLyrics lyrics, int maxTiles)
    {
        // A line may fill the board edge to edge; shorter ones get a blank tile or more each side.
        int cap = maxTiles;
        var pages = new List<Page>();
        var lines = lyrics.Lines;
        int first = -1;
        for (int i = 0; i < lines.Count && first < 0; i++)
            if (!lines[i].IsBlank && Tiles(lines[i]).Glyphs.Count > 0) first = i;

        // Before the first line: the song's title, like a flight's destination (or a ♪ without one).
        double firstChange = first >= 0 ? lines[first].Start.TotalSeconds - Lead : double.PositiveInfinity;
        if (first < 0 || firstChange >= IntroMin)
        {
            var title = Title(cap);
            pages.Add(new Page(0, [.. title], Fill(title.Count, double.PositiveInfinity), double.NaN, double.NaN));
        }

        for (int i = 0; i < lines.Count; i++)
        {
            var line = lines[i];
            if (line.IsBlank)
            {
                if (pages.Count > 0) AddGap(line.Start.TotalSeconds);
                continue;
            }
            var (glyphs, lit) = Tiles(line);
            if (glyphs.Count == 0) continue;
            double start = line.Start.TotalSeconds, sungEnd = start + line.Sung.TotalSeconds;
            var split = Split((glyphs, lit), cap);
            for (int k = 0; k < split.Count; k++)
            {
                var (g, l) = split[k];
                double firstLit = FirstLit(l, start);
                double change = (k == 0 ? start : firstLit) - Lead;
                double singTo = k + 1 < split.Count ? FirstLit(split[k + 1].Lit, sungEnd) : Math.Max(sungEnd, LastLit(l, start) + 0.25);
                pages.Add(new Page(change, [.. g], [.. l], firstLit, singTo));
            }
            // A long break before the next line (or the song's end): the board flips to a ♪ a moment after the singing.
            int next = i + 1;
            while (next < lines.Count && !lines[next].IsBlank && Tiles(lines[next]).Glyphs.Count == 0) next++;
            if (next >= lines.Count) AddGap(Math.Max(sungEnd, pages[^1].SingTo) + GapHold);
            else if (!lines[next].IsBlank && lines[next].Start.TotalSeconds - sungEnd > LyricsChat.LongBreak.TotalSeconds)
                AddGap(Math.Max(sungEnd, pages[^1].SingTo) + GapHold);
        }

        // A gap too short to be worth clearing the board for: the line stays until the next one.
        for (int k = pages.Count - 2; k >= 1; k--)
            if (pages[k].Glyphs is [var only] && only == _note && pages[k + 1].Change - pages[k].Change < ShortGap) pages.RemoveAt(k);
        // Each page stays a moment at least, whatever the timing says.
        for (int k = 1; k < pages.Count; k++)
            if (pages[k].Change < pages[k - 1].Change + MinShow)
                pages[k] = pages[k] with { Change = pages[k - 1].Change + MinShow };

        int longest = 0;
        foreach (var p in pages) longest = Math.Max(longest, p.Glyphs.Length);
        int tiles = Math.Clamp(longest + 2, MinTiles, maxTiles);

        // Before anything: a blank board.
        var states = new List<State>(pages.Count + 1)
        {
            new(double.NegativeInfinity, new int[tiles], Fill(tiles, double.PositiveInfinity))
            {
                Start = Fill(tiles, double.NegativeInfinity), Flips = new byte[tiles], Settled = double.NegativeInfinity,
            },
        };
        foreach (var p in pages)
        {
            var g = new int[tiles];
            var l = Fill(tiles, double.PositiveInfinity);
            int at = (tiles - p.Glyphs.Length) / 2;
            Array.Copy(p.Glyphs, 0, g, at, p.Glyphs.Length);
            Array.Copy(p.Lit, 0, l, at, p.Lit.Length);
            states.Add(new State(p.Change, g, l));
        }
        // The singing, page by page, joined where one page runs into the next.
        var sing = new List<(double From, double To)>();
        foreach (var p in pages)
        {
            if (double.IsNaN(p.SingFrom) || p.SingTo <= p.SingFrom) continue;
            if (sing.Count > 0 && p.SingFrom <= sing[^1].To + 0.05) sing[^1] = (sing[^1].From, Math.Max(sing[^1].To, p.SingTo));
            else sing.Add((p.SingFrom, p.SingTo));
        }
        // Each tile's run: it starts when the wave reaches it (left to right) and its last run has ended; a tile
        // flaps through two to five letters to a new letter, once to change only its colour, not at all otherwise.
        for (int s = 1; s < states.Count; s++)
        {
            var st = states[s];
            var prev = states[s - 1];
            st.Start = new double[tiles];
            st.Flips = new byte[tiles];
            st.Settled = st.Change;
            for (int k = 0; k < tiles; k++)
            {
                double end = prev.Start[k] + prev.Flips[k] * Flip;
                double start = Math.Max(st.Change + k * Stagger, end);
                int from = prev.Glyphs[k], to = st.Glyphs[k];
                bool wasLit = from != 0 && prev.Lit[k] <= start;
                int flips = from != to ? 1 + 2 + (int)(Hash(s, k, 97) % 4) : wasLit ? 1 : 0;
                // Clearing to a blank takes fewer.
                if (from != to && to == 0) flips = 1 + 1 + (int)(Hash(s, k, 98) % 3);
                st.Start[k] = start;
                st.Flips[k] = (byte)flips;
                if (flips > 0) st.Settled = Math.Max(st.Settled, start + flips * Flip);
            }
        }
        var changes = new double[states.Count];
        for (int s = 0; s < states.Count; s++) changes[s] = states[s].Change;
        return new Plan
        {
            Tiles = tiles, States = [.. states], Changes = changes,
            SingFrom = [.. sing.Select(x => x.From)], SingTo = [.. sing.Select(x => x.To)],
        };

        void AddGap(double at)
        {
            if (pages.Count > 0 && pages[^1].Glyphs is [var only] && only == _note) return;
            pages.Add(new Page(at, [_note], [double.PositiveInfinity], double.NaN, double.NaN));
        }
    }

    /// <summary>The song's title as tiles: cut at a word with an ellipsis when it is longer than a page; a ♪ without one.</summary>
    List<int> Title(int cap)
    {
        var (glyphs, _) = Shape(_title, double.PositiveInfinity);
        if (glyphs.Count == 0) return [_note];
        if (glyphs.Count <= cap) return glyphs;
        int cut = cap - 1;
        int space = glyphs.LastIndexOf(0, cut);
        if (space > cap / 2) cut = space;
        var shown = glyphs.GetRange(0, cut);
        while (shown.Count > 0 && shown[^1] == 0) shown.RemoveAt(shown.Count - 1);
        shown.Add(Id("…"));
        return shown;
    }

    static double[] Fill(int n, double v)
    {
        var a = new double[n];
        Array.Fill(a, v);
        return a;
    }

    static double FirstLit(List<double> lit, double fallback)
    {
        foreach (var t in lit)
            if (!double.IsInfinity(t)) return t;
        return fallback;
    }

    static double LastLit(List<double> lit, double fallback)
    {
        double last = fallback;
        foreach (var t in lit)
            if (!double.IsInfinity(t)) last = Math.Max(last, t);
        return last;
    }

    /// <summary>A line as tiles: its letters in capitals (one grapheme a tile, a space a blank tile) and when each is sung.</summary>
    (List<int> Glyphs, List<double> Lit) Tiles(LyricLine line)
    {
        string text = line.Text.Trim();
        var tag = LyricsChat.DuetTag.Match(text);
        if (tag.Success && text.Length > tag.Length) text = text[tag.Length..].Trim();
        var glyphs = new List<int>(text.Length);
        var lit = new List<double>(text.Length);
        foreach (var (word, from, to) in LyricsChat.Words(line, text))
        {
            var (g, _) = Shape(word, 0);
            int letters = 0;
            foreach (int id in g)
                if (id != 0) letters++;
            double a = from.TotalSeconds, span = Math.Max(0, (to - from).TotalSeconds);
            int n = 0;
            foreach (int id in g)
            {
                if (id == 0)
                {
                    if (glyphs.Count > 0 && glyphs[^1] != 0)
                    {
                        glyphs.Add(0);
                        lit.Add(double.PositiveInfinity);
                    }
                    continue;
                }
                glyphs.Add(id);
                lit.Add(a + span * n / Math.Max(1, letters));
                n++;
            }
            // The space after the word (the words come with it).
            if (word.Length > 0 && char.IsWhiteSpace(word[^1]) && glyphs.Count > 0 && glyphs[^1] != 0)
            {
                glyphs.Add(0);
                lit.Add(double.PositiveInfinity);
            }
        }
        while (glyphs.Count > 0 && glyphs[^1] == 0)
        {
            glyphs.RemoveAt(glyphs.Count - 1);
            lit.RemoveAt(lit.Count - 1);
        }
        return (glyphs, lit);
    }

    /// <summary>Text as tiles (capitals, graphemes, runs of white space as one blank), all lit at <paramref name="lit"/>.</summary>
    (List<int> Glyphs, List<double> Lit) Shape(string text, double lit)
    {
        var glyphs = new List<int>();
        var times = new List<double>();
        text = text.ToUpper(Vietnamese).Normalize(NormalizationForm.FormC);
        var e = StringInfo.GetTextElementEnumerator(text);
        while (e.MoveNext())
        {
            string g = e.GetTextElement();
            if (string.IsNullOrWhiteSpace(g))
            {
                if (glyphs.Count > 0 && glyphs[^1] != 0)
                {
                    glyphs.Add(0);
                    times.Add(double.PositiveInfinity);
                }
                continue;
            }
            if (char.IsControl(g[0])) continue;
            glyphs.Add(Id(g));
            times.Add(lit);
        }
        while (glyphs.Count > 0 && glyphs[^1] == 0)
        {
            glyphs.RemoveAt(glyphs.Count - 1);
            times.RemoveAt(times.Count - 1);
        }
        return (glyphs, times);
    }

    /// <summary>
    /// A line longer than the board split at spaces into as few pages as it needs, as even as they can be (the way a
    /// real board pages); a word longer than a page is cut.
    /// </summary>
    static List<(List<int> Glyphs, List<double> Lit)> Split((List<int> Glyphs, List<double> Lit) line, int cap)
    {
        var (glyphs, lit) = line;
        if (glyphs.Count <= cap) return [line];
        // Words as [from, to) ranges of tiles.
        var words = new List<(int From, int To)>();
        for (int i = 0; i < glyphs.Count;)
        {
            if (glyphs[i] == 0)
            {
                i++;
                continue;
            }
            int j = i;
            while (j < glyphs.Count && glyphs[j] != 0) j++;
            for (int a = i; a < j; a += cap) words.Add((a, Math.Min(j, a + cap)));
            i = j;
        }
        int Count(int width, List<(int From, int To)>? breaks)
        {
            int pages = 1, startWord = 0;
            int len = words[0].To - words[0].From;
            for (int w = 1; w < words.Count; w++)
            {
                int add = words[w].To - words[w].From;
                if (len + 1 + add <= width)
                {
                    len += 1 + add;
                    continue;
                }
                breaks?.Add((words[startWord].From, words[w - 1].To));
                startWord = w;
                pages++;
                len = add;
            }
            breaks?.Add((words[startWord].From, words[^1].To));
            return pages;
        }
        int least = Count(cap, null);
        int lo = 1, hi = cap;
        foreach (var w in words) lo = Math.Max(lo, w.To - w.From);
        while (lo < hi)
        {
            int mid = (lo + hi) / 2;
            if (Count(mid, null) <= least) hi = mid;
            else lo = mid + 1;
        }
        var ranges = new List<(int From, int To)>();
        Count(lo, ranges);
        var result = new List<(List<int>, List<double>)>(ranges.Count);
        foreach (var (from, to) in ranges) result.Add((glyphs.GetRange(from, to - from), lit.GetRange(from, to - from)));
        return result;
    }

    static uint Hash(int a, int b, int c)
    {
        uint h = (uint)a * 0x9E3779B1u ^ (uint)(b + 1) * 0x85EBCA77u ^ (uint)(c + 7) * 0xC2B2AE3Du;
        h ^= h >> 15;
        h *= 0x2C1B3C6Du;
        h ^= h >> 12;
        h *= 0x297A2D39u;
        h ^= h >> 15;
        return h;
    }

    /// <summary>The letter a tile shows on the <paramref name="j"/>th flip of its run to state <paramref name="s"/>.</summary>
    int Between(int s, int k, int j, int from, int to)
    {
        int shown = from;
        for (int i = 0; i <= j; i++)
        {
            int at = (int)(Hash(s, k, i) % (uint)_drum.Length);
            for (int tries = 0; tries < 3 && (_drum[at] == shown || _drum[at] == to); tries++) at = (at + 7) % _drum.Length;
            shown = _drum[at];
        }
        return shown;
    }

    // ------------------------------------------------------------------ a frame

    /// <summary>What a tile shows: the letters on its upper and lower flap, and the leaf turning over them.</summary>
    struct Cell : IEquatable<Cell>
    {
        public int Top, Bottom, Leaf;
        public byte TopInk, BottomInk, LeafInk;
        // -1: no leaf; 0..Q the upper leaf tipping (its height in Q-ths); Q+1..2Q+1 the lower leaf coming down.
        public sbyte Turn;

        public readonly bool Equals(Cell o) => Top == o.Top && Bottom == o.Bottom && Leaf == o.Leaf && TopInk == o.TopInk
                                                && BottomInk == o.BottomInk && LeafInk == o.LeafInk && Turn == o.Turn;

        public override readonly bool Equals(object? obj) => obj is Cell c && Equals(c);

        public override readonly int GetHashCode() => HashCode.Combine(Top, Bottom, Leaf, Turn);
    }

    bool _playing, _hooked;
    double _lastT = double.NaN;
    long _lastTick;
    // Paused in the middle of a change: how far the flips have run on past the song's position, and for which state.
    double _settle;
    int _settleState = -1;

    void Step(double t, bool playing)
    {
        long now = Clock();
        double dt = _lastTick == 0 ? 0 : Math.Clamp((now - _lastTick) / 1000.0, 0, 0.25);
        _lastTick = now;
        if (_plan is not { } plan || ActualWidth <= 0 || ActualHeight <= 0)
        {
            _lastT = t;
            return;
        }
        if (_layout is not { } layout || layout.Scale != Scale() || layout.Size != RenderSize || layout.Above != _above)
        {
            // Too narrow for the board's tiles (a small screen): planned again with fewer (long lines paged sooner);
            // given room again, as the song asks.
            int fit = FitTiles();
            if (fit < plan.Tiles || (_planFit < MaxTiles && fit != _planFit))
            {
                _plan = plan = Build(_lyrics!, fit);
                _planFit = fit;
                _lastT = double.NaN;
            }
            layout = Lay(plan);
        }

        int s = Index(plan.Changes, t);
        // A seek (or the first frame, or a song looping back): the board is simply as the position says.
        bool jump = double.IsNaN(_lastT) || t < _lastT - 0.25 || t > _lastT + (playing ? 1.5 : 0.25);
        if (jump || s != _settleState)
        {
            _settle = 0;
            _settleState = s;
        }
        var st = plan.States[s];
        if (!playing)
        {
            // Paused in the middle of a change: the board finishes it as a real one would, never the next one.
            double until = Math.Min(st.Settled, s + 1 < plan.States.Length ? plan.States[s + 1].Change - 1e-3 : double.PositiveInfinity);
            if (t + _settle < until && !jump) _settle = Math.Min(until - t, _settle + dt);
        }
        else if (t >= st.Settled) _settle = 0;
        _lastT = t;
        Hook(!playing && t + _settle < Math.Min(st.Settled, s + 1 < plan.States.Length ? plan.States[s + 1].Change : double.PositiveInfinity));

        double tf = t + _settle;
        var cells = layout.Cells;
        for (int k = 0; k < cells.Length; k++)
        {
            var c = Evaluate(plan, s, k, t, tf);
            if (layout.Drawn[k] is { } drawn && drawn.Equals(c)) continue;
            layout.Drawn[k] = c;
            using var dc = cells[k].RenderOpen();
            Paint(dc, layout, c);
        }

        // The light: blinking while a line is sung, dark otherwise.
        int light = 0;
        int sung = Index(plan.SingFrom, t, -1);
        if (sung >= 0 && t < plan.SingTo[sung])
        {
            double phase = (t - plan.SingFrom[sung]) % BlinkPeriod;
            double b = phase < BlinkRise ? phase / BlinkRise
                : phase < BlinkHold ? 1
                : phase < BlinkHold + BlinkFall ? 1 - (phase - BlinkHold) / BlinkFall : 0;
            light = (int)Math.Round(b * LightSteps);
        }
        if (light != layout.LightDrawn)
        {
            layout.LightDrawn = light;
            using var dc = layout.Light.RenderOpen();
            PaintLight(dc, layout, light);
        }
    }

    /// <summary>The last of the sorted times at or before <paramref name="t"/>; <paramref name="none"/> before them all.</summary>
    static int Index(double[] changes, double t, int none = 0)
    {
        int lo = 0, hi = changes.Length - 1, found = none;
        while (lo <= hi)
        {
            int mid = (lo + hi) / 2;
            if (changes[mid] <= t)
            {
                found = mid;
                lo = mid + 1;
            }
            else hi = mid - 1;
        }
        return found;
    }

    /// <summary>A tile at song time <paramref name="t"/>, its flips run to <paramref name="tf"/> (the same unless settling).</summary>
    Cell Evaluate(Plan plan, int s, int k, double t, double tf)
    {
        var states = plan.States;
        // The wave hasn't reached this tile yet: it is still on an earlier state.
        while (s > 0 && states[s].Start[k] > tf) s--;
        var st = states[s];
        int flips = st.Flips[k];
        double e = tf - st.Start[k];
        if (flips == 0 || e >= flips * Flip || s == 0)
        {
            int g = st.Glyphs[k];
            byte ink = g == 0 ? (byte)0 : Ink(st.Lit[k], t);
            return new Cell { Top = g, Bottom = g, TopInk = ink, BottomInk = ink, Leaf = -1, Turn = -1 };
        }
        int j = Math.Clamp((int)(e / Flip), 0, flips - 1);
        double p = Math.Clamp(e / Flip - j, 0, 1);
        var prev = states[s - 1];
        int target = st.Glyphs[k];
        int from = j == 0 ? prev.Glyphs[k] : Between(s, k, j - 1, prev.Glyphs[k], target);
        int to = j == flips - 1 ? target : Between(s, k, j, prev.Glyphs[k], target);
        byte fromInk = j == 0 ? (from != 0 ? Ink(prev.Lit[k], t) : (byte)0) : Passing;
        byte toInk = j == flips - 1 ? (to != 0 ? Ink(st.Lit[k], t) : (byte)0) : Passing;
        // The leaf falls like a flap let go: a little slower off the top, quickest as it lands (gentle, so a frame
        // seldom catches a tile looking still in the middle of its turn).
        double angle = Math.PI * Math.Pow(p, 1.12);
        double h = Math.Cos(angle);
        var c = new Cell { Top = to, TopInk = toInk, Bottom = from, BottomInk = fromInk };
        if (h >= 0)
        {
            c.Leaf = from;
            c.LeafInk = fromInk;
            c.Turn = (sbyte)Math.Round(h * Q);
        }
        else
        {
            c.Leaf = to;
            c.LeafInk = toInk;
            c.Turn = (sbyte)(Q + 1 + Math.Round(-h * Q));
        }
        return c;
    }

    static byte Ink(double lit, double t)
    {
        if (t < lit) return 0;
        if (t >= lit + LitFade) return InkSteps;
        return (byte)Math.Round((t - lit) / LitFade * InkSteps);
    }

    /// <summary>Paused, the app updates a few times a second: while the board finishes a change it steps on every display frame.</summary>
    void Hook(bool on)
    {
        on &= IsVisible;
        if (on == _hooked) return;
        _hooked = on;
        if (on) CompositionTarget.Rendering += OnDisplayFrame;
        else CompositionTarget.Rendering -= OnDisplayFrame;
    }

    void OnDisplayFrame(object? sender, EventArgs e)
    {
        if (_playing || _plan == null || double.IsNaN(_lastT)) Hook(false);
        // At most about 60 a second, whatever the display's rate.
        else if (Clock() - _lastTick >= 15) Step(_lastT, false);
    }

    // ------------------------------------------------------------------ layout and drawing

    /// <summary>The board laid out for a size and scale: its visuals, where they are, and what each tile last drew.</summary>
    sealed class Layout
    {
        public required double Scale;
        public required Size Size;
        public required bool Above;
        public required Rect Board;
        public required double W, H, Mid, Split;
        public required DrawingVisual[] Cells;
        public required Cell?[] Drawn;
        public required DrawingVisual Light;
        public required Point LightAt;
        public int LightDrawn = -1;
        // The tile's two faces, the leaf's turns about the split, the clips of each half.
        public required Geometry TopShape, BottomShape;
        public required RectangleGeometry TopClip, BottomClip;
        public required ScaleTransform[] Turns;
        public required GlyphTypeface? Face;
        public required double Baseline;
    }

    sealed class GlyphArt
    {
        public GlyphRun? Run;
        public Geometry? Shape;
    }

    Layout? _layout;
    GlyphArt?[] _art = new GlyphArt?[64];
    readonly List<Visual> _kids = [];

    protected override int VisualChildrenCount => _kids.Count;

    protected override Visual GetVisualChild(int index) => _kids[index];

    void Unbuild()
    {
        foreach (var v in _kids) RemoveVisualChild(v);
        _kids.Clear();
    }

    /// <summary>Everything drawn again (new colours, a new layout) at the last position, if there was one.</summary>
    void Redraw()
    {
        if (_layout != null)
        {
            Array.Clear(_layout.Drawn);
            _layout.LightDrawn = -1;
        }
        if (!double.IsNaN(_lastT)) Step(_lastT, _playing);
    }

    double Scale()
    {
        if (ScaleOverride > 0) return ScaleOverride;
        var dpi = VisualTreeHelper.GetDpi(this);
        return dpi.PixelsPerDip > 0 ? dpi.PixelsPerDip : 1;
    }

    protected override void OnDpiChanged(DpiScale oldDpi, DpiScale newDpi)
    {
        base.OnDpiChanged(oldDpi, newDpi);
        _layout = null;
        Redraw();
    }

    protected override void OnRenderSizeChanged(SizeChangedInfo sizeInfo)
    {
        base.OnRenderSizeChanged(sizeInfo);
        _layout = null;
        Redraw();
    }

    /// <summary>
    /// Lays the board out in whole device pixels (every tile the same), and draws what stays still: the shadow, the
    /// bezel, the light's socket and the tiles' faces under the tiles; the splits and the flaps' edges over them.
    /// </summary>
    Layout Lay(Plan plan)
    {
        double s = Scale();
        int n = plan.Tiles;
        double Px(double dips, int least = 1) => Math.Max(least, Math.Round(dips * s)) / s;
        double w = Px(TileW), h = Math.Max(2, 2 * Math.Round(TileH * s / 2)) / s, gap = Px(Gap), padY = Px(PadY);
        double padLeft = Px(PadLeft), padRight = Px(PadRight);
        double boardW = padLeft + n * w + (n - 1) * gap + padRight, boardH = h + 2 * padY;
        double x0 = Math.Round((RenderSize.Width - boardW) / 2 * s) / s;
        double y0 = _above ? Math.Round((RenderSize.Height - Room - boardH) * s) / s : Math.Round(Room * s) / s;
        var board = new Rect(x0, y0, boardW, boardH);
        double mid = h / 2, split = Px(1);

        Unbuild();
        var under = new DrawingVisual();
        var over = new DrawingVisual();
        var light = new DrawingVisual();
        var cells = new DrawingVisual[n];

        var topShape = Frozen(Half(w, mid, Corner, true));
        var bottomShape = Frozen(Half(w, h - mid, Corner, false));
        bottomShape = Frozen(new GeometryGroup { Children = { bottomShape }, Transform = Frozen(new TranslateTransform(0, mid)) });

        using (var dc = under.RenderOpen())
        {
            // Each pixel filled as few times as it can be (the software renderer pays for every fill): the shadow only
            // round the bezel (it has the strip's few DIPs to fall in), the bezel only round the channel the tiles sit
            // in, the channel (a little deeper than the bezel) under the tiles.
            // (Each ring's hole is a pixel smaller than what fills it, so no see-through seam is left at the edges.)
            double one = 1 / s;
            var bezelHole = Frozen(new RectangleGeometry(Rect.Inflate(board, -one, -one), BezelCorner - one, BezelCorner - one));
            for (int i = 3; i >= 1; i--)
            {
                var r = new Rect(board.X - i * 0.9, board.Y - i * 0.7 + 0.8, board.Width + i * 1.8, board.Height + i * 1.4);
                dc.DrawGeometry(ShadowStep, null, Frozen(new CombinedGeometry(GeometryCombineMode.Exclude, new RectangleGeometry(r, BezelCorner + i, BezelCorner + i), bezelHole)));
            }
            double lip = Px(1);
            var channel = new Rect(board.X + padLeft - lip, board.Y + padY - lip, n * w + (n - 1) * gap + 2 * lip, h + 2 * lip);
            var channelHole = Frozen(new RectangleGeometry(Rect.Inflate(channel, -one, -one), Corner + lip - one, Corner + lip - one));
            dc.DrawGeometry(Bezel, null, Frozen(new CombinedGeometry(GeometryCombineMode.Exclude, new RectangleGeometry(board, BezelCorner, BezelCorner), channelHole)));
            dc.DrawRoundedRectangle(Channel, null, channel, Corner + lip, Corner + lip);
            var rim = new Rect(board.X + 0.5 / s, board.Y + 0.5 / s, board.Width - 1 / s, board.Height - 1 / s);
            dc.DrawRoundedRectangle(null, new Pen(BezelRim, 1 / s), rim, BezelCorner - 0.5 / s, BezelCorner - 0.5 / s);
            for (int k = 0; k < n; k++)
            {
                dc.PushTransform(Frozen(new TranslateTransform(board.X + padLeft + k * (w + gap), board.Y + padY)));
                dc.DrawGeometry(TopFace, null, topShape);
                dc.DrawGeometry(BottomFace, null, bottomShape);
                dc.Pop();
            }
        }
        var lightAt = new Point(Math.Round((board.X + padLeft / 2 + 0.5) * s) / s, Math.Round((board.Y + boardH / 2) * s) / s);
        using (var dc = over.RenderOpen())
        {
            double px = 1 / s;
            for (int k = 0; k < n; k++)
            {
                double x = board.X + padLeft + k * (w + gap), y = board.Y + padY;
                // The split between the flaps: the upper flap's edge catching the light, the gap, the lower flap in
                // its shadow; the upper flap's top edge lit, the lower one's bottom edge in shade.
                double sy = y + mid - Math.Round(split * s / 2) / s;
                dc.DrawRectangle(SplitEdge, null, new Rect(x, sy - px, w, px));
                dc.DrawRectangle(SplitInk, null, new Rect(x, sy, w, split));
                dc.DrawRectangle(SplitShadow, null, new Rect(x, sy + split, w, px));
                if (s >= 1.5) dc.DrawRectangle(SplitShadowSoft, null, new Rect(x, sy + split + px, w, px));
                dc.DrawRectangle(EdgeLight, null, new Rect(x + Corner * 0.6, y, w - Corner * 1.2, px));
                dc.DrawRectangle(EdgeDark, null, new Rect(x + Corner * 0.6, y + h - px, w - Corner * 1.2, px));
            }
            // The light's socket: a little hollow in the bezel.
            dc.DrawEllipse(LightSocket, null, lightAt, LightR + 1.2, LightR + 1.2);
        }
        for (int k = 0; k < n; k++)
        {
            cells[k] = new DrawingVisual { Offset = new Vector(board.X + padLeft + k * (w + gap), board.Y + padY) };
        }
        _kids.Add(under);
        foreach (var c in cells) _kids.Add(c);
        _kids.Add(over);
        _kids.Add(light);
        foreach (var v in _kids) AddVisualChild(v);

        var turns = new ScaleTransform[2 * Q + 2];
        for (int q = 0; q <= Q; q++)
        {
            turns[q] = Frozen(new ScaleTransform(1, q / (double)Q, 0, mid));
            turns[Q + 1 + q] = Frozen(new ScaleTransform(1, q / (double)Q, 0, mid));
        }
        var tf = new Typeface(BoardFamily, FontStyles.Normal, FontWeights.Bold, FontStretches.Normal);
        tf.TryGetGlyphTypeface(out var face);
        double cap = face?.CapsHeight ?? 0.74;
        // The capitals' middle on the split, as on a real board; their marks have the upper flap's room above.
        double baseline = Math.Round((mid + cap * LetterSize / 2 + 0.25) * s) / s;
        Array.Clear(_art);
        var layout = new Layout
        {
            Scale = s, Size = RenderSize, Above = _above, Board = board, W = w, H = h, Mid = mid, Split = split,
            Cells = cells, Drawn = new Cell?[n], Light = light, LightAt = lightAt,
            TopShape = topShape, BottomShape = bottomShape,
            TopClip = Frozen(new RectangleGeometry(new Rect(-2, -4, w + 4, mid + 4))),
            BottomClip = Frozen(new RectangleGeometry(new Rect(-2, mid, w + 4, h - mid + 4))),
            Turns = turns, Face = face, Baseline = baseline,
        };
        _layout = layout;
        return layout;
    }

    /// <summary>A flap's face: a rectangle with its outer corners rounded (the upper flap's top, the lower one's bottom).</summary>
    static Geometry Half(double w, double h, double r, bool top)
    {
        var g = new StreamGeometry();
        using (var c = g.Open())
        {
            if (top)
            {
                c.BeginFigure(new Point(0, h), true, true);
                c.LineTo(new Point(0, r), false, false);
                c.ArcTo(new Point(r, 0), new Size(r, r), 0, false, SweepDirection.Clockwise, false, false);
                c.LineTo(new Point(w - r, 0), false, false);
                c.ArcTo(new Point(w, r), new Size(r, r), 0, false, SweepDirection.Clockwise, false, false);
                c.LineTo(new Point(w, h), false, false);
            }
            else
            {
                c.BeginFigure(new Point(0, 0), true, true);
                c.LineTo(new Point(w, 0), false, false);
                c.LineTo(new Point(w, h - r), false, false);
                c.ArcTo(new Point(w - r, h), new Size(r, r), 0, false, SweepDirection.Clockwise, false, false);
                c.LineTo(new Point(r, h), false, false);
                c.ArcTo(new Point(0, h - r), new Size(r, r), 0, false, SweepDirection.Clockwise, false, false);
            }
        }
        return g;
    }

    /// <summary>One tile: the letter (settled), or the halves showing and the leaf turning over them.</summary>
    void Paint(DrawingContext dc, Layout l, Cell c)
    {
        if (c.Turn < 0)
        {
            if (c.Top != 0) Letter(dc, l, c.Top, c.TopInk);
            return;
        }
        // Behind the leaf: the new letter's upper half, the old one's lower half.
        if (c.Top != 0)
        {
            dc.PushClip(l.TopClip);
            Letter(dc, l, c.Top, c.TopInk);
            dc.Pop();
        }
        bool upper = c.Turn <= Q;
        int q = upper ? c.Turn : c.Turn - Q - 1;
        if (c.Bottom != 0)
        {
            dc.PushClip(l.BottomClip);
            Letter(dc, l, c.Bottom, c.BottomInk);
            dc.Pop();
        }
        if (!upper)
        {
            // The leaf coming down shades the flap it is about to cover.
            double below = l.Mid + (l.H - l.Mid) * q / Q;
            if (below < l.H) dc.DrawRectangle(LeafShadow[q], null, new Rect(0, below, l.W, l.H - below));
        }
        if (q > 0)
        {
            dc.PushTransform(l.Turns[c.Turn]);
            dc.DrawGeometry(upper ? TopFace : BottomFace, null, upper ? l.TopShape : l.BottomShape);
            if (c.Leaf != 0)
            {
                dc.PushClip(upper ? l.TopClip : l.BottomClip);
                Letter(dc, l, c.Leaf, c.LeafInk);
                dc.Pop();
            }
            dc.DrawGeometry(upper ? LeafDark[q] : LeafLight[q], null, upper ? l.TopShape : l.BottomShape);
            dc.Pop();
        }
        // Edge-on, the leaf's edge catches the light for a moment.
        if (q <= 2) dc.DrawRectangle(LeafLight[0], null, new Rect(0, l.Mid - (upper ? 1 / l.Scale : 0), l.W, 1 / l.Scale));
    }

    void Letter(DrawingContext dc, Layout l, int id, byte ink)
    {
        var art = Art(l, id);
        var brush = _ink[ink];
        if (art.Run != null) dc.DrawGlyphRun(brush, art.Run);
        else if (art.Shape != null) dc.DrawGeometry(brush, null, art.Shape);
    }

    /// <summary>A letter made once per scale: a glyph run of the board's face, centred on its ink; a shape otherwise.</summary>
    GlyphArt Art(Layout l, int id)
    {
        if (_art[id] is { } made) return made;
        string text = _texts[id];
        var art = new GlyphArt();
        double s = l.Scale;
        if (id == _note) art.Shape = NoteShape(l);
        else if (text.Length == 1 && l.Face is { } face && face.CharacterToGlyphMap.TryGetValue(text[0], out ushort g))
        {
            double adv = face.AdvanceWidths[g] * LetterSize, lsb = face.LeftSideBearings[g] * LetterSize, rsb = face.RightSideBearings[g] * LetterSize;
            double x = Math.Round((l.W / 2 - (lsb + (adv - lsb - rsb) / 2)) * s) / s;
            art.Run = new GlyphRun(face, 0, false, LetterSize, (float)s, [g], new Point(x, l.Baseline), [adv], null, null, null, null, null, null);
        }
        else
        {
            // Not in the board's face (a symbol, Chinese, Japanese, Korean): its outline from a fallback font, its ink
            // centred on the tile.
            var ft = new FormattedText(text, Vietnamese, FlowDirection.LeftToRight,
                new Typeface(FallbackFamily, FontStyles.Normal, FontWeights.Bold, FontStretches.Normal), LetterSize, Brushes.White, s);
            var shape = ft.BuildGeometry(new Point(0, 0));
            var b = shape.Bounds;
            if (!b.IsEmpty)
            {
                // Wider than the tile (a wide symbol): made to fit.
                double k = Math.Min(1, (l.W - 3) / Math.Max(1e-6, b.Width));
                var mx = Matrix.Identity;
                mx.Translate(-(b.Left + b.Width / 2), -(b.Top + b.Height / 2));
                mx.Scale(k, k);
                mx.Translate(Math.Round(l.W / 2 * s) / s, Math.Round(l.Mid * s) / s);
                var flat = shape.GetFlattenedPathGeometry(0.02, ToleranceType.Absolute);
                flat.Transform = new MatrixTransform(mx);
                art.Shape = Frozen(flat);
            }
        }
        _art[id] = art;
        return art;
    }

    /// <summary>The gaps' note, drawn as heavy as the letters (the fonts' ♪ is thin): a tilted head, a stem, a flag.</summary>
    static Geometry NoteShape(Layout l)
    {
        var note = new GeometryGroup { FillRule = FillRule.Nonzero };
        var head = new EllipseGeometry(new Point(0, 0), 3.15, 2.3) { Transform = new RotateTransform(-24) };
        note.Children.Add(new GeometryGroup { Children = { head }, Transform = new TranslateTransform(-1.55, 3.6) });
        double right = 1.75, top = -6.4;
        note.Children.Add(new RectangleGeometry(new Rect(right - 1.6, top, 1.6, 10.0)));
        var flag = new StreamGeometry();
        using (var c = flag.Open())
        {
            c.BeginFigure(new Point(right - 0.2, top), true, true);
            c.BezierTo(new Point(right + 0.5, top + 2.6), new Point(right + 4.6, top + 3.0), new Point(right + 3.7, top + 7.4), true, false);
            c.BezierTo(new Point(right + 3.4, top + 5.2), new Point(right + 1.8, top + 4.4), new Point(right - 0.2, top + 4.1), true, false);
        }
        note.Children.Add(flag);
        var b = note.Bounds;
        var flat = note.GetFlattenedPathGeometry(0.02, ToleranceType.Absolute);
        flat.Transform = new TranslateTransform(Math.Round(l.W / 2 * l.Scale) / l.Scale - (b.Left + b.Width / 2), l.Mid - 0.3 - (b.Top + b.Height / 2));
        return Frozen(flat);
    }

    // The light at each step of its blink: the glow round it and the lit lamp (over the dark one).
    static readonly Brush[] Halo = LightBrushes(k => [(0, Argb(0.50 * k, LightOn.R, LightOn.G, LightOn.B)), (0.4, Argb(0.16 * k, LightOn.R, LightOn.G, LightOn.B)), (1, Argb(0, LightOn.R, LightOn.G, LightOn.B))]);
    static readonly Brush[] Lamp = LightBrushes(k => [(0, Argb(k, 0xDC, 0xFF, 0xE6)), (0.5, Argb(k, LightOn.R, LightOn.G, LightOn.B)), (1, Argb(k, 0x1E, 0xA0, 0x4A))], new Point(0.42, 0.36));

    static Brush[] LightBrushes(Func<double, (double At, Color C)[]> stops, Point? origin = null)
    {
        var all = new Brush[LightSteps + 1];
        for (int i = 0; i <= LightSteps; i++)
        {
            var b = new RadialGradientBrush { RadiusX = 0.5, RadiusY = 0.5 };
            if (origin is { } o) b.GradientOrigin = o;
            foreach (var (at, c) in stops(i / (double)LightSteps)) b.GradientStops.Add(new GradientStop(c, at));
            all[i] = Frozen(b);
        }
        return all;
    }

    static void PaintLight(DrawingContext dc, Layout l, int step)
    {
        var at = l.LightAt;
        if (step > 0) dc.DrawEllipse(Halo[step], null, at, LightR * 3.4, LightR * 3.4);
        dc.DrawEllipse(LightOff, null, at, LightR, LightR);
        if (step > 0) dc.DrawEllipse(Lamp[step], null, at, LightR, LightR);
        // The glass's glint.
        dc.DrawEllipse(LightGlint, null, new Point(at.X - LightR * 0.35, at.Y - LightR * 0.4), LightR * 0.38, LightR * 0.3);
    }
}
