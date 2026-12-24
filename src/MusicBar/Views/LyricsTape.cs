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
/// The lyrics typed onto a thin paper tape above the player (<see cref="AppSettings.LyricsAbove"/>): the tape comes off
/// a small roll at the player's right end, and a typewriter strikes each letter onto it at the moment it is sung, by a
/// coral type guide; the carriage then steps the tape one letter to the left. The lines already sung stay on the tape
/// behind, a dot between them, and fade out at its far end; a line in brackets is typed in the red half of the ribbon.
/// The ink is a typewriter's: each slug a hair off its line or a little tilted (the same letter always the same way),
/// each strike a little lighter or darker, now and then struck twice.
/// Everything is worked out from the song's position each frame (the tape is the song's letters up to that moment, and
/// every letter's ink is seeded by where it stands in the lyrics), so a seek or a pause never leaves it wrong. The tape
/// is drawn by hand into one bitmap at the screen's pixel size, only on frames where something on it moved: the paper
/// (its fibre moving with it), the guide's marks, the letters' ink (each drawn once, just before it is typed), the
/// fade at its far end. The roll and the shadows are drawn once; in a gap the guide blinks as a small drawing of its
/// own over the tape, which costs almost nothing.
/// </summary>
public sealed class LyricsTape : FrameworkElement, IAboveLyrics
{
    // ------------------------------------------------------------------ sizes, in DIPs

    // The strip: the tape, the roll a little taller, the shadow under them.
    const double StripWidth = 520, StripHeight = 34;
    // The paper's height; its distance from the strip's edge on the taskbar's side (room for its shadow under it when
    // the taskbar is at the bottom); the roll, and the room right of it for its shadow.
    const double TapeHeight = 25, Under = 5, Over = 3.5, RollWidth = 22, RollHeight = 31, RollEnd = 3;
    // Blank paper between the printing point and the roll. At the far end the letters fade into the paper over the
    // longer stretch, then the paper itself fades out: the lyrics dissolve before whatever is behind shows through.
    const double Lead = 11, PaperFade = 50, InkFade = 104;
    const double TypeSize = 14.5;

    // ------------------------------------------------------------------ timing, in seconds

    // A letter is struck, then the carriage steps after a moment and settles; the strike's stamp.
    const double StepDelay = 0.02, StepTime = 0.075, StampTime = 0.1;
    // Letters of a word follow each other at most this far apart (a held note waits after its word), at least this.
    const double LetterMax = 0.1, LetterMin = 0.022;
    // The dot between lines is typed just before the next line, a key at a time.
    const double SeparatorPace = 0.05;
    // The song's title is typed at the start when there is time before the first line.
    const double TitleFrom = 0.45, TitlePace = 0.07;
    // A pause in the typing this long is a gap: the guide blinks, once every so long.
    const double GapAfter = 0.9, BlinkPeriod = 1.5;

    const string Separator = "  ·  ";

    // ------------------------------------------------------------------ colours

    static readonly Color PaperTop = Color.FromRgb(0xF8, 0xF3, 0xE9), PaperBottom = Color.FromRgb(0xEC, 0xE4, 0xD5);
    static readonly Color Ink = Color.FromRgb(0x1D, 0x19, 0x16), RedInk = Color.FromRgb(0xB3, 0x2A, 0x25), MarkInk = Color.FromRgb(0x7A, 0x70, 0x62);
    static readonly Color Coral = Color.FromRgb(0xFF, 0x6B, 0x6B);

    // IBM Plex Mono (bundled, SIL Open Font License): a typewriter's monospace drawn for Vietnamese, every mark in place.
    // Other scripts fall back to faces that have them (Chinese, Japanese, Korean lyrics), a wide letter given two cells.
    static readonly Uri Assets = new("pack://application:,,,/MusicBar;component/");
    static readonly FontFamily Family = new(Assets, "./Assets/Fonts/#IBM Plex Mono, Segoe UI, Microsoft YaHei UI, Yu Gothic UI, Malgun Gothic, Segoe UI Symbol");
    static readonly FontWeight Weight = FontWeights.Medium;

    static readonly CultureInfo Vi = CultureInfo.GetCultureInfo("vi-VN");

    // ------------------------------------------------------------------ state

    enum InkKind : byte { Black, Red, Mark }

    /// <summary>One key struck on the tape: a letter, a space or the dot between lines, and when.</summary>
    sealed class Key
    {
        public double Time;
        // Where it stands on the tape (cells from the first key) and how many cells it takes.
        public int Cell, Cells = 1;
        public string Text = " ";
        public InkKind Ink;
        public bool Blank;
        // Its place in the lyrics, the seed of its ink: the line (or -1 for the title) and the letter in it.
        public int Line, Index;
        public Mask? Mask;
    }

    /// <summary>A letter's ink at the screen's pixel size: coverage, and where it sits from the tape's first cell and top row.</summary>
    sealed class Mask(byte[] a, int w, int h, int x, int y)
    {
        public readonly byte[] A = a;
        public readonly int W = w, H = h, X = x, Y = y;
    }

    readonly List<Key> _keys = [];
    SyncedLyrics? _lyrics;
    string _title = "", _artist = "";
    bool _above = true, _stale;

    // The face's measures (DIPs): a cell's width, the baseline from the paper's top, the x-height.
    readonly Typeface _face = new(Family, FontStyles.Normal, Weight, FontStretches.Normal);
    double _cell, _baseline, _xHeight;
    readonly Dictionary<string, int> _widths = new(StringComparer.Ordinal);

    Statics? _st;
    WriteableBitmap? _tape;
    readonly SolidColorBrush _guideBrush = new(Coral);

    // The drawn clock (the song's position, small corrections held), and what the tape shows now.
    double _drawn = double.NaN, _shownT;
    int _shownOffset = int.MinValue, _shownTyped = -1, _shownLow = -1, _shownStamp = -1, _shownGuide = -2, _trimFrom;
    double _guideAlpha = -1;
    bool _prefetching;
    int _prefetchFrom;
    readonly Action _prefetchStep;

    // For the off-screen harness: a fixed pixel scale instead of the screen's, and how many times a tape was composed.
    internal double TestScale { get; set; }
    internal static int Composed;

    public LyricsTape()
    {
        IsHitTestVisible = false;
        Focusable = false;
        SnapsToDevicePixels = true;
        _prefetchStep = PrefetchStep;
        MeasureFace();
    }

    // ------------------------------------------------------------------ the contract

    /// <summary>The tape and its roll: the thinnest style, over the player.</summary>
    public Size Strip => new(StripWidth, StripHeight);

    /// <summary>Over the player on the taskbar, the roll at its right end.</summary>
    public bool Centered => false;

    public bool HasLyrics => _lyrics != null;

    /// <summary>The tape keeps its own typewriter face, whatever the lyrics' font; only the taskbar's side matters.</summary>
    public void Configure(bool above, FontFamily font)
    {
        if (above == _above) return;
        _above = above;
        _st = null;
        InvalidateVisual();
    }

    public void SetTrack(string title, string artist)
    {
        title = (title ?? "").Trim();
        artist = (artist ?? "").Trim();
        if (title == _title && artist == _artist) return;
        _title = title;
        _artist = artist;
        // The title is typed at the start of the tape: laid out again with the next frame (the lyrics usually follow).
        _stale = true;
    }

