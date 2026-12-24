using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using MusicBar.Models;

namespace MusicBar.Views;

/// <summary>
/// The line being sung as a neon sign in the middle of the screen, mounted on smoked acrylic: the words not sung yet are
/// unlit glass tubes, and each word buzzes on as it is sung (a short irregular flicker, then steady), its colour glowing
/// on the board and the wall around it. The colour changes with the song's parts (pink and blue taking turns, a line
/// the song repeats in amber, a duet's tags by singer). At a new line the old sign switches off with a double flicker,
/// the board eases to the new line's width and the new tubes are there, unlit, before they light. In a pause between
/// parts the board shrinks to a small unlit note and, in a long one, fades away. Paused, the light dims to half.
/// Everything on screen is worked out from the playback position each frame (the flicker is a pattern seeded by the
/// line and the word), so a seek shows exactly what playing through shows; only the pause's dimming carries from frame
/// to frame. The glass, the light and the board are made once per line as pixels (true blurs, no live effects); each
/// frame only blends the words whose light changed into a surface cut in tiles, so the software renderer repaints just
/// the tiles that changed, and a frame where nothing changed costs nothing.
/// </summary>
public sealed class LyricsNeon : FrameworkElement, IAboveLyrics
{
    // The strip and the board in it (DIPs): the board's height, its corner, the room between the tubes and its edges,
    // the room beside it for the glow on the wall, and the smallest board (a short word, the note).
    const double StripW = 1100, StripH = 56, BoardH = 44, Corner = 12, PadX = 18, GlowX = 26, MinBoard = 92, NoteBoard = 62;
    // The tubes' size: as large as this, smaller for a long line, never below the least.
    const double FontMax = 25, FontMin = 19;
    // The least room between the tubes' ink and the board's top and bottom edges.
    const double Room = 3.2;
    // How much of a lit word's light reaches the wall round the board, and the acrylic's edge.
    const double WallLight = 1.6, EdgeLight = 2.4;

    // Timing (s): how long before a line its board is ready (the old one off, the width eased, the tubes there), the
    // shortest that may take, the old sign's switching off, how long a sung line stays lit before a pause between
    // parts, the note's time before the board fades in a long pause, the fades in and out.
    const double Lead = 0.62, MinLead = 0.2, OffTime = 0.28, Hold = 1.5, NoteHold = 2.6, FadeIn = 0.8, FadeOut = 0.6;
    // The least time a board takes to shrink to a shorter line.
    const double Shrink = 0.34;
    // A word's lighting: the longest flicker before it is steady; a pause long enough for the note sign; the intro long
    // enough to show the note before the first line, and for how long.
    const double IgniteMax = 0.5, NoteAfter = 3.6, NoteMin = 1.6, IntroNote = 4.0;
    // Paused, the light falls to this; its time constants down and back up (s).
    const double PausedLight = 0.5, DimDown = 0.34, DimUp = 0.1;

    /// <summary>The colours of the tubes, as the settings offer them (Auto: by the song).</summary>
    static readonly Color[] Tones =
    [
        Color.FromRgb(0xFF, 0x4F, 0xA3), // pink
        Color.FromRgb(0x36, 0xD9, 0xFF), // ice blue
        Color.FromRgb(0xFF, 0xB4, 0x3C), // amber
        Color.FromRgb(0xFF, 0x50, 0x38), // red
        Color.FromRgb(0xA8, 0x72, 0xFF), // violet
    ];
    const int Pink = 0, Blue = 1, Amber = 2;

    static readonly FontFamily TubeFamily = new(new Uri("pack://application:,,,/MusicBar;component/"), "./Assets/Fonts/#Comfortaa, Segoe UI");
    static readonly Typeface TubeFace = new(TubeFamily, FontStyles.Normal, FontWeights.SemiBold, FontStretches.Normal);
    static readonly CultureInfo Vietnamese = CultureInfo.GetCultureInfo("vi-VN");

    /// <summary>A centred sign, as wide as its line can be.</summary>
    public Size Strip => new(StripW, StripH);

    public bool Centered => true;

    // Set by a harness: the clock (seconds) and the pixel scale (off screen there is no monitor to ask).
    internal Func<double>? TestClock { get; set; }
    internal double TestScale { get; set; }

    // ------------------------------------------------------------------ the song as signs

    /// <summary>A word: its text, when it is sung, and its flicker as it lights (pairs of end time and brightness).</summary>
    sealed class Word
    {
        public required string Text;
        public required double From;
        public required double[] Steps;
    }

    /// <summary>A line as a sign: its words, its colour, when it is sung.</summary>
    sealed class Sign
    {
        public required string Text;
        public required Word[] Words;
        public required int Tone;
        public required double Start, LastWord, End;
        public required int Seed;
        public required bool PartStart;
    }

    /// <summary>From <see cref="From"/> the board shows <see cref="Show"/> (a sign, <see cref="Note"/> or <see cref="None"/>), getting there over <see cref="In"/>.</summary>
    readonly record struct Seg(double From, int Show, double In);

    const int Note = -1, None = -2;

    readonly List<Sign> _signs = [];
    readonly List<Seg> _segs = [];
    SyncedLyrics? _lyrics;
    NeonColor _colour = NeonColor.Auto;
    bool _above = true;
    int _noteTone = Pink;

    // ------------------------------------------------------------------ what is drawn

    /// <summary>A sign made into pixels at a scale: the board's width, the glass of its tubes, each word's light.</summary>
    sealed class Built
    {
        public required double BoardW;
        public required Patch Glass;
        public required Patch?[] Lit;
        public required int[] Shown;
        public Action? Rest;
        public bool Done => Rest == null;
    }

    /// <summary>Premultiplied pixels for columns [X, X + W) from the board's centre, all the strip's rows.</summary>
    sealed class Patch
    {
        public required int X, W;
        public required byte[] Px;
    }

    readonly Dictionary<int, Built> _built = [];
    double _builtScale;
    int _builtH;
    double _builtWidth;

    // The surface: the strip's width cut into tiles, each a bitmap in a visual of its own, so the renderer repaints only
    // the tiles whose pixels changed (a word flickering costs a few tiles, not the whole sign). Shown: the tiles in use.
    const int TilePx = 80;
    readonly VisualCollection _kids;
    WriteableBitmap[] _tiles = [];
    DrawingVisual[] _tileVisuals = [];
    bool[] _tileShown = [];
    byte[] _base = [], _px = [];
    int _wpx, _hpx, _cx;
    double _scale;
    int _used0, _used1;

    // The board's ends made once per scale (shadow, rounded corners, hairline, standoffs), copied at any width, and the
    // colour of each row in between.
    uint[] _capL = [], _capR = [], _mid = [];
    int _capOut, _capIn;

    // The board as last made into the base: what it showed, its width (quarter pixels), the opacities.
    (int Prev, int Cur, int Width, int Alpha, int PrevGlass, int CurGlass) _baseKey = (int.MinValue, 0, 0, 0, 0, 0);
    int _litSign = int.MinValue;
    readonly int[] _spans = new int[64];
    int _spanCount;

    // This frame's state, worked out from the position.
    int _prev, _cur, _lit;
    double _boardW, _boardA, _prevGlass, _curGlass, _litLevel;

    // The pause's dimming, the clock, whether playing.
    double _dim = 1, _pos;
    bool _playing, _primed, _hooked, _prefetching;
    long _lastTick;

    public LyricsNeon()
    {
        _kids = new VisualCollection(this);
        IsHitTestVisible = false;
        ClipToBounds = true;
        // Drawn 1:1 in the strip; scaled down in the settings' previews, where it should stay smooth.
        RenderOptions.SetBitmapScalingMode(this, BitmapScalingMode.HighQuality);
    }

    // ------------------------------------------------------------------ the contract

    /// <summary>Synced lyrics with at least one sung line (blank lines alone light no sign).</summary>
    public bool HasLyrics => _lyrics != null && _signs.Count > 0;

    public void Configure(bool above, FontFamily font)
    {
        // The tubes are always Comfortaa (a rounded line of even width, as a bent tube is); the board sits in the
        // middle of the strip either way, its shadow below it.
        if (above == _above) return;
        _above = above;
        Forget();
    }

    public void SetTrack(string title, string artist)
    {
    }

    /// <summary>The tubes' colour: by the song (parts, chorus, duet) or one colour throughout.</summary>
    public void SetOptions(NeonColor colour)
    {
        if (colour == _colour) return;
        _colour = colour;
        if (_lyrics != null) Plan(_lyrics);
        Forget();
    }

