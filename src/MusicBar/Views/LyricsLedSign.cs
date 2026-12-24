using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Text;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using MusicBar.Models;

namespace MusicBar.Views;

/// <summary>
/// The lyrics on a scrolling LED shop sign above the taskbar ("CẮT TÓC GỘI ĐẦU"): a black panel in a thin aluminium
/// frame, sixteen rows of round dots, the unlit ones faintly there. Each line is set in Be Vietnam Pro turned into dots
/// (every Vietnamese mark its own dots, a blank row clear of its letter) after a "♪"; it slides in from the right as the
/// line before slides out left, in whole dots, and stops in the middle, or keeps scrolling while it is sung when it is
/// longer than the sign, so the sung point stays two thirds across. The sung part turns amber, the rest stays red. Before
/// the first line the song's title; in a long break three notes take turns. Everything shown is worked out from the
/// playback position alone, so a seek or a pause never leaves it wrong. The dots are drawn into one bitmap at the
/// screen's pixel size from dot pictures made once (each lit dot a bright core and a soft halo), only where they changed.
/// </summary>
public sealed class LyricsLedSign : FrameworkElement, IAboveLyrics
{
    // The sign: rows and columns of dots, their pitch, and the aluminium frame round them (DIPs).
    const int Rows = 16, Cols = 288;
    const double Pitch = 2.0, Frame = 2.0;
    // A new line slides in over Slide (s) once the line before is sung, at most Ahead before it is sung itself. A break
    // longer than LyricsChat.LongBreak, or a blank line, brings the notes GapAfter after the line before is sung. A line
    // longer than the sign scrolls so its sung point (averaged over ± Smooth) stays at two thirds across; a long title
    // scrolls at TitleSpeed (dots a second). Room kept at the ends (dots).
    const double Slide = 0.7, Ahead = 1.1, GapAfter = 1.2, Smooth = 0.7, TitleSpeed = 22, NoteStep = 0.6;
    const int EndRoom = 4;

    // What a dot shows: off, the part still to sing, the part sung, a dimmer one (the artist, the resting notes).
    const byte Off = 0, Unsung = 1, Sung = 2, Dim = 3, Front = 4;
    // The columns at the sung part's edge that flare as they turn, while the line is being sung.
    const double FrontCols = 2;

    /// <summary>The sign and its frame, standing on the taskbar at the middle of the screen.</summary>
    public Size Strip => new(Cols * Pitch + 2 * Frame, Rows * Pitch + 2 * Frame);

    public bool Centered => true;

    // Set by a harness to draw at a given scale (off screen there is no monitor to ask).
    static double ScaleOverride = 0;

    SyncedLyrics? _lyrics;
    string _title = "", _artist = "";
    bool _above = true;
    LedSignColors _colors = LedSignColors.RedAmber;
    List<Scene>? _scenes;

    // The sign's dots this frame and as last drawn: a column's lit rows (bit r = row r) and what they show.
    readonly ushort[] _mask = new ushort[Cols], _shownMask = new ushort[Cols];
    readonly byte[] _ink = new byte[Cols], _shownInk = new byte[Cols];
    bool _fresh = true;
    Surface? _surface;
    bool _visible;

    public LyricsLedSign()
    {
        IsHitTestVisible = false;
        SnapsToDevicePixels = true;
    }

    // ------------------------------------------------------------------ the contract

    public bool HasLyrics => _lyrics != null;

    public void Configure(bool above, FontFamily font)
    {
        // The sign keeps its own lettering; only the side it hangs from matters.
        if (above == _above) return;
        _above = above;
        InvalidateVisual();
    }

    public void SetTrack(string title, string artist)
    {
        title = (title ?? "").Trim();
        artist = (artist ?? "").Trim();
        if (title == _title && artist == _artist) return;
        _title = title;
        _artist = artist;
        if (_lyrics != null) Build();
    }

    public void ShowLyrics(SyncedLyrics lyrics)
    {
        _lyrics = lyrics;
        Build();
    }

    public void Clear()
    {
        _lyrics = null;
        _scenes = null;
        _fresh = true;
        if (_visible)
        {
            _visible = false;
            InvalidateVisual();
        }
    }

    /// <summary>The sign's colours: red with amber for what is sung, green, or blue with white.</summary>
    public void SetOptions(LedSignColors colors)
    {
        if (colors == _colors) return;
        _colors = colors;
        _surface = null;
        _fresh = true;
    }

    public bool Covers(Point p) => _visible && new Rect(PanelOrigin(), Strip).Contains(p);

    Point PanelOrigin() => new(Math.Round((ActualWidth - Strip.Width) / 2), _above ? Math.Max(0, ActualHeight - Strip.Height) : 0);

    public void Update(TimeSpan position, bool playing, ImageSource? cover)
    {
        if (_scenes == null) return;
        Fill(position.TotalSeconds);
        // The pixels the sign covers per DIP: the screen's scale, times any scaling round it (the settings page's
        // previews), looked at now and then; a change of more than a few percent makes the bitmap again.
        if (_surface == null || ++_looks % 10 == 0) _scale = Scale() * LayoutScale();
        if (_surface is not { } s || Math.Abs(s.Target - _scale) > 0.04 * _scale || s.Colors != _colors)
        {
            _surface = s = Surface.Make(_scale, _colors, Strip);
            _fresh = true;
        }
        int from = Cols, to = -1;
        if (_fresh)
        {
            from = 0;
            to = Cols - 1;
        }
        else
            for (int c = 0; c < Cols; c++)
                if (_mask[c] != _shownMask[c] || (_mask[c] != 0 && _ink[c] != _shownInk[c]))
                {
                    if (c < from) from = c;
                    to = c;
                }
        if (to >= 0)
        {
            Array.Copy(_mask, _shownMask, Cols);
            Array.Copy(_ink, _shownInk, Cols);
            s.Draw(_shownMask, _shownInk, from, to);
        }
        bool fresh = _fresh;
        _fresh = false;
        if (!_visible || fresh)
        {
            _visible = true;
            InvalidateVisual();
        }
    }

    protected override void OnRender(DrawingContext dc)
    {
        if (!_visible || _surface == null) return;
        var o = PanelOrigin();
        dc.DrawImage(_surface.Bitmap, new Rect(o, Strip));
    }

    double _scale = 1;
    int _looks;

    double Scale()
    {
        if (ScaleOverride > 0) return ScaleOverride;
        var dpi = VisualTreeHelper.GetDpi(this);
        return dpi.PixelsPerDip > 0 ? dpi.PixelsPerDip : 1;
    }

    /// <summary>How much the sign is scaled on its way to the window (1 in its own strip, about 0.2 in a settings tile).</summary>
    double LayoutScale()
    {
        // Up the tree first (nothing made): only a scaling ancestor (a Viewbox, a zoom) needs the transform worked out.
        bool scaled = false;
        for (var v = VisualParent; v != null && !scaled; v = VisualTreeHelper.GetParent(v))
            if (v is Visual visual && VisualTreeHelper.GetTransform(visual) is { } t)
            {
                var m = t.Value;
                scaled = m.M11 != 1 || m.M22 != 1 || m.M12 != 0 || m.M21 != 0;
            }
        if (!scaled || PresentationSource.FromVisual(this)?.RootVisual is not { } root || !IsDescendantOf(root)) return 1;
        var box = TransformToAncestor(root).TransformBounds(new Rect(0, 0, 100, 100));
        return box.Width > 0 ? box.Width / 100 : 1;
    }

    protected override void OnDpiChanged(DpiScale oldDpi, DpiScale newDpi)
    {
        base.OnDpiChanged(oldDpi, newDpi);
        _surface = null;
        _fresh = true;
    }

    // ------------------------------------------------------------------ what the sign shows

    enum Kind : byte { Title, Line, Notes }

    /// <summary>One thing the sign shows: the title, a line, the notes of a break; from when it slides in.</summary>
    sealed class Scene
    {
        public required Kind Kind;
        public required double From;
        public required ushort[] Ink;
        // What each column belongs to: the title or the artist, which note.
        public byte[]? Part;
        // A line: when its singing starts and ends, and how many of its columns are sung over time.
        public double Start, End;
        public Curve? Sung;
        // Where its first column rests on the sign; or it scrolls (longer than the sign).
        public int Rest;
        public bool Scrolls;
    }