    public void ShowLyrics(SyncedLyrics lyrics)
    {
        _lyrics = lyrics;
        Build();
    }

    public void Clear()
    {
        _lyrics = null;
        _keys.Clear();
        Reset();
        InvalidateVisual();
    }

    void Reset()
    {
        _drawn = double.NaN;
        _shownOffset = int.MinValue;
        _shownTyped = _shownLow = _shownStamp = -1;
        _shownGuide = -2;
        _guideAlpha = -1;
        _trimFrom = 0;
    }

    /// <summary>On the tape (where it is not faded away) or the roll.</summary>
    public bool Covers(Point p)
    {
        if (_lyrics == null || _st is not { } st) return false;
        var tape = st.TapeRect;
        double from = tape.Left + PaperFade * 0.5;
        var r = new Rect(from, tape.Top - 2, Math.Max(0, tape.Right - from), tape.Height + 4);
        var roll = st.RollRect;
        roll.Inflate(0.5, 2);
        return r.Contains(p) || roll.Contains(p);
    }

    /// <summary>Every frame: the tape as typed up to this moment of the song.</summary>
    public void Update(TimeSpan position, bool playing, ImageSource? cover)
    {
        if (_lyrics == null) return;
        if (_stale) Build();
        if (!Ready()) return;
        double t = Clock(position.TotalSeconds, playing);
        // The tape is the position's alone: the same moment again (paused) has nothing to do.
        if (t == _shownT && _shownOffset != int.MinValue) return;
        Show(t);
    }

    // ------------------------------------------------------------------ the clock

    /// <summary>
    /// The position as drawn: the song's own, except that a small step back (a player correcting its clock by a few
    /// tens of milliseconds) is held until the song catches up, so a letter just typed never flickers off and on. A
    /// real seek (a bigger jump either way) is taken at once.
    /// </summary>
    double Clock(double pos, bool playing)
    {
        bool seek = double.IsNaN(_drawn) || pos < _drawn - 0.35 || pos > _drawn + (playing ? 1.2 : 0.35);
        if (seek || pos > _drawn) _drawn = pos;
        return _drawn;
    }

    // ------------------------------------------------------------------ the frame

    double Scale() => TestScale > 0 ? TestScale : Math.Max(0.5, VisualTreeHelper.GetDpi(this).PixelsPerDip);

    /// <summary>The bitmaps for this size, scale and side are made (again, when any changed).</summary>
    bool Ready(bool rendering = false)
    {
        double w = ActualWidth, h = ActualHeight;
        if (w < 60 || h < 10) return false;
        double s = Scale();
        if (_st is { } st && st.Scale == s && st.Width == w && st.Height == h && st.Above == _above) return true;
        _st = MakeStatics(w, h, s);
        _tape = new WriteableBitmap(_st.TapePx.Width, _st.TapePx.Height, 96 * s, 96 * s, PixelFormats.Pbgra32, null);
        // Every letter's ink was drawn for the old pixel size; the tape is composed again from the same moment.
        foreach (var k in _keys) k.Mask = null;
        _shownOffset = int.MinValue;
        _shownTyped = _shownLow = _shownStamp = -1;
        _shownGuide = -2;
        _trimFrom = 0;
        if (!rendering) InvalidateVisual();
        return true;
    }

    /// <summary>The tape at a moment: composed again only when something on it moved.</summary>
    void Show(double t)
    {
        var st = _st!;
        var keys = _keys;
        _shownT = t;
        int typed = Typed(t);

        // The carriage: one cell per key struck, each step eased in just after its strike.
        double cells = typed > 0 ? keys[typed - 1].Cell + keys[typed - 1].Cells : 0;
        int stamp = -1;
        for (int j = typed - 1; j >= 0; j--)
        {
            double u = t - keys[j].Time;
            if (u >= StepDelay + StepTime && u >= StampTime) break;
            cells -= keys[j].Cells * (1 - Step(u));
            if (u < StampTime && !keys[j].Blank) stamp = Math.Max(stamp, j * 16 + (int)(u / StampTime * 15));
        }
        // Where the tape's first cell is in the bitmap, in whole pixels: the letters move as one, crisp.
        int offset = (int)Math.Round((st.PrintLeft - cells * _cell) * st.Scale);
        int low = FirstVisible(offset);
        int guide = Guide(t, typed);

        if (offset != _shownOffset || typed != _shownTyped || low != _shownLow || stamp != _shownStamp || guide != _shownGuide)
        {
            for (int j = Math.Max(0, low); j < typed; j++)
                if (!keys[j].Blank && keys[j].Mask == null) keys[j].Mask = DrawMask(keys[j]);
            Compose(offset, low, typed, t, guide);
            _shownOffset = offset;
            _shownTyped = typed;
            _shownLow = low;
            _shownStamp = stamp;
            _shownGuide = guide;
            Trim(low);
        }
        Prefetch(typed);
    }

    static double Step(double u)
    {
        if (u <= StepDelay) return 0;
        double p = Math.Min(1, (u - StepDelay) / StepTime);
        return 1 - (1 - p) * (1 - p) * (1 - p);
    }

    /// <summary>How many keys are struck by <paramref name="t"/> (their times only ever rise).</summary>
    int Typed(double t)
    {
        int lo = 0, hi = _keys.Count;
        while (lo < hi)
        {
            int mid = (lo + hi) >> 1;
            if (_keys[mid].Time <= t) lo = mid + 1;
            else hi = mid;
        }
        return lo;
    }

    /// <summary>The first key whose cell is still on the bitmap (or just off its left end).</summary>
    int FirstVisible(int offset)
    {
        double cellPx = _cell * _st!.Scale;
        int minCell = (int)Math.Floor(-offset / cellPx) - 2;
        int lo = 0, hi = _keys.Count;
        while (lo < hi)
        {
            int mid = (lo + hi) >> 1;
            if (_keys[mid].Cell < minCell) lo = mid + 1;
            else hi = mid;
        }
        return lo;
    }

    /// <summary>The ink of letters gone off the far end is let go; drawn again if a seek brings them back.</summary>
    void Trim(int low)
    {
        if (low < _trimFrom) _trimFrom = Math.Max(0, low - 8);
        int until = Math.Min(_keys.Count, low - 8);
        for (int j = _trimFrom; j < until; j++) _keys[j].Mask = null;
        _trimFrom = Math.Max(_trimFrom, until);
    }

    /// <summary>
    /// The type guide, worked out from the position like everything else (still while paused): while the singing goes
    /// on it is part of the paper, under the ink (the letter struck at it stays whole), brighter as a letter is struck;
    /// in a gap it is a small drawing of its own over the tape, blinking slowly, so the blink costs almost nothing.
    /// Returns its strength in the paper (0 to 32), or -1 when it is the blinking one.
    /// </summary>
    int Guide(double t, int typed)
    {
        double last = typed > 0 ? _keys[typed - 1].Time : double.NegativeInfinity;
        double next = typed < _keys.Count ? _keys[typed].Time : double.PositiveInfinity;
        double since = t - last, blink = 0;
        int inPaper = -1;
        if (since < GapAfter || next - t < 0.25)
            inPaper = (int)Math.Round((since < 0.15 ? 0.86 + 0.14 * (1 - since / 0.15) : 0.86) * 32);
        else
        {
            // From steady into the blink: a breath, every BlinkPeriod, down to a glimmer.
            double from = double.IsNegativeInfinity(last) ? 0 : last + GapAfter;
            double c = 0.5 + 0.5 * Math.Cos((t - from) / BlinkPeriod * Math.PI * 2);
            blink = Math.Round((0.18 + 0.68 * c * c) * 48) / 48;
        }
        if (blink != _guideAlpha)
        {
            _guideAlpha = blink;
            _guideBrush.Opacity = blink;
        }
        return inPaper;
    }

