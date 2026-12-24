using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.Text;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using MusicBar.Models;

namespace MusicBar.Views;

/// <summary>
/// The lyrics as flying comments ("bình luận bay", danmaku) across the whole screen above the taskbar
/// (<see cref="AppSettings.LyricsAbove"/>). Every line comes in from the right and flies left at one steady pace; the
/// line being sung is the hero, large in the lane by the taskbar and lit word by word as it reaches the middle right of
/// the screen; once the next line starts it rises into the lane above, smaller and dimmer, and flies on out. A line heard
/// before brings the crowd: copies of it in danmaku colours race across the upper lanes, more each time it comes back.
/// In a long instrumental part the stream quiets and a few notes drift by; before the first line, the song's title.
/// Every comment's place is worked out once per song (lanes chosen so none ever overlaps another) and drawn each frame
/// from the playback position alone, so a seek or a pause never leaves it wrong. Each comment is drawn once into a
/// bitmap at the screen's pixel size and then only moved, on whole pixels: crisp text, little work per frame.
/// </summary>
public sealed class LyricsDanmaku : FrameworkElement, IAboveLyrics
{
    // Sizes in DIPs. The hero is the line being sung; "small" is a line already sung, flying on above it.
    const double StripHeight = 164, HeroSize = 24, SmallSize = 16, SubSize = 14, CrowdSize = 16.5, NoteSize = 17, TitleSize = 15;
    // A sung line rises into its lane over this long; the gap that keeps one line from reading on into the next in the
    // hero's lane, and between comments elsewhere; the room a lit word keeps from the screen's right edge; how far ahead
    // the bitmaps of comments about to come in are drawn.
    const double RiseTime = 0.8, HeroGap = 110, MinGap = 64, LaneGap = 30, EdgeRoom = 44, Lookahead = 2.5, Hold = 2.2;
    // A line not yet sung waits at this opacity in the hero's lane, so it never reads as the rest of the current one.
    const double Waiting = 0.5;

    // Lanes from the taskbar's edge outward, as (distance of the lane's near edge from the taskbar, its height): the
    // hero's lane first, then four for the lines already sung, the crowd and the notes.
    static readonly (double Near, double Size)[] Lanes = [(10, 34), (51, 25), (77, 25), (103, 25), (129, 25)];

    // Ink above the baseline that the lanes make room for (Vietnamese stacked marks on small letters reach 1.01 em; a
    // capital with two marks, 1.22 em, may lean into the gap above), and below it (descenders, the dot under ợ).
    const double InkAbove = 1.06, InkBelow = 0.25;

    // Be Vietnam Pro Bold (bundled): drawn for Vietnamese, every mark in place. Segoe UI and the CJK faces fill in
    // whatever it lacks (Chinese, Japanese and Korean lyrics). Named by its assembly so it resolves wherever loaded.
    static readonly FontFamily Face = new(new Uri("pack://application:,,,/MusicBar;component/"),
        "./Assets/Fonts/#Be Vietnam Pro, Segoe UI, Microsoft YaHei UI, Yu Gothic UI, Malgun Gothic, Segoe UI Symbol");
    static readonly Typeface Bold = new(Face, FontStyles.Normal, FontWeights.Bold, FontStretches.Normal);

    // Danmaku colours, a little softened so they sit well on a desktop: white, yellow, pink, cyan, mint.
    static readonly Color[] Palette =
    [
        Color.FromRgb(0xFF, 0xFF, 0xFF), Color.FromRgb(0xFF, 0xE1, 0x5C), Color.FromRgb(0xFF, 0x8F, 0xBC),
        Color.FromRgb(0x66, 0xE0, 0xFF), Color.FromRgb(0x84, 0xF0, 0xC6),
    ];
    static readonly Color Unsung = Color.FromRgb(0xA9, 0xAF, 0xBC), Sung = Color.FromRgb(0xFF, 0xFF, 0xFF),
        HerSung = Color.FromRgb(0xFF, 0xB8, 0xD2), HimSung = Color.FromRgb(0xA6, 0xE9, 0xFF), BothSung = Color.FromRgb(0xFF, 0xE6, 0x8C),
        Pastline = Color.FromRgb(0xD4, 0xD8, 0xE0), Ink = Color.FromRgb(0x0A, 0x0C, 0x11), Now = Color.FromRgb(0xFF, 0xDA, 0x7A);

    /// <summary>
    /// Text with how it is outlined: the thin dark edge every danmaku colour reads on, and a soft shadow (spread wider
    /// round small text, so it keeps apart from a document's lines behind it). Fills are opaque (dimmer by colour, not by
    /// opacity), so a document's black text never shows through the letters.
    /// </summary>
    readonly record struct Look(double Size, Color Fill, double Outline, double OutlineAlpha, double Blur, double ShadowAlpha, double Spread = 0);

    static readonly Look HeroLook = new(HeroSize, Unsung, 1.15, 0.8, 4.5, 0.56, 0.6);
    static readonly Look SmallLook = new(SmallSize, Pastline, 0.95, 0.8, 3.0, 0.6, 1.3);
    static readonly Look SubLook = new(SubSize, Color.FromRgb(0xE6, 0xE9, 0xF0), 0.9, 0.8, 3.0, 0.6, 1.2);

    enum Kind : byte { Hero, Crowd, Note, Title }

    /// <summary>A word of a hero line: where it is (DIPs from the line's start) and when it is sung.</summary>
    readonly record struct Word(double X0, double X1, double From, double To);

    /// <summary>A comment pre-drawn at the screen's pixel size, and its box (DIPs) from the text's top-left.</summary>
    sealed record Inked(BitmapSource Bitmap, Rect Box);

    /// <summary>One flying comment, its whole flight worked out once per song.</summary>
    sealed class Item
    {
        public Kind Kind;
        public string Text = "";
        public Look Look;
        public Color Lit;
        public double Alpha = 1;
        // The head (the text's left end) is at the strip's right edge at S and moves left at V DIPs a second.
        public double S, V;
        public double Width, SmallWidth, Baseline, SmallBaseline;
        public int Lane;
        // A hero line rises into RiseLane from Rise on (never, while it is still Infinity).
        public double Rise = double.PositiveInfinity;
        public int RiseLane = 1;
        // On screen from..to (seconds of the song).
        public double From, To;
        public double Phase, Start, Until = double.PositiveInfinity;
        public Word[] Words = [];
        // A hero's second line (its romanization or translation): over it while it is the line being sung, from SubFrom.
        public string? Sub;
        public double SubBaseline, SubFrom;
        public Inked? Base, LitFill, NowFill, Small, SubInk;
        public Sprite? Sprite;
        public int Seen;
        public Rect Hit, HitSmall, HitSub;
    }