    public void ShowLyrics(SyncedLyrics lyrics)
    {
        _lyrics = lyrics;
        Plan(lyrics);
        Forget();
    }

    public void Clear()
    {
        _lyrics = null;
        _signs.Clear();
        _segs.Clear();
        Forget();
    }

    public bool Covers(Point p)
    {
        if (_lyrics == null || _boardA < 0.3 || _boardW <= 0) return false;
        double cx = _wpx > 0 ? _cx / _scale : ActualWidth / 2, top = BoardTop;
        return Math.Abs(p.X - cx) <= _boardW / 2 + 2 && p.Y >= top - 2 && p.Y <= top + BoardH + 2;
    }

    /// <summary>The board's top in the strip: in its middle, so it hangs the same from a taskbar at the top.</summary>
    double BoardTop => Math.Round((Math.Max(BoardH, ActualHeight > 0 ? ActualHeight : StripH) - BoardH) / 2);

    public void Update(TimeSpan position, bool playing, ImageSource? cover)
    {
        _playing = playing;
        _pos = position.TotalSeconds;
        Step();
    }

    // ------------------------------------------------------------------ planning: the song's signs and the board's times

    /// <summary>
    /// The lines as signs with their words' times and colours, and when the board changes from one to the next: a line
    /// stays lit until the next is near, or, before a pause between parts, a moment after it is sung, then the small
    /// note waits (and in a long pause fades away). The first line's board fades in a moment before it is sung.
    /// </summary>
    void Plan(SyncedLyrics lyrics)
    {
        _signs.Clear();
        _segs.Clear();
        var lines = lyrics.Lines;
        bool tagged = false;
        var heard = new Dictionary<string, int>();
        foreach (var line in lines)
        {
            if (line.IsBlank) continue;
            var text = line.Text.Trim();
            var tag = LyricsChat.DuetTag.Match(text);
            if (tag.Success && text.Length > tag.Length)
            {
                tagged = true;
                text = text[tag.Length..];
            }
            string key = Key(text);
            if (key.Length > 0) heard[key] = heard.GetValueOrDefault(key) + 1;
        }

        int song = Seed(lines), part = 0, singer = -1;
        bool gap = false;
        Sign? prev = null;
        for (int i = 0; i < lines.Count; i++)
        {
            var line = lines[i];
            if (line.IsBlank)
            {
                gap = prev != null;
                continue;
            }
            string text = line.Text.Trim();
            var tag = LyricsChat.DuetTag.Match(text);
            if (tag.Success && text.Length > tag.Length)
            {
                string who = tag.Groups["who"].Value;
                singer = LyricsChat.IsBoth(who) ? 2 : LyricsChat.IsHer(who) ? 0 : 1;
                text = text[tag.Length..].Trim();
            }
            var words = new List<Word>();
            double end = line.Start.TotalSeconds;
            int w = 0;
            foreach (var (word, from, to) in LyricsChat.Words(line, text))
            {
                string bare = word.Trim();
                if (bare.Length == 0) continue;
                int seed = Mix(song, i * 977 + w * 131 + 17);
                words.Add(new Word { Text = bare, From = from.TotalSeconds, Steps = Flicker(seed, w == 0) });
                end = Math.Max(end, to.TotalSeconds);
                w++;
            }
            if (words.Count == 0) continue;
            double start = words[0].From;
            bool partStart = prev != null && (gap || start - prev.End > LyricsChat.LongBreak.TotalSeconds);
            if (partStart) part++;
            gap = false;
            int tone = _colour switch
            {
                NeonColor.Pink => Pink,
                NeonColor.Blue => Blue,
                NeonColor.Amber => Amber,
                NeonColor.Red => 3,
                NeonColor.Violet => 4,
                _ when tagged && singer >= 0 => singer == 2 ? Amber : singer == 0 ? Pink : Blue,
                _ when heard.GetValueOrDefault(Key(text)) >= 2 => Amber,
                _ => part % 2 == 0 ? Pink : Blue,
            };
            var sb = new StringBuilder();
            foreach (var x in words)
            {
                if (sb.Length > 0) sb.Append(' ');
                sb.Append(x.Text);
            }
            prev = new Sign
            {
                Text = sb.ToString(), Words = words.ToArray(), Tone = tone, Start = start, LastWord = words[^1].From,
                End = Math.Max(end, words[^1].From + 0.2), Seed = Mix(song, i * 7919 + 3), PartStart = partStart,
            };
            _signs.Add(prev);
        }
        _noteTone = _signs.Count > 0 ? _signs[0].Tone : Pink;
        if (_signs.Count == 0) return;

        void Add(double from, int show, double inTime)
        {
            // Strictly in order, each change given at least a frame.
            if (_segs.Count > 0 && from < _segs[^1].From + 0.04) from = _segs[^1].From + 0.04;
            _segs.Add(new Seg(from, show, Math.Max(0.04, inTime)));
        }

        _segs.Add(new Seg(double.NegativeInfinity, None, 0));
        var first = _signs[0];
        if (first.Start - IntroNote > FadeIn + 1.0)
        {
            // A long intro: the note's board a few seconds before the first line, so the sign is expected.
            Add(first.Start - IntroNote, Note, FadeIn);
            Add(first.Start - Lead, 0, Lead);
        }
        else Add(first.Start - FadeIn - 0.2, 0, FadeIn);

        for (int i = 0; i + 1 < _signs.Count; i++)
        {
            Sign a = _signs[i], b = _signs[i + 1];
            // The last word has finished lighting before anything else happens to the sign.
            double settled = a.LastWord + IgniteMax + 0.08;
            double offAt = Math.Max(settled, a.End + Hold);
            bool pause = b.PartStart || b.Start - a.End > NoteAfter;
            if (pause && b.Start - Lead - (offAt + Lead) >= NoteMin)
            {
                Add(offAt, Note, Lead);
                double gone = offAt + Lead + NoteHold;
                double back = b.Start - FadeIn - 0.2;
                if (back - gone > 1.2)
                {
                    Add(gone, None, FadeOut);
                    Add(back, i + 1, FadeIn);
                }
                else Add(b.Start - Lead, i + 1, Lead);
            }
            else
            {
                double from = Math.Max(b.Start - Lead, settled);
                from = Math.Min(from, b.Start - MinLead);
                Add(from, i + 1, b.Start - from);
            }
        }
        var last = _signs[^1];
        double off = Math.Max(last.LastWord + IgniteMax + 0.08, last.End + Hold + 0.5);
        Add(off, Note, Lead);
        Add(off + Lead + NoteHold, None, FadeOut);
    }

    /// <summary>
    /// A word's flicker as it lights, from its seed: a faint strike, out, caught, a stutter or two, then steady. Some
    /// words catch cleanly; the first of a line, switching the sign on, stutters a little more.
    /// </summary>
    static double[] Flicker(int seed, bool first)
    {
        uint s = (uint)seed | 1;
        double R()
        {
            s ^= s << 13;
            s ^= s >> 17;
            s ^= s << 5;
            return (s & 0xFFFFFF) / 16777216.0;
        }
        var steps = new List<double>(12);
        double at = 0;
        void Add(double length, double level)
        {
            at += length;
            steps.Add(at);
            steps.Add(level);
        }
        if (first)
        {
            // The sign switching on: a faint strike, out, caught, a stutter, a last wobble.
            Add(0.045 + 0.03 * R(), 0.28 + 0.18 * R());
            Add(0.04 + 0.03 * R(), 0.04 + 0.08 * R());
            Add(0.05 + 0.05 * R(), 0.9 + 0.1 * R());
            Add(0.04 + 0.035 * R(), 0.22 + 0.25 * R());
            Add(0.06 + 0.05 * R(), 1.0);
            Add(0.04 + 0.03 * R(), 0.5 + 0.25 * R());
            Add(0.06 + 0.05 * R(), 0.88 + 0.12 * R());
            return [.. steps];
        }
        // A word along a lit sign catches more easily: a strike and on, or a single gentle stutter.
        if (R() < 0.45)
        {
            Add(0.05 + 0.03 * R(), 0.4 + 0.12 * R());
            Add(0.05 + 0.03 * R(), 0.82 + 0.1 * R());
            return [.. steps];
        }
        Add(0.045 + 0.025 * R(), 0.32 + 0.12 * R());
        Add(0.035 + 0.025 * R(), 0.1 + 0.08 * R());
        Add(0.06 + 0.05 * R(), 0.92 + 0.08 * R());
        Add(0.04 + 0.02 * R(), 0.5 + 0.15 * R());
        return [.. steps];
    }