    // ------------------------------------------------------------------ drawing

    protected override void OnRender(DrawingContext dc)
    {
        if (_lyrics == null || !Ready(rendering: true) || _st is not { } st || _tape == null) return;
        if (_shownOffset == int.MinValue) Show(double.IsNaN(_drawn) ? 0 : _drawn);
        dc.DrawImage(st.Shadow, st.ShadowRect);
        dc.DrawImage(st.ShadowTop, st.ShadowTopRect);
        dc.DrawImage(_tape, st.TapeRect);
        dc.DrawImage(st.Roll, st.RollRect);
        dc.DrawDrawing(st.Guide);
    }

    protected override void OnDpiChanged(DpiScale oldDpi, DpiScale newDpi)
    {
        base.OnDpiChanged(oldDpi, newDpi);
        _st = null;
        InvalidateVisual();
    }

    protected override void OnRenderSizeChanged(SizeChangedInfo info)
    {
        base.OnRenderSizeChanged(info);
        _st = null;
        InvalidateVisual();
    }

    /// <summary>
    /// The tape bitmap for one moment: the paper (its fibre moving with the tape), the guide's marks on it while the
    /// singing goes on (<paramref name="guide"/>: their strength out of 32, or -1), every letter's ink over them, the
    /// far end faded out and the near end shaded where it curls onto the roll. Written straight into the bitmap's pixels.
    /// </summary>
    unsafe void Compose(int offset, int low, int typed, double t, int guide)
    {
        var st = _st!;
        var bmp = _tape!;
        int w = st.TapePx.Width, h = st.TapePx.Height, period = st.Period;
        Composed++;
        bmp.Lock();
        try
        {
            int* px = (int*)bmp.BackBuffer;
            int stride = bmp.BackBufferStride / 4;
            // The paper, from its texture: the tape's first cell sits at x = offset.
            int start = Mod(-offset, period);
            fixed (int* paper = st.Paper)
                for (int y = 0; y < h; y++)
                {
                    int* row = px + y * stride;
                    int* src = paper + y * period;
                    for (int x = 0, c = start; x < w;)
                    {
                        int run = Math.Min(w - x, period - c);
                        Buffer.MemoryCopy(src + c, row + x, (w - x) * 4L, run * 4L);
                        x += run;
                        c = 0;
                    }
                }

            if (guide > 0) Blend(px, stride, w, h, st.GuideMask, st.GuideMask.X, 0, st.Coral, [], guide * 8);

            // The letters, oldest first; one being struck is stamped (a little larger, its ink still coming).
            for (int j = Math.Max(0, low); j < typed; j++)
            {
                var k = _keys[j];
                if (k.Mask is not { } m) continue;
                int color = k.Ink switch { InkKind.Red => st.Red, InkKind.Mark => st.Mark, _ => st.Ink };
                double u = t - k.Time;
                if (u < StampTime) Stamp(px, stride, w, h, m, offset, color, u / StampTime);
                else Blend(px, stride, w, h, m, offset + m.X, m.Y, color, st.InkFadeAt);
            }

            // The far end fades out, curling a little; the near end shades where it goes onto the roll.
            fixed (byte* fadeA = st.FadeAlpha, fadeC = st.FadeShade, shade = st.EndShade)
            {
                int fw = Math.Min(w, st.FadePx);
                for (int y = 0; y < h; y++)
                {
                    int* row = px + y * stride;
                    byte* cRow = fadeC + y * st.FadePx;
                    for (int x = 0; x < fw; x++)
                    {
                        int a = fadeA[x];
                        int p = row[x];
                        if (a == 0)
                        {
                            row[x] = 0;
                            continue;
                        }
                        int k = a * cRow[x] / 255;
                        row[x] = ((((p >> 24) & 255) * a / 255) << 24) | ((((p >> 16) & 255) * k / 255) << 16)
                                 | ((((p >> 8) & 255) * k / 255) << 8) | ((p & 255) * k / 255);
                    }
                    int from = w - st.EndPx;
                    for (int x = Math.Max(fw, from); x < w; x++)
                    {
                        int k = shade[x - from];
                        int p = row[x];
                        row[x] = (p & unchecked((int)0xFF000000)) | ((((p >> 16) & 255) * k / 255) << 16)
                                 | ((((p >> 8) & 255) * k / 255) << 8) | ((p & 255) * k / 255);
                    }
                }
            }
            bmp.AddDirtyRect(new Int32Rect(0, 0, w, h));
        }
        finally
        {
            bmp.Unlock();
        }
    }

    static int Mod(int a, int m)
    {
        int r = a % m;
        return r < 0 ? r + m : r;
    }

    /// <summary>
    /// A letter's ink over the paper at a pixel place (premultiplied, the paper opaque under it); toward the far end,
    /// fainter by column (<paramref name="fade"/>, for the columns it covers).
    /// </summary>
    static unsafe void Blend(int* px, int stride, int w, int h, Mask m, int bx, int by, int color, byte[] fade, int gain = 256)
    {
        int cr = (color >> 16) & 255, cg = (color >> 8) & 255, cb = color & 255;
        int x0 = Math.Max(0, -bx), x1 = Math.Min(m.W, w - bx), y0 = Math.Max(0, -by), y1 = Math.Min(m.H, h - by);
        bool fading = bx < fade.Length;
        fixed (byte* a = m.A, f = fade)
            for (int y = y0; y < y1; y++)
            {
                int* row = px + (by + y) * stride + bx;
                byte* src = a + y * m.W;
                for (int x = x0; x < x1; x++)
                {
                    int v = src[x];
                    if (fading && bx + x < fade.Length) v = v * f[bx + x] / 255;
                    if (gain < 256) v = v * gain >> 8;
                    if (v == 0) continue;
                    int p = row[x], n = 255 - v;
                    row[x] = ((v + ((p >> 24) & 255) * n / 255) << 24) | ((cr * v + ((p >> 16) & 255) * n) / 255 << 16)
                             | ((cg * v + ((p >> 8) & 255) * n) / 255 << 8) | ((cb * v + (p & 255) * n) / 255);
                }
            }
    }