    /// <summary>
    /// The song as scenes, each sliding in after the one before: the title (or the notes) until the first line, every
    /// line once the one before is sung, the notes in a long break.
    /// </summary>
    void Build()
    {
        _fresh = true;
        _scenes = null;
        if (_lyrics is not { } lyrics) return;
        var font = DotFont.Shared;
        var scenes = new List<Scene>();
        var made = new Dictionary<string, (ushort[] Ink, List<(int From, int To)> Words)>(StringComparer.Ordinal);

        // Before the first line: the title (and the artist, dimmer) when there is one, else the notes.
        var opening = _title.Length > 0 ? TitleScene(font) : NotesScene(font, 0);
        opening.From = double.NegativeInfinity;
        scenes.Add(opening);

        // When the line before is sung, and when it may leave: once its last word has been under way a moment (a
        // held last note need not keep the next line waiting).
        double prevEnd = double.NegativeInfinity, prevDone = double.NegativeInfinity;
        bool blank = false;
        double blankAt = 0;
        foreach (var line in lyrics.Lines)
        {
            if (line.IsBlank)
            {
                if (!blank) blankAt = line.Start.TotalSeconds;
                blank = true;
                continue;
            }
            string text = line.Text.Trim();
            var tag = LyricsChat.DuetTag.Match(text);
            if (tag.Success && text.Length > tag.Length) text = text[tag.Length..].Trim();
            if (text.Length == 0) continue;

            var words = new List<(string Word, TimeSpan From, TimeSpan To)>(LyricsChat.Words(line, text));
            if (!made.TryGetValue(text, out var laid))
            {
                laid = font.Lay(words.ConvertAll(w => w.Word));
                made[text] = laid;
            }
            double start = line.Start.TotalSeconds;
            // The sung part: the "♪" as the singing starts, then each word across its columns while it is sung.
            var keys = new List<(double T, double V)> { (start - 0.001, 0), (start, laid.Words.Count > 0 ? laid.Words[0].From : laid.Ink.Length) };
            double end = start, last = start;
            for (int w = 0, k = 0; w < words.Count; w++)
            {
                if (words[w].Word.Trim().Length == 0) continue;
                if (k >= laid.Words.Count) break;
                var (c0, c1) = laid.Words[k++];
                keys.Add((words[w].From.TotalSeconds, c0));
                keys.Add((Math.Max(words[w].To.TotalSeconds, words[w].From.TotalSeconds + 0.02), c1));
                end = Math.Max(end, words[w].To.TotalSeconds);
                last = words[w].From.TotalSeconds;
            }
            keys.Add((end + 0.001, laid.Ink.Length));

            // A long break (or a blank line) since the line before: the notes come once that one is sung.
            if (scenes.Count > 1 && (blank || start - prevEnd > LyricsChat.LongBreak.TotalSeconds))
            {
                double at = Math.Max(prevEnd + GapAfter, blank ? blankAt : double.NegativeInfinity);
                if (start - Ahead - at > 2.5) scenes.Add(NotesScene(font, at));
            }
            double from = Math.Clamp(prevDone, start - Ahead, start - 0.3);
            if (scenes.Count == 1) from = Math.Max(0.05, start - Ahead);
            from = Math.Max(from, scenes[^1].From + 0.05);
            int length = laid.Ink.Length;
            scenes.Add(new Scene
            {
                Kind = Kind.Line, From = from, Ink = laid.Ink, Start = start, End = end, Sung = new Curve(keys),
                Scrolls = length > Cols - 2 * EndRoom, Rest = Math.Max(EndRoom, (Cols - length) / 2),
            });
            prevEnd = end;
            prevDone = Math.Min(end + 0.1, last + 0.6);
            blank = false;
        }
        // After the last line: the notes.
        if (scenes.Count > 1) scenes.Add(NotesScene(font, Math.Max(prevEnd + GapAfter, blank ? blankAt : double.NegativeInfinity)));
        _scenes = scenes;
    }

    Scene TitleScene(DotFont font)
    {
        var (ink, part) = font.Title(_title, _artist);
        return new Scene
        {
            Kind = Kind.Title, From = 0, Ink = ink, Part = part,
            Scrolls = ink.Length > Cols - 2 * EndRoom, Rest = Math.Max(EndRoom, (Cols - ink.Length) / 2),
        };
    }

    static Scene NotesScene(DotFont font, double from)
    {
        var (ink, part) = font.Notes();
        return new Scene { Kind = Kind.Notes, From = from, Ink = ink, Part = part, Rest = (Cols - ink.Length) / 2 };
    }

    /// <summary>The sign's columns at a moment: the scene on show, or the one sliding out and the one sliding in.</summary>
    void Fill(double t)
    {
        var scenes = _scenes!;
        int lo = 0, hi = scenes.Count - 1, k = 0;
        while (lo <= hi)
        {
            int mid = (lo + hi) / 2;
            if (scenes[mid].From <= t)
            {
                k = mid;
                lo = mid + 1;
            }
            else hi = mid - 1;
        }
        var now = scenes[k];
        double u = (t - now.From) / Slide;
        if (k == 0 || u >= 1)
        {
            Window(now, t, 0, 0, Cols);
            return;
        }
        // Old and new side by side, the pair moved left by a sign's width as it eases in, in whole dots.
        int shift = (int)Math.Round(Cols * Ease(Math.Max(0, u)));
        Window(scenes[k - 1], t, shift, 0, Cols - shift);
        Window(now, t, shift - Cols, Cols - shift, Cols);
    }

    /// <summary>The slide: under way at once but not with a jump, a long soft settle (half ease-out, half ease-in-out).</summary>
    static double Ease(double u)
    {
        double v = 1 - u;
        return 0.5 * (1 - v * v * v) + 0.5 * u * u * (3 - 2 * u);
    }

    /// <summary>A scene's columns, moved left by <paramref name="shift"/>, into the sign's columns [from, to).</summary>
    void Window(Scene s, double t, int shift, int from, int to)
    {
        int length = s.Ink.Length, at = s.Rest;
        double sung = 0, front = double.MaxValue;
        int note = 0;
        switch (s.Kind)
        {
            case Kind.Line:
                if (s.Scrolls)
                    at = (int)Math.Clamp(Math.Round(Cols * 2 / 3.0 - s.Sung!.Mean(t, Smooth)), Cols - EndRoom - length, EndRoom);
                sung = t >= s.Start ? s.Sung!.At(t) : 0;
                if (t >= s.Start && t < s.End) front = sung - FrontCols;
                break;
            case Kind.Title:
                if (s.Scrolls)
                    at = (int)Math.Clamp(EndRoom - Math.Floor(Math.Max(0, t - 1.5) * TitleSpeed), Cols - EndRoom - length, EndRoom);
                break;
            case Kind.Notes:
                // Taking turns from when they came (from the song's start when they open it).
                note = 1 + (int)(Math.Floor(Math.Max(0, t - Math.Max(0, s.From)) / NoteStep) % 3);
                break;
        }
        for (int c = from; c < to; c++)
        {
            int i = c + shift - at;
            if (i < 0 || i >= length || s.Ink[i] == 0)
            {
                _mask[c] = 0;
                _ink[c] = Off;
                continue;
            }
            _mask[c] = s.Ink[i];
            _ink[c] = s.Kind switch
            {
                Kind.Line => i >= sung ? Unsung : i >= front ? Front : Sung,
                Kind.Title => s.Part![i] == 2 ? Dim : Unsung,
                _ => s.Part![i] == note ? Sung : Dim,
            };
        }
    }

    /// <summary>A value over time through keys, straight between them, held before the first and after the last, and its mean over a window.</summary>
    sealed class Curve
    {
        readonly double[] _t, _v, _f;