    /// <summary>A word's brightness at a time: unlit before it is sung, its flicker, then steady.</summary>
    static double Ignition(Word w, double t)
    {
        double u = t - w.From;
        if (u < 0) return 0;
        var steps = w.Steps;
        for (int i = 0; i < steps.Length; i += 2)
            if (u < steps[i]) return steps[i + 1];
        return 1;
    }

    /// <summary>The old sign switching off: a quick double flicker over <paramref name="v"/> 0 to 1, then dark.</summary>
    static double SwitchOff(double v) => v < 0.18 ? 0.16 : v < 0.40 ? 0.92 : v < 0.60 ? 0.08 : v < 0.80 ? 0.5 : 0;

    /// <summary>
    /// The lit sign's hum: a slow drift of a couple of percent in whole-percent steps (so it costs a few frames a second),
    /// and now and then, from the line's seed and the time, a brief sputter.
    /// </summary>
    static double Hum(double t, int seed)
    {
        double phase = (seed & 1023) / 163.0;
        double drift = 0.012 * (1 + Math.Sin(t * 1.9 + phase)) + 0.008 * (1 + Math.Sin(t * 0.83 + phase * 1.7));
        double level = 1 - Math.Round(drift * 100) / 100;
        // A sputter in some 7-second slots, at a seeded moment within it.
        int slot = (int)Math.Floor(t / 7.0);
        uint h = (uint)Mix(seed, slot * 31 + 7);
        if ((h & 7) < 3)
        {
            double at = slot * 7.0 + 1.5 + (h >> 8 & 1023) / 1023.0 * 4.0;
            double u = t - at;
            if (u >= 0 && u < 0.07) level *= 0.8;
            else if (u >= 0.07 && u < 0.12) level *= 0.94;
        }
        return level;
    }

    // ------------------------------------------------------------------ each frame

    double Now() => TestClock != null ? TestClock() : Environment.TickCount64 / 1000.0;

    void Step()
    {
        double now = Now();
        long tick = (long)Math.Round(now * 1000);
        double dt = _lastTick == 0 ? 1.0 / 30 : Math.Clamp((tick - _lastTick) / 1000.0, 0, 0.25);
        _lastTick = tick;
        // The pause's dimming: down slowly, back up quickly; at once on the first frame.
        double target = _playing ? 1 : PausedLight;
        if (!_primed) _dim = target;
        else
        {
            _dim += (target - _dim) * (1 - Math.Exp(-dt / (target < _dim ? DimDown : DimUp)));
            if (Math.Abs(_dim - target) < 0.01) _dim = target;
        }
        _primed = true;

        if (_lyrics == null || _segs.Count == 0 || !Ready())
        {
            Hook(false);
            return;
        }
        Evaluate(_pos);
        Paint();
        // Paused, the app draws a few frames a second: while the light dims, every display frame instead.
        Hook(!_playing && _dim != target && _lit >= 0);
        Prefetch();
    }

    /// <summary>The board's state at a time: what it shows (and showed), its width and opacity, the light on the tubes.</summary>
    void Evaluate(double t)
    {
        int j = SegAt(t);
        var seg = _segs[j];
        int prev = j > 0 ? _segs[j - 1].Show : None, cur = seg.Show;
        double u = t - seg.From, T = seg.In;
        bool prevLit = prev >= 0;
        double off = prevLit ? Math.Min(OffTime, 0.45 * T) : 0;
        _prev = None;
        _cur = cur;
        _prevGlass = 0;
        _curGlass = 1;
        _lit = cur >= 0 ? cur : None;
        _litLevel = 1;
        double curW = BoardOf(cur), prevW = BoardOf(prev);
        // A board shrinking to a shorter line may go on easing after it starts: its words are inside it already. (A
        // line sung right up to the next leaves almost no time, and the board would jump.)
        if (prev != None && cur >= 0 && curW < prevW) T = Math.Max(T, off + Shrink);
        _boardW = curW;
        _boardA = cur == None ? 0 : 1;
        if (u < T)
        {
            if (u < off)
            {
                // The old sign switching off; the new one not there yet.
                _prev = prev;
                _cur = None;
                _prevGlass = 1;
                _boardW = prevW;
                _boardA = 1;
                _lit = prev;
                _litLevel = SwitchOff(u / off);
            }
            else
            {
                double p = Math.Clamp((u - off) / Math.Max(1e-6, T - off), 0, 1);
                _lit = None;
                if (prev == None)
                {
                    _boardA = Smooth(p);
                    _curGlass = Smooth(Math.Clamp(p * 1.4 - 0.25, 0, 1));
                }
                else if (cur == None)
                {
                    _prev = prev;
                    _cur = None;
                    _boardW = prevW;
                    _boardA = 1 - Smooth(p);
                    _prevGlass = 1;
                }
                else
                {
                    _prev = prev;
                    _boardW = prevW + (curW - prevW) * EaseInOut(Math.Clamp(p / 0.85, 0, 1));
                    _prevGlass = 1 - Smooth(Math.Clamp(p / 0.45, 0, 1));
                    _curGlass = Smooth(Math.Clamp((p - 0.35) / 0.5, 0, 1));
                    // Its words light on time even while the board settles.
                    if (cur >= 0 && t >= _signs[cur].Start)
                    {
                        _lit = cur;
                        _curGlass = 1;
                    }
                }
            }
        }
        if (_lit >= 0) _litLevel *= _dim * Hum(t, _signs[_lit].Seed);
    }

    int SegAt(double t)
    {
        int lo = 0, hi = _segs.Count - 1, found = 0;
        while (lo <= hi)
        {
            int mid = (lo + hi) / 2;
            if (_segs[mid].From <= t)
            {
                found = mid;
                lo = mid + 1;
            }
            else hi = mid - 1;
        }
        return found;
    }

    double BoardOf(int show) => show == None ? 0 : show == Note ? NoteSign().BoardW : Get(show).BoardW;

    static double Smooth(double p) => p * p * (3 - 2 * p);

    static double EaseInOut(double p) => p < 0.5 ? 4 * p * p * p : 1 - Math.Pow(-2 * p + 2, 3) / 2;

    // ------------------------------------------------------------------ the surface

    double Scale()
    {
        if (TestScale > 0) return TestScale;
        var dpi = VisualTreeHelper.GetDpi(this);
        return dpi.PixelsPerDip > 0 ? dpi.PixelsPerDip : 1;
    }

    protected override void OnDpiChanged(DpiScale oldDpi, DpiScale newDpi)
    {
        base.OnDpiChanged(oldDpi, newDpi);
        Forget();
    }

    /// <summary>Everything made is dropped (a new song, scale, size or colour): made again at the next frame.</summary>
    void Forget()
    {
        _built.Clear();
        _kids.Clear();
        _tiles = [];
        _tileVisuals = [];
        _tileShown = [];
        _wpx = _hpx = 0;
        _used0 = _used1 = 0;
        _baseKey = (int.MinValue, 0, 0, 0, 0, 0);
        _litSign = int.MinValue;
        _boardA = 0;
    }

    protected override int VisualChildrenCount => _kids.Count;

    protected override Visual GetVisualChild(int index) => _kids[index];

    /// <summary>The surface's tiles for the strip's size and scale, and the board's ends; the signs made for another are dropped.</summary>
    bool Ready()
    {
        double w = ActualWidth, h = ActualHeight;
        if (w <= 0 || h <= 0) return false;
        double s = Scale();
        int wpx = (int)Math.Round(w * s), hpx = (int)Math.Round(h * s);
        if (_tiles.Length > 0 && wpx == _wpx && hpx == _hpx && s == _scale) return true;
        if (s != _builtScale || hpx != _builtH || w != _builtWidth)
        {
            _built.Clear();
            _builtScale = s;
            _builtH = hpx;
            _builtWidth = w;
        }
        _scale = s;
        _wpx = wpx;
        _hpx = hpx;
        _cx = wpx / 2;
        _kids.Clear();
        int n = (wpx + TilePx - 1) / TilePx;
        _tiles = new WriteableBitmap[n];
        _tileVisuals = new DrawingVisual[n];
        _tileShown = new bool[n];
        for (int i = 0; i < n; i++)
        {
            _tiles[i] = new WriteableBitmap(Math.Min(TilePx, wpx - i * TilePx), hpx, 96 * s, 96 * s, PixelFormats.Pbgra32, null);
            _tileVisuals[i] = new DrawingVisual();
            _kids.Add(_tileVisuals[i]);
        }
        _base = new byte[wpx * hpx * 4];
        _px = new byte[wpx * hpx * 4];
        _used0 = _used1 = 0;
        _baseKey = (int.MinValue, 0, 0, 0, 0, 0);
        _litSign = int.MinValue;
        MakeEnds();
        return true;
    }