    /// <summary>
    /// A letter as it is struck, <paramref name="p"/> 0 to 1 through the stamp: pressed in a little larger and lighter,
    /// settling to its own size and ink. Sampled from its ink, scaled about its middle.
    /// </summary>
    static unsafe void Stamp(int* px, int stride, int w, int h, Mask m, int offset, int color, double p)
    {
        double e = 1 - (1 - p) * (1 - p);
        double scale = 1 + 0.18 * (1 - e), gain = 0.62 + 0.38 * e;
        int cr = (color >> 16) & 255, cg = (color >> 8) & 255, cb = color & 255;
        double cx = m.W / 2.0, cy = m.H * 0.55;
        int bx = offset + m.X, by = m.Y;
        int ex = (int)Math.Ceiling(m.W * (scale - 1) / 2) + 1, ey = (int)Math.Ceiling(m.H * (scale - 1) / 2) + 1;
        int x0 = Math.Max(-ex, -bx), x1 = Math.Min(m.W + ex, w - bx), y0 = Math.Max(-ey, -by), y1 = Math.Min(m.H + ey, h - by);
        int g = (int)(gain * 256);
        fixed (byte* a = m.A)
            for (int y = y0; y < y1; y++)
            {
                double sy = (y + 0.5 - cy) / scale + cy - 0.5;
                int iy = (int)Math.Floor(sy);
                double fy = sy - iy;
                int* row = px + (by + y) * stride + bx;
                for (int x = x0; x < x1; x++)
                {
                    double sx = (x + 0.5 - cx) / scale + cx - 0.5;
                    int ix = (int)Math.Floor(sx);
                    double fx = sx - ix;
                    double v = (1 - fy) * ((1 - fx) * At(a, m, ix, iy) + fx * At(a, m, ix + 1, iy))
                               + fy * ((1 - fx) * At(a, m, ix, iy + 1) + fx * At(a, m, ix + 1, iy + 1));
                    int c = (int)(v * g) >> 8;
                    if (c <= 0) continue;
                    if (c > 255) c = 255;
                    int q = row[x], n = 255 - c;
                    row[x] = ((c + ((q >> 24) & 255) * n / 255) << 24) | ((cr * c + ((q >> 16) & 255) * n) / 255 << 16)
                             | ((cg * c + ((q >> 8) & 255) * n) / 255 << 8) | ((cb * c + (q & 255) * n) / 255);
                }
            }
    }

    static unsafe int At(byte* a, Mask m, int x, int y) => x < 0 || y < 0 || x >= m.W || y >= m.H ? 0 : a[y * m.W + x];

    // ------------------------------------------------------------------ the ink

    // One bitmap reused for drawing every letter (a new one each time makes WPF ask for full garbage collections).
    RenderTargetBitmap? _scratch;
    byte[] _pixels = [];

    /// <summary>
    /// A letter's ink, drawn once when it is first needed: the slug's own tilt and height (the same for that letter all
    /// song long), this strike's on top, sometimes struck twice; then the ribbon's grain and the strike's uneven pressure
    /// on its coverage, and its strength.
    /// </summary>
    Mask DrawMask(Key k)
    {
        var st = _st!;
        double s = st.Scale;
        // The cell's left edge and the baseline in the tape's pixels: whole pixels here, the rest goes into the drawing.
        double xPx = k.Cell * _cell * s, yPx = _baseline * s;
        int ix = (int)Math.Floor(xPx), iy = (int)Math.Floor(yPx);
        double fx = (xPx - ix) / s, fy = (yPx - iy) / s;

        uint slug = Hash(k.Text);
        double tilt = 1.25 * Signed(slug, 1) + 1.1 * Signed(k.Line, k.Index, 2);
        double lift = 0.38 * Signed(slug, 3) + 0.4 * Signed(k.Line, k.Index, 4);
        double shift = 0.12 * Signed(slug, 5) + 0.16 * Signed(k.Line, k.Index, 6);
        double strength = 0.78 + 0.22 * Math.Pow(Rand(k.Line, k.Index, 7), 0.55);
        bool twice = Rand(k.Line, k.Index, 8) < 0.07;
        if (twice) strength = Math.Min(1, strength + 0.12);
        // Drawn larger than 100 %, letters get none of the contrast WPF gives small text: their edges are lifted to match.
        double edges = s >= 1.5 ? 0.8 : s >= 1.2 ? 0.88 : 1.0;

        double width = k.Cells * _cell;
        var ft = new FormattedText(k.Text, Vi, FlowDirection.LeftToRight, _face, TypeSize, Brushes.Black, s);
        double gx = (width - ft.WidthIncludingTrailingWhitespace) / 2;

        // Room round the letter for its tilt and marks, in whole pixels.
        int padX = (int)Math.Ceiling(_cell * 0.8 * s), padTop = (int)Math.Ceiling(TypeSize * 1.45 * s);
        int bw = padX * 2 + (int)Math.Ceiling(width * s), bh = padTop + (int)Math.Ceiling(TypeSize * 0.75 * s);
        var dv = new DrawingVisual();
        using (var dc = dv.RenderOpen())
        {
            dc.PushTransform(new TranslateTransform(padX / s + fx + shift, padTop / s + fy + lift));
            dc.PushTransform(new RotateTransform(tilt, width / 2, -_xHeight / 2));
            dc.DrawText(ft, new Point(gx, -ft.Baseline));
            if (twice) dc.DrawText(ft, new Point(gx + 0.32, -ft.Baseline - 0.06));
            dc.Pop();
            dc.Pop();
        }
        var scratch = _scratch;
        if (scratch == null || scratch.PixelWidth < bw || scratch.PixelHeight < bh || Math.Abs(scratch.DpiX - 96 * s) > 0.01)
            _scratch = scratch = new RenderTargetBitmap(Math.Max(bw, 8) + 16, Math.Max(bh, 8) + 8, 96 * s, 96 * s, PixelFormats.Pbgra32);
        else scratch.Clear();
        scratch.Render(dv);
        if (_pixels.Length < bw * bh * 4) _pixels = new byte[bw * bh * 4];
        scratch.CopyPixels(new Int32Rect(0, 0, bw, bh), _pixels, bw * 4, 0);

        // What the letter covers, cropped.
        int x0 = bw, y0 = bh, x1 = -1, y1 = -1;
        for (int y = 0; y < bh; y++)
            for (int x = 0; x < bw; x++)
                if (_pixels[(y * bw + x) * 4 + 3] > 0)
                {
                    if (x < x0) x0 = x;
                    if (x > x1) x1 = x;
                    if (y < y0) y0 = y;
                    y1 = y;
                }
        if (x1 < 0) return new Mask([], 0, 0, 0, 0);
        int mw = x1 - x0 + 1, mh = y1 - y0 + 1;
        var a = new byte[mw * mh];
        // The tape pixel of the mask's corner: the grain is the ribbon's, so it is seeded by where the ink lands.
        int ox = ix - padX + x0, oy = iy - padTop + y0;
        // Uneven pressure: one side of the slug strikes lighter.
        double angle = Rand(k.Line, k.Index, 9) * Math.PI * 2, uneven = 0.34 * Math.Pow(Rand(k.Line, k.Index, 10), 1.5);
        double ux = Math.Cos(angle) / Math.Max(1, mw * 0.5), uy = Math.Sin(angle) / Math.Max(1, mh * 0.5);
        for (int y = 0; y < mh; y++)
            for (int x = 0; x < mw; x++)
            {
                int v = _pixels[((y + y0) * bw + x + x0) * 4 + 3];
                if (v == 0) continue;
                double side = Math.Clamp(0.5 + 0.5 * ((x - mw * 0.5) * ux + (y - mh * 0.5) * uy), 0, 1);
                double grain = 0.88 + 0.12 * Rand(ox + x, oy + y, 11);
                double f = strength * (1 - uneven * side) * grain;
                double c = edges < 1 ? Math.Pow(v / 255.0, edges) * 255 : v;
                a[y * mw + x] = (byte)Math.Clamp(Math.Round(c * f), 0, 255);
            }
        return new Mask(a, mw, mh, ox, oy);
    }