    /// <summary>The visuals of a comment on screen: moved and faded each frame, drawn once.</summary>
    sealed class Sprite
    {
        public ContainerVisual? Main;
        public MatrixTransform? MainMove;
        public DrawingVisual? Base;
        public DrawingVisual[]? Lit, Now;
        public DrawingVisual? Small, Sub;
        public MatrixTransform? SmallMove, SubMove;
        public bool MainIn, SmallIn, SubIn;
    }

    /// <summary>A comment's stay in a lane, for choosing lanes where nothing overlaps.</summary>
    readonly record struct Stay(double S, double V, double Width, double In, double Out);

    readonly ContainerVisual _back = new(), _front = new();
    readonly List<Item> _items = [];
    readonly List<Stay>[] _stays = [[], [], [], [], []];
    readonly Stopwatch _watch = Stopwatch.StartNew();
    SyncedLyrics? _lyrics;
    string _title = "", _artist = "";
    bool _above = true, _planned, _prefetching;
    double _planWidth, _scale = 1, _clock, _lastFrame = -1;
    int _frame;

    // For the off-screen harness: a fixed pixel scale and a clock of its own (seconds), instead of the screen's.
    internal double TestScale { get; set; }
    internal Func<double>? TestClock { get; set; }

    public LyricsDanmaku()
    {
        IsHitTestVisible = false;
        Focusable = false;
        AddVisualChild(_back);
        AddVisualChild(_front);
    }

    protected override int VisualChildrenCount => 2;

    protected override Visual GetVisualChild(int index) => index == 0 ? _back : _front;

    /// <summary>The whole width of the screen (the window clamps it to the monitor), five lanes tall.</summary>
    public Size Strip => new(3840, StripHeight);

    /// <summary>Comments fly across the whole screen, so the strip spans it rather than sitting over the player.</summary>
    public bool Centered => true;

    public bool HasLyrics => _lyrics != null;

    /// <summary>
    /// Which side the taskbar is on: the hero's lane is the one by it (the lanes are placed every frame). The danmaku
    /// keeps its own heavy font, whatever the lyrics' font: a script or serif face with an outline is no danmaku.
    /// </summary>
    public void Configure(bool above, FontFamily font) => _above = above;

    public void SetTrack(string title, string artist)
    {
        title = title?.Trim() ?? "";
        artist = artist?.Trim() ?? "";
        if (title == _title && artist == _artist) return;
        _title = title;
        _artist = artist;
        _planned = false;
    }

    public void ShowLyrics(SyncedLyrics lyrics)
    {
        _lyrics = lyrics;
        Reset();
    }

    public void Clear()
    {
        _lyrics = null;
        Reset();
    }

    void Reset()
    {
        foreach (var it in _items) Release(it);
        _items.Clear();
        _back.Children.Clear();
        _front.Children.Clear();
        _planned = false;
        _lastFrame = -1;
    }

    /// <summary>Whether a point (DIPs) is on a comment that is drawn: the window fades while the pointer is.</summary>
    public bool Covers(Point p)
    {
        foreach (var it in _items)
        {
            if (it.Sprite is not { } sp) continue;
            if (sp.MainIn && Near(it.Hit, p)) return true;
            if (sp.SmallIn && Near(it.HitSmall, p)) return true;
            if (sp.SubIn && Near(it.HitSub, p)) return true;
        }
        return false;
    }

    // The boxes are the bitmaps', which already hold a few DIPs of shadow round the letters.
    static bool Near(Rect r, Point p) => !r.IsEmpty && r.Contains(p);

    protected override void OnDpiChanged(DpiScale oldDpi, DpiScale newDpi)
    {
        base.OnDpiChanged(oldDpi, newDpi);
        // Every bitmap is drawn for the old pixel size: drawn again as the comments come back.
        foreach (var it in _items) Release(it, inks: true);
    }

    // ------------------------------------------------------------------ the frame

    /// <summary>Every frame: each comment where the song's position puts it.</summary>
    public void Update(TimeSpan position, bool playing, ImageSource? cover)
    {
        double w = ActualWidth, h = ActualHeight;
        if (_lyrics == null || w <= 0 || h <= 0)
        {
            if (_items.Count > 0) Reset();
            return;
        }
        double scale = TestScale > 0 ? TestScale : VisualTreeHelper.GetDpi(this).PixelsPerDip;
        if (scale != _scale)
        {
            _scale = scale;
            foreach (var it in _items) Release(it, inks: true);
        }
        if (!_planned || Math.Abs(w - _planWidth) > 0.5) Plan(w);
        double t = Clock(position.TotalSeconds, playing);
        int frame = ++_frame;
        foreach (var it in _items)
        {
            if (t < it.From || t > it.To) continue;
            it.Seen = frame;
            Show(it, t, w);
        }
        foreach (var it in _items)
            if (it.Sprite != null && it.Seen != frame) Release(it, inks: it.To < t || it.From > t + Lookahead);
        Prefetch(t);
    }

    /// <summary>
    /// The song's position as drawn: the position itself, followed smoothly while playing. The player's position is
    /// corrected now and then by a few tens of milliseconds, which would make the whole stream jump by a few pixels;
    /// small corrections are eased in over a few frames instead, while a seek (or a pause) is taken at once.
    /// </summary>
    double Clock(double pos, bool playing)
    {
        double now = TestClock?.Invoke() ?? _watch.Elapsed.TotalSeconds;
        double dt = _lastFrame < 0 ? 0 : Math.Clamp(now - _lastFrame, 0, 0.25);
        _lastFrame = now;
        if (!playing || dt <= 0)
        {
            _clock = pos;
            return pos;
        }
        double ahead = _clock + dt, miss = pos - ahead;
        _clock = Math.Abs(miss) > 0.3 ? pos : ahead + miss * (1 - Math.Exp(-dt * 6));
        return _clock;
    }