    /// <summary>The tiles over the columns in use drawn, the others empty (a repaint never touches them).</summary>
    void ShowTiles()
    {
        for (int i = 0; i < _tiles.Length; i++)
        {
            int t0 = i * TilePx, t1 = t0 + _tiles[i].PixelWidth;
            bool show = t1 > _used0 && t0 < _used1;
            if (show == _tileShown[i]) continue;
            _tileShown[i] = show;
            using var dc = _tileVisuals[i].RenderOpen();
            if (show) dc.DrawImage(_tiles[i], new Rect(t0 / _scale, 0, _tiles[i].PixelWidth / _scale, _hpx / _scale));
        }
    }

    /// <summary>
    /// This frame into the surface: the board and the glass made again when they changed (a new sign, the width easing,
    /// a fade), then the light of each word whose brightness changed blended over them, column span by column span.
    /// </summary>
    void Paint()
    {
        var prevB = _prev >= 0 ? Get(_prev) : _prev == Note ? NoteSign() : null;
        var curB = _cur >= 0 ? Get(_cur) : _cur == Note ? NoteSign() : null;
        var litB = _lit >= 0 ? Get(_lit) : null;

        // The columns in use, in whole tiles: the board with its glow, the wider of the two while one becomes the other.
        double reach = Math.Max(_boardW, Math.Max(prevB?.BoardW ?? 0, curB?.BoardW ?? 0)) / 2 + GlowX;
        int u0 = 0, u1 = 0;
        if (_boardA > 0 && reach > GlowX)
        {
            u0 = Math.Max(0, _cx - (int)Math.Ceiling(reach * _scale)) / TilePx * TilePx;
            u1 = Math.Min(_wpx, (_cx + (int)Math.Ceiling(reach * _scale) + TilePx - 1) / TilePx * TilePx);
        }
        // The board's half width in whole pixels, so its ends are copied, not worked out again.
        int hw = Math.Max(_capIn, (int)Math.Round(_boardW * _scale / 2));
        var key = (_prev, _cur, hw, (int)Math.Round(_boardA * 255), (int)Math.Round(_prevGlass * 255), (int)Math.Round(_curGlass * 255));
        if (key == _baseKey && u0 >= _used0 && u1 <= _used1)
        {
            u0 = _used0;
            u1 = _used1;
        }
        _spanCount = 0;
        bool changed = key != _baseKey || u0 != _used0 || u1 != _used1;
        bool all = changed || _lit != _litSign;
        if (changed)
        {
            _baseKey = key;
            MakeBase(u0, u1, hw, prevB, curB);
        }
        if (_lit != _litSign)
        {
            if (_litSign >= 0 && _built.TryGetValue(_litSign, out var was)) Array.Fill(was.Shown, 0);
            _litSign = _lit;
        }

        // The words' brightness this frame, to 1/255: a word whose brightness changed is blended again.
        if (litB != null)
        {
            var sign = _signs[_lit];
            for (int i = 0; i < sign.Words.Length; i++)
            {
                int level = (int)Math.Round(Math.Clamp(Ignition(sign.Words[i], _pos) * _litLevel, 0, 1) * 255);
                if (level == litB.Shown[i] && !all) continue;
                litB.Shown[i] = level;
                if (!all && litB.Lit[i] is { } patch) AddSpan(_cx + patch.X, _cx + patch.X + patch.W);
            }
        }
        if (all && u1 > u0)
        {
            _spanCount = 0;
            AddSpan(u0, u1);
        }
        if (_spanCount > 0 && u1 > u0) Compose(u0, u1, litB);
        if (u0 != _used0 || u1 != _used1)
        {
            _used0 = u0;
            _used1 = u1;
            ShowTiles();
        }
    }

    /// <summary>A column span to blend again, merged with the ones that touch it.</summary>
    void AddSpan(int x0, int x1)
    {
        for (int i = 0; i < _spanCount; i += 2)
        {
            if (x1 < _spans[i] || x0 > _spans[i + 1]) continue;
            _spans[i] = Math.Min(_spans[i], x0);
            _spans[i + 1] = Math.Max(_spans[i + 1], x1);
            return;
        }
        if (_spanCount + 2 > _spans.Length)
        {
            // Too many separate spans (never in practice): one covering them all.
            for (int i = 2; i < _spanCount; i += 2)
            {
                _spans[0] = Math.Min(_spans[0], _spans[i]);
                _spans[1] = Math.Max(_spans[1], _spans[i + 1]);
            }
            _spanCount = 2;
            AddSpan(x0, x1);
            return;
        }
        _spans[_spanCount++] = x0;
        _spans[_spanCount++] = x1;
    }

    /// <summary>
    /// The spans blended again (the base copied, each lit word blended over it at its brightness) and copied into the
    /// tiles they cross, each marked changed there.
    /// </summary>
    unsafe void Compose(int u0, int u1, Built? lit)
    {
        int stride = _wpx * 4;
        fixed (byte* b = _base)
        fixed (byte* px = _px)
            for (int k = 0; k < _spanCount; k += 2)
            {
                int x0 = Math.Max(u0, _spans[k]), x1 = Math.Min(u1, _spans[k + 1]);
                if (x1 <= x0) continue;
                for (int y = 0; y < _hpx; y++)
                    Buffer.MemoryCopy(b + y * stride + x0 * 4, px + y * stride + x0 * 4, (x1 - x0) * 4, (x1 - x0) * 4);
                if (lit != null)
                    for (int i = 0; i < lit.Lit.Length; i++)
                    {
                        int level = lit.Shown[i];
                        if (level == 0 || lit.Lit[i] is not { } patch) continue;
                        int p0 = Math.Max(x0, _cx + patch.X), p1 = Math.Min(x1, _cx + patch.X + patch.W);
                        if (p1 > p0) Blend(px, stride, patch, p0, p1, level + (level >> 7));
                    }
                for (int t = x0 / TilePx; t < _tiles.Length && t * TilePx < x1; t++)
                {
                    var tile = _tiles[t];
                    int t0 = t * TilePx, c0 = Math.Max(x0, t0), c1 = Math.Min(x1, t0 + tile.PixelWidth);
                    if (c1 <= c0) continue;
                    tile.Lock();
                    byte* dst = (byte*)tile.BackBuffer;
                    int ts = tile.BackBufferStride;
                    for (int y = 0; y < _hpx; y++)
                        Buffer.MemoryCopy(px + y * stride + c0 * 4, dst + y * ts + (c0 - t0) * 4, (c1 - c0) * 4, (c1 - c0) * 4);
                    tile.AddDirtyRect(new Int32Rect(c0 - t0, 0, c1 - c0, _hpx));
                    tile.Unlock();
                }
            }
    }

    /// <summary>A patch blended over a buffer's columns [x0, x1) at a brightness (0 to 256), premultiplied, two channels at a time.</summary>
    unsafe void Blend(byte* dst, int stride, Patch patch, int x0, int x1, int k)
    {
        int from = x0 - (_cx + patch.X), n = x1 - x0;
        fixed (byte* src0 = patch.Px)
            for (int y = 0; y < _hpx; y++)
            {
                uint* s = (uint*)(src0 + (y * patch.W + from) * 4);
                uint* d = (uint*)(dst + y * stride + x0 * 4);
                for (int i = 0; i < n; i++)
                {
                    uint sp = s[i];
                    if (sp == 0) continue;
                    if (k < 256) sp = (sp & 0x00FF00FF) * (uint)k >> 8 & 0x00FF00FF | (sp >> 8 & 0x00FF00FF) * (uint)k & 0xFF00FF00;
                    uint inv = 255 - (sp >> 24);
                    if (inv == 0)
                    {
                        d[i] = sp;
                        continue;
                    }
                    uint dp = d[i];
                    uint rb = (dp & 0x00FF00FF) * inv + 0x00800080;
                    rb = (rb + (rb >> 8 & 0x00FF00FF)) >> 8 & 0x00FF00FF;
                    uint ag = (dp >> 8 & 0x00FF00FF) * inv + 0x00800080;
                    ag = (ag + (ag >> 8 & 0x00FF00FF)) & 0xFF00FF00;
                    d[i] = sp + (rb | ag);
                }
            }
    }

    // ------------------------------------------------------------------ the board