    /// <summary>Draws, between frames, the ink of the next few letters to be struck, so a frame never waits for one.</summary>
    void Prefetch(int typed)
    {
        if (_prefetching) return;
        for (int j = typed; j < Math.Min(_keys.Count, typed + 12); j++)
        {
            if (_keys[j].Blank || _keys[j].Mask != null) continue;
            _prefetching = true;
            _prefetchFrom = j;
            Dispatcher.BeginInvoke(DispatcherPriority.Background, _prefetchStep);
            return;
        }
    }

    void PrefetchStep()
    {
        _prefetching = false;
        if (_st == null) return;
        for (int j = _prefetchFrom, made = 0; j < _keys.Count && made < 3; j++)
        {
            var k = _keys[j];
            if (k.Blank || k.Mask != null) continue;
            k.Mask = DrawMask(k);
            made++;
        }
    }

    // ------------------------------------------------------------------ the song as keys

    /// <summary>The face's measures, once: a cell, the x-height, the baseline that centres the letters on the paper.</summary>
    void MeasureFace()
    {
        if (_face.TryGetGlyphTypeface(out var gt))
        {
            _cell = gt.CharacterToGlyphMap.TryGetValue('0', out ushort zero) ? gt.AdvanceWidths[zero] * TypeSize : TypeSize * 0.6;
            _xHeight = gt.XHeight * TypeSize;
            double caps = gt.CapsHeight * TypeSize;
            // Centred between the caps and the x-height, a little lower: a capital's stacked marks (Ẫ, Ễ) keep clear of
            // the paper's top edge, where the descenders have room to spare.
            _baseline = TapeHeight / 2 + (caps + _xHeight) / 4 + 0.4;
        }
        else
        {
            _cell = TypeSize * 0.6;
            _xHeight = TypeSize * 0.52;
            _baseline = TapeHeight / 2 + TypeSize * 0.3;
        }
    }

    /// <summary>How many cells a letter takes: one for the face's own, two for a wide one from a fallback face.</summary>
    int Cells(string text)
    {
        if (text.Length == 1 && text[0] < 0x2E80) return 1;
        if (_widths.TryGetValue(text, out int n)) return n;
        var ft = new FormattedText(text, Vi, FlowDirection.LeftToRight, _face, TypeSize, Brushes.Black, 1.0);
        n = Math.Clamp((int)Math.Round(ft.WidthIncludingTrailingWhitespace / _cell), 1, 2);
        _widths[text] = n;
        return n;
    }

    /// <summary>
    /// The whole song as keys on the tape: the title (when there is time before the singing), then every line, each
    /// letter when it is sung (the lyrics' own word times, or the line's sung time spread by letters), a word's letters
    /// in a quick run from its start; the dot between lines typed just before the next.
    /// </summary>
    void Build()
    {
        _stale = false;
        _keys.Clear();
        Reset();
        InvalidateVisual();
        if (_lyrics is not { } lyrics) return;

        var groups = new List<List<Key>>();
        var lines = lyrics.Lines;
        for (int i = 0; i < lines.Count; i++)
        {
            var line = lines[i];
            if (line.IsBlank) continue;
            string text = line.Text.Trim();
            var tag = LyricsChat.DuetTag.Match(text);
            if (tag.Success && text.Length > tag.Length) text = text[tag.Length..].Trim();
            if (text.Length == 0) continue;
            var group = new List<Key>();
            int depth = 0, index = 0;
            var words = new List<(string Word, TimeSpan From, TimeSpan To)>(LyricsChat.Words(line, text));
            for (int w = 0; w < words.Count; w++)
            {
                string part = words[w].Word.Normalize(NormalizationForm.FormC);
                string body = part.Trim();
                bool spaceAfter = part.Length > 0 && char.IsWhiteSpace(part[^1]) && w < words.Count - 1;
                double from = words[w].From.TotalSeconds, span = Math.Max(0, (words[w].To - words[w].From).TotalSeconds);
                var letters = Letters(body);
                bool cjk = false;
                foreach (var l in letters) cjk |= l.Length > 0 && IsWide(l);
                // A word's letters in a quick run as it is sung (a held note waits after them); each Chinese, Japanese
                // or Korean character is its own syllable, so those are spread over the word's time.
                double step = letters.Count == 0 ? 0
                    : cjk ? span / letters.Count
                    : Math.Clamp(span * 0.8 / letters.Count, LetterMin, LetterMax);
                if (step * letters.Count > span && span > 0) step = span / letters.Count;
                for (int c = 0; c < letters.Count; c++)
                {
                    string l = letters[c];
                    bool open = l is "(" or "（" or "[", close = l is ")" or "）" or "]";
                    if (open) depth++;
                    group.Add(new Key { Time = from + c * step, Text = l, Ink = depth > 0 ? InkKind.Red : InkKind.Black, Line = i, Index = index++ });
                    if (close && depth > 0) depth--;
                }
                if (spaceAfter && letters.Count > 0)
                    group.Add(new Key { Time = double.NaN, Blank = true, Line = i, Index = index++ });
            }
            // A space goes just before the next word (a typist's thumb), never before the word it follows is typed.
            for (int c = 0; c < group.Count; c++)
            {
                if (!double.IsNaN(group[c].Time)) continue;
                double prev = c > 0 ? group[c - 1].Time : 0, next = c + 1 < group.Count ? group[c + 1].Time : prev + 0.1;
                group[c].Time = Math.Min(Math.Max(prev + 0.03, next - 0.04), Math.Max(prev, next - 0.004));
            }
            if (group.Count > 0) groups.Add(group);
        }

        // The title, in the ribbon's red, while the tape waits for the first line.
        if (_title.Length > 0 && groups.Count > 0)
        {
            double first = groups[0][0].Time, room = first - 0.9 - TitleFrom;
            const string by = " · ";
            string head = _artist.Length > 0 ? _title + by + _artist : _title;
            if (Letters(head).Count * TitlePace > room) head = _title;
            var letters = Letters(head.Normalize(NormalizationForm.FormC));
            double pace = Math.Min(TitlePace, room / Math.Max(1, letters.Count));
            if (pace >= 0.03)
            {
                var group = new List<Key>();
                string sep = by.Trim();
                for (int c = 0; c < letters.Count; c++)
                {
                    string l = letters[c];
                    bool blank = string.IsNullOrWhiteSpace(l);
                    group.Add(new Key
                    {
                        Time = TitleFrom + c * pace, Text = blank ? " " : l, Blank = blank,
                        Ink = l == sep ? InkKind.Mark : InkKind.Red, Line = -1, Index = c,
                    });
                }
                groups.Insert(0, group);
            }
        }

        // One tape: the groups in order, the dot between them typed just before the next begins.
        int cell = 0;
        double last = double.NegativeInfinity;
        void Add(Key k)
        {
            if (!(k.Time > last)) k.Time = double.IsNegativeInfinity(last) ? Math.Max(0, k.Time) : last + 0.0005;
            if (!k.Blank) k.Cells = Cells(k.Text);
            k.Cell = cell;
            cell += k.Cells;
            last = k.Time;
            _keys.Add(k);
        }
        for (int g = 0; g < groups.Count; g++)
        {
            var group = groups[g];
            if (g > 0)
            {
                double next = group[0].Time, room = next - 0.03 - (last + 0.04);
                int n = Separator.Length;
                double step = Math.Clamp(room / n, 0.004, SeparatorPace), from = next - 0.03 - step * n;
                for (int c = 0; c < n; c++)
                {
                    bool blank = Separator[c] == ' ';
                    Add(new Key
                    {
                        Time = from + c * step, Text = blank ? " " : Separator[c].ToString(), Blank = blank, Ink = InkKind.Mark,
                        Line = group[0].Line, Index = -1 - c,
                    });
                }
            }
            foreach (var k in group) Add(k);
        }
    }