    void Show(Item it, double t, double w)
    {
        var sp = it.Sprite ??= new Sprite();
        switch (it.Kind)
        {
            case Kind.Hero:
                ShowHero(it, sp, t, w);
                break;
            case Kind.Title:
            {
                // Fixed in the middle of the hero's lane, as danmaku pin a notice; it fades in and out.
                double a = Math.Min(Smooth((t - it.From) / 0.5), Smooth((it.To - t) / 0.6));
                Place(it, sp, (w - it.Width) / 2, LaneBaseline(0, it.Look.Size), a);
                break;
            }
            case Kind.Note:
            {
                double x = w - it.V * (t - it.S);
                double bob = 2.4 * Math.Sin((t - it.S) * Math.PI * 2 / 3.4 + it.Phase);
                double a = it.Alpha * Math.Min(Smooth((t - it.S) / 1.2), Smooth((it.Until - t) / 1.2));
                Place(it, sp, x, LaneBaseline(it.Lane, it.Look.Size) + bob, a);
                break;
            }
            default:
                Place(it, sp, w - it.V * (t - it.S), LaneBaseline(it.Lane, it.Look.Size), it.Alpha);
                break;
        }
    }

    /// <summary>A comment that is one bitmap (the crowd, a note, the title): moved on whole pixels and faded.</summary>
    void Place(Item it, Sprite sp, double x, double baseline, double alpha)
    {
        if (sp.Main == null)
        {
            var ink = it.Base ??= Draw(it.Text, it.Look);
            var dv = new DrawingVisual();
            using (var dc = dv.RenderOpen()) dc.DrawImage(ink.Bitmap, ink.Box);
            sp.MainMove = new MatrixTransform();
            dv.Transform = sp.MainMove;
            sp.Main = dv;
        }
        double top = baseline - it.Baseline;
        Move(sp.MainMove!, Snap(x), Snap(top), 1);
        SetAlpha(sp.Main, alpha);
        In(sp, main: alpha > 0.002, small: false, front: false);
        it.Hit = Offset(it.Base!.Box, Snap(x), Snap(top));
    }

    /// <summary>
    /// The line being sung, and the lines on either side of it in the hero's lane: large, unsung words grey, each word
    /// lit as it is sung. Once it rises, its large self shrinks and fades into its small self in the lane above.
    /// </summary>
    void ShowHero(Item it, Sprite sp, double t, double w)
    {
        double x = w - it.V * (t - it.S);
        double p = t <= it.Rise ? 0 : Math.Min(1, (t - it.Rise) / RiseTime), e = Smoother(p);
        double k = SmallSize / HeroSize;
        double from = LaneBaseline(0, HeroSize), to = LaneBaseline(it.RiseLane, SmallSize);
        double baseline = from + (to - from) * e;

        if (p < 1)
        {
            if (sp.Main == null) MakeHero(it, sp);
            double s = 1 + (k - 1) * e;
            double top = baseline - it.Baseline * s;
            // Still: on whole pixels, the bitmap drawn one to one. Rising: the shrink is smooth, so positions are too.
            double X = p > 0 ? x : Snap(x), Y = p > 0 ? top : Snap(top);
            Move(sp.MainMove!, X, Y, s);
            SetAlpha(sp.Main!, 1 - Smooth((e - 0.3) / 0.6));
            // Waiting behind the line being sung: faint, brought up just before its turn.
            SetAlpha(sp.Base!, Waiting + (1 - Waiting) * Smooth((t - it.Start + 0.45) / 0.45));
            // Each word lights as it is sung, warm while it is being sung, and settles to the line's colour after.
            for (int i = 0; i < it.Words.Length; i++)
            {
                var word = it.Words[i];
                double lit = Smooth((t - word.From) / Math.Clamp(word.To - word.From, 0.09, 0.22));
                SetAlpha(sp.Lit![i], lit);
                SetAlpha(sp.Now![i], lit * (1 - Smooth((t - word.To) / 0.35)));
            }
            it.Hit = Scaled(it.Base!.Box, X, Y, s);
        }
        if (p > 0)
        {
            if (sp.Small == null)
            {
                var ink = it.Small ??= Draw(it.Text, SmallLook);
                var dv = new DrawingVisual();
                using (var dc = dv.RenderOpen()) dc.DrawImage(ink.Bitmap, ink.Box);
                sp.SmallMove = new MatrixTransform();
                dv.Transform = sp.SmallMove;
                sp.Small = dv;
            }
            double s = (1 + (k - 1) * e) / k;
            double top = baseline - it.SmallBaseline * s;
            double X = p < 1 ? x : Snap(x), Y = p < 1 ? top : Snap(top);
            Move(sp.SmallMove!, X, Y, s);
            SetAlpha(sp.Small, Smooth(e / 0.55));
            it.HitSmall = Scaled(it.Small!.Box, X, Y, s);
        }
        In(sp, main: p < 1, small: p > 0, front: true);

        // Its second line, in the lane above, while it is the line being sung: gone just before it rises there itself.
        double sub = it.Sub == null ? 0 : Smooth((t - it.SubFrom) / 0.3) * (1 - Smooth((t - it.Rise + 0.2) / 0.25));
        if (sub > 0.002)
        {
            if (sp.Sub == null)
            {
                var ink = it.SubInk ??= Draw(it.Sub!, SubLook);
                var dv = new DrawingVisual();
                using (var dc = dv.RenderOpen()) dc.DrawImage(ink.Bitmap, ink.Box);
                sp.SubMove = new MatrixTransform();
                dv.Transform = sp.SubMove;
                sp.Sub = dv;
            }
            double X = Snap(x), Y = Snap(LaneBaseline(1, SubSize) - it.SubBaseline);
            Move(sp.SubMove!, X, Y, 1);
            SetAlpha(sp.Sub, sub);
            it.HitSub = Offset(it.SubInk!.Box, X, Y);
        }
        if (sp.Sub != null && (sub > 0.002) != sp.SubIn)
        {
            if (sp.SubIn) _back.Children.Remove(sp.Sub);
            else _back.Children.Add(sp.Sub);
            sp.SubIn = !sp.SubIn;
        }
    }

    /// <summary>
    /// The hero's visuals: the outlined line with its words grey, and over it each word's lit fill and its warm "being
    /// sung" fill, both faded in and out as the words are sung.
    /// </summary>
    void MakeHero(Item it, Sprite sp)
    {
        Inks(it);
        var ink = it.Base!;
        var root = new ContainerVisual();
        var base0 = new DrawingVisual();
        using (var dc = base0.RenderOpen()) dc.DrawImage(ink.Bitmap, ink.Box);
        root.Children.Add(base0);
        sp.Base = base0;
        sp.Lit = Words(it, it.LitFill!, root);
        sp.Now = Words(it, it.NowFill!, root);
        sp.MainMove = new MatrixTransform();
        root.Transform = sp.MainMove;
        sp.Main = root;
    }