    /// <summary>
    /// The board's two ends made once per scale and strip height, for a board of any width: the shadow and the dark
    /// line round the edge outside, the rounded corners, the hairline, the standoffs; and each row's colour between them.
    /// </summary>
    unsafe void MakeEnds()
    {
        double s = _scale, top = BoardTop, mid = top + BoardH / 2, hh = BoardH / 2;
        // Past the shadow's reach outside the edge; inside, past the corners and the standoffs.
        _capOut = (int)Math.Ceiling(9 * s);
        _capIn = (int)Math.Ceiling((Corner + 10) * s);
        int w = _capOut + _capIn;
        // As if the board were very wide: its far end is out of reach of these columns.
        const double half = 500;
        var left = new byte[w * _hpx * 4];
        var right = new byte[w * _hpx * 4];
        _mid = new uint[_hpx];
        fixed (byte* l = left)
        fixed (byte* r = right)
        {
            for (int y = 0; y < _hpx; y++)
            {
                double yd = (y + 0.5) / s;
                _mid[y] = BoardPixel(0, yd, half, hh, mid, top);
                for (int c = 0; c < w; c++)
                {
                    ((uint*)l)[y * w + c] = BoardPixel(-half + (c - _capOut + 0.5) / s, yd, half, hh, mid, top);
                    ((uint*)r)[y * w + c] = BoardPixel(half + (c - _capIn + 0.5) / s, yd, half, hh, mid, top);
                }
            }
            for (int sy = -1; sy <= 1; sy += 2)
            {
                double cy = (mid + sy * (hh - 8.5)) * s;
                Standoff(l, w, _capOut + 8.5 * s, cy);
                Standoff(r, w, _capIn - 8.5 * s, cy);
            }
        }
        _capL = new uint[w * _hpx];
        _capR = new uint[w * _hpx];
        Buffer.BlockCopy(left, 0, _capL, 0, left.Length);
        Buffer.BlockCopy(right, 0, _capR, 0, right.Length);
    }

    /// <summary>
    /// The base over columns [u0, u1): the board at a half width (whole pixels) and opacity, its ends copied and its
    /// middle filled row by row, then the glass of the tubes shown (the old sign's and the new one's, crossfading).
    /// </summary>
    unsafe void MakeBase(int u0, int u1, int hw, Built? prev, Built? cur)
    {
        if (u1 <= u0) return;
        int w = _capOut + _capIn;
        int edgeL = _cx - hw, edgeR = _cx + hw;
        int k = (int)Math.Round(_boardA * 256);
        fixed (byte* b = _base)
        fixed (uint* capL = _capL)
        fixed (uint* capR = _capR)
        {
            for (int y = 0; y < _hpx; y++)
            {
                var row = new Span<uint>((uint*)b + y * _wpx, _wpx);
                row[u0..u1].Clear();
                if (k <= 0) continue;
                // Left end, middle, right end, each clipped to the columns in use.
                Copy(new ReadOnlySpan<uint>(capL + y * w, w), row, edgeL - _capOut, u0, u1);
                int m0 = Math.Max(u0, edgeL + _capIn), m1 = Math.Min(u1, edgeR - _capIn);
                if (m1 > m0) row[m0..m1].Fill(_mid[y]);
                Copy(new ReadOnlySpan<uint>(capR + y * w, w), row, edgeR - _capIn, u0, u1);
                if (k < 256)
                    for (int x = u0; x < u1; x++)
                    {
                        uint p = row[x];
                        row[x] = (p & 0x00FF00FF) * (uint)k >> 8 & 0x00FF00FF | (p >> 8 & 0x00FF00FF) * (uint)k & 0xFF00FF00;
                    }
            }
            if (k <= 0) return;
            // The glass only on the board: while it grows or shrinks, a sign wider than it is cut at its edges.
            int inset = (int)Math.Round(3 * _scale), g0 = Math.Max(u0, edgeL + inset), g1 = Math.Min(u1, edgeR - inset);
            if (prev != null && _prevGlass > 0) Glass(b, prev.Glass, _prevGlass * _boardA, g0, g1);
            if (cur != null && _curGlass > 0) Glass(b, cur.Glass, _curGlass * _boardA, g0, g1);
        }
    }

    /// <summary>Pixels placed from a column of a row, only within [u0, u1).</summary>
    static void Copy(ReadOnlySpan<uint> from, Span<uint> row, int at, int u0, int u1)
    {
        int a = Math.Max(u0, at), z = Math.Min(u1, at + from.Length);
        if (z > a) from[(a - at)..(z - at)].CopyTo(row[a..z]);
    }

    /// <summary>One pixel of the board and its shadow (premultiplied BGRA) at x from the centre, y from the strip's top.</summary>
    uint BoardPixel(double x, double y, double half, double hh, double mid, double top)
    {
        double s = _scale;
        double d = RoundBox(x, y - mid, half, hh, Corner);
        // The shadow: soft, a little below, never reaching the strip's edges; a dark line hugging the edge outside.
        double ds = RoundBox(x, y - mid - 1.6, half, hh, Corner);
        double shadow = ds > 0 ? 0.34 * Math.Exp(-ds * ds / (2 * 2.6 * 2.6)) : 0.34;
        double edge = d > 0 ? 0.30 * Math.Clamp(1.4 - d * s, 0, 1) : 0;
        double strip = _hpx / s;
        double env = Math.Clamp(y / 2.5, 0, 1) * Math.Clamp((strip - y) / 2.5, 0, 1);
        double sa = Math.Max(shadow, edge) * env;
        // Black shadow first.
        double r = 0, g = 0, bl = 0, aa = sa;
        // The acrylic: smoked, a little lighter at the top; covered by how much of the pixel is inside.
        double cover = Math.Clamp(0.5 - d * s, 0, 1);
        if (cover > 0)
        {
            double v = Math.Clamp((y - top) / BoardH, 0, 1);
            double fa = (0.90 + 0.04 * v) * cover;
            double fr = Lerp(30, 11, v) / 255, fg = Lerp(30, 11, v) / 255, fb = Lerp(37, 15, v) / 255;
            // A faint sheen across the upper part, as polished acrylic catches the room's light.
            double sheen = 0.035 * Math.Clamp(1 - (y - top) / (BoardH * 0.45), 0, 1);
            fr += sheen;
            fg += sheen;
            fb += sheen;
            (r, g, bl, aa) = Over(fr, fg, fb, fa, r, g, bl, aa);
            // The hairline just inside the edge: bright along the top, faint down the sides and at the bottom.
            double inner = -d * s;
            double hair = Math.Clamp(1.6 - inner, 0, 1) * Math.Clamp(inner + 0.5, 0, 1);
            if (hair > 0)
            {
                double light = Lerp(0.05, 0.26, Math.Clamp((mid - y) / hh, 0, 1));
                (r, g, bl, aa) = Over(1, 1, 1, hair * light * cover, r, g, bl, aa);
            }
        }
        return Pack(r, g, bl, aa);
    }

    /// <summary>A chrome standoff cap, lit from the top left, centred at a pixel position of a buffer w pixels wide.</summary>
    unsafe void Standoff(byte* b, int w, double cxp, double cyp)
    {
        double s = _scale, rad = 1.8 * s;
        int x0 = (int)Math.Floor(cxp - rad - 2), x1 = (int)Math.Ceiling(cxp + rad + 2);
        int y0 = (int)Math.Floor(cyp - rad - 2), y1 = (int)Math.Ceiling(cyp + rad + 2);
        for (int y = Math.Max(0, y0); y < Math.Min(_hpx, y1); y++)
            for (int x = Math.Max(0, x0); x < Math.Min(w, x1); x++)
            {
                double dx = x + 0.5 - cxp, dy = y + 0.5 - cyp, dist = Math.Sqrt(dx * dx + dy * dy);
                double cover = Math.Clamp(rad + 0.5 - dist, 0, 1);
                // Its little shadow below right.
                double sd = Math.Sqrt((dx - 0.5 * s) * (dx - 0.5 * s) + (dy - 0.8 * s) * (dy - 0.8 * s));
                double shade = 0.45 * Math.Clamp(rad + 0.6 * s - sd, 0, 1) * (1 - cover);
                byte* p = b + (y * w + x) * 4;
                var (r, g, bl, a) = Unpack(*(uint*)p);
                (r, g, bl, a) = Over(0, 0, 0, shade, r, g, bl, a);
                if (cover > 0)
                {
                    double lit = Math.Clamp(0.5 - (dx + dy) / (rad * 2.4), 0, 1);
                    double c = Lerp(0.22, 0.6, lit);
                    double ring = Math.Clamp(dist - (rad - 0.8), 0, 1);
                    c *= 1 - 0.45 * ring;
                    double spec = Math.Exp(-((dx + 0.35 * rad) * (dx + 0.35 * rad) + (dy + 0.4 * rad) * (dy + 0.4 * rad)) / (0.18 * rad * rad));
                    c = Math.Min(1, c + 0.25 * spec);
                    (r, g, bl, a) = Over(c, c, c * 1.02, cover * 0.95, r, g, bl, a);
                }
                *(uint*)p = Pack(r, g, bl, a);
            }
    }