    /// <summary>A text's letters as they are typed (grapheme clusters), spaces as single blanks.</summary>
    static List<string> Letters(string text)
    {
        var list = new List<string>(text.Length);
        var e = StringInfo.GetTextElementEnumerator(text);
        bool space = false;
        while (e.MoveNext())
        {
            string l = e.GetTextElement();
            bool blank = string.IsNullOrWhiteSpace(l);
            if (blank && space) continue;
            space = blank;
            list.Add(blank ? " " : l);
        }
        return list;
    }

    static bool IsWide(string l)
    {
        char c = l[0];
        return c is >= '⺀' and <= '鿿' or >= '가' and <= '힯' or >= '豈' and <= '﫿' or >= '＀' and <= '｠';
    }

    // ------------------------------------------------------------------ what stays still

    sealed class Statics
    {
        public double Scale, Width, Height;
        public bool Above;
        // The tape bitmap's place (DIPs) and size (pixels); the printing slot's left edge (DIPs, the element's x).
        public Rect TapeRect, ShadowRect, ShadowTopRect, RollRect;
        public Int32Rect TapePx;
        public double PrintLeft;
        public BitmapSource Shadow = null!, ShadowTop = null!, Roll = null!;
        public Drawing Guide = null!;
        // The paper's texture (premultiplied, Period pixels long, repeating), the far end's fade (alpha by column,
        // shade by column and row), the near end's shade by column.
        public int[] Paper = [];
        public int Period, FadePx, EndPx;
        public byte[] FadeAlpha = [], FadeShade = [], EndShade = [], InkFadeAt = [];
        public int Ink, Red, Mark, Coral;
        // The guide's marks as coverage in the tape bitmap (its X a column of the bitmap, its top the paper's top).
        public Mask GuideMask = null!;
    }

    /// <summary>Everything that only changes with the size, the scale or the taskbar's side.</summary>
    Statics MakeStatics(double w, double h, double s)
    {
        var st = new Statics { Scale = s, Width = w, Height = h, Above = _above };
        double tapeTop = _above ? h - Under - TapeHeight : Over;
        int top = (int)Math.Round(tapeTop * s), bottom = top + (int)Math.Round(TapeHeight * s);
        double rollLeft = w - RollEnd - RollWidth;
        int rollPx = (int)Math.Round(rollLeft * s);
        // The tape runs a little under the roll, so no gap shows where it comes off it.
        int tapeW = rollPx + (int)Math.Round(3 * s);
        st.TapePx = new Int32Rect(0, top, tapeW, bottom - top);
        st.TapeRect = new Rect(0, top / s, tapeW / s, (bottom - top) / s);
        st.PrintLeft = rollLeft - Lead - _cell / 2;

        st.Ink = Pack(Ink);
        st.Red = Pack(RedInk);
        st.Mark = Pack(MarkInk);
        st.Coral = Pack(Coral);
        MakePaper(st, bottom - top);
        MakeEnds(st, tapeW, bottom - top);
        MakeShadow(st, top, bottom, rollLeft);
        MakeRoll(st, rollLeft, tapeTop + TapeHeight / 2 - RollHeight / 2);
        MakeGuide(st, rollLeft - Lead, top / s, bottom / s);
        return st;
    }

    static int Pack(Color c) => (255 << 24) | (c.R << 16) | (c.G << 8) | c.B;

    /// <summary>
    /// The paper, as a strip that repeats every Period pixels: warm off-white, lighter at the top where the light falls,
    /// a hairline highlight on its top edge and a darker bottom edge; a very fine fibre running along it (short streaks a
    /// shade lighter or darker) and faint laid lines across it.
    /// </summary>
    static void MakePaper(Statics st, int h)
    {
        double s = st.Scale;
        int period = Math.Max(256, (int)Math.Round(640 * s));
        st.Period = period;
        var f = new float[period * h];
        for (int y = 0; y < h; y++)
            for (int x = 0; x < period; x++)
                f[y * period + x] = (float)((Rand(x, y, 20) - 0.5) * 0.012);
        // Fibres along the tape: short soft streaks, lighter or darker.
        int count = (int)(period / s * h / s * 0.05);
        for (int i = 0; i < count; i++)
        {
            double x0 = Rand(i, 0, 21) * period, y0 = Rand(i, 1, 21) * h;
            double len = (2.5 + 12 * Math.Pow(Rand(i, 2, 21), 2)) * s, amp = (Rand(i, 3, 21) - 0.5) * 0.07, slope = (Rand(i, 4, 21) - 0.5) * 0.12;
            for (int j = 0; j < len; j++)
            {
                double y = y0 + slope * j;
                int iy = (int)Math.Floor(y);
                double fy = y - iy, v = amp * Math.Sin(Math.PI * (j + 0.5) / len);
                int x = (int)(x0 + j) % period;
                if (iy >= 0 && iy < h) f[iy * period + x] += (float)(v * (1 - fy));
                if (iy + 1 >= 0 && iy + 1 < h) f[(iy + 1) * period + x] += (float)(v * fy);
            }
        }
        // Laid lines: every 3 DIPs a faint darker line across the paper, barely there.
        double pitch = 3 * s;
        for (int x = 0; x < period; x++)
        {
            double d = (x % pitch) / pitch;
            double line = Math.Exp(-Math.Pow((d - 0.5) * pitch / Math.Max(0.6, 0.45 * s), 2)) * -0.0055;
            for (int y = 0; y < h; y++) f[y * period + x] += (float)line;
        }
        var paper = new int[period * h];
        for (int y = 0; y < h; y++)
        {
            double k = h > 1 ? y / (double)(h - 1) : 0;
            double r = PaperTop.R + (PaperBottom.R - PaperTop.R) * k, g = PaperTop.G + (PaperBottom.G - PaperTop.G) * k,
                b = PaperTop.B + (PaperBottom.B - PaperTop.B) * k;
            // The edges: a hairline of light along the top, the bottom edge a shade darker.
            double edge = y == 0 ? 0.55 : 0, dark = y == h - 1 ? 0.11 : y == h - 2 ? 0.035 : 0;
            for (int x = 0; x < period; x++)
            {
                double m = 1 + f[y * period + x] - dark;
                double R = r * m + (255 - r * m) * edge, G = g * m + (255 - g * m) * edge, B = b * m + (255 - b * m) * edge;
                paper[y * period + x] = (255 << 24) | (Byte(R) << 16) | (Byte(G) << 8) | Byte(B);
            }
        }
        st.Paper = paper;
    }