    /// <summary>One visual per word showing a fill of the line, each clipped to its word: from halfway across the space
    /// before it to halfway across the one after. Hidden until the frame fades it in.</summary>
    static DrawingVisual[] Words(Item it, Inked fill, ContainerVisual root)
    {
        var made = new DrawingVisual[it.Words.Length];
        for (int i = 0; i < it.Words.Length; i++)
        {
            double l = i == 0 ? fill.Box.Left : (it.Words[i - 1].X1 + it.Words[i].X0) / 2;
            double r = i == it.Words.Length - 1 ? fill.Box.Right : (it.Words[i].X1 + it.Words[i + 1].X0) / 2;
            var dv = new DrawingVisual { Opacity = 0 };
            using (var dc = dv.RenderOpen())
            {
                dc.PushClip(new RectangleGeometry(new Rect(l, fill.Box.Top, Math.Max(0, r - l), fill.Box.Height)));
                dc.DrawImage(fill.Bitmap, fill.Box);
                dc.Pop();
            }
            made[i] = dv;
            root.Children.Add(dv);
        }
        return made;
    }

    /// <summary>A comment's bitmaps for flying (a hero's: the outlined line, its lit fill and its warm fill).</summary>
    void Inks(Item it)
    {
        if (it.Kind != Kind.Hero)
        {
            it.Base ??= Draw(it.Text, it.Look);
            return;
        }
        if (it.Base == null || it.LitFill == null || it.NowFill == null)
        {
            // The three from one drawing of the text, so they line up to the pixel.
            var cover = Cover(it.Text, it.Look);
            it.Base = Compose(cover, it.Look);
            it.LitFill = Compose(cover, it.Look with { Fill = it.Lit }, fillOnly: true);
            it.NowFill = Compose(cover, it.Look with { Fill = it.Lit == Sung ? Now : Mix(it.Lit, Colors.White, 0.5) }, fillOnly: true);
        }
        if (it.Sub != null) it.SubInk ??= Draw(it.Sub, SubLook);
    }

    static Color Mix(Color a, Color b, double p) => Color.FromRgb(
        (byte)Math.Round(a.R + (b.R - a.R) * p), (byte)Math.Round(a.G + (b.G - a.G) * p), (byte)Math.Round(a.B + (b.B - a.B) * p));

    /// <summary>Puts a comment's visuals on screen or takes them off; the hero's lane draws over the others.</summary>
    void In(Sprite sp, bool main, bool small, bool front)
    {
        if (sp.Main != null && main != sp.MainIn)
        {
            var layer = front ? _front : _back;
            if (main) layer.Children.Add(sp.Main);
            else layer.Children.Remove(sp.Main);
            sp.MainIn = main;
        }
        if (sp.Small != null && small != sp.SmallIn)
        {
            if (small) _back.Children.Add(sp.Small);
            else _back.Children.Remove(sp.Small);
            sp.SmallIn = small;
        }
    }

    void Release(Item it, bool inks = false)
    {
        if (it.Sprite is { } sp)
        {
            if (sp.MainIn && sp.Main != null) (it.Kind == Kind.Hero ? _front : _back).Children.Remove(sp.Main);
            if (sp.SmallIn && sp.Small != null) _back.Children.Remove(sp.Small);
            if (sp.SubIn && sp.Sub != null) _back.Children.Remove(sp.Sub);
            it.Sprite = null;
        }
        it.Hit = it.HitSmall = it.HitSub = Rect.Empty;
        if (inks) it.Base = it.LitFill = it.NowFill = it.Small = it.SubInk = null;
    }

    static void Move(MatrixTransform m, double x, double y, double s)
    {
        var to = new Matrix(s, 0, 0, s, x, y);
        if (m.Matrix != to) m.Matrix = to;
    }

    static void SetAlpha(Visual v, double a)
    {
        var cv = (ContainerVisual)v;
        if (Math.Abs(cv.Opacity - a) > 0.003 || (a is 0 or 1 && cv.Opacity != a)) cv.Opacity = a;
    }

    static Rect Offset(Rect box, double x, double y) => new(box.X + x, box.Y + y, box.Width, box.Height);

    static Rect Scaled(Rect box, double x, double y, double s) => new(x + box.X * s, y + box.Y * s, box.Width * s, box.Height * s);

    double Snap(double v) => Math.Round(v * _scale) / _scale;

    /// <summary>Where text of a size sits in a lane: its ink centred in it, the lanes counted from the taskbar's edge.</summary>
    double LaneBaseline(int lane, double size)
    {
        var (near, height) = Lanes[lane];
        double top = _above ? ActualHeight - near - height : near;
        return top + (height - (InkAbove + InkBelow) * size) / 2 + InkAbove * size;
    }

    static double Smooth(double p)
    {
        p = Math.Clamp(p, 0, 1);
        return p * p * (3 - 2 * p);
    }

    static double Smoother(double p)
    {
        p = Math.Clamp(p, 0, 1);
        return p * p * p * (p * (p * 6 - 15) + 10);
    }

    // ------------------------------------------------------------------ drawing

    /// <summary>A comment drawn once, at the screen's pixel size: a soft shadow, the thin dark outline, the fill.</summary>
    Inked Draw(string text, Look look) => Compose(Cover(text, look), look);

    /// <summary>How much of each pixel the text covers, and where the first pixel is (DIPs from the text's top-left).</summary>
    sealed record Coverage(byte[] A, int W, int H, double Left, double Top);

    // One bitmap reused for drawing every comment's text (a new one each time makes WPF ask for full garbage
    // collections), and the bytes read back from it.
    RenderTargetBitmap? _scratch;
    byte[] _pixels = [];