    /// <summary>A sign's glass blended over the base at an opacity.</summary>
    unsafe void Glass(byte* b, Patch glass, double opacity, int u0, int u1)
    {
        int k = (int)Math.Round(opacity * 256);
        if (k <= 0) return;
        int x0 = Math.Max(u0, _cx + glass.X), x1 = Math.Min(u1, _cx + glass.X + glass.W);
        if (x1 <= x0) return;
        Blend(b, _wpx * 4, glass, x0, x1, k);
    }

    /// <summary>The signed distance from a rounded box (centred at 0, half sizes) to a point: negative inside.</summary>
    static double RoundBox(double x, double y, double hx, double hy, double r)
    {
        double qx = Math.Abs(x) - (hx - r), qy = Math.Abs(y) - (hy - r);
        double ox = Math.Max(qx, 0), oy = Math.Max(qy, 0);
        return Math.Sqrt(ox * ox + oy * oy) + Math.Min(Math.Max(qx, qy), 0) - r;
    }

    static (double, double, double, double) Over(double r, double g, double b, double a, double r0, double g0, double b0, double a0)
        => (r * a + r0 * (1 - a), g * a + g0 * (1 - a), b * a + b0 * (1 - a), a + a0 * (1 - a));

    static uint Pack(double r, double g, double b, double a)
    {
        uint A = ToByte(a);
        uint R = Math.Min(A, ToByte(r)), G = Math.Min(A, ToByte(g)), B = Math.Min(A, ToByte(b));
        return B | G << 8 | R << 16 | A << 24;
    }

    static (double, double, double, double) Unpack(uint p) => ((p >> 16 & 255) / 255.0, (p >> 8 & 255) / 255.0, (p & 255) / 255.0, (p >> 24) / 255.0);

    static uint ToByte(double v) => (uint)Math.Clamp(Math.Round(v * 255), 0, 255);

    static double Lerp(double a, double b, double t) => a + (b - a) * t;

    // ------------------------------------------------------------------ making a sign's pixels

    /// <summary>A sign's pixels, finished now if they were still being made between frames.</summary>
    Built Get(int index)
    {
        if (_built.TryGetValue(index, out var b))
        {
            while (b.Rest != null) b.Rest();
            return b;
        }
        b = Make(index);
        while (b.Rest != null) b.Rest();
        _built[index] = b;
        // Only the signs near the one in use are kept.
        if (_built.Count > 5)
        {
            int far = int.MinValue, dist = -1;
            foreach (var k in _built.Keys)
                if (k >= 0 && Math.Abs(k - index) > dist)
                {
                    dist = Math.Abs(k - index);
                    far = k;
                }
            if (far != int.MinValue && far != _litSign && far != _prev && far != _cur) _built.Remove(far);
        }
        return b;
    }

    Built NoteSign()
    {
        if (_built.TryGetValue(Note, out var b)) return b;
        b = Make(Note);
        _built[Note] = b;
        return b;
    }

    /// <summary>
    /// Ready the next sign between frames, a word at a time, so no frame pays for a whole line; the one after a seek is
    /// made at once when it is needed.
    /// </summary>
    void Prefetch()
    {
        if (_prefetching) return;
        int next = None;
        int j = SegAt(_pos);
        for (int k = j; k < _segs.Count && k <= j + 3; k++)
        {
            int show = _segs[k].Show;
            if (show == None || _built.TryGetValue(show, out var have) && have.Done) continue;
            next = show;
            break;
        }
        if (next != None) Schedule(next);
    }

    /// <summary>Makes a piece of a sign at the dispatcher's next idle moment (apart, so a frame with nothing to queue allocates nothing).</summary>
    void Schedule(int next)
    {
        _prefetching = true;
        Dispatcher.BeginInvoke(DispatcherPriority.Background, () =>
        {
            _prefetching = false;
            if (_lyrics == null || next >= _signs.Count || _hpx <= 0) return;
            if (!_built.TryGetValue(next, out var b))
            {
                b = Make(next);
                _built[next] = b;
            }
            else b.Rest?.Invoke();
            Prefetch();
        });
    }

    /// <summary>
    /// A sign laid out and made into pixels: its size (smaller for a long line), the baseline that fits its marks on
    /// the board, the outline of its letters drawn once into a mask, the glass from that mask at once, each word's
    /// light later (<see cref="Built.Rest"/>, a word a call).
    /// </summary>
    Built Make(int index)
    {
        double s = _scale;
        bool note = index == Note;
        var sign = note ? null : _signs[index];
        int tone = note ? _noteTone : sign!.Tone;
        double top = BoardTop, bottom = top + BoardH;

        // The letters' outlines, word by word, from the line's start; their ink bounds.
        double size = FontMax, condense = 1;
        var shapes = new List<Geometry>();
        var starts = new List<double>();
        Rect ink = Rect.Empty;
        double maxInk = Math.Min(StripW, ActualWidth > 0 ? ActualWidth : StripW) - 2 * GlowX - 2 * PadX - 8;
        if (note)
        {
            shapes.Add(NoteShape());
            ink = shapes[0].Bounds;
        }
        else
        {
            for (int pass = 0; pass < 3; pass++)
            {
                shapes.Clear();
                starts.Clear();
                ink = Rect.Empty;
                double x = 0;
                double space = new FormattedText(" ", Vietnamese, FlowDirection.LeftToRight, TubeFace, size, Brushes.White, s).WidthIncludingTrailingWhitespace;
                foreach (var w in sign!.Words)
                {
                    var ft = new FormattedText(w.Text, Vietnamese, FlowDirection.LeftToRight, TubeFace, size, Brushes.White, s);
                    var g = ft.BuildGeometry(new Point(x, -ft.Baseline));
                    shapes.Add(g);
                    starts.Add(x);
                    if (!g.Bounds.IsEmpty) ink.Union(g.Bounds);
                    x += ft.WidthIncludingTrailingWhitespace + space;
                }
                if (ink.IsEmpty) ink = new Rect(0, -size * 0.6, size, size * 0.8);
                // Smaller for a long line (to fit the strip) or for marks stacked on a capital (to fit the board).
                double fitW = ink.Width <= maxInk ? size : size * maxInk / ink.Width;
                double fitH = ink.Height <= BoardH - 2 * Room ? size : size * (BoardH - 2 * Room) / ink.Height;
                double want = Math.Max(FontMin, Math.Floor(Math.Min(fitW, fitH) * 4) / 4);
                if (want >= size - 0.01) break;
                size = want;
            }
            if (ink.Width > maxInk) condense = maxInk / ink.Width;
        }

        // Where the baseline goes: the ink centred on the board (a line's marks above, descenders below), kept inside.
        double inkW = ink.Width * condense;
        double baseline = top + BoardH / 2 + 0.38 * size;
        if (note) baseline = top + BoardH / 2 - (ink.Top + ink.Bottom) / 2;
        else
        {
            double least = top + Room - ink.Top, most = bottom - Room - ink.Bottom;
            baseline = least > most ? top + BoardH / 2 - (ink.Top + ink.Bottom) / 2 : Math.Clamp(baseline, least, most);
        }
        double boardW = Math.Max(note ? NoteBoard : MinBoard, inkW + 2 * PadX);

        // The mask: columns from the ink's left (whole pixels from the board's centre) to its right, all rows.
        int gx0 = (int)Math.Floor(-inkW / 2 * s) - 2;
        int cols = (int)Math.Ceiling(inkW * s) + 5, rows = _hpx;
        // The ink's left edge lands at the board's centre less half its width, exactly.
        double shiftX = (-inkW / 2 * s - gx0) / s - ink.Left * condense;
        var dv = new DrawingVisual();
        using (var dc = dv.RenderOpen())
        {
            dc.PushTransform(new MatrixTransform(condense, 0, 0, 1, shiftX, baseline));
            foreach (var g in shapes) dc.DrawGeometry(Brushes.White, null, g);
            dc.Pop();
        }
        var rtb = new RenderTargetBitmap(cols, rows, 96 * s, 96 * s, PixelFormats.Pbgra32);
        rtb.Render(dv);
        var bytes = new byte[cols * rows * 4];
        rtb.CopyPixels(bytes, cols * 4, 0);
        var mask = new float[cols * rows];
        for (int i = 0; i < mask.Length; i++) mask[i] = bytes[i * 4 + 3] / 255f;

        // The tubes' width decides the blurs: in pixels, for this size.
        double k = s * size / FontMax;
        var glass = MakeGlass(mask, cols, rows, gx0, tone, k);
        int n = note ? 0 : sign!.Words.Length;
        var built = new Built { BoardW = boardW, Glass = glass, Lit = new Patch?[n], Shown = new int[n] };
        if (n == 0) return built;

        // Each word's columns in the mask: from halfway across the space before it to halfway across the one after.
        var cuts = new int[n + 1];
        cuts[0] = 0;
        cuts[n] = cols;
        for (int i = 1; i < n; i++)
        {
            double endPrev = shapes[i - 1].Bounds.IsEmpty ? starts[i] : shapes[i - 1].Bounds.Right;
            double startNext = shapes[i].Bounds.IsEmpty ? starts[i] : shapes[i].Bounds.Left;
            double xm = ((endPrev + startNext) / 2 * condense + shiftX) * s;
            cuts[i] = Math.Clamp((int)Math.Round(xm), cuts[i - 1], cols);
        }
        int next = 0;
        built.Rest = () =>
        {
            if (next < n)
            {
                built.Lit[next] = MakeLight(mask, cols, rows, gx0, cuts[next], cuts[next + 1], tone, k, boardW);
                next++;
            }
            if (next >= n) built.Rest = null;
        };
        return built;
    }