        public Curve(List<(double T, double V)> keys)
        {
            int n = keys.Count;
            _t = new double[n];
            _v = new double[n];
            _f = new double[n];
            for (int i = 0; i < n; i++)
            {
                double t = keys[i].T;
                if (i > 0 && t <= _t[i - 1]) t = _t[i - 1] + 1e-4;
                _t[i] = t;
                _v[i] = Math.Max(keys[i].V, i > 0 ? _v[i - 1] : double.NegativeInfinity);
                if (i > 0) _f[i] = _f[i - 1] + (_v[i] + _v[i - 1]) / 2 * (_t[i] - _t[i - 1]);
            }
        }

        int Segment(double t)
        {
            int lo = 0, hi = _t.Length - 1, found = -1;
            while (lo <= hi)
            {
                int mid = (lo + hi) / 2;
                if (_t[mid] <= t)
                {
                    found = mid;
                    lo = mid + 1;
                }
                else hi = mid - 1;
            }
            return found;
        }

        public double At(double t)
        {
            int j = Segment(t);
            if (j < 0) return _v[0];
            if (j == _t.Length - 1) return _v[j];
            return _v[j] + (_v[j + 1] - _v[j]) * (t - _t[j]) / (_t[j + 1] - _t[j]);
        }

        double Integral(double t)
        {
            int j = Segment(t);
            if (j < 0) return _v[0] * (t - _t[0]);
            if (j == _t.Length - 1) return _f[j] + _v[j] * (t - _t[j]);
            double v = At(t);
            return _f[j] + (_v[j] + v) / 2 * (t - _t[j]);
        }

        public double Mean(double t, double h) => (Integral(t + h) - Integral(t - h)) / (2 * h);
    }

    // ------------------------------------------------------------------ the dots, drawn

    /// <summary>
    /// The sign at one scale: its bitmap, what stays (the frame, the black panel, the unlit dots) and a picture of a lit
    /// dot in each colour. Drawing copies what stays over the columns that changed and adds the lit dots there.
    /// </summary>
    sealed class Surface
    {
        public required double Scale, Target;
        public required LedSignColors Colors;
        public required int W, H, X0, Y0, X1, Y1, Radius, Reach;
        public required int[] ColX, RowY;
        public required uint[] Base;
        public required uint[][] Dots;
        public required WriteableBitmap Bitmap;
        // Shown much smaller than a screen's pixels (a settings preview): drawn here at a scale the dots work at, then
        // averaged down into the bitmap, so the dots never alias into stripes.
        public uint[]? Work;
        public (int From, int To, float[] Weights)[]? AcrossX, AcrossY;

        public static Surface Make(double target, LedSignColors colors, Size strip)
        {
            // On a screen's own scale the pitch is a whole or half pixel (100 %, 125 %, 150 %, 175 % ...): the dots are
            // set straight on the pixels. Any other size (a preview scaled to fit) is drawn larger and averaged down.
            double half = Pitch * target * 2;
            if (target >= 0.95 && Math.Abs(half - Math.Round(half)) < 0.02) return Make(target, target, colors, strip);
            var s = Make(Math.Clamp(Math.Ceiling(2 * target), 1, 4), target, colors, strip);
            int w = Math.Max(1, (int)Math.Round(strip.Width * target)), h = Math.Max(1, (int)Math.Round(strip.Height * target));
            s.Work = (uint[])s.Base.Clone();
            s.Bitmap = new WriteableBitmap(w, h, 96 * target, 96 * target, PixelFormats.Bgr32, null);
            s.AcrossX = Weights(s.W, w);
            s.AcrossY = Weights(s.H, h);
            return s;
        }

        /// <summary>For each of <paramref name="to"/> pixels, the run of the <paramref name="from"/> pixels it covers and their shares.</summary>
        static (int From, int To, float[] Weights)[] Weights(int from, int to)
        {
            var list = new (int, int, float[])[to];
            double k = (double)from / to;
            for (int i = 0; i < to; i++)
            {
                double a = i * k, b = (i + 1) * k;
                int f = (int)Math.Floor(a), t = Math.Min(from, (int)Math.Ceiling(b));
                var w = new float[t - f];
                for (int j = f; j < t; j++) w[j - f] = (float)((Math.Min(b, j + 1) - Math.Max(a, j)) / k);
                list[i] = (f, t, w);
            }
            return list;
        }

        static Surface Make(double scale, double target, LedSignColors colors, Size strip)
        {
            int w = Math.Max(1, (int)Math.Round(strip.Width * scale)), h = Math.Max(1, (int)Math.Round(strip.Height * scale));
            int aw = (int)Math.Round(Cols * Pitch * scale), ah = (int)Math.Round(Rows * Pitch * scale);
            int x0 = (w - aw) / 2, y0 = (h - ah) / 2;
            var colX = new int[Cols];
            var rowY = new int[Rows];
            for (int c = 0; c < Cols; c++) colX[c] = x0 + (int)Math.Floor((c + 0.5) * aw / Cols);
            for (int r = 0; r < Rows; r++) rowY[r] = y0 + (int)Math.Floor((r + 0.5) * ah / Rows);
            double pitch = Pitch * scale;
            var look = Look.Of(colors);
            // Far enough for the bloom to fade under one step of light (1.6 dots).
            int radius = (int)Math.Ceiling(pitch * 1.6);
            var dots = new uint[5][];
            dots[Unsung] = DotPicture(radius, pitch, look.Unsung, look.UnsungHot, 1);
            dots[Sung] = DotPicture(radius, pitch, look.Sung, look.SungHot, 1);
            dots[Dim] = DotPicture(radius, pitch, look.Unsung, look.UnsungHot, 0.4);
            dots[Front] = DotPicture(radius, pitch, Mix(look.Sung, look.SungHot, 0.35), look.SungHot, 1.06);
            var base_ = Panel(w, h, x0, y0, x0 + aw, y0 + ah, colX, rowY, pitch, look);
            var bitmap = new WriteableBitmap(w, h, 96 * scale, 96 * scale, PixelFormats.Bgr32, null);
            var s = new Surface
            {
                Scale = scale, Target = target, Colors = colors, W = w, H = h, X0 = x0, Y0 = y0, X1 = x0 + aw, Y1 = y0 + ah, Radius = radius,
                // The columns whose dots reach into a band redrawn round a changed column: both pictures' widths.
                Reach = (int)Math.Ceiling((2.0 * radius + 2) / pitch) + 1, ColX = colX, RowY = rowY, Base = base_, Dots = dots, Bitmap = bitmap,
            };
            return s;
        }

        /// <summary>The columns [from, to] drawn again: what stays copied over them, then their lit dots and their neighbours' halos.</summary>
        public unsafe void Draw(ushort[] mask, byte[] ink, int from, int to)
        {
            int bx0 = from == 0 ? 0 : Math.Max(0, ColX[from] - Radius - 1);
            int bx1 = to == Cols - 1 ? W : Math.Min(W, ColX[to] + Radius + 2);
            Bitmap.Lock();
            try
            {
                if (Work is { } work)
                {
                    fixed (uint* buf = work) Compose(buf, W, mask, ink, from, to, bx0, bx1);
                    Shrink(work, bx0, bx1);
                    return;
                }
                Compose((uint*)Bitmap.BackBuffer, Bitmap.BackBufferStride / 4, mask, ink, from, to, bx0, bx1);
                Bitmap.AddDirtyRect(new Int32Rect(bx0, 0, bx1 - bx0, H));
            }
            finally
            {
                Bitmap.Unlock();
            }
        }