    static int Byte(double v) => (int)Math.Clamp(Math.Round(v), 0, 255);

    /// <summary>
    /// The far end: the letters fading into the paper, then the paper fading out (and curling a little: darker toward
    /// its edges); the near end's shade where it goes onto the roll.
    /// </summary>
    static void MakeEnds(Statics st, int w, int h)
    {
        double s = st.Scale;
        int ink = Math.Min(w, (int)Math.Round(InkFade * s)), inkFrom = (int)Math.Round(PaperFade * 0.3 * s);
        st.InkFadeAt = new byte[ink];
        for (int x = 0; x < ink; x++)
        {
            double p = Math.Clamp((x + 0.5 - inkFrom) / (ink - inkFrom), 0, 1);
            st.InkFadeAt[x] = (byte)Byte(p * p * (3 - 2 * p) * 255);
        }
        int fade = Math.Min(w, (int)Math.Round(PaperFade * s));
        st.FadePx = fade;
        st.FadeAlpha = new byte[fade];
        st.FadeShade = new byte[fade * h];
        for (int x = 0; x < fade; x++)
        {
            double p = (x + 0.5) / fade;
            double a = p * p * (3 - 2 * p);
            st.FadeAlpha[x] = (byte)Byte(Math.Pow(a, 1.2) * 255);
            double curl = Math.Pow(1 - p, 2);
            for (int y = 0; y < h; y++)
            {
                double e = (y + 0.5) / h * 2 - 1;
                st.FadeShade[y * fade + x] = (byte)Byte((1 - 0.09 * curl * e * e - 0.03 * curl) * 255);
            }
        }
        int end = (int)Math.Round(7 * s);
        st.EndPx = end;
        st.EndShade = new byte[end];
        for (int x = 0; x < end; x++)
        {
            double p = (x + 0.5) / end;
            st.EndShade[x] = (byte)Byte((1 - 0.16 * p * p * p) * 255);
        }
    }

    /// <summary>
    /// The shadows, below the tape and the roll only (never under the tape, which redraws every frame): soft and close,
    /// fading out with the tape at its far end.
    /// </summary>
    static void MakeShadow(Statics st, int tapeTop, int tapeBottom, double rollLeft)
    {
        double s = st.Scale;
        int w = (int)Math.Round(st.Width * s), h = (int)Math.Round(st.Height * s);
        int y0 = tapeBottom, y1 = h;
        if (y1 <= y0) y1 = y0 + 1;
        int rh = y1 - y0;
        var px = new byte[w * rh * 4];
        double fadeLen = PaperFade * s, rollL = rollLeft * s, rollR = (rollLeft + RollWidth) * s;
        double bottomDip = tapeBottom / s;
        double rollBottom = (st.Above ? st.Height - Under - TapeHeight : Over) + TapeHeight / 2 + RollHeight / 2;
        for (int y = 0; y < rh; y++)
            for (int x = 0; x < w; x++)
            {
                double X = (x + 0.5) / s, Y = (y0 + y + 0.5) / s;
                double d = Y - bottomDip;
                // Under the tape: a tight contact shadow and a soft one.
                double p = Math.Clamp((x + 0.5) / fadeLen, 0, 1), along = Math.Pow(p * p * (3 - 2 * p), 1.6);
                double tape = X < rollLeft + 2 ? along * (0.26 * Math.Exp(-d * d / (2 * 0.8 * 0.8)) + 0.16 * Math.Exp(-d * d / (2 * 2.4 * 2.4))) : 0;
                // Under the roll: its own, rounder.
                double rx = Math.Max(0, Math.Max(rollL / s + 3 - X, X - (rollR / s - 2))), rd = Y - (rollBottom - 2.2);
                double roll = rd > -1 ? 0.34 * Math.Exp(-(rx * rx) / (2 * 1.6 * 1.6)) * Math.Exp(-Math.Max(0, rd) * Math.Max(0, rd) / (2 * 1.5 * 1.5)) : 0;
                double a = Math.Min(0.6, 1 - (1 - tape) * (1 - roll));
                px[(y * w + x) * 4 + 3] = (byte)Byte(a * 255);
            }
        var bmp = BitmapSource.Create(w, rh, 96 * s, 96 * s, PixelFormats.Pbgra32, null, px, w * 4);
        bmp.Freeze();
        st.Shadow = bmp;
        st.ShadowRect = new Rect(0, y0 / s, w / s, rh / s);

        // Above the tape, a hairline of shade: its top edge stays crisp on a white window, where its light edge would not.
        int ah = Math.Max(1, (int)Math.Round(1.5 * s)), aw = (int)Math.Round((rollLeft + 1) * s);
        var top = new byte[aw * ah * 4];
        for (int y = 0; y < ah; y++)
            for (int x = 0; x < aw; x++)
            {
                double d = (ah - y - 0.5) / s, p = Math.Clamp((x + 0.5) / fadeLen, 0, 1);
                double a = 0.13 * Math.Exp(-d * d / (2 * 0.45 * 0.45)) * Math.Pow(p * p * (3 - 2 * p), 1.6);
                top[(y * aw + x) * 4 + 3] = (byte)Byte(a * 255);
            }
        var above = BitmapSource.Create(aw, ah, 96 * s, 96 * s, PixelFormats.Pbgra32, null, top, aw * 4);
        above.Freeze();
        st.ShadowTop = above;
        st.ShadowTopRect = new Rect(0, (tapeTop - ah) / s, aw / s, ah / s);
    }