    /// <summary>
    /// The text drawn once, white, at the screen's pixel size, with room round it for the outline and shadow. Drawn as
    /// text, which WPF does fast; the outline and shadow are worked out from it (<see cref="Compose"/>): stroking and
    /// blurring the letters' outlines in WPF cost ten to thirty times as much.
    /// </summary>
    Coverage Cover(string text, Look look)
    {
        var ft = Format(text, look.Size);
        double s = _scale, size = look.Size, pad = look.Outline + look.Spread + look.Blur * 1.6 + 3;
        double l = Math.Floor((-0.25 * size - pad) * s) / s;
        double t = Math.Floor((Math.Min(0, ft.Baseline - 1.35 * size) - pad) * s) / s;
        double r = Math.Ceiling((ft.WidthIncludingTrailingWhitespace + 0.25 * size + pad) * s) / s;
        double b = Math.Ceiling((Math.Max(ft.Height, ft.Baseline + 0.45 * size) + pad) * s) / s;
        int w = Math.Max(1, (int)Math.Round((r - l) * s)), h = Math.Max(1, (int)Math.Round((b - t) * s));
        var scratch = _scratch;
        if (scratch == null || scratch.PixelWidth < w || scratch.PixelHeight < h || Math.Abs(scratch.DpiX - 96 * s) > 0.01)
        {
            bool keep = scratch != null && Math.Abs(scratch.DpiX - 96 * s) <= 0.01;
            _scratch = scratch = new RenderTargetBitmap(Math.Max(w, keep ? scratch!.PixelWidth : 0) + 64,
                Math.Max(h, keep ? scratch!.PixelHeight : 0), 96 * s, 96 * s, PixelFormats.Pbgra32);
        }
        else scratch.Clear();
        var dv = new DrawingVisual();
        using (var dc = dv.RenderOpen()) dc.DrawText(ft, new Point(-l, -t));
        scratch.Render(dv);
        if (_pixels.Length < w * h * 4) _pixels = new byte[w * h * 4];
        scratch.CopyPixels(new Int32Rect(0, 0, w, h), _pixels, w * 4, 0);
        var a = new byte[w * h];
        for (int i = 0; i < a.Length; i++) a[i] = _pixels[i * 4 + 3];
        return new Coverage(a, w, h, l, t);
    }