        /// <summary>The band [bx0, bx1) of the drawing, averaged into the smaller bitmap shown.</summary>
        unsafe void Shrink(uint[] work, int bx0, int bx1)
        {
            var ax = AcrossX!;
            var ay = AcrossY!;
            int w = ax.Length, h = ay.Length;
            int x0 = 0, x1 = w;
            while (x0 < w && ax[x0].To <= bx0) x0++;
            while (x1 > x0 && ax[x1 - 1].From >= bx1) x1--;
            uint* dst = (uint*)Bitmap.BackBuffer;
            int stride = Bitmap.BackBufferStride / 4;
            for (int y = 0; y < h; y++)
            {
                var (fy, ty, wy) = ay[y];
                for (int x = x0; x < x1; x++)
                {
                    var (fx, tx, wx) = ax[x];
                    float a = 0, r = 0, g = 0, b = 0;
                    for (int sy = fy; sy < ty; sy++)
                    {
                        float ky = wy[sy - fy];
                        int row = sy * W;
                        for (int sx = fx; sx < tx; sx++)
                        {
                            float k = ky * wx[sx - fx];
                            uint p = work[row + sx];
                            a += k * (p >> 24);
                            r += k * ((p >> 16) & 255);
                            g += k * ((p >> 8) & 255);
                            b += k * (p & 255);
                        }
                    }
                    dst[y * stride + x] = (uint)Math.Min(255, a + 0.5f) << 24 | (uint)Math.Min(255, r + 0.5f) << 16 | (uint)Math.Min(255, g + 0.5f) << 8 | (uint)Math.Min(255, b + 0.5f);
                }
            }
            if (x1 > x0) Bitmap.AddDirtyRect(new Int32Rect(x0, 0, x1 - x0, h));
        }

        /// <summary>The band [bx0, bx1) drawn again: what stays copied over it, then the lit dots of the columns reaching into it.</summary>
        unsafe void Compose(uint* buf, int stride, ushort[] mask, byte[] ink, int from, int to, int bx0, int bx1)
        {
            for (int y = 0; y < H; y++)
            {
                uint* row = buf + y * stride;
                int b = y * W;
                for (int x = bx0; x < bx1; x++) row[x] = Base[b + x];
            }
            int cx0 = Math.Max(bx0, X0), cx1 = Math.Min(bx1, X1);
            int size = 2 * Radius + 1;
            for (int c = Math.Max(0, from - Reach); c <= Math.Min(Cols - 1, to + Reach); c++)
            {
                ushort m = mask[c];
                if (m == 0) continue;
                var dot = Dots[ink[c]];
                int left = ColX[c] - Radius;
                int sx0 = Math.Max(0, cx0 - left), sx1 = Math.Min(size, cx1 - left);
                if (sx0 >= sx1) continue;
                for (int r = 0; r < Rows; r++)
                {
                    if ((m & (1 << r)) == 0) continue;
                    int top = RowY[r] - Radius;
                    int sy0 = Math.Max(0, Y0 - top), sy1 = Math.Min(size, Y1 - top);
                    for (int sy = sy0; sy < sy1; sy++)
                    {
                        uint* row = buf + (top + sy) * stride + left;
                        int si = sy * size;
                        for (int sx = sx0; sx < sx1; sx++)
                        {
                            uint add = dot[si + sx];
                            if (add != 0) row[sx] = Add(row[sx], add);
                        }
                    }
                }
            }
        }

        /// <summary>Four bytes added each with saturation (the halos of neighbours add up, never wrap).</summary>
        static uint Add(uint a, uint b)
        {
            const uint high = 0x80808080;
            uint t0 = (a ^ b) & high, t1 = a & b & high;
            a &= ~high;
            b &= ~high;
            a += b;
            t1 |= t0 & a;
            t1 = (t1 << 1) - (t1 >> 7);
            return (a ^ t0) | t1;
        }
    }

    /// <summary>
    /// The sign's colours: the lit dots still to sing and sung, each with the hotter colour at its middle (the same hue
    /// run toward yellow-white, as an LED looks when it is bright), and the unlit dots.
    /// </summary>
    readonly record struct Look(Color Unsung, Color UnsungHot, Color Sung, Color SungHot, Color Unlit)
    {
        static readonly Color Amber = Color.FromRgb(0xFF, 0xC2, 0x3A), AmberHot = Color.FromRgb(0xFF, 0xEC, 0xB4);

        public static Look Of(LedSignColors colors) => colors switch
        {
            LedSignColors.Green => new(Color.FromRgb(0x2E, 0xE0, 0x6A), Color.FromRgb(0xB8, 0xFF, 0xC4), Amber, AmberHot, Color.FromRgb(0x09, 0x1C, 0x0F)),
            LedSignColors.BlueWhite => new(Color.FromRgb(0x2F, 0x8C, 0xFF), Color.FromRgb(0xA8, 0xD4, 0xFF), Color.FromRgb(0xEC, 0xF2, 0xFF), Colors.White, Color.FromRgb(0x0A, 0x13, 0x24)),
            _ => new(Color.FromRgb(0xFF, 0x3B, 0x30), Color.FromRgb(0xFF, 0x98, 0x62), Amber, AmberHot, Color.FromRgb(0x2E, 0x0B, 0x09)),
        };
    }

    static Color Mix(Color a, Color b, double k) =>
        Color.FromRgb((byte)(a.R + (b.R - a.R) * k), (byte)(a.G + (b.G - a.G) * k), (byte)(a.B + (b.B - a.B) * k));

    /// <summary>
    /// A lit dot as added light, centred on a pixel: a round core, hot at its middle, and a soft halo reaching into the
    /// gaps round it (where the halos of lit neighbours add up into a glow along the strokes).
    /// </summary>
    static uint[] DotPicture(int radius, double pitch, Color c, Color hot, double bright)
    {
        int size = 2 * radius + 1;
        var px = new uint[size * size];
        double core = Math.Max(0.62, 0.33 * pitch);
        // At 100 % the gaps are a single pixel: a lighter halo there keeps the dots apart.
        double halo = Math.Clamp(0.18 + (pitch - 2) * 0.09, 0.18, 0.32), bloom = 0.075;
        const int n = 5;
        for (int y = 0; y < size; y++)
            for (int x = 0; x < size; x++)
            {
                double r = 0, g = 0, b = 0;
                for (int sy = 0; sy < n; sy++)
                    for (int sx = 0; sx < n; sx++)
                    {
                        double dx = x - radius + (sx + 0.5) / n - 0.5, dy = y - radius + (sy + 0.5) / n - 0.5;
                        double d = Math.Sqrt(dx * dx + dy * dy);
                        if (d <= core)
                        {
                            double heat = Math.Pow(1 - d / core, 1.3) * 0.85;
                            r += c.R + (hot.R - c.R) * heat;
                            g += c.G + (hot.G - c.G) * heat;
                            b += c.B + (hot.B - c.B) * heat;
                            continue;
                        }
                        // Light spilling round the lens: a halo close in, a wide faint bloom.
                        double a = halo * Math.Exp(-Math.Pow(d / (0.5 * pitch), 2)) + bloom * Math.Exp(-Math.Pow(d / (1.15 * pitch), 2));
                        r += a * c.R;
                        g += a * c.G * 0.9;
                        b += a * c.B * 0.9;
                    }
                double k = bright / (n * n);
                px[y * size + x] = Pack(r * k, g * k, b * k, 0);
            }
        return px;
    }

    static uint Pack(double r, double g, double b, double a) =>
        (uint)Math.Clamp(Math.Round(a), 0, 255) << 24 | (uint)Math.Clamp(Math.Round(r), 0, 255) << 16
        | (uint)Math.Clamp(Math.Round(g), 0, 255) << 8 | (uint)Math.Clamp(Math.Round(b), 0, 255);