    /// <summary>
    /// The unlit glass: a faint tinted fill, a brighter rim where the tube's wall is seen edge on, and a highlight
    /// along the edges facing up, as clear tubes look with a light above them.
    /// </summary>
    Patch MakeGlass(float[] mask, int cols, int rows, int gx0, int tone, double k)
    {
        var soft = Scratch(1, mask.Length);
        Gauss(mask, soft, cols, rows, 0.55 * k, Scratch(0, mask.Length));
        var c = Tones[tone];
        double gr = Lerp(1, c.R / 255.0, 0.3), gg = Lerp(1, c.G / 255.0, 0.3), gb = Lerp(1, c.B / 255.0, 0.3);
        int up = Math.Max(1, (int)Math.Round(0.9 * _scale));
        var px = new byte[cols * rows * 4];
        for (int y = 0; y < rows; y++)
            for (int x = 0; x < cols; x++)
            {
                int i = y * cols + x;
                double a = mask[i];
                if (a <= 0) continue;
                double rim = a * (1 - SmoothStep(0.5, 0.86, soft[i]));
                double above = y - up >= 0 ? mask[i - up * cols] : 0;
                double hi = a * (1 - above);
                double alpha = Math.Clamp(0.085 * a + 0.27 * rim + 0.24 * hi, 0, 1);
                double white = Math.Clamp(hi * 0.6, 0, 1);
                Put(px, i, Lerp(gr, 1, white), Lerp(gg, 1, white), Lerp(gb, 1, white), alpha);
            }
        return new Patch { X = gx0, W = cols, Px = px };
    }

    /// <summary>
    /// A word's light, its columns [c0, c1) of the mask with room around them for the glow: on the wall a wide soft
    /// haze, then a closer glow, a tight halo hugging the tube, the tube itself in a pale tint of its colour and a
    /// white-hot core down its middle. Round the board near the word, the light that escapes onto the wall and catches
    /// the acrylic's edge. The glow fades out before the strip's top and bottom edges.
    /// </summary>
    Patch MakeLight(float[] mask, int cols, int rows, int gx0, int c0, int c1, int tone, double k, double boardW)
    {
        double s = _scale;
        int pad = (int)Math.Ceiling(GlowX * s);
        int w = c1 - c0 + 2 * pad;
        // Scratch kept from word to word: a word's buffers would otherwise be large objects, made and dropped each time.
        int n = w * rows;
        var a = Scratch(1, n);
        Array.Clear(a, 0, n);
        for (int y = 0; y < rows; y++)
            Array.Copy(mask, y * cols + c0, a, y * w + pad, c1 - c0);
        float[] tmp = Scratch(0, n), core = Scratch(2, n), tight = Scratch(3, n), near = Scratch(4, n), wide = Scratch(5, n);
        Gauss(a, core, w, rows, 0.5 * k, tmp);
        Gauss(a, tight, w, rows, 1.15 * k, tmp);
        Gauss(a, near, w, rows, 3.4 * k, tmp);
        Wide(a, wide, w, rows, 9.5 * k);

        // How much light the word gives off along the board: its ink in each column, spread wide.
        var column = new float[w];
        double em = FontMax * k;
        for (int x = 0; x < w; x++)
        {
            double sum = 0;
            for (int y = 0; y < rows; y++) sum += a[y * w + x];
            column[x] = (float)(sum / em);
        }
        var spread = new float[w];
        var scratch = new float[w];
        // Along the row only (a vertical pass over one row would only darken it).
        int box = Math.Max(1, (int)Math.Round((Math.Sqrt(4 * 11 * s * 11 * s + 1) - 1) / 2));
        Array.Copy(column, spread, w);
        for (int pass = 0; pass < 3; pass++)
        {
            BoxBlur(spread, scratch, w, 1, box, true);
            Array.Copy(scratch, spread, w);
        }

        // The board as the base draws it (half width in whole pixels), in this patch's columns.
        int patchX = gx0 + c0 - pad;
        double hw = Math.Max(_capIn, Math.Round(boardW * s / 2)) / s, top = BoardTop, mid = top + BoardH / 2;

        var c = Tones[tone];
        double cr = c.R / 255.0, cg = c.G / 255.0, cb = c.B / 255.0;
        // The tube's tint and the halo's: the colour toward white.
        double tr = Lerp(cr, 1, 0.2), tg = Lerp(cg, 1, 0.2), tb = Lerp(cb, 1, 0.2);
        double hr = Lerp(cr, 1, 0.12), hg = Lerp(cg, 1, 0.12), hb = Lerp(cb, 1, 0.12);
        double kr = Lerp(cr, 1, 0.94), kg = Lerp(cg, 1, 0.94), kb = Lerp(cb, 1, 0.94);
        double er = Lerp(cr, 1, 0.35), eg = Lerp(cg, 1, 0.35), eb = Lerp(cb, 1, 0.35);
        double h = rows / s, fade = 4.0;
        var px = new byte[w * rows * 4];
        for (int y = 0; y < rows; y++)
        {
            double yd = (y + 0.5) / s;
            double env = SmoothStep(0, fade, yd) * SmoothStep(0, fade, h - yd);
            for (int x = 0; x < w; x++)
            {
                int i = y * w + x;
                double r = 0, g = 0, b = 0, al = 0;
                double light = spread[x];
                if (light > 0.004)
                {
                    double d = RoundBox((patchX + x + 0.5) / s, yd - mid, hw, BoardH / 2, Corner);
                    if (d > 0)
                    {
                        // On the wall just outside the board.
                        double wall = Math.Min(0.5, WallLight * light * Math.Exp(-d / 3.2)) * env;
                        if (wall > 0.002) (r, g, b, al) = Over(cr, cg, cb, wall, r, g, b, al);
                    }
                    else
                    {
                        // The acrylic's polished edge catching the light inside it.
                        double inner = -d * s;
                        double edge = Math.Clamp(1.8 - inner, 0, 1) * Math.Clamp(inner + 0.5, 0, 1);
                        double ea = Math.Min(0.6, EdgeLight * light) * edge;
                        if (ea > 0.002) (r, g, b, al) = Over(er, eg, eb, ea, r, g, b, al);
                    }
                }
                double wa = Math.Min(0.42, 1.25 * wide[i]) * env;
                if (wa > 0.002) (r, g, b, al) = Over(cr, cg, cb, wa, r, g, b, al);
                double na = Math.Min(0.7, 1.9 * near[i]) * env;
                if (na > 0.002) (r, g, b, al) = Over(cr, cg, cb, na, r, g, b, al);
                double ta = Math.Min(0.75, 2.0 * tight[i]) * env;
                if (ta > 0.002) (r, g, b, al) = Over(hr, hg, hb, ta, r, g, b, al);
                double tube = a[i];
                if (tube > 0) (r, g, b, al) = Over(tr, tg, tb, tube, r, g, b, al);
                double hot = SmoothStep(0.32, 0.78, core[i]) * tube;
                if (hot > 0) (r, g, b, al) = Over(kr, kg, kb, hot, r, g, b, al);
                if (al > 0.002) Put(px, i, r / al, g / al, b / al, al);
            }
        }
        return new Patch { X = gx0 + c0 - pad, W = w, Px = px };
    }