    /// <summary>
    /// The paper roll, seen a little from above: a cylinder of the same paper lit from the upper left, its top face the
    /// wound tape round a card core and its hole; the tape comes off it on the left.
    /// </summary>
    static void MakeRoll(Statics st, double left, double top)
    {
        double s = st.Scale;
        var box = new Rect(left - 1, top - 1, RollWidth + 2, RollHeight + 2);
        int x0 = (int)Math.Floor(box.X * s), y0 = (int)Math.Floor(box.Y * s), x1 = (int)Math.Ceiling(box.Right * s), y1 = (int)Math.Ceiling(box.Bottom * s);
        box = new Rect(x0 / s, y0 / s, (x1 - x0) / s, (y1 - y0) / s);
        double e = 2.6, cx = left + RollWidth / 2, rx = RollWidth / 2;
        double topY = top + e, bottomY = top + RollHeight - e;
        var dv = new DrawingVisual();
        using (var dc = dv.RenderOpen())
        {
            dc.PushTransform(new TranslateTransform(-box.X, -box.Y));
            // The side: from the top face's middle down to the bottom face's front edge.
            var side = new StreamGeometry();
            using (var g = side.Open())
            {
                g.BeginFigure(new Point(cx - rx, topY), true, true);
                g.LineTo(new Point(cx - rx, bottomY), true, false);
                g.ArcTo(new Point(cx + rx, bottomY), new Size(rx, e), 0, false, SweepDirection.Counterclockwise, true, false);
                g.LineTo(new Point(cx + rx, topY), true, false);
            }
            side.Freeze();
            var body = new LinearGradientBrush { StartPoint = new Point(0, 0.5), EndPoint = new Point(1, 0.5) };
            body.GradientStops.Add(new GradientStop(Color.FromRgb(0xB4, 0xAA, 0x97), 0));
            body.GradientStops.Add(new GradientStop(Color.FromRgb(0xDA, 0xD2, 0xC2), 0.1));
            body.GradientStops.Add(new GradientStop(Color.FromRgb(0xF7, 0xF2, 0xE8), 0.3));
            body.GradientStops.Add(new GradientStop(Color.FromRgb(0xEE, 0xE8, 0xDB), 0.45));
            body.GradientStops.Add(new GradientStop(Color.FromRgb(0xD8, 0xD0, 0xBF), 0.75));
            body.GradientStops.Add(new GradientStop(Color.FromRgb(0xA9, 0x9F, 0x8B), 1));
            dc.DrawGeometry(body, null, side);
            // Light falls from above: the side a little darker toward its bottom.
            var fall = new LinearGradientBrush(Color.FromArgb(0, 0, 0, 0), Color.FromArgb(34, 40, 30, 20), 90);
            dc.DrawGeometry(fall, null, side);
            // The bottom rim.
            var rim = new StreamGeometry();
            using (var g = rim.Open())
            {
                g.BeginFigure(new Point(cx - rx, bottomY), false, false);
                g.ArcTo(new Point(cx + rx, bottomY), new Size(rx, e), 0, false, SweepDirection.Counterclockwise, true, false);
            }
            rim.Freeze();
            dc.DrawGeometry(null, new Pen(new SolidColorBrush(Color.FromArgb(70, 60, 48, 36)), 0.6), rim);

            // The top face: the wound tape, rings of it, the card core and its hole.
            var face = new RadialGradientBrush { GradientOrigin = new Point(0.35, 0.3), Center = new Point(0.45, 0.45), RadiusX = 0.7, RadiusY = 0.7 };
            face.GradientStops.Add(new GradientStop(Color.FromRgb(0xFB, 0xF7, 0xEF), 0));
            face.GradientStops.Add(new GradientStop(Color.FromRgb(0xE9, 0xE2, 0xD3), 1));
            dc.DrawEllipse(face, null, new Point(cx, topY), rx, e);
            var ring = new Pen(new SolidColorBrush(Color.FromArgb(52, 90, 74, 52)), 0.35);
            foreach (double k in new[] { 0.9, 0.8, 0.7, 0.6 })
                dc.DrawEllipse(null, ring, new Point(cx, topY), rx * k, e * k);
            var card = new LinearGradientBrush(Color.FromRgb(0xC9, 0xA2, 0x73), Color.FromRgb(0xA5, 0x7D, 0x52), 0);
            dc.DrawEllipse(card, null, new Point(cx, topY), rx * 0.44, e * 0.44);
            var hole = new LinearGradientBrush(Color.FromRgb(0x2A, 0x22, 0x1B), Color.FromRgb(0x55, 0x45, 0x36), 90);
            dc.DrawEllipse(hole, null, new Point(cx, topY + e * 0.04), rx * 0.3, e * 0.3);
            // The top face's front edge catches the light.
            var lip = new StreamGeometry();
            using (var g = lip.Open())
            {
                g.BeginFigure(new Point(cx - rx, topY), false, false);
                g.ArcTo(new Point(cx + rx, topY), new Size(rx, e), 0, false, SweepDirection.Counterclockwise, true, false);
            }
            lip.Freeze();
            dc.DrawGeometry(null, new Pen(new SolidColorBrush(Color.FromArgb(150, 255, 255, 255)), 0.5), lip);
            dc.DrawEllipse(null, new Pen(new SolidColorBrush(Color.FromArgb(50, 70, 56, 40)), 0.5), new Point(cx, topY), rx, e);
            dc.Pop();
        }
        var rtb = new RenderTargetBitmap(x1 - x0, y1 - y0, 96 * s, 96 * s, PixelFormats.Pbgra32);
        rtb.Render(dv);
        rtb.Freeze();
        st.Roll = rtb;
        st.RollRect = box;
    }

    /// <summary>
    /// The coral type guide: two short marks on the paper at the printing point, from its top and bottom edges, the
    /// slot between them; on the paper they read over any wallpaper.
    /// </summary>
    void MakeGuide(Statics st, double at, double top, double bottom)
    {
        double s = st.Scale;
        int wPx = Math.Max(2, (int)Math.Round(1.6 * s));
        double x = (Math.Round(at * s) - wPx / 2.0) / s, w = wPx / s, inside = 4.2;
        // Square where they meet the paper's edge, rounded at their tips.
        var g = new StreamGeometry();
        using (var c = g.Open())
        {
            foreach (var (edge, dir) in new[] { (top, 1.0), (bottom, -1.0) })
            {
                double tip = edge + dir * inside, r = w / 2;
                c.BeginFigure(new Point(x, edge), true, true);
                c.LineTo(new Point(x + w, edge), true, false);
                c.LineTo(new Point(x + w, tip - dir * r), true, false);
                c.ArcTo(new Point(x, tip - dir * r), new Size(r, r), 0, false, dir > 0 ? SweepDirection.Clockwise : SweepDirection.Counterclockwise, true, false);
            }
        }
        g.Freeze();
        st.Guide = new GeometryDrawing(_guideBrush, null, g);

        // The same marks as coverage for the paper, in the tape bitmap's pixels.
        int x0 = (int)Math.Floor(x * s) - 1, gw = wPx + 2, gh = st.TapePx.Height;
        var dv = new DrawingVisual();
        using (var dc = dv.RenderOpen())
        {
            dc.PushTransform(new TranslateTransform(-x0 / s, -top));
            dc.DrawGeometry(Brushes.Black, null, g);
            dc.Pop();
        }
        var rtb = new RenderTargetBitmap(gw, gh, 96 * s, 96 * s, PixelFormats.Pbgra32);
        rtb.Render(dv);
        var px = new byte[gw * gh * 4];
        rtb.CopyPixels(px, gw * 4, 0);
        var a = new byte[gw * gh];
        for (int i = 0; i < a.Length; i++) a[i] = px[i * 4 + 3];
        st.GuideMask = new Mask(a, gw, gh, x0, 0);
    }

    // ------------------------------------------------------------------ seeds

    /// <summary>A number in [0, 1) that is always the same for the same three numbers: every song types the same way.</summary>
    static double Rand(int a, int b, int c)
    {
        uint h = unchecked((uint)a * 0x9E3779B1u ^ (uint)b * 0x85EBCA77u ^ (uint)c * 0xC2B2AE3Du);
        h ^= h >> 15;
        h = unchecked(h * 0x2C1B3C6Du);
        h ^= h >> 12;
        h = unchecked(h * 0x297A2D39u);
        h ^= h >> 15;
        return (h & 0xFFFFFF) / (double)0x1000000;
    }

    static double Signed(int a, int b, int c) => Rand(a, b, c) * 2 - 1;

    static double Signed(uint slug, int c) => Rand((int)slug, 77, c) * 2 - 1;

    /// <summary>A letter as a number (FNV-1a): its slug's own tilt and height.</summary>
    static uint Hash(string text)
    {
        uint h = 2166136261;
        foreach (char c in text)
        {
            h ^= c;
            h = unchecked(h * 16777619);
        }
        return h;
    }
}