    /// <summary>
    /// What stays: the aluminium frame, an extrusion with mitred corners lit from above (its outer edge catching the
    /// light along the top and darker toward the taskbar, a dark lip where it meets the panel), the black panel, and
    /// every dot unlit: a dim lens of the sign's colour. All of it opaque, so the bitmap is drawn as a plain copy.
    /// </summary>
    static uint[] Panel(int w, int h, int x0, int y0, int x1, int y1, int[] colX, int[] rowY, double pitch, Look look)
    {
        var px = new uint[w * h];
        const int n = 3;
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                if (x >= x0 && x < x1 && y >= y0 && y < y1)
                {
                    double k = 12 - 5 * (y - y0 + 0.5) / (y1 - y0);
                    px[y * w + x] = Pack(k, k, k * 1.08, 255);
                    continue;
                }
                double r = 0, g = 0, b = 0, a = 0;
                for (int sy = 0; sy < n; sy++)
                    for (int sx = 0; sx < n; sx++)
                    {
                        double fx = x + (sx + 0.5) / n, fy = y + (sy + 0.5) / n;
                        // The side nearest (the corners split on the diagonal, as a mitre does), and how deep into the
                        // frame from its outer edge (0) to the panel (1).
                        double t = 2, light = 0;
                        if (fy < y0 && fy / y0 < t) (t, light) = (fy / y0, 1.0);
                        if (fy >= y1 && (h - fy) / (h - y1) < t) (t, light) = ((h - fy) / (h - y1), 0.30);
                        if (fx < x0 && fx / x0 < t) (t, light) = (fx / x0, 0.72);
                        if (fx >= x1 && (w - fx) / (w - x1) < t) (t, light) = ((w - fx) / (w - x1), 0.6);
                        double face = 90 + 70 * light;
                        double v = t < 0.38 ? face + 22 * (light - 0.5) : t < 0.74 ? face - 14 : face * 0.36;
                        r += v * 0.97;
                        g += v * 0.985;
                        b += v;
                        a++;
                    }
                if (a == 0) continue;
                const double k2 = 1.0 / (n * n);
                px[y * w + x] = Pack(r * k2, g * k2, b * k2, 255 * a * k2);
            }
        // The unlit dots, each a dim lens.
        double r0 = Math.Max(0.55, 0.3 * pitch);
        int reach = (int)Math.Ceiling(r0) + 1, size = 2 * reach + 1;
        var lens = new double[size * size];
        for (int y = 0; y < size; y++)
            for (int x = 0; x < size; x++)
                for (int sy = 0; sy < n; sy++)
                    for (int sx = 0; sx < n; sx++)
                    {
                        double dx = x - reach + (sx + 0.5) / n - 0.5, dy = y - reach + (sy + 0.5) / n - 0.5;
                        if (dx * dx + dy * dy <= r0 * r0) lens[y * size + x] += 1.0 / (n * n);
                    }
        var u = look.Unlit;
        foreach (int cx in colX)
            foreach (int cy in rowY)
                for (int y = 0; y < size; y++)
                    for (int x = 0; x < size; x++)
                    {
                        double cover = lens[y * size + x];
                        int X = cx - reach + x, Y = cy - reach + y;
                        if (cover <= 0 || X < x0 || X >= x1 || Y < y0 || Y >= y1) continue;
                        uint p = px[Y * w + X];
                        double br = (p >> 16) & 255, bg = (p >> 8) & 255, bb = p & 255;
                        px[Y * w + X] = Pack(br + (u.R - br) * cover, bg + (u.G - bg) * cover, bb + (u.B - bb) * cover, 255);
                    }
        return px;
    }

    // ------------------------------------------------------------------ the lettering

    /// <summary>
    /// Be Vietnam Pro turned into a 16-row dot font, letter by letter, made once and shared by every sign. Each letter's
    /// outline is fitted to the rows (x-height six dots, capitals and ascenders eight, descenders two) and filled by area at
    /// whichever horizontal phase gives the crispest dots (a thin part that fell apart, such as the horn of ơ, joined
    /// again); its strokes are then doubled across, as sign lettering is. At this size a font's own accents come out as
    /// two or three dots that no longer say which mark they are (a tilde reads as a macron, a circumflex as two dots), so
    /// the Vietnamese marks are set as a sign writer sets them: a small dot pattern for each (acute, grave, hook, tilde,
    /// circumflex, breve, the dot below, the dot of i), centred where the font puts that mark and placed as low as it goes
    /// with one blank row between it and the letter or the mark under it. So ẫ, ổ, Ẫ and ữ read as separate dots, never
    /// one blob. Marks of other languages come from the font's outlines, set apart the same way.
    /// </summary>
    sealed class DotFont
    {
        public static readonly DotFont Shared = new();

        // Rows from the top: letters stand on the baseline (rows 8-13 the x-height, 6-13 capitals), rows 14-15 hold
        // descenders and the dot below; marks above.
        const int Baseline = 14, XRows = 6, CapRows = 8, DescRows = 2;
        // Be Vietnam Pro's x-height, cap height and descender (em).
        const double XHeight = 0.53, CapHeight = 0.74, Descent = 0.21;
        // Dots per em across (x-height six rows), and the blank columns a space and between letters.
        const double Across = XRows / XHeight;
        const int SpaceCols = 2, LetterGap = 1;
        const double Threshold = 0.45, LowThreshold = 0.3, MarkThreshold = 0.40;

        static readonly FontFamily Family = new(new Uri("pack://application:,,,/MusicBar;component/"),
            "./Assets/Fonts/#Be Vietnam Pro, Segoe UI, Microsoft YaHei UI, Yu Gothic UI, Malgun Gothic, Segoe UI Symbol");
        static readonly Typeface Regular = new(Family, FontStyles.Normal, FontWeights.Normal, FontStretches.Normal);

        readonly Dictionary<string, ushort[]> _made = new(StringComparer.Ordinal);

        /// <summary>A line laid out: its columns (after a "♪"), and each word's first and last column.</summary>
        public (ushort[] Ink, List<(int From, int To)> Words) Lay(List<string> words)
        {
            var cols = new List<ushort>(256);
            Append(cols, Note);
            cols.Add(0);
            var spans = new List<(int, int)>();
            foreach (var word in words)
            {
                string w = word.Trim();
                if (w.Length == 0) continue;
                Space(cols);
                int from = cols.Count;
                AppendText(cols, w);
                spans.Add((from, cols.Count));
            }
            return (cols.ToArray(), spans);
        }

        /// <summary>The title, and after a dot the artist (marked 2, drawn dimmer).</summary>
        public (ushort[] Ink, byte[] Part) Title(string title, string artist)
        {
            var cols = new List<ushort>(256);
            var part = new List<byte>(256);
            Append(cols, Note);
            cols.Add(0);
            Space(cols);
            AppendText(cols, title);
            while (part.Count < cols.Count) part.Add(1);
            if (artist.Length > 0)
            {
                Space(cols);
                Append(cols, Separator);
                Space(cols);
                AppendText(cols, artist);
            }
            while (part.Count < cols.Count) part.Add(2);
            return (cols.ToArray(), part.ToArray());
        }

        /// <summary>Three notes, each marked with its number.</summary>
        public (ushort[] Ink, byte[] Part) Notes()
        {
            var cols = new List<ushort>();
            var part = new List<byte>();
            for (int i = 1; i <= 3; i++)
            {
                if (i > 1)
                    for (int k = 0; k < 7; k++)
                    {
                        cols.Add(0);
                        part.Add(0);
                    }
                foreach (var c in Note)
                {
                    cols.Add(c);
                    part.Add((byte)i);
                }
            }
            return (cols.ToArray(), part.ToArray());
        }

        static void Space(List<ushort> cols)
        {
            for (int i = 0; i < SpaceCols + LetterGap; i++) cols.Add(0);
        }

        static void Append(List<ushort> cols, ushort[] glyph) => cols.AddRange(glyph);

        void AppendText(List<ushort> cols, string text)
        {
            var e = StringInfo.GetTextElementEnumerator(text.Normalize(NormalizationForm.FormC));
            bool first = true;
            while (e.MoveNext())
            {
                string g = e.GetTextElement();
                if (string.IsNullOrWhiteSpace(g))
                {
                    Space(cols);
                    first = true;
                    continue;
                }
                var glyph = Get(g);
                if (glyph.Length == 0) continue;
                if (!first)
                    for (int i = 0; i < LetterGap; i++) cols.Add(0);
                cols.AddRange(glyph);
                first = false;
            }
        }

        /// <summary>The eighth note before each line, drawn dot by dot.</summary>
        static readonly ushort[] Note = Bitmap(
        [
            "...##....",
            "...###...",
            "...####..",
            "...##.##.",
            "...##..##",
            "...##...#",
            "...##..#.",
            "...##....",
            ".####....",
            "#####....",
            ".###.....",
        ], 3);

        /// <summary>The dot between the title and the artist, square in the middle of the x-height.</summary>
        static readonly ushort[] Separator = Bitmap(["##", "##"], 10);

        static ushort[] Bitmap(string[] rows, int top)
        {
            int w = rows[0].Length;
            var cols = new ushort[w];
            for (int r = 0; r < rows.Length; r++)
                for (int c = 0; c < w; c++)
                    if (rows[r][c] == '#') cols[c] |= (ushort)(1 << (top + r));
            return cols;
        }

        /// <summary>A letter (grapheme) as dot columns, trimmed of empty columns.</summary>
        public ushort[] Get(string g)
        {
            if (_made.TryGetValue(g, out var have)) return have;
            ushort[] made;
            try
            {
                // The small punctuation as a sign writer sets it: square dots, a comma with a tail (from the font they
                // come out as one low dot, too like the dot under ạ).
                made = g switch
                {
                    "." => Bitmap(["##", "##"], 12),
                    "," => Bitmap(["##", "##", ".#", "#."], 12),
                    ":" => Bitmap(["##", "##", "..", "..", "##", "##"], 8),
                    ";" => Bitmap(["##", "##", "..", "..", "##", "##", ".#", "#."], 8),
                    _ => Make(g),
                };
            }
            catch (Exception)
            {
                made = [];
            }
            _made[g] = made;
            return made;
        }

        /// <summary>An outline figure of a letter, in em (y up), with its bounds.</summary>
        sealed class Figure
        {
            public required List<Point> Points;
            public double MinX, MaxX, MinY, MaxY;
        }

        ushort[] Make(string g)
        {
            var ft = new FormattedText(g, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, Regular, 1000, Brushes.White, 1.0);
            var flat = ft.BuildGeometry(new Point(0, -ft.Baseline)).GetFlattenedPathGeometry(1.5, ToleranceType.Absolute);
            var figures = new List<Figure>();
            foreach (var fig in flat.Figures)
            {
                var pts = new List<Point> { Em(fig.StartPoint) };
                foreach (var seg in fig.Segments)
                    switch (seg)
                    {
                        case LineSegment l:
                            pts.Add(Em(l.Point));
                            break;
                        case PolyLineSegment pl:
                            foreach (var p in pl.Points) pts.Add(Em(p));
                            break;
                    }
                if (pts.Count < 3) continue;
                var f = new Figure { Points = pts, MinX = double.MaxValue, MaxX = double.MinValue, MinY = double.MaxValue, MaxY = double.MinValue };
                foreach (var p in pts)
                {
                    f.MinX = Math.Min(f.MinX, p.X);
                    f.MaxX = Math.Max(f.MaxX, p.X);
                    f.MinY = Math.Min(f.MinY, p.Y);
                    f.MaxY = Math.Max(f.MaxY, p.Y);
                }
                figures.Add(f);
            }
            if (figures.Count == 0) return [];
            string parts = g.Normalize(NormalizationForm.FormD);
            char first = parts[0];
            if (Tall(first)) return Trim(Whole(figures));

            // The letter's body: the figures reaching into the x-height (or the capitals' height), and whatever touches them.
            double top = char.IsUpper(first) || char.IsDigit(first) ? CapHeight : XHeight;
            var body = new List<Figure>();
            var marks = new List<Figure>();
            foreach (var f in figures) (f.MinY <= top - 0.03 && f.MaxY >= 0.02 ? body : marks).Add(f);
            if (body.Count == 0)
            {
                body.AddRange(marks);
                marks.Clear();
            }
            for (bool grew = true; grew;)
            {
                grew = false;
                for (int i = marks.Count - 1; i >= 0; i--)
                {
                    var m = marks[i];
                    // The dot under ỵ dips into the tail of the y: still a mark.
                    if (m.MaxY < 0.05 && parts.Contains('̣')) continue;
                    // Inside the letter's own height (the bar of đ), not a mark resting on its top (ừ, whose grave
                    // dips just below the horn).
                    foreach (var b in body)
                        if (m.MinX < b.MaxX + 0.01 && m.MaxX > b.MinX - 0.01 && Math.Min(m.MaxY, b.MaxY) - Math.Max(m.MinY, b.MinY) > 0.5 * (m.MaxY - m.MinY))
                        {
                            body.Add(m);
                            marks.RemoveAt(i);
                            grew = true;
                            break;
                        }
                }
            }

            // The body fitted to the rows and filled at its crispest phase across, its strokes doubled.
            int width = (int)Math.Ceiling(figures.Max(f => f.MaxX) * Across) + 2 * Pad;
            double bestScore = double.MaxValue, phase = 0;
            float[]? cover = null;
            var bodyEdges = Edges(body, Fit, 0);
            for (int k = 0; k < 8; k++)
            {
                var cov = Raster(bodyEdges, Pad + k / 8.0, width);
                double score = Fuzz(cov);
                if (score < bestScore)
                {
                    bestScore = score;
                    phase = Pad + k / 8.0;
                    cover = cov;
                }
            }
            var thin = Threshold1(cover!, width);
            if (char.IsLetter(first)) Bridge(thin, cover!, width);
            var cols = Bolden(thin);
            if (first is 'đ' or 'Đ') Bar(cols, first == 'Đ');

            // The marks: which ones from the letter's parts, where across from the font's own.
            var aboveFigs = marks.Where(m => m.MaxY >= 0.05).OrderBy(m => m.MinY).ToList();
            var belowFigs = marks.Where(m => m.MaxY < 0.05).ToList();
            Mark? vowel = null, tone = null, under = null;
            bool known = true;
            foreach (char m in parts.AsSpan(1))
                switch (m)
                {
                    case '̂': vowel = Hat; break;
                    case '̆': vowel = Cup; break;
                    case '̀': tone = Grave; break;
                    case '́': tone = Acute; break;
                    case '̃': tone = Tilde; break;
                    case '̉': tone = Hook; break;
                    case '̣': under = Dot; break;
                    case '̛': break; // the horn of ơ, ư: part of the letter's outline
                    default: known = false; break;
                }
            if (!known)
            {
                // Marks of other languages: from the font's outlines, each set clear of the letter.
                foreach (var m in aboveFigs) Place(cols, m, phase, width, false);
                foreach (var m in belowFigs) Place(cols, m, phase, width, true);
                return Trim(cols);
            }
            if (vowel == null && tone == null && aboveFigs.Count > 0 && first is 'i' or 'j') tone = Dot; // the dot of i and j
            double bodyMid = (body.Min(f => f.MinX) + body.Max(f => f.MaxX)) / 2;
            double aboveMid = aboveFigs.Count == 0 ? bodyMid
                : vowel != null ? (aboveFigs[0].MinX + aboveFigs[0].MaxX) / 2
                : (aboveFigs.Min(f => f.MinX) + aboveFigs.Max(f => f.MaxX)) / 2;
            double belowMid = belowFigs.Count == 0 ? bodyMid : (belowFigs.Min(f => f.MinX) + belowFigs.Max(f => f.MaxX)) / 2;
            bool stacked = vowel != null && tone != null;
            if (vowel != null) Set(cols, vowel, aboveMid * Across + phase, false, null);
            if (tone != null) Set(cols, tone, aboveMid * Across + phase, false, stacked && tone == Hook ? HookLow : null);
            if (under != null) Set(cols, under, belowMid * Across + phase, true, null);
            return Trim(cols);
        }

        // Room left and right of a letter while it is made (a mark may reach past a narrow letter).
        const int Pad = 4;

        /// <summary>
        /// The bar of đ and Đ, set by hand: the font's is thinner than a row and falls out, and đ must never read as d.
        /// On đ it crosses the stem near its top (the stem one row taller, a blank row over the bowl); on Đ it crosses
        /// the stem at mid height, two dots out to the left.
        /// </summary>
        static void Bar(ushort[] cols, bool capital)
        {
            // The stem: the outermost column lit down most of the letter's height (right on đ, left on Đ).
            int stem = -1;
            for (int c = 0; c < cols.Length; c++)
            {
                int lit = 0;
                for (int r = Baseline - XRows - 2; r < Baseline; r++)
                    if ((cols[c] & (1 << r)) != 0) lit++;
                if (lit < 7) continue;
                if (capital)
                {
                    stem = c;
                    break;
                }
                stem = c - 1;
            }
            if (stem < 2 || stem + 3 >= cols.Length) return;
            int top = Baseline - CapRows;
            if (capital)
            {
                int row = top + 3;
                for (int c = stem - 2; c <= stem + 3; c++)
                    if (c < stem || c > stem + 1) cols[c] = (ushort)(cols[c] & ~(7 << (row - 1)) | (1 << row));
            }
            else
            {
                // Clear what the font's bar left above the bowl, raise the stem a row, cross it one row below its top.
                for (int c = stem - 3; c <= stem + 2; c++)
                    if (c < stem || c > stem + 1) cols[c] = (ushort)(cols[c] & ~(7 << (top - 1)));
                cols[stem] |= (ushort)(1 << (top - 1));
                cols[stem + 1] |= (ushort)(1 << (top - 1));
                for (int c = stem - 2; c <= stem + 2; c++) cols[c] |= (ushort)(1 << top);
            }
        }

        /// <summary>Whether a mark set at (c0, top) would have no lit dot next to any of its own, side or corner.</summary>
        static bool Clear(ushort[] cols, Mark mark, int c0, int top)
        {
            for (int c = 0; c < mark.Cols.Length; c++)
                for (int r = 0; r < mark.Height; r++)
                {
                    if ((mark.Cols[c] & (1 << r)) == 0) continue;
                    for (int dc = -1; dc <= 1; dc++)
                    {
                        int cc = c0 + c + dc;
                        if (cc < 0 || cc >= cols.Length) continue;
                        if ((cols[cc] & (7 << Math.Max(0, top + r - 1)) & 0xFFFF) != 0) return false;
                    }
                }
            return true;
        }

        /// <summary>A mark as dots: its columns (bit r = row r from the mark's top) and its height in rows.</summary>
        sealed record Mark(ushort[] Cols, int Height);

        static Mark Pattern(params string[] rows)
        {
            var cols = new ushort[rows[0].Length];
            for (int r = 0; r < rows.Length; r++)
                for (int c = 0; c < cols.Length; c++)
                    if (rows[r][c] == '#') cols[c] |= (ushort)(1 << r);
            return new Mark(cols, rows.Length);
        }

        // The Vietnamese marks as a sign writer sets them: two rows each (the hook three, or two where marks stack).
        static readonly Mark Acute = Pattern(".##", "##.");
        static readonly Mark Grave = Pattern("##.", ".##");
        static readonly Mark Hook = Pattern("###.", "..##", ".##.");
        static readonly Mark HookLow = Pattern("###", ".##");
        static readonly Mark Tilde = Pattern(".##..#", "#..##.");
        static readonly Mark Hat = Pattern(".##.", "#..#");
        static readonly Mark Cup = Pattern("#..#", ".##.");
        static readonly Mark Dot = Pattern("##");

        /// <summary>
        /// A mark set on the letter, centred on <paramref name="mid"/> (columns): above it with one blank row between the
        /// mark and the highest dot beneath (or below it, with a blank row under the lowest). Where it would leave the
        /// sign, its shorter form, then as near as it fits.
        /// </summary>
        static void Set(ushort[] cols, Mark mark, double mid, bool below, Mark? tight)
        {
            int w = mark.Cols.Length;
            int c0 = Math.Clamp((int)Math.Round(mid - w / 2.0), 0, cols.Length - w);
            int Edge(int from)
            {
                int edge = below ? -1 : Rows;
                for (int c = Math.Max(0, from - 1); c <= Math.Min(cols.Length - 1, from + w); c++)
                    for (int r = 0; r < Rows; r++)
                        if ((cols[c] & (1 << r)) != 0)
                            edge = below ? Math.Max(edge, r) : Math.Min(edge, r);
                return edge;
            }
            int edge = Edge(c0);
            int top;
            if (below)
            {
                if (edge < 0) edge = Baseline - 1;
                // Under a descender (ỵ) there is no room: on the bottom row beside it, clear of it, a few columns along.
                if (edge + 1 + mark.Height >= Rows)
                    foreach (int step in (ReadOnlySpan<int>)[1, 2, 3, 4, -1, -2, -3, -4])
                    {
                        int at = c0 + step;
                        if (at < 0 || at > cols.Length - w || !Clear(cols, mark, at, Rows - mark.Height)) continue;
                        c0 = at;
                        edge = Rows - mark.Height - 2;
                        break;
                    }
                top = Math.Min(edge + 2, Rows - mark.Height);
            }
            else
            {
                if (edge == Rows) edge = Baseline - XRows;
                top = edge - 1 - mark.Height;
                if (top < 0 && tight != null)
                {
                    Set(cols, tight, mid, below, null);
                    return;
                }
                top = Math.Max(0, top);
            }
            for (int c = 0; c < w; c++) cols[c0 + c] |= (ushort)(mark.Cols[c] << top);
        }

        static Point Em(Point p) => new(p.X / 1000, -p.Y / 1000);

        /// <summary>A height (em above the baseline) as rows from the top: x-height, capitals and descenders on whole rows.</summary>
        static double Fit(double y)
        {
            double above;
            if (y <= 0) above = y / Descent * DescRows;
            else if (y <= XHeight) above = y / XHeight * XRows;
            else if (y <= CapHeight) above = XRows + (y - XHeight) / (CapHeight - XHeight) * (CapRows - XRows);
            else above = CapRows + (y - CapHeight) * Across;
            return Baseline - above;
        }

        static bool Tall(char c) => c is >= 'ᄀ' and <= 'ᇿ' or >= '⺀' and <= '鿿' or >= '가' and <= '힯' or >= '豈' and <= '﫿' or >= '＀' and <= '￯';

        /// <summary>A Chinese, Japanese or Korean character: the whole em on the rows, thin strokes, no marks to set.</summary>
        static ushort[] Whole(List<Figure> figures)
        {
            const double across = 14.5;
            int width = (int)Math.Ceiling(figures.Max(f => f.MaxX) * across) + 2 * Pad;
            var edges = new List<(double, double, double, double)>();
            foreach (var f in figures)
                for (int i = 0; i < f.Points.Count; i++)
                {
                    var a = f.Points[i];
                    var b = f.Points[(i + 1) % f.Points.Count];
                    edges.Add((a.X * across, 13.4 - a.Y * across, b.X * across, 13.4 - b.Y * across));
                }
            float[]? best = null;
            double bestScore = double.MaxValue;
            for (int k = 0; k < 8; k++)
            {
                var cov = Raster(edges, Pad + k / 8.0, width);
                double s = Fuzz(cov);
                if (s < bestScore)
                {
                    bestScore = s;
                    best = cov;
                }
            }
            return Threshold1(best!, width);
        }

        static List<(double X0, double Y0, double X1, double Y1)> Edges(List<Figure> figures, Func<double, double> fit, double lift)
        {
            var edges = new List<(double, double, double, double)>();
            foreach (var f in figures)
                for (int i = 0; i < f.Points.Count; i++)
                {
                    var a = f.Points[i];
                    var b = f.Points[(i + 1) % f.Points.Count];
                    edges.Add((a.X * Across, fit(a.Y) + lift, b.X * Across, fit(b.Y) + lift));
                }
            return edges;
        }

        /// <summary>
        /// A mark set on the letter: tried at heights a sixteenth of a dot apart, kept where it is crispest and sits with
        /// exactly one blank row between it and the letter (or the mark) under it, never touching, never off the sign.
        /// </summary>
        static void Place(ushort[] cols, Figure mark, double phase, int width, bool below)
        {
            // At its own size (not fitted): marks keep their shapes.
            int c0 = Math.Max(0, (int)Math.Floor(mark.MinX * Across + phase) - 1), c1 = Math.Min(width - 1, (int)Math.Ceiling(mark.MaxX * Across + phase) + 1);
            // What is under (or over) the mark now.
            int edge = below ? -1 : Rows;
            for (int c = c0; c <= c1; c++)
                for (int r = 0; r < Rows; r++)
                    if ((cols[c] & (1 << r)) != 0)
                    {
                        if (below) edge = Math.Max(edge, r);
                        else edge = Math.Min(edge, r);
                    }
            if (!below && edge == Rows) edge = Baseline;
            if (below && edge < 0) edge = Baseline - 1;
            double height = (mark.MaxY - mark.MinY) * Across;
            ushort[]? best = null;
            double bestScore = double.MaxValue;
            var list = new List<Figure> { mark };
            for (int k = -40; k <= 40; k++)
            {
                // The mark's lowest point (above) or highest (below) at this height, in rows from the top.
                double at = below ? edge + 1.5 + k / 16.0 : edge - 1.0 + k / 16.0;
                double lift = below ? at - (-mark.MaxY * Across) : at - (-mark.MinY * Across);
                var edges = Edges(list, y => -y * Across, lift);
                if (!below && at - height < -0.3) continue;
                if (below && at + height > Rows + 0.3) continue;
                var cov = Raster(edges, phase, width);
                var dots = Bolden(Threshold1(cov, width, MarkThreshold, MarkThreshold));
                int lowest = -1, highest = Rows, lit = 0;
                bool touch = false;
                for (int c = 0; c < width; c++)
                {
                    if (dots[c] == 0) continue;
                    for (int r = 0; r < Rows; r++)
                    {
                        if ((dots[c] & (1 << r)) == 0) continue;
                        lit++;
                        lowest = Math.Max(lowest, r);
                        highest = Math.Min(highest, r);
                        for (int dc = -1; dc <= 1 && !touch; dc++)
                        {
                            int cc = c + dc;
                            if (cc < 0 || cc >= width) continue;
                            for (int dr = -1; dr <= 1; dr++)
                            {
                                int rr = r + dr;
                                if (rr >= 0 && rr < Rows && (cols[cc] & (1 << rr)) != 0) touch = true;
                            }
                        }
                    }
                }
                if (lit == 0 || touch) continue;
                int gap = below ? highest - edge - 1 : edge - lowest - 1;
                double score = Math.Abs(gap - 1) * 3 + Fuzz(cov) * 0.6 + Math.Abs(k) * 0.004;
                if (score < bestScore)
                {
                    bestScore = score;
                    best = dots;
                }
            }
            if (best == null) return;
            for (int c = 0; c < width; c++) cols[c] |= best[c];
        }

        /// <summary>
        /// A letter is one piece (its marks come later): where a thin part fell apart in the dots (the horn of ơ, the tail
        /// of y), the dot between the pieces that the outline covers most is lit to join them again.
        /// </summary>
        static void Bridge(ushort[] cols, float[] cov, int width)
        {
            for (int pass = 0; pass < 6; pass++)
            {
                var group = new int[width * Rows];
                int groups = 0, biggest = 0, biggestSize = 0;
                var stack = new Stack<int>();
                for (int i = 0; i < width * Rows; i++)
                {
                    int c0 = i % width, r0 = i / width;
                    if ((cols[c0] & (1 << r0)) == 0 || group[i] != 0) continue;
                    groups++;
                    int size = 0;
                    group[i] = groups;
                    stack.Push(i);
                    while (stack.Count > 0)
                    {
                        int j = stack.Pop();
                        size++;
                        int c = j % width, r = j / width;
                        for (int dc = -1; dc <= 1; dc++)
                            for (int dr = -1; dr <= 1; dr++)
                            {
                                int cc = c + dc, rr = r + dr;
                                if (cc < 0 || cc >= width || rr < 0 || rr >= Rows || (cols[cc] & (1 << rr)) == 0 || group[rr * width + cc] != 0) continue;
                                group[rr * width + cc] = groups;
                                stack.Push(rr * width + cc);
                            }
                    }
                    if (size > biggestSize)
                    {
                        biggestSize = size;
                        biggest = groups;
                    }
                }
                if (groups <= 1) return;
                // The unlit dot touching the biggest piece and another one, covered most.
                int best = -1;
                float bestCover = 0.05f;
                for (int c = 0; c < width; c++)
                    for (int r = 0; r < Rows; r++)
                    {
                        if ((cols[c] & (1 << r)) != 0) continue;
                        bool main = false, other = false;
                        for (int dc = -1; dc <= 1; dc++)
                            for (int dr = -1; dr <= 1; dr++)
                            {
                                int cc = c + dc, rr = r + dr;
                                if (cc < 0 || cc >= width || rr < 0 || rr >= Rows) continue;
                                int g = group[rr * width + cc];
                                if (g == 0) continue;
                                if (g == biggest) main = true;
                                else other = true;
                            }
                        if (main && other && cov[r * width + c] > bestCover)
                        {
                            bestCover = cov[r * width + c];
                            best = r * width + c;
                        }
                    }
                if (best < 0) return;
                cols[best % width] |= (ushort)(1 << (best / width));
            }
        }

        /// <summary>How unsure the dots are: the coverage that is neither clearly in nor clearly out.</summary>
        static double Fuzz(float[] cov)
        {
            double s = 0;
            foreach (var c in cov) s += Math.Min(c, 1 - Math.Min(1, c));
            return s;
        }

        /// <summary>Dots lit where covered enough; the descenders' two rows, squeezed thin, need less.</summary>
        static ushort[] Threshold1(float[] cov, int width, double threshold = Threshold, double low = LowThreshold)
        {
            var cols = new ushort[width];
            for (int r = 0; r < Rows; r++)
                for (int c = 0; c < width; c++)
                    if (cov[r * width + c] >= (r >= Baseline ? low : threshold)) cols[c] |= (ushort)(1 << r);
            return cols;
        }

        /// <summary>Strokes doubled across: each dot also lights the one to its right.</summary>
        static ushort[] Bolden(ushort[] cols)
        {
            var bold = new ushort[cols.Length];
            for (int c = 0; c < cols.Length; c++) bold[c] = (ushort)(cols[c] | (c > 0 ? cols[c - 1] : 0));
            return bold;
        }

        static ushort[] Trim(ushort[] cols)
        {
            int a = 0, b = cols.Length;
            while (a < b && cols[a] == 0) a++;
            while (b > a && cols[b - 1] == 0) b--;
            return cols[a..b];
        }

        /// <summary>Each dot's share covered by the outline (nonzero winding), the outline moved right by <paramref name="dx"/>.</summary>
        static float[] Raster(List<(double X0, double Y0, double X1, double Y1)> edges, double dx, int width)
        {
            const int ss = 8;
            var cov = new float[width * Rows];
            Span<double> xs = stackalloc double[64];
            Span<int> winds = stackalloc int[64];
            for (int k = 0; k < Rows * ss; k++)
            {
                double y = (k + 0.5) / ss;
                int n = 0;
                foreach (var (x0, y0, x1, y1) in edges)
                {
                    if (y0 == y1) continue;
                    if ((y >= y0 && y < y1) || (y >= y1 && y < y0))
                    {
                        if (n == xs.Length) break;
                        xs[n] = x0 + (y - y0) * (x1 - x0) / (y1 - y0) + dx;
                        winds[n] = y1 > y0 ? 1 : -1;
                        n++;
                    }
                }
                if (n < 2) continue;
                // Insertion sort: a handful of crossings.
                for (int i = 1; i < n; i++)
                {
                    double x = xs[i];
                    int w = winds[i], j = i - 1;
                    while (j >= 0 && xs[j] > x)
                    {
                        xs[j + 1] = xs[j];
                        winds[j + 1] = winds[j];
                        j--;
                    }
                    xs[j + 1] = x;
                    winds[j + 1] = w;
                }
                int wind = 0, row = k / ss;
                for (int i = 0; i < n - 1; i++)
                {
                    wind += winds[i];
                    if (wind == 0) continue;
                    double a = Math.Max(0, xs[i]), b = Math.Min(width, xs[i + 1]);
                    for (int c = (int)Math.Floor(a); c < width && c < b; c++)
                    {
                        double o = Math.Min(b, c + 1) - Math.Max(a, c);
                        if (o > 0) cov[row * width + c] += (float)(o / ss);
                    }
                }
            }
            return cov;
        }
    }
}