    /// <summary>A pixel as premultiplied BGRA from a colour and its alpha.</summary>
    static void Put(byte[] px, int i, double r, double g, double b, double a)
    {
        uint A = ToByte(a);
        px[i * 4] = (byte)Math.Min(A, ToByte(b * a));
        px[i * 4 + 1] = (byte)Math.Min(A, ToByte(g * a));
        px[i * 4 + 2] = (byte)Math.Min(A, ToByte(r * a));
        px[i * 4 + 3] = (byte)A;
    }

    /// <summary>
    /// The note shown between parts, bent from one tube as a sign maker would: two heads as small loops, their stems
    /// and the beam joining them (DIPs, centred near 0).
    /// </summary>
    static Geometry NoteShape()
    {
        var path = new StreamGeometry();
        using (var ctx = path.Open())
        {
            // The heads: tilted loops.
            foreach (var (hx, hy) in new[] { (-6.2, 6.4), (6.2, 4.0) })
            {
                const double rx = 3.6, ry = 2.6, tilt = -0.42;
                double ca = Math.Cos(tilt), sa = Math.Sin(tilt);
                Point At(double t) => new(hx + rx * Math.Cos(t) * ca - ry * Math.Sin(t) * sa, hy + rx * Math.Cos(t) * sa + ry * Math.Sin(t) * ca);
                ctx.BeginFigure(At(0), false, true);
                for (int i = 1; i < 32; i++) ctx.LineTo(At(i * Math.PI * 2 / 32), true, true);
            }
            // The stems up from each head's right side, and the beam.
            ctx.BeginFigure(new Point(-2.9, 5.2), false, false);
            ctx.LineTo(new Point(-2.9, -9.0), true, true);
            ctx.LineTo(new Point(9.5, -11.4), true, true);
            ctx.LineTo(new Point(9.5, 2.8), true, true);
        }
        var pen = new Pen(Brushes.White, 2.4) { StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round, LineJoin = PenLineJoin.Round };
        var shape = path.GetWidenedPathGeometry(pen, 0.02, ToleranceType.Absolute);
        shape.Freeze();
        return shape;
    }

    // ------------------------------------------------------------------ blurs

    readonly float[][] _scratch = new float[6][];

    /// <summary>A scratch buffer of at least n floats, kept for the next word (its contents are whatever was left).</summary>
    float[] Scratch(int slot, int n)
    {
        var a = _scratch[slot];
        if (a == null || a.Length < n) _scratch[slot] = a = new float[Math.Max(n, (a?.Length ?? 0) * 5 / 4)];
        return a;
    }

    /// <summary>A gaussian blur of a mask: exact for small radii, three box passes each way for larger ones.</summary>
    static void Gauss(float[] src, float[] dst, int w, int h, double sigma, float[] tmp)
    {
        if (sigma < 0.25)
        {
            Array.Copy(src, dst, w * h);
            return;
        }
        if (sigma < 2.6)
        {
            int r = (int)Math.Ceiling(sigma * 3);
            var kernel = new float[2 * r + 1];
            float sum = 0;
            for (int i = -r; i <= r; i++) sum += kernel[i + r] = (float)Math.Exp(-i * i / (2 * sigma * sigma));
            for (int i = 0; i < kernel.Length; i++) kernel[i] /= sum;
            Convolve(src, tmp, w, h, kernel, r, true);
            Convolve(tmp, dst, w, h, kernel, r, false);
            return;
        }
        // Three boxes of this width make a gaussian of the sigma.
        int box = Math.Max(1, (int)Math.Round((Math.Sqrt(12 * sigma * sigma / 3 + 1) - 1) / 2));
        Array.Copy(src, dst, w * h);
        for (int pass = 0; pass < 3; pass++)
        {
            BoxBlur(dst, tmp, w, h, box, true);
            BoxBlur(tmp, dst, w, h, box, false);
        }
    }

    static void Convolve(float[] from, float[] to, int w, int h, float[] kernel, int r, bool horizontal)
    {
        // Along a row the taps are a step of 1 apart, along a column a row's width; the taps past an edge are skipped.
        int step = horizontal ? 1 : w, len = horizontal ? w : h;
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                int at = horizontal ? x : y, lo = Math.Max(-r, -at), hi = Math.Min(r, len - 1 - at);
                int i0 = y * w + x;
                float sum = 0;
                for (int i = lo; i <= hi; i++) sum += from[i0 + i * step] * kernel[i + r];
                to[i0] = sum;
            }
    }

    /// <summary>A box blur of radius r along rows or columns, zero beyond the edges.</summary>
    static void BoxBlur(float[] from, float[] to, int w, int h, int r, bool horizontal)
    {
        int len = horizontal ? w : h, lines = horizontal ? h : w;
        float k = 1f / (2 * r + 1);
        for (int l = 0; l < lines; l++)
        {
            int Index(int i) => horizontal ? l * w + i : i * w + l;
            float sum = 0;
            for (int i = 0; i <= Math.Min(r, len - 1); i++) sum += from[Index(i)];
            for (int i = 0; i < len; i++)
            {
                to[Index(i)] = sum * k;
                int add = i + r + 1, drop = i - r;
                if (add < len) sum += from[Index(add)];
                if (drop >= 0) sum -= from[Index(drop)];
            }
        }
    }

    /// <summary>The wide haze: blurred at a quarter of the size and drawn back up smoothly (it has no detail to lose).</summary>
    static void Wide(float[] src, float[] dst, int w, int h, double sigma)
    {
        const int f = 4;
        int sw = (w + f - 1) / f, sh = (h + f - 1) / f;
        var small = new float[sw * sh];
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
                small[y / f * sw + x / f] += src[y * w + x] / (f * f);
        var blurred = new float[small.Length];
        Gauss(small, blurred, sw, sh, sigma / f, new float[small.Length]);
        for (int y = 0; y < h; y++)
        {
            double sy = (y + 0.5) / f - 0.5;
            int y0 = Math.Clamp((int)Math.Floor(sy), 0, sh - 1), y1 = Math.Min(sh - 1, y0 + 1);
            double fy = Math.Clamp(sy - y0, 0, 1);
            for (int x = 0; x < w; x++)
            {
                double sx = (x + 0.5) / f - 0.5;
                int x0 = Math.Clamp((int)Math.Floor(sx), 0, sw - 1), x1 = Math.Min(sw - 1, x0 + 1);
                double fx = Math.Clamp(sx - x0, 0, 1);
                double top = blurred[y0 * sw + x0] * (1 - fx) + blurred[y0 * sw + x1] * fx;
                double bottom = blurred[y1 * sw + x0] * (1 - fx) + blurred[y1 * sw + x1] * fx;
                dst[y * w + x] = (float)(top * (1 - fy) + bottom * fy);
            }
        }
    }

    static double SmoothStep(double a, double b, double x)
    {
        double t = Math.Clamp((x - a) / (b - a), 0, 1);
        return t * t * (3 - 2 * t);
    }

    // ------------------------------------------------------------------ hooks and helpers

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
        if (_playing || _lyrics == null) Hook(false);
        else Step();
    }

    /// <summary>A line as heard: letters and digits only, lower case, so "Em ơi!" and "em ơi" are the same line.</summary>
    static string Key(string text)
    {
        var sb = new StringBuilder(text.Length);
        foreach (char c in text.ToLowerInvariant())
            if (char.IsLetterOrDigit(c)) sb.Append(c);
            else if (char.IsWhiteSpace(c) && sb.Length > 0 && sb[^1] != ' ') sb.Append(' ');
        return sb.ToString().Trim();
    }

    /// <summary>A song's lyrics as a number (FNV-1a): the seed of its flickers.</summary>
    static int Seed(IReadOnlyList<LyricLine> lines)
    {
        uint h = 2166136261;
        foreach (var l in lines)
            foreach (char c in l.Text)
            {
                h ^= c;
                h *= 16777619;
            }
        return (int)(h & 0x7FFFFFFF);
    }

    static int Mix(int a, int b)
    {
        uint x = (uint)a * 2654435761u ^ (uint)b * 2246822519u;
        x ^= x >> 15;
        x *= 3266489917u;
        x ^= x >> 13;
        return (int)(x & 0x7FFFFFFF);
    }
}