    /// <summary>
    /// A look from the text's coverage, as premultiplied pixels: the fill, under it the outline (the coverage grown by
    /// the outline's width, in ink), under that a soft shadow (the outline blurred, a pixel lower, black). With fillOnly,
    /// the fill alone (a hero's lit words, laid over its outlined self). Cropped to what is drawn.
    /// </summary>
    Inked Compose(Coverage c, Look look, bool fillOnly = false)
    {
        int w = c.W, h = c.H, drop = 0;
        double s = _scale;
        byte[] a = c.A;
        byte[]? edge = null, shade = null;
        if (!fillOnly)
        {
            edge = Grow(a, w, h, look.Outline * s);
            shade = Soften(edge, w, h, look.Blur * s * 0.45);
            drop = (int)Math.Round(s);
        }
        // A spread shadow is a denser one: it reaches its full strength further from the letters.
        double gain = (1 + look.Spread / Math.Max(0.5, look.Outline)) / 255, oa = look.OutlineAlpha / 255;
        double fr = look.Fill.R, fg = look.Fill.G, fb = look.Fill.B;
        var px = new byte[w * h * 4];
        int x0 = w, y0 = h, x1 = -1, y1 = -1;
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                int i = y * w + x;
                double f = a[i] / 255.0, A = f, R = fr * f, G = fg * f, B = fb * f;
                if (edge != null)
                {
                    double o = edge[i] * oa;
                    double d = y >= drop ? Math.Min(1, shade![i - drop * w] * gain) * look.ShadowAlpha : 0;
                    double under = o + d * (1 - o);
                    A = f + under * (1 - f);
                    R += Ink.R * o * (1 - f);
                    G += Ink.G * o * (1 - f);
                    B += Ink.B * o * (1 - f);
                }
                if (A < 0.004) continue;
                int at = i * 4;
                px[at] = (byte)Math.Round(B);
                px[at + 1] = (byte)Math.Round(G);
                px[at + 2] = (byte)Math.Round(R);
                px[at + 3] = (byte)Math.Round(A * 255);
                if (x < x0) x0 = x;
                if (x > x1) x1 = x;
                if (y < y0) y0 = y;
                y1 = y;
            }
        if (x1 < 0) x0 = x1 = y0 = y1 = 0;
        int cw = x1 - x0 + 1, ch = y1 - y0 + 1;
        var crop = new byte[cw * ch * 4];
        for (int y = 0; y < ch; y++) Buffer.BlockCopy(px, ((y0 + y) * w + x0) * 4, crop, y * cw * 4, cw * 4);
        var bmp = BitmapSource.Create(cw, ch, 96 * s, 96 * s, PixelFormats.Pbgra32, null, crop, cw * 4);
        bmp.Freeze();
        return new Inked(bmp, new Rect(c.Left + x0 / s, c.Top + y0 / s, cw / s, ch / s));
    }

    /// <summary>Coverage grown by a radius (pixels): each pixel takes the most of its neighbours' within a soft disc.</summary>
    static byte[] Grow(byte[] a, int w, int h, double radius)
    {
        var o = (byte[])a.Clone();
        int reach = (int)Math.Ceiling(radius + 0.5);
        for (int dy = -reach; dy <= reach; dy++)
            for (int dx = -reach; dx <= reach; dx++)
            {
                double weight = Math.Clamp(radius + 0.5 - Math.Sqrt(dx * dx + dy * dy), 0, 1);
                if ((dx == 0 && dy == 0) || weight <= 0) continue;
                int k = (int)(weight * 256);
                for (int y = Math.Max(0, -dy); y < h - Math.Max(0, dy); y++)
                {
                    int row = y * w, from = (y + dy) * w + dx;
                    for (int x = Math.Max(0, -dx); x < w - Math.Max(0, dx); x++)
                    {
                        int v = (a[from + x] * k) >> 8;
                        if (v > o[row + x]) o[row + x] = (byte)v;
                    }
                }
            }
        return o;
    }

    /// <summary>Coverage blurred: three box blurs each way, close to a Gaussian of the given sigma (pixels).</summary>
    static byte[] Soften(byte[] a, int w, int h, double sigma)
    {
        int r = Math.Max(1, (int)Math.Round((Math.Sqrt(1 + 4 * sigma * sigma) - 1) / 2));
        var v = new int[a.Length];
        for (int i = 0; i < a.Length; i++) v[i] = a[i] << 4;
        var line = new int[Math.Max(w, h)];
        for (int pass = 0; pass < 3; pass++)
        {
            for (int y = 0; y < h; y++) Box(v, y * w, 1, w, r, line);
            for (int x = 0; x < w; x++) Box(v, x, w, h, r, line);
        }
        var o = new byte[a.Length];
        for (int i = 0; i < a.Length; i++) o[i] = (byte)Math.Clamp((v[i] + 8) >> 4, 0, 255);
        return o;
    }

    /// <summary>One line of a box blur, in place: each value the mean of those within r of it (nothing past the ends).</summary>
    static void Box(int[] v, int start, int step, int count, int r, int[] line)
    {
        for (int i = 0; i < count; i++) line[i] = v[start + i * step];
        int sum = 0, span = 2 * r + 1;
        for (int j = 0; j <= r && j < count; j++) sum += line[j];
        for (int i = 0; i < count; i++)
        {
            v[start + i * step] = (sum + span / 2) / span;
            if (i + r + 1 < count) sum += line[i + r + 1];
            if (i - r >= 0) sum -= line[i - r];
        }
    }

    FormattedText Format(string text, double size) =>
        new(text, CultureFor(text), FlowDirection.LeftToRight, Bold, size, Brushes.White, _scale);

    static readonly CultureInfo Vi = CultureInfo.GetCultureInfo("vi-VN"), Ja = CultureInfo.GetCultureInfo("ja-JP"),
        Ko = CultureInfo.GetCultureInfo("ko-KR"), Zh = CultureInfo.GetCultureInfo("zh-CN");

    /// <summary>Whether a stretch of text holds Chinese, Japanese or Korean (written without spaces between words).</summary>
    static bool IsCjk(string text, int start, int count)
    {
        for (int i = start; i < start + count; i++)
            if (text[i] is >= '぀' and <= 'ヿ' or >= '㐀' and <= '鿿' or >= '가' and <= '힣') return true;
        return false;
    }

    /// <summary>The language of a line, so Chinese, Japanese and Korean fall back to their own faces.</summary>
    static CultureInfo CultureFor(string text)
    {
        bool han = false;
        foreach (char c in text)
        {
            if (c is >= '぀' and <= 'ヿ') return Ja;
            if (c is >= '가' and <= '힣') return Ko;
            han |= c is >= '一' and <= '鿿';
        }
        return han ? Zh : Vi;
    }

    /// <summary>
    /// Draws, between frames, the bitmap of the next comment about to come in, so a frame never waits for one. One at a
    /// time, at background priority; a comment on screen without one is drawn at once instead.
    /// </summary>
    void Prefetch(double t)
    {
        if (_prefetching) return;
        Item? next = null;
        bool small = false;
        foreach (var it in _items)
        {
            bool wantMain = it.Sprite == null && it.Base == null && it.From > t && it.From < t + Lookahead;
            bool wantSmall = it.Kind == Kind.Hero && it.Small == null && it.Rise > t && it.Rise < t + Lookahead;
            if (!wantMain && !wantSmall) continue;
            double at = wantMain ? it.From : it.Rise;
            if (next == null || at < (small ? next.Rise : next.From))
            {
                next = it;
                small = !wantMain;
            }
        }
        if (next == null) return;
        _prefetching = true;
        var item = next;
        bool forSmall = small;
        Dispatcher.BeginInvoke(DispatcherPriority.Background, () =>
        {
            _prefetching = false;
            if (!_items.Contains(item)) return;
            if (forSmall) item.Small ??= Draw(item.Text, SmallLook);
            else Inks(item);
        });
    }

    // ------------------------------------------------------------------ the plan

    /// <summary>
    /// Every comment of the song with its flight: when it comes in, how fast, in which lane, when the sung line rises.
    /// Worked out from the lines' widths and times for this strip's width, so the same position always draws the same.
    /// </summary>
    void Plan(double w)
    {
        foreach (var it in _items) Release(it, inks: true);
        _items.Clear();
        _back.Children.Clear();
        _front.Children.Clear();
        foreach (var lane in _stays) lane.Clear();
        _planned = true;
        _planWidth = w;
        if (_lyrics == null) return;
        var lines = _lyrics.Lines;

        // The lines as heroes, with their words' places and times, and how often each was heard before.
        var heroes = new List<(Item It, int Line, int Heard, double End)>();
        var paces = new List<double>();
        var heard = new Dictionary<string, int>();
        bool tagged = false, subs = false;
        foreach (var l in lines)
            if (LyricsChat.DuetTag.IsMatch(l.Text)) tagged = true;
        Color voice = Sung;
        for (int i = 0; i < lines.Count; i++)
        {
            var line = lines[i];
            if (line.IsBlank) continue;
            string text = line.Text.Trim();
            var tag = LyricsChat.DuetTag.Match(text);
            if (tag.Success && text.Length > tag.Length)
            {
                string who = tag.Groups["who"].Value;
                voice = LyricsChat.IsHer(who) ? HerSung : LyricsChat.IsBoth(who) ? BothSung : HimSung;
                text = text[tag.Length..].Trim();
            }
            var ft = Format(text, HeroSize);
            if (ft.Width <= 0) continue;
            var words = new List<Word>();
            int at = 0;
            foreach (var (word, from, to) in LyricsChat.Words(line, text))
            {
                int lead = word.Length - word.TrimStart().Length, len = word.Trim().Length;
                int start = Math.Min(at + lead, text.Length);
                len = Math.Min(len, text.Length - start);
                // Chinese, Japanese and Korean have no spaces between words: each character lights in its turn.
                int pieces = 1;
                if (len > 1 && IsCjk(text, start, len)) pieces = len;
                double a = from.TotalSeconds, step = (to.TotalSeconds - a) / pieces;
                for (int p = 0, c = start; p < pieces && len > 0; p++)
                {
                    int n = pieces == 1 ? len : char.IsHighSurrogate(text[c]) && c + 1 < start + len ? 2 : 1;
                    if (ft.BuildHighlightGeometry(new Point(0, 0), c, n) is { } hl)
                        words.Add(new Word(hl.Bounds.Left, hl.Bounds.Right, a + p * step, a + (p + 1) * step));
                    c += n;
                    if (c >= start + len) break;
                }
                at += word.Length;
            }
            if (words.Count == 0) words.Add(new Word(0, ft.Width, line.Start.TotalSeconds, (line.Start + line.Sung).TotalSeconds));
            if (words.Count >= 2 && words[^1].From - words[0].From > 0.6)
                paces.Add(((words[^1].X0 + words[^1].X1) - (words[0].X0 + words[0].X1)) / 2 / (words[^1].From - words[0].From));
            string key = Key(text);
            int times = heard.GetValueOrDefault(key) + 1;
            heard[key] = times;
            var small = Format(text, SmallSize);
            var it = new Item
            {
                Kind = Kind.Hero, Text = text, Look = HeroLook, Lit = tagged ? voice : Sung, Start = line.Start.TotalSeconds,
                Width = ft.Width, Baseline = ft.Baseline,
                SmallWidth = small.Width, SmallBaseline = small.Baseline, Words = [.. words],
            };
            if (line.Sub?.Trim() is { Length: > 0 } sub)
            {
                it.Sub = sub;
                it.SubBaseline = Format(sub, SubSize).Baseline;
                subs = true;
            }
            heroes.Add((it, i, times, Math.Max(words[^1].To, words[^1].From + 0.3)));
        }
        if (heroes.Count == 0) return;

        // One pace for the whole song, close to how fast its words go by when sung: the word being sung then stays near
        // one place on screen while the line flows through it. Steady, so lines in a lane keep their distance and the
        // stream reads as one; within a calm range, as it sits on a desktop all day.
        // Fast enough, too, that a line and the gap after it have flown in by the time the next one starts (for most
        // lines): slower, the lane fills up and each line comes to be sung further right than the one before.
        var flow = new List<double>();
        for (int h = 0; h + 1 < heroes.Count; h++)
        {
            double apart = heroes[h + 1].It.Start - heroes[h].It.Start;
            if (apart > 0.5 && apart < LyricsChat.LongBreak.TotalSeconds) flow.Add((heroes[h].It.Width + HeroGap) / apart);
        }
        paces.Sort();
        flow.Sort();
        double pace = paces.Count > 0 ? paces[paces.Count / 2] : 135, need = flow.Count > 0 ? flow[flow.Count * 3 / 4] : 0;
        double v = Math.Clamp(Math.Max(pace, need), 110, 180);
        // Where the singing happens: a little right of the middle (not at the edge it comes in from).
        double reach = Math.Clamp(w * 0.3, 340, 620);

        // When each line rises out of the hero's lane: as the next line starts, or once sung when a long break follows.
        for (int h = 0; h < heroes.Count; h++)
        {
            var (it, li, _, end) = heroes[h];
            var line = lines[li];
            var next = li + 1 < lines.Count ? lines[li + 1] : null;
            double rise = next == null ? end + Hold
                : next.IsBlank ? Math.Max(next.Start.TotalSeconds + 0.4, end)
                : next.Start.TotalSeconds - end > LyricsChat.LongBreak.TotalSeconds ? end + Hold
                : next.Start.TotalSeconds;
            it.Rise = Math.Max(rise, line.Start.TotalSeconds + 0.9);
        }

        // When each comes in: early enough that its words are sung around the reading place, every word well clear of
        // the right edge when lit, and a gap behind the line still in the lane ahead of it. When the lane is too full for
        // both, the gap gives way first (down to a narrow one); the line comes in no closer than that.
        for (int h = 0; h < heroes.Count; h++)
        {
            var it = heroes[h].It;
            double sum = 0, latest = double.PositiveInfinity;
            foreach (var word in it.Words)
            {
                sum += word.From - (reach + (word.X0 + word.X1) / 2) / v;
                latest = Math.Min(latest, word.From - (word.X1 + EdgeRoom) / v);
            }
            double s = Math.Min(sum / it.Words.Length, latest), roomy = s, tight = s;
            for (int j = h - 1; j >= 0; j--)
            {
                var ahead = heroes[j].It;
                if (ahead.Rise + RiseTime * 0.6 <= s) continue;
                roomy = Math.Max(roomy, ahead.S + (ahead.Width + HeroGap) / v);
                tight = Math.Max(tight, ahead.S + (ahead.Width + MinGap) / v);
            }
            s = roomy <= latest ? roomy : Math.Max(latest, tight);
            it.S = s;
            it.V = v;
            it.From = s - 0.1;
            double outBig = s + (w + it.Width + 8) / v;
            if (it.Rise >= outBig)
            {
                it.Rise = double.PositiveInfinity;
                it.To = outBig;
            }
            else it.To = s + (w + it.SmallWidth + 8) / v;
            // Its second line shows once the one before it has gone, so two never overlap.
            it.SubFrom = Math.Max(it.Start - 0.2, h > 0 ? heroes[h - 1].It.Rise + 0.05 : 0);
            _items.Add(it);
        }

        // The sung lines' lane: the one above the hero's, where they stay in order; a lane further up only if a long
        // line would come too close to the one before it.
        foreach (var (it, _, _, _) in heroes)
        {
            if (double.IsPositiveInfinity(it.Rise)) continue;
            for (int lane = 1; lane < Lanes.Length; lane++)
            {
                bool free = Free(lane, it.S, v, it.SmallWidth, it.Rise + RiseTime, it.To) && Free(lane, it.S, v, it.Width, it.Rise, it.Rise + RiseTime);
                for (int c = 1; c < lane && free; c++) free = Free(c, it.S, v, it.Width, it.Rise, it.Rise + RiseTime);
                if (!free) continue;
                it.RiseLane = lane;
                _stays[lane].Add(new Stay(it.S, v, it.Width, it.Rise, it.Rise + RiseTime));
                _stays[lane].Add(new Stay(it.S, v, it.SmallWidth, it.Rise + RiseTime, it.To));
                for (int c = 1; c < lane; c++) _stays[c].Add(new Stay(it.S, v, it.Width, it.Rise, it.Rise + RiseTime));
                break;
            }
        }

        // The crowd: a line heard before flies again in the upper lanes, two to five more times (more each time it comes
        // back), staggered, in danmaku colours, each a little bigger or smaller. The first to come in is the fastest, so
        // the copies fan out as they cross instead of catching each other up.
        foreach (var (hero, li, times, _) in heroes)
        {
            if (times < 2) continue;
            int copies = Math.Min(5, times), shade = (int)(Rand(li, 7, 1) * Palette.Length);
            int[] order = PreferLanes(li, subs);
            double enter = hero.Start + 0.1;
            for (int c = 0; c < copies; c++)
            {
                double size = CrowdSize * (0.92 + 0.2 * Rand(li, c, 2));
                double speed = v * (1.34 - 0.07 * c + 0.06 * (Rand(li, c, 3) - 0.5));
                double r = Rand(li, c, 4);
                string text = r < 0.22 ? "♪ " + hero.Text : r < 0.36 ? hero.Text + " ♥" : hero.Text;
                var look = new Look(size, Palette[(shade + c * 2) % Palette.Length], 1.0, 0.8, 3.0, 0.58, 1.2);
                var ft = Format(text, size);
                Seat(new Item { Kind = Kind.Crowd, Text = text, Look = look, Width = ft.Width, Baseline = ft.Baseline, V = speed },
                    enter, order, c, 1.4);
                enter += 0.3 + 0.16 * Rand(li, c, 5);
            }
        }

        // Instrumental parts (from a line's rising to the next line, a long while later): the stream quiets, and a few
        // notes drift by, slower than the words, gone before the singing comes back.
        var gaps = new List<(double From, double To)>();
        if (heroes[0].It.Start > 6) gaps.Add((0.2, heroes[0].It.Start));
        for (int h = 0; h < heroes.Count; h++)
        {
            var it = heroes[h].It;
            double quiet = double.IsPositiveInfinity(it.Rise) ? heroes[h].End + Hold : it.Rise;
            double next = h + 1 < heroes.Count ? heroes[h + 1].It.Start : quiet + 12;
            if (next - quiet >= 6) gaps.Add((quiet, next));
        }
        for (int g = 0; g < gaps.Count; g++)
        {
            var (a, b) = gaps[g];
            int[] order = PreferLanes(1000 + g, subs);
            int n = 0;
            for (double at = a + 0.9 + 0.8 * Rand(g, 0, 6); at < b - 2.0 && n < 4; at += 2.4 + 1.4 * Rand(g, n, 7), n++)
            {
                string text = Rand(g, n, 8) < 0.5 ? "♪" : "♫";
                double size = NoteSize * (0.9 + 0.25 * Rand(g, n, 9));
                var look = new Look(size, Palette[(int)(Rand(g, n, 10) * Palette.Length)], 1.0, 0.78, 3.0, 0.45, 0.8);
                var ft = Format(text, size);
                Seat(new Item
                {
                    Kind = Kind.Note, Text = text, Look = look, Alpha = 0.72 + 0.18 * Rand(g, n, 11), Until = b + 0.4, Width = ft.Width, Baseline = ft.Baseline,
                    V = v * (0.55 + 0.15 * Rand(g, n, 12)), Phase = Rand(g, n, 13) * Math.PI * 2,
                }, at, order, n, 0.8);
            }
        }

        // Before the first line, when there is room: the song's title, pinned in the middle of the hero's lane until the
        // singing starts or the first line, flying in, comes near it.
        if (_title.Length > 0)
        {
            string text = "♪  " + _title + (_artist.Length > 0 ? "  ·  " + _artist : "");
            var ft = Format(text, TitleSize);
            var first = heroes[0].It;
            double until = Math.Min(Math.Min(7.5, first.Start - 0.2), first.S + ((w - ft.Width) / 2 - 80) / v);
            if (until - 0.3 >= 2.2)
                _items.Add(new Item
                {
                    Kind = Kind.Title, Text = text, Look = SmallLook with { Size = TitleSize }, Width = ft.Width,
                    Baseline = ft.Baseline, From = 0.3, To = until,
                });
        }
    }

    /// <summary>Puts a crowd comment or a note in the first lane (in its order) where it overlaps nothing, coming in a
    /// little later if none is free; left out if none is free in time.</summary>
    void Seat(Item it, double enter, int[] order, int turn, double wait)
    {
        for (double late = 0; late <= wait; late += 0.25)
        {
            double s = enter + late, until = s + (_planWidth + it.Width + 8) / it.V;
            for (int o = 0; o < order.Length; o++)
            {
                int lane = order[(o + turn) % order.Length];
                if (!Free(lane, s, it.V, it.Width, s, until)) continue;
                it.S = s;
                it.Lane = lane;
                it.From = s - 0.1;
                it.To = Math.Min(until, it.Until);
                _stays[lane].Add(new Stay(s, it.V, it.Width, s, until));
                _items.Add(it);
                return;
            }
        }
    }

    /// <summary>
    /// The upper lanes in an order of the line's own, the sung lines' lane last; not that one at all when the lines
    /// carry a second line (it shows there, over the line being sung).
    /// </summary>
    static int[] PreferLanes(int seed, bool subs)
    {
        int[] lanes = [2, 3, 4];
        for (int i = lanes.Length - 1; i > 0; i--)
        {
            int j = (int)(Rand(seed, i, 14) * (i + 1));
            (lanes[i], lanes[j]) = (lanes[j], lanes[i]);
        }
        return subs ? lanes : [.. lanes, 1];
    }

    /// <summary>
    /// Whether a comment (its head at the right edge at <paramref name="s"/>, moving at <paramref name="v"/>) can be in a
    /// lane from <paramref name="from"/> to <paramref name="to"/> without coming within a gap of anything there. Both
    /// move steadily, so if one is clear of the other at both ends of the time they share, it is all along.
    /// </summary>
    bool Free(int lane, double s, double v, double width, double from, double to)
    {
        double w = _planWidth;
        foreach (var o in _stays[lane])
        {
            double a = Math.Max(from, o.In), b = Math.Min(to, o.Out);
            if (a >= b) continue;
            double ca = w - v * (a - s), cb = w - v * (b - s), oa = w - o.V * (a - o.S), ob = w - o.V * (b - o.S);
            bool behind = ca >= oa + o.Width + LaneGap && cb >= ob + o.Width + LaneGap;
            bool ahead = oa >= ca + width + LaneGap && ob >= cb + width + LaneGap;
            if (!behind && !ahead) return false;
        }
        return true;
    }

    /// <summary>A number in [0, 1) that is always the same for the same three numbers: every song plays the same way.</summary>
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

    /// <summary>A line as heard: letters and digits only, lower case, so "Em ơi!" and "em ơi" are the same line.</summary>
    static string Key(string text)
    {
        var sb = new StringBuilder(text.Length);
        foreach (char c in text.ToLowerInvariant())
            if (char.IsLetterOrDigit(c)) sb.Append(c);
            else if (char.IsWhiteSpace(c) && sb.Length > 0 && sb[^1] != ' ') sb.Append(' ');
        return sb.ToString().Trim();
    }
}
