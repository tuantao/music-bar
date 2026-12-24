using System;
using System.Collections.Generic;
using System.Globalization;
using System.Text;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using MusicBar.Models;

namespace MusicBar.Views;

/// <summary>
/// The lyrics on a vinyl record rising half out of the taskbar: the lines written one after another round its rim,
/// turning with it, and a tonearm whose stylus reads them. The record is turned so that the word being sung passes
/// under the stylus as it is sung: what has passed is lit, what is still to come waits dim. Its speed is the singing
/// pace averaged over a second, so it never jerks; the tape between two lines is as long as the pause between them, so
/// a break in the song is empty grooves turning by. Paused, the platter runs down and the arm lifts; played, it spins
/// up and locks back onto the song. The centre label is the song's cover (or a printed label) with its title and artist.
/// Everything is worked out from the playback position each frame; only the platter's run-down and spin-up, and the
/// arm's lift, carry from frame to frame. What stays still is made once per size and scale (the record as one gradient
/// fill, the lamp's streak and the arm as bitmaps, the letters as flattened outlines); each frame only turns the label
/// and the lyrics (one transform) and the light on them (another).
/// </summary>
public sealed class LyricsVinyl : FrameworkElement, IAboveLyrics
{
    // The record, in DIPs from its centre: its edge, the label, the run-out, where the stylus rests (just outside the
    // lyrics) and the lyrics' outer edge (the tallest accent).
    const double R = 168, LabelR = 56, RunOutR = LabelR + 14, NeedleR = R - 3.2, BandOuter = R - 8.5;
    // Room beside the record and above it (the arm, the shadows).
    const double Room = 12, Headroom = 44;
    const double LyricSize = 15, SubSize = 11, IntroSize = 10, LabelSize = 7.2;
    // Lyrics are drawn in pieces of at most this angle (radians), only those on the visible half.
    const double PieceMax = 0.5;
    // The record turns at the sung pace averaged over ± Smooth (s), so a held word or a quick run barely changes its
    // speed; the light follows the words themselves (± Exact). The platter's run-down once paused (s), and how fast
    // it locks back onto the song once playing (1/s).
    const double Smooth = 1.1, Exact = 0.1, CoastTime = 0.42, CatchUp = 3.4;
    // Tape between two lines, and between two parts of the song (a blank line or a long break), at the least.
    const double MinGap = 34, PartGap = 70;

    /// <summary>The half record, the arm above its right shoulder, and their shadows; over the player.</summary>
    public Size Strip => new(2 * (R + Room), R + Headroom);

    public bool Centered => false;

    // Read through this so a harness can run the motion on a clock of its own.
    static Func<long> Clock = () => Environment.TickCount64;

    // Set by a harness to draw the cached bitmaps at a given scale (off screen there is no monitor to ask).
    static double ScaleOverride = 0;

    static readonly Uri Assets = new("pack://application:,,,/MusicBar;component/");
    static readonly FontFamily LabelFamily = new(Assets, "./Assets/Fonts/#Be Vietnam Pro, Segoe UI");
    static readonly FontFamily SymbolFamily = new("Segoe UI Symbol, Segoe UI");

    // The light on the lyrics: lit warm white just behind the stylus, fading back the further a line has gone; the
    // lines to come dim and cool. Defined along x in the record's frame, turned each frame so its edge sits at the
    // song's position (_light).
    static readonly Color Lit = Color.FromRgb(0xFF, 0xF5, 0xEA), Waiting = Color.FromRgb(0xE4, 0xE9, 0xF2);
    static readonly Color Coral = Color.FromRgb(0xFF, 0x8A, 0x80);

    readonly RotateTransform _spin = new(), _light = new();
    readonly LinearGradientBrush _ink, _subInk, _introInk;
    readonly DrawingGroup _armDown = new(), _armUp = new();

    SyncedLyrics? _lyrics;
    string _title = "", _artist = "";
    FontFamily _font = new("Segoe UI");
    bool _above = true;
    ImageSource? _cover;
    Tape? _tape;

    // Motion: the record runs this far ahead of the song (DIP along the lyrics' circle) and changes that at this
    // rate; while paused, its own coasting speed. The arm's lift, 0 down to 1 up.
    double _ahead, _aheadRate, _coast, _lift, _lastSpeed, _lastTurn, _lastRecord;
    double _lastPos;
    bool _primed, _wasPlaying;
    long _lastTick;

    // What is drawn: the lyric pieces on the visible half, and the bitmaps made for the current size and scale.
    readonly List<Piece> _shown = [];
    readonly List<Piece> _want = [];
    Statics? _statics;
    BitmapSource? _label;
    Geometry? _labelInk, _labelInk2;
    Brush? _labelBrush, _labelBrush2;
    bool _labelDirty = true;

    public LyricsVinyl()
    {
        IsHitTestVisible = false;
        ClipToBounds = true;
        _ink = Light(Lit, Waiting, 1.0);
        _subInk = Light(Lit, Waiting, 0.74);
        _introInk = Light(Coral, Color.FromRgb(0xFF, 0xB4, 0xAC), 1.0);
        _ink.Transform = _subInk.Transform = _introInk.Transform = _light;
        _armDown.Opacity = 1;
        _armUp.Opacity = 0;
    }

    static LinearGradientBrush Light(Color lit, Color waiting, double k)
    {
        // Offsets along x from -R (far behind, 9 o'clock) to +R (far ahead, 3 o'clock); the edge is the song's point.
        static double At(double x) => (x + R) / (2 * R);
        var b = new LinearGradientBrush { MappingMode = BrushMappingMode.Absolute, StartPoint = new Point(-R, 0), EndPoint = new Point(R, 0) };
        b.GradientStops.Add(new GradientStop(WithAlpha(lit, 0.42 * k), At(-R)));
        b.GradientStops.Add(new GradientStop(WithAlpha(lit, 0.60 * k), At(-0.62 * R)));
        b.GradientStops.Add(new GradientStop(WithAlpha(lit, 0.90 * k), At(-0.24 * R)));
        b.GradientStops.Add(new GradientStop(WithAlpha(lit, 1.00 * k), At(-1.6)));
        b.GradientStops.Add(new GradientStop(WithAlpha(waiting, 0.50 * k), At(1.6)));
        b.GradientStops.Add(new GradientStop(WithAlpha(waiting, 0.42 * k), At(0.55 * R)));
        b.GradientStops.Add(new GradientStop(WithAlpha(waiting, 0.32 * k), At(R)));
        return b;
    }

    static Color WithAlpha(Color c, double a) => Color.FromArgb((byte)Math.Round(Math.Clamp(a, 0, 1) * 255), c.R, c.G, c.B);

    // ------------------------------------------------------------------ the contract

    public bool HasLyrics => _lyrics != null;

    public void Configure(bool above, FontFamily font)
    {
        bool changed = above != _above || font.Source != _font.Source || !Equals(font.BaseUri, _font.BaseUri);
        _above = above;
        _font = font;
        if (!changed) return;
        _statics = null;
        _labelDirty = true;
        _stale = true;
        InvalidateVisual();
    }

    public void SetTrack(string title, string artist)
    {
        title = (title ?? "").Trim();
        artist = (artist ?? "").Trim();
        if (title == _title && artist == _artist) return;
        _title = title;
        _artist = artist;
        _labelDirty = true;
        // The title runs in on the rim too: laid out again at the next frame (the lyrics usually follow at once).
        _stale = true;
        InvalidateVisual();
    }

    public void ShowLyrics(SyncedLyrics lyrics)
    {
        _lyrics = lyrics;
        Build();
    }

    // The song's layout no longer fits the font, the taskbar's side or the title: made again at the next frame.
    bool _stale;

    (FontFamily Family, bool Heavy, Face Main, Face Sub, Face Intro, Face Dot)? _faces;

    public void Clear()
    {
        _lyrics = null;
        _tape = null;
        Settle(false);
        Reset();
    }

    void Reset()
    {
        _primed = false;
        _ahead = _aheadRate = _coast = _lastSpeed = 0;
        _shown.Clear();
        InvalidateVisual();
    }

    public bool Covers(Point p)
    {
        if (_lyrics == null || _tape == null || ActualWidth <= 0) return false;
        var c = Centre;
        double dx = p.X - c.X, dy = p.Y - c.Y;
        bool onSide = _above ? dy <= 1 : dy >= -1;
        if (onSide && dx * dx + dy * dy <= (R + 2) * (R + 2)) return true;
        var arm = ArmPoints();
        if (Near(p, arm.Pivot, 14)) return true;
        return DistanceToSegment(p, arm.Back, arm.Tip) <= 7;
    }

    static bool Near(Point a, Point b, double r) => (a - b).LengthSquared <= r * r;

    static double DistanceToSegment(Point p, Point a, Point b)
    {
        var ab = b - a;
        double t = Math.Clamp(Vector.Multiply(p - a, ab) / Math.Max(1e-9, ab.LengthSquared), 0, 1);
        return (p - (a + ab * t)).Length;
    }

    public void Update(TimeSpan position, bool playing, ImageSource? cover)
    {
        if (!ReferenceEquals(cover, _cover))
        {
            _cover = cover;
            _labelDirty = true;
            InvalidateVisual();
        }
        _playing = playing;
        Step(position.TotalSeconds, playing);
    }

    // Paused, the app draws a few frames a second: while the platter runs down and the arm lifts (about a second),
    // the record moves itself on every display frame instead, then lets go.
    bool _playing, _hooked;

    void Settle(bool moving)
    {
        moving &= IsVisible;
        if (moving == _hooked) return;
        _hooked = moving;
        if (moving) CompositionTarget.Rendering += OnDisplayFrame;
        else CompositionTarget.Rendering -= OnDisplayFrame;
    }

    void OnDisplayFrame(object? sender, EventArgs e)
    {
        if (_playing || _lyrics == null) Settle(false);
        else Step(_lastPos, false);
    }

    // ------------------------------------------------------------------ motion

    /// <summary>One frame: where the song is on the record, where the record is, and the light on the lyrics.</summary>
    void Step(double pos, bool playing)
    {
        long now = Clock();
        double dt = _lastTick == 0 ? 1.0 / 60 : Math.Clamp((now - _lastTick) / 1000.0, 0, 0.25);
        _lastTick = now;
        if (_stale && _lyrics != null) Build();
        if (_tape is not { } tape) return;

        // The song's point on the tape (the light's edge), and where the record turns it to (the stylus).
        double song = tape.Time.At(pos, Exact), turn = tape.Time.At(pos, Smooth), speed = tape.Time.Speed(pos, Smooth);
        // A seek (or the first frame): the record is simply there.
        double expected = _wasPlaying ? dt : 0;
        bool seek = !_primed || pos - _lastPos < -0.4 || pos - _lastPos > expected + 1.5 || (!playing && !_wasPlaying && Math.Abs(pos - _lastPos) > 0.25);
        if (seek)
        {
            _ahead = 0;
            _aheadRate = 0;
            _coast = 0;
            _lift = playing ? 0 : 1;
            _primed = true;
        }
        else
        {
            // Anything else that moves the song's point without a seek (a player correcting its clock, a stalled
            // frame) is taken up by the record smoothly: it stays where it was and catches up, never steps back.
            if (playing == _wasPlaying)
            {
                double jump = turn - (_lastTurn + (playing ? _lastSpeed * dt : 0));
                if (Math.Abs(jump) > 0.5) _ahead -= jump;
            }
            if (playing)
            {
                // Played again: the platter starts from its own speed (at rest, or still running down) and spins up
                // until it has caught the song: a critically damped approach, which never overshoots.
                // (On the frame it starts the song has not moved yet: the approach begins with the next one.)
                double step = _wasPlaying ? dt : 0;
                if (!_wasPlaying) _aheadRate = _coast - speed;
                double k = CatchUp, ex = Math.Exp(-k * step), c = _aheadRate + k * _ahead;
                _ahead = (_ahead + c * step) * ex;
                _aheadRate = (_aheadRate - k * c * step) * ex;
                if (speed + _aheadRate < 0) _aheadRate = -speed;
                if (Math.Abs(_ahead) < 0.02 && Math.Abs(_aheadRate) < 0.05) _ahead = _aheadRate = 0;
                _coast = 0;
            }
            else
            {
                // Paused: the song stands still and the platter runs down from the speed it had.
                if (_wasPlaying) _coast = Math.Max(0, _lastSpeed + _aheadRate);
                double ex = Math.Exp(-dt / CoastTime);
                _ahead += _coast * CoastTime * (1 - ex);
                _coast *= ex;
                if (_coast < 2) _coast = 0; // the last of it too slow to see
                _aheadRate = 0;
            }
        }
        _lastTurn = turn;
        _lastPos = pos;
        _wasPlaying = playing;
        if (playing) _lastSpeed = speed;

        double target = playing ? 0 : 1;
        _lift += (target - _lift) * (1 - Math.Exp(-dt * (playing ? 9 : 6)));
        if (Math.Abs(_lift - target) < 0.004) _lift = target;
        _armDown.Opacity = 1 - _lift;
        _armUp.Opacity = _lift;
        // Only the shadows that show are drawn: the drawing is made again when that changes.
        int lifted = _lift <= 0 ? 0 : _lift >= 1 ? 1 : 2;
        if (lifted != _liftDrawn) InvalidateVisual();
        Settle(!playing && (_coast > 0 || lifted == 2));

        // The record turns backwards only at a seek.
        double record = turn + _ahead;
        if (!seek && record < _lastRecord)
        {
            _ahead = _lastRecord - turn;
            record = _lastRecord;
            if (speed + _aheadRate < 0) _aheadRate = -speed;
        }
        _lastRecord = record;
        double sign = _above ? 1 : -1;
        _spin.Angle = Degrees(-sign * record / tape.Ref);
        _light.Angle = Degrees(sign * song / tape.Ref);
        Choose(tape, record);
    }

    static double Degrees(double radians)
    {
        double d = radians * 180 / Math.PI % 360;
        return d < 0 ? d + 360 : d;
    }

    /// <summary>The pieces of lyrics on the visible half of the record (and a little past it); redrawn when they change.</summary>
    void Choose(Tape tape, double record)
    {
        double reach = tape.Ref * (Math.PI / 2 + 0.16) + 12;
        _want.Clear();
        var pieces = tape.Pieces;
        int i = tape.FirstEnding(record - reach);
        for (; i < pieces.Count; i++)
        {
            var p = pieces[i];
            if (p.From > record + reach) break;
            if (p.To < record - reach) continue;
            p.Shape ??= p.Make();
            _want.Add(p);
        }
        // Ready the next piece to come into view ahead of time, one a frame, so no frame pays for several.
        for (; i < pieces.Count; i++)
        {
            if (pieces[i].From > record + reach + 400) break;
            if (pieces[i].Shape != null) continue;
            pieces[i].Shape = pieces[i].Make();
            break;
        }
        bool same = _want.Count == _shown.Count;
        for (int k = 0; same && k < _want.Count; k++) same = ReferenceEquals(_want[k], _shown[k]);
        if (same) return;
        _shown.Clear();
        _shown.AddRange(_want);
        InvalidateVisual();
    }

    // ------------------------------------------------------------------ the tape: the lyrics round the rim, and time

    /// <summary>A piece of lyrics on the record: where it lies along the lyrics' circle, and its letters (made when first needed).</summary>
    sealed class Piece
    {
        public required double From, To;
        public required Brush Ink;
        public required Func<Geometry> Make;
        public Geometry? Shape;
    }

    sealed class Tape
    {
        public required double Ref;           // the radius the tape is measured at (DIP along it = DIP of lyrics)
        public required List<Piece> Pieces;   // in order along the tape
        public required Timeline Time;
        public required double[] Ends;        // running maximum of the pieces' ends, to find the first one in view

        public int FirstEnding(double at)
        {
            int lo = 0, hi = Ends.Length - 1, found = Ends.Length;
            while (lo <= hi)
            {
                int mid = (lo + hi) / 2;
                if (Ends[mid] >= at)
                {
                    found = mid;
                    hi = mid - 1;
                }
                else lo = mid + 1;
            }
            return found;
        }
    }

    /// <summary>
    /// Where the song is on the tape at a time: through the start of every word (the sung point crosses each word as
    /// it is sung), straight on before the first line and after the last, then averaged over ± <see cref="Smooth"/>
    /// with a triangle so the speed changes gently: exact, from the curve's second integral.
    /// </summary>
    sealed class Timeline
    {
        readonly double[] _t, _s, _m, _f1, _f2;
        readonly double _lead, _tail;

        public Timeline(List<(double T, double S)> keys, double cruise)
        {
            if (keys.Count == 0) keys = [(0, 0)];
            int n = keys.Count;
            _t = new double[n];
            _s = new double[n];
            _m = new double[n];
            _f1 = new double[n];
            _f2 = new double[n];
            for (int i = 0; i < n; i++) (_t[i], _s[i]) = keys[i];
            for (int i = 0; i + 1 < n; i++) _m[i] = (_s[i + 1] - _s[i]) / (_t[i + 1] - _t[i]);
            _m[n - 1] = cruise;
            for (int i = 0; i + 1 < n; i++)
            {
                double d = _t[i + 1] - _t[i];
                _f1[i + 1] = _f1[i] + _s[i] * d + _m[i] * d * d / 2;
                _f2[i + 1] = _f2[i] + _f1[i] * d + _s[i] * d * d / 2 + _m[i] * d * d * d / 6;
            }
            _lead = cruise;
            _tail = cruise;
        }

        // The curve's first and second integrals from its first key.
        void Integrals(double t, out double f1, out double f2)
        {
            int j = Segment(t);
            double s, m, a1, a2, tau;
            if (j < 0)
            {
                s = _s[0];
                m = _lead;
                a1 = a2 = 0;
                tau = t - _t[0];
            }
            else
            {
                s = _s[j];
                m = j == _t.Length - 1 ? _tail : _m[j];
                a1 = _f1[j];
                a2 = _f2[j];
                tau = t - _t[j];
            }
            f1 = a1 + s * tau + m * tau * tau / 2;
            f2 = a2 + a1 * tau + s * tau * tau / 2 + m * tau * tau * tau / 6;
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

        /// <summary>The point on the tape at a time, averaged over ± h seconds (the record: a long h; the light: a short one).</summary>
        public double At(double t, double h)
        {
            Integrals(t - h, out _, out double a);
            Integrals(t, out _, out double b);
            Integrals(t + h, out _, out double c);
            return (a - 2 * b + c) / (h * h);
        }

        public double Speed(double t, double h)
        {
            Integrals(t - h, out double a, out _);
            Integrals(t, out double b, out _);
            Integrals(t + h, out double c, out _);
            return (a - 2 * b + c) / (h * h);
        }
    }

    /// <summary>A typeface at a size: each letter's outline (baseline at 0) and advance, made once.</summary>
    sealed class Face
    {
        readonly Dictionary<string, Glyph> _glyphs = new(StringComparer.Ordinal);
        readonly Typeface _type;
        readonly double _size, _track;
        public readonly double Ascent, Descent, XHeight;

        public Face(FontFamily family, FontWeight weight, double size, double trackEm)
        {
            _type = new Typeface(family, FontStyles.Normal, weight, FontStretches.Normal);
            _size = size;
            _track = trackEm * size;
            Ascent = -Math.Min(Extent("ẪỖỮẤẰĐ").Top, Extent("ẫỗữấằđ").Top);
            Descent = Math.Max(0, Extent("gjpqyỵ").Bottom);
            XHeight = -Extent("xvwz").Top;
        }

        Rect Extent(string s)
        {
            var g = Shape(s);
            return g.Bounds.IsEmpty ? new Rect(0, -_size * 0.7, 1, _size * 0.9) : g.Bounds;
        }

        FormattedText Text(string s) => new(s, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, _type, _size, Brushes.White, 1.0);

        Geometry Shape(string s)
        {
            var ft = Text(s);
            return ft.BuildGeometry(new Point(0, -ft.Baseline));
        }

        /// <summary>A letter's advance now (laying out a song needs only that); its outline when first drawn.</summary>
        public Glyph Get(string g)
        {
            if (_glyphs.TryGetValue(g, out var have)) return have;
            double width = Text(g).WidthIncludingTrailingWhitespace;
            var glyph = new Glyph(this, g, width, width + _track);
            _glyphs[g] = glyph;
            return glyph;
        }

        public PathGeometry? Outline(string g)
        {
            var ft = Text(g);
            // Flattened once: the software renderer draws straight edges faster than curves.
            var outline = ft.BuildGeometry(new Point(0, -ft.Baseline)).GetFlattenedPathGeometry(0.03, ToleranceType.Absolute);
            outline.Freeze();
            return outline.Figures.Count > 0 ? outline : null;
        }
    }

    sealed class Glyph(Face face, string text, double width, double advance)
    {
        PathGeometry? _outline;
        bool _made;

        public double Width => width;
        public double Advance => advance;

        public PathGeometry? Outline
        {
            get
            {
                if (_made) return _outline;
                _made = true;
                return _outline = face.Outline(text);
            }
        }
    }

    /// <summary>A run of text laid out flat: each letter (grapheme cluster) and the middle of its advance.</summary>
    sealed class Run
    {
        public readonly List<(Glyph G, double Mid)> Letters = [];
        public readonly List<int> WordStarts = [];
        public double Width;

        public void Add(Face face, string text, bool wordStart)
        {
            text = text.Normalize(NormalizationForm.FormC);
            var e = StringInfo.GetTextElementEnumerator(text);
            bool first = true;
            while (e.MoveNext())
            {
                var g = face.Get(e.GetTextElement());
                if (first && wordStart) WordStarts.Add(Letters.Count);
                first = false;
                Letters.Add((g, Width + g.Advance / 2));
                Width += g.Advance;
            }
        }
    }

    /// <summary>The radii a face runs at on the record: its baseline, and where its letters are spaced (mid x-height).</summary>
    readonly record struct Ring(double Base, double Space)
    {
        public static Ring For(Face f, double outer, bool above) => above
            ? new Ring(outer - f.Ascent, outer - f.Ascent + f.XHeight / 2)
            : new Ring(outer - f.Descent, outer - f.Descent - f.XHeight / 2);
    }

    /// <summary>The song laid round the rim: every line, its words' times, the gaps, the title before the first line.</summary>
    void Build()
    {
        _primed = false;
        _stale = false;
        _shown.Clear();
        _tape = null;
        if (_lyrics is not { } lyrics) return;

        // The letters are kept from song to song while the font stays the same. Drawn as outlines they get no
        // hinting, so at 100 % and 125 % a semibold reads as a regular weight does on a sharper screen.
        var family = LyricFamily(_font);
        bool heavy = Scale() < 1.5;
        if (_faces is not { } faces || faces.Heavy != heavy || !ReferenceEquals(faces.Family, family) && faces.Family.Source != family.Source)
        {
            var weight = heavy ? FontWeights.SemiBold : FontWeights.Normal;
            _faces = faces = (family, heavy, new Face(family, weight, LyricSize, 0.02), new Face(family, weight, SubSize, 0.02),
                new Face(LabelFamily, FontWeights.Bold, IntroSize, 0.16), new Face(SymbolFamily, FontWeights.Normal, LyricSize * 0.8, 0));
        }
        var (_, _, main, sub, intro, dot) = faces;
        var mainRing = Ring.For(main, BandOuter, _above);
        double inner = BandOuter - main.Ascent - main.Descent;
        var subRing = Ring.For(sub, inner - 3, _above);
        var introRing = Ring.For(intro, BandOuter - 1.5, _above);
        double rRef = mainRing.Space;
        int sign = _above ? 1 : -1;

        // Each line laid out word by word, with when each word is sung.
        var laid = new List<(LyricLine Line, Run Main, Run? Sub, List<(double At, double X)> Words, double End, bool Part)>();
        bool part = false;
        foreach (var line in lyrics.Lines)
        {
            if (line.IsBlank)
            {
                part = laid.Count > 0;
                continue;
            }
            string text = line.Text.Trim();
            var tag = LyricsChat.DuetTag.Match(text);
            if (tag.Success && text.Length > tag.Length) text = text[tag.Length..].Trim();
            if (text.Length == 0) continue;
            var run = new Run();
            var words = new List<(double, double)>();
            double end = line.Start.TotalSeconds;
            var pieces = new List<(string Word, TimeSpan From, TimeSpan To)>(LyricsChat.Words(line, text));
            for (int w = 0; w < pieces.Count; w++)
            {
                string word = pieces[w].Word;
                if (w == 0) word = word.TrimStart();
                if (w == pieces.Count - 1) word = word.TrimEnd();
                if (word.Length == 0) continue;
                words.Add((pieces[w].From.TotalSeconds, run.Width));
                run.Add(main, word, true);
                end = Math.Max(end, pieces[w].To.TotalSeconds);
            }
            if (words.Count == 0) continue;
            Run? subRun = null;
            if (line.Sub is { Length: > 0 } s && s.Trim().Length > 0)
            {
                subRun = new Run();
                subRun.Add(sub, s.Trim(), true);
            }
            laid.Add((line, run, subRun, words, end, part));
            part = false;
        }

        // The record's cruising speed: the pace lines are usually sung at.
        var paces = new List<double>();
        foreach (var l in laid)
        {
            double span = l.End - l.Words[0].At;
            if (span > 0.3) paces.Add(l.Main.Width / span);
        }
        paces.Sort();
        double cruise = paces.Count > 0 ? Math.Clamp(paces[paces.Count / 2], 30, 110) : 55;

        var pieceList = new List<Piece>();
        var keys = new List<(double T, double S)>();
        void Key(double t, double s)
        {
            if (keys.Count > 0)
            {
                var (lt, ls) = keys[^1];
                if (t <= lt + 0.02) t = lt + 0.02;
                if (s < ls) s = ls;
            }
            keys.Add((t, s));
        }

        double at = 0, prevEnd = double.NaN, prevTail = 0;
        foreach (var (line, run, subRun, words, end, isPart) in laid)
        {
            double start = words[0].At;
            if (!double.IsNaN(prevEnd))
            {
                double pause = Math.Max(0, start - prevEnd);
                bool longBreak = isPart || pause > LyricsChat.LongBreak.TotalSeconds;
                double gap = Math.Max(longBreak ? PartGap : MinGap, pause * cruise - (at - prevTail));
                double from = at;
                at += gap;
                // A dot between lines, a note between parts, in the middle of the gap.
                string mark = longBreak ? "♪" : "•";
                double mid = (from + at) / 2;
                var g = dot.Get(mark);
                var markRun = new Run();
                markRun.Add(dot, mark, false);
                pieceList.Add(Text(markRun, 0, 1, mid - g.Advance / 2 * rRef / mainRing.Space, mainRing, rRef, sign, _ink));
            }
            double lineStart = at;
            foreach (var (t, x) in words) Key(t, lineStart + x);
            Key(end, lineStart + run.Width);
            AddPieces(pieceList, run, lineStart, mainRing, rRef, sign, _ink);
            double span = run.Width;
            if (subRun != null)
            {
                AddPieces(pieceList, subRun, lineStart, subRing, rRef, sign, _subInk);
                span = Math.Max(span, subRun.Width * rRef / subRing.Space);
            }
            prevTail = lineStart + run.Width;
            at = lineStart + span;
            prevEnd = end;
        }

        var time = new Timeline(keys, cruise);

        // The title and artist run in before the first line, so the record opens with them under the stylus.
        if (_title.Length > 0)
        {
            var head = new Run();
            head.Add(intro, _title.ToUpperInvariant(), true);
            Run? by = null;
            if (_artist.Length > 0)
            {
                by = new Run();
                by.Add(intro, _artist.ToUpperInvariant(), true);
            }
            double scale = rRef / introRing.Space, sep = 22;
            double width = head.Width * scale + (by != null ? sep + by.Width * scale : 0);
            double first = laid.Count > 0 ? keys[0].S : time.At(0, Smooth) + 200;
            double begin = Math.Min(time.At(0, Smooth) - 6, first - 50 - width);
            AddPieces(pieceList, head, begin, introRing, rRef, sign, _introInk);
            if (by != null) AddPieces(pieceList, by, begin + head.Width * scale + sep, introRing, rRef, sign, _ink);
        }

        pieceList.Sort((a, b) => a.From.CompareTo(b.From));
        var ends = new double[pieceList.Count];
        double most = double.NegativeInfinity;
        for (int i = 0; i < pieceList.Count; i++) ends[i] = most = Math.Max(most, pieceList[i].To);
        _tape = new Tape { Ref = rRef, Pieces = pieceList, Time = time, Ends = ends };
        InvalidateVisual();
    }

    /// <summary>The user's lyrics font, unless it is a joined script, which falls apart letter by letter round a curve.</summary>
    static FontFamily LyricFamily(FontFamily font)
    {
        string name = font.Source ?? "";
        return name.Contains("Dancing Script", StringComparison.OrdinalIgnoreCase) || name.Contains("Pacifico", StringComparison.OrdinalIgnoreCase)
            ? LabelFamily
            : font;
    }

    /// <summary>A run cut into pieces of at most <see cref="PieceMax"/> at word starts, each made when first needed.</summary>
    static void AddPieces(List<Piece> into, Run run, double start, Ring ring, double rRef, int sign, Brush ink)
    {
        if (run.Letters.Count == 0) return;
        int from = 0;
        double fromX = 0;
        foreach (int ws in run.WordStarts)
        {
            if (ws <= from) continue;
            double x = run.Letters[ws].Mid - run.Letters[ws].G.Advance / 2;
            if ((x - fromX) / ring.Space < PieceMax) continue;
            // Long enough: the piece ends before this word.
            into.Add(Text(run, from, ws, start, ring, rRef, sign, ink, fromX, x));
            from = ws;
            fromX = x;
        }
        into.Add(Text(run, from, run.Letters.Count, start, ring, rRef, sign, ink, fromX, run.Width));
    }

    static Piece Text(Run run, int from, int to, double start, Ring ring, double rRef, int sign, Brush ink, double fromX = 0, double toX = double.NaN)
    {
        if (double.IsNaN(toX)) toX = run.Width;
        double scale = rRef / ring.Space;
        return new Piece
        {
            From = start + fromX * scale,
            To = start + toX * scale,
            Ink = ink,
            Make = () => Bend(run, from, to, start / rRef, ring, sign),
        };
    }

    /// <summary>The letters of a run round the circle, each upright on it (tops outward above the taskbar, inward below it).</summary>
    static Geometry Bend(Run run, int from, int to, double startAngle, Ring ring, int sign)
    {
        var geo = new StreamGeometry { FillRule = FillRule.Nonzero };
        using (var ctx = geo.Open())
            for (int i = from; i < to; i++)
            {
                var (g, mid) = run.Letters[i];
                if (g.Outline == null) continue;
                double theta = startAngle + mid / ring.Space;
                var mx = g.Outline.Transform is { } own && !own.Value.IsIdentity ? own.Value : Matrix.Identity;
                mx.Translate(-g.Width / 2, 0);
                mx.Rotate(sign * theta * 180 / Math.PI);
                mx.Translate(ring.Base * Math.Sin(theta), -sign * ring.Base * Math.Cos(theta));
                Emit(ctx, g.Outline, mx);
            }
        geo.Freeze();
        return geo;
    }

    static void Emit(StreamGeometryContext ctx, PathGeometry outline, Matrix mx)
    {
        foreach (var fig in outline.Figures)
        {
            ctx.BeginFigure(mx.Transform(fig.StartPoint), fig.IsFilled, fig.IsClosed);
            foreach (var seg in fig.Segments)
                switch (seg)
                {
                    case LineSegment l:
                        ctx.LineTo(mx.Transform(l.Point), true, false);
                        break;
                    case PolyLineSegment pl:
                        ctx.PolyLineTo(Map(pl.Points, mx), true, false);
                        break;
                    case BezierSegment b:
                        ctx.BezierTo(mx.Transform(b.Point1), mx.Transform(b.Point2), mx.Transform(b.Point3), true, false);
                        break;
                    case PolyBezierSegment pb:
                        ctx.PolyBezierTo(Map(pb.Points, mx), true, false);
                        break;
                    case QuadraticBezierSegment q:
                        ctx.QuadraticBezierTo(mx.Transform(q.Point1), mx.Transform(q.Point2), true, false);
                        break;
                    case PolyQuadraticBezierSegment pq:
                        ctx.PolyQuadraticBezierTo(Map(pq.Points, mx), true, false);
                        break;
                    case ArcSegment a:
                        ctx.LineTo(mx.Transform(a.Point), true, false);
                        break;
                }
        }
    }

    static List<Point> Map(PointCollection points, Matrix mx)
    {
        var list = new List<Point>(points.Count);
        foreach (var p in points) list.Add(mx.Transform(p));
        return list;
    }

    // ------------------------------------------------------------------ drawing

    Point Centre => new(Math.Round(ActualWidth / 2), _above ? ActualHeight : 0);

    protected override void OnRender(DrawingContext dc)
    {
        if (_lyrics == null || _tape == null || ActualWidth <= 0 || ActualHeight <= 0) return;
        double scale = Scale();
        var c = Centre;
        // Laid out before it was on a screen (or moved to another): the lyrics' weight follows the scale (see Build).
        if (_faces is { } faces && faces.Heavy != scale < 1.5) _stale = true;
        if (_statics is not { } st || st.Scale != scale || st.Size != RenderSize || st.Above != _above)
            _statics = st = MakeStatics(scale);
        if (_labelDirty || _label == null)
        {
            MakeLabel(scale);
            _labelDirty = false;
        }

        // The record (still), then what turns with it: the label and the lyrics, under one transform.
        dc.DrawDrawing(st.Under);
        dc.PushTransform(st.Origin);
        dc.PushTransform(_spin);
        if (_label != null) dc.DrawImage(_label, new Rect(-LabelR, -LabelR, 2 * LabelR, 2 * LabelR));
        if (_labelInk != null) dc.DrawGeometry(_labelBrush, null, _labelInk);
        if (_labelInk2 != null) dc.DrawGeometry(_labelBrush2, null, _labelInk2);
        foreach (var p in _shown)
            if (p.Shape != null) dc.DrawGeometry(p.Ink, null, p.Shape);
        dc.Pop();
        dc.Pop();
        // Still again: the lamp on the label, the spindle, the record going into the taskbar; the arm and its shadow
        // (one picture when resting or lifted, the two shadows cross-faded under it while it moves).
        dc.DrawDrawing(st.Over);
        _liftDrawn = _lift <= 0 ? 0 : _lift >= 1 ? 1 : 2;
        if (_liftDrawn == 0) dc.DrawImage(st.ArmDown, st.ArmRect);
        else if (_liftDrawn == 1) dc.DrawImage(st.ArmUp, st.ArmRect);
        else
        {
            dc.DrawDrawing(_armDown);
            dc.DrawDrawing(_armUp);
            dc.DrawImage(st.ArmBare, st.ArmRect);
        }
    }

    int _liftDrawn = -1;

    double Scale()
    {
        if (ScaleOverride > 0) return ScaleOverride;
        var dpi = VisualTreeHelper.GetDpi(this);
        return dpi.PixelsPerDip > 0 ? dpi.PixelsPerDip : 1;
    }

    protected override void OnDpiChanged(DpiScale oldDpi, DpiScale newDpi)
    {
        base.OnDpiChanged(oldDpi, newDpi);
        _statics = null;
        _labelDirty = true;
        // The lyrics' weight follows the scale (see Build).
        if ((oldDpi.PixelsPerDip < 1.5) != (newDpi.PixelsPerDip < 1.5)) _stale = true;
        InvalidateVisual();
    }

    sealed record Statics(double Scale, Size Size, bool Above, Transform Origin, Drawing Under, Drawing Over,
        BitmapSource ArmDown, BitmapSource ArmUp, BitmapSource ArmBare, Rect ArmRect);

    /// <summary>
    /// What stays still, made once per size and scale. Under the turning label and lyrics: the record's shadow, the
    /// vinyl (one radial gradient carries its grooves, bands, lead-in and run-out), its rim catching the lamp, and the
    /// lamp's streaks (the only bitmaps, cut to their sectors). Over them: the label's gloss, the spindle, and the
    /// record darkening into the taskbar. Vector fills cost the software renderer far less than full bitmaps.
    /// </summary>
    Statics MakeStatics(double scale)
    {
        var c = Centre;
        var size = RenderSize;
        double s = _above ? 1 : -1;

        var under = new DrawingGroup();
        using (var dc = under.Open())
        {
            // The vinyl and its shadow as one fill whose colour depends on the radius alone: the grooves (each ring a
            // shade of its own), two quiet bands, the smooth lead-in and run-out with its locked groove, the bevelled
            // edge catching the light, then outside it the shadow, tight at the edge and soft further out.
            const double reach = 18;
            var vinyl = new RadialGradientBrush { MappingMode = BrushMappingMode.Absolute, Center = c, GradientOrigin = c, RadiusX = R + reach, RadiusY = R + reach };
            for (double r = LabelR - 1; r < R; r += 0.275)
            {
                double b = VinylAt(r);
                vinyl.GradientStops.Add(new GradientStop(Color.FromRgb(ToByte(b), ToByte(b), ToByte(b * 1.05)), r / (R + reach)));
            }
            for (double d = 0; d <= reach; d += 0.5)
            {
                double a = d >= reach ? 0 : Math.Min(0.62, 0.34 * Math.Exp(-d * d / (2 * 6.5 * 6.5)) + 0.28 * Math.Exp(-d * d / (2 * 1.3 * 1.3)));
                vinyl.GradientStops.Add(new GradientStop(Color.FromArgb(ToByte(a), 0, 0, 0), (R + d) / (R + reach)));
            }
            dc.DrawGeometry(vinyl, null, HalfRing(c, LabelR - 1, R + reach, _above));

            // The lamp's streak in the grooves, toward the upper left (the lower right of a record hanging from a top
            // taskbar: the same light, the other side of the bow tie).
            foreach (var (angle, width, line, spread) in new[] { (-0.70, 0.26, 0.20, 0.03) })
            {
                double phi = _above ? angle : angle + Math.PI;
                var sector = SectorBounds(c, phi, width, RunOutR + 24, R);
                sector.Intersect(new Rect(size));
                if (sector.IsEmpty) continue;
                var rect = Snap(sector, scale);
                var bmp = Pixels(rect, scale, 2, (x, y) =>
                {
                    double dx = x - c.X, dy = y - c.Y, r = Math.Sqrt(dx * dx + dy * dy);
                    if (r < RunOutR + 24 || r > R) return (0, 0, 0, 0);
                    double off = Math.Abs(Wrap(Math.Atan2(dx, -dy) - phi));
                    if (off > width) return (0, 0, 0, 0);
                    double window = 1 - SmoothStep(width * 0.6, width, off);
                    double a = SheenAt(r, off, line, spread) * window;
                    return (0.92, 0.95, 1.0, a);
                });
                dc.DrawImage(bmp, rect);
            }
        }
        under.Freeze();

        var over = new DrawingGroup();
        using (var dc = over.Open())
        {
            // The lamp's gloss on the label, its edge pressed into the vinyl, the spindle through the hole.
            var gloss = new RadialGradientBrush
            {
                MappingMode = BrushMappingMode.Absolute, Center = c + new Vector(-LabelR * 0.35, -s * LabelR * 0.55),
                GradientOrigin = c + new Vector(-LabelR * 0.35, -s * LabelR * 0.55), RadiusX = LabelR * 1.1, RadiusY = LabelR * 0.9,
            };
            gloss.GradientStops.Add(new GradientStop(Color.FromArgb(40, 255, 255, 255), 0));
            gloss.GradientStops.Add(new GradientStop(Color.FromArgb(10, 255, 255, 255), 0.55));
            gloss.GradientStops.Add(new GradientStop(Color.FromArgb(0, 255, 255, 255), 1));
            dc.DrawGeometry(gloss, null, HalfRing(c, 0, LabelR, _above));
            var steel = new RadialGradientBrush { GradientOrigin = new Point(0.35, 0.3), Center = new Point(0.45, 0.4), RadiusX = 0.7, RadiusY = 0.7 };
            steel.GradientStops.Add(new GradientStop(Color.FromRgb(0xF4, 0xF5, 0xF7), 0));
            steel.GradientStops.Add(new GradientStop(Color.FromRgb(0xA9, 0xAE, 0xB6), 0.6));
            steel.GradientStops.Add(new GradientStop(Color.FromRgb(0x5E, 0x63, 0x6B), 1));
            dc.DrawEllipse(steel, null, c, 3.6, 3.6);

            // Where the record meets the taskbar it darkens, as if going into a slot.
            const double edge = 16;
            var band = new RectangleGeometry(new Rect(c.X - R, _above ? c.Y - edge : c.Y, 2 * R, edge));
            var slot = Geometry.Combine(band, new EllipseGeometry(c, R, R), GeometryCombineMode.Intersect, null);
            var shade = new LinearGradientBrush { MappingMode = BrushMappingMode.Absolute, StartPoint = new Point(0, c.Y - s * edge), EndPoint = new Point(0, c.Y) };
            shade.GradientStops.Add(new GradientStop(Color.FromArgb(0, 0, 0, 0), 0));
            shade.GradientStops.Add(new GradientStop(Color.FromArgb(70, 0, 0, 0), 0.6));
            shade.GradientStops.Add(new GradientStop(Color.FromArgb(130, 0, 0, 0), 1));
            dc.DrawGeometry(shade, null, slot);
        }
        over.Freeze();

        var (down, up, bare, armRect) = MakeArm(scale);
        var origin = new TranslateTransform(c.X, c.Y);
        origin.Freeze();
        return new Statics(scale, size, _above, origin, under, over, down, up, bare, armRect);
    }

    /// <summary>A bitmap of a rectangle of the strip (DIPs) drawn with WPF at a scale.</summary>
    static BitmapSource Draw(Rect rect, double scale, Action<DrawingContext> paint)
    {
        var dv = new DrawingVisual();
        using (var dc = dv.RenderOpen())
        {
            dc.PushTransform(new TranslateTransform(-rect.X, -rect.Y));
            paint(dc);
            dc.Pop();
        }
        return Render(dv, rect, scale);
    }

    /// <summary>The visible half of a ring (a disc when the inner radius is 0): above the centre, or below it.</summary>
    static Geometry HalfRing(Point c, double r0, double r1, bool above)
    {
        var g = new StreamGeometry();
        using (var ctx = g.Open())
        {
            var outer = above ? SweepDirection.Clockwise : SweepDirection.Counterclockwise;
            var inner = above ? SweepDirection.Counterclockwise : SweepDirection.Clockwise;
            ctx.BeginFigure(new Point(c.X - r1, c.Y), true, true);
            ctx.ArcTo(new Point(c.X + r1, c.Y), new Size(r1, r1), 0, false, outer, true, false);
            if (r0 > 0)
            {
                ctx.LineTo(new Point(c.X + r0, c.Y), true, false);
                ctx.ArcTo(new Point(c.X - r0, c.Y), new Size(r0, r0), 0, false, inner, true, false);
            }
        }
        g.Freeze();
        return g;
    }

    static Geometry HalfArc(Point c, double r, bool above)
    {
        var g = new StreamGeometry();
        using (var ctx = g.Open())
        {
            ctx.BeginFigure(new Point(c.X - r, c.Y), false, false);
            ctx.ArcTo(new Point(c.X + r, c.Y), new Size(r, r), 0, false, above ? SweepDirection.Clockwise : SweepDirection.Counterclockwise, true, false);
        }
        g.Freeze();
        return g;
    }

    /// <summary>A line's outline at a width, made once: a stroke is widened again at every frame, a fill is not.</summary>
    static Geometry Outline(Geometry line, double width)
    {
        var g = line.GetWidenedPathGeometry(new Pen(Brushes.Black, width), 0.05, ToleranceType.Absolute);
        g.Freeze();
        return g;
    }

    /// <summary>The bounding box of a sector of a ring (angle from up, clockwise).</summary>
    static Rect SectorBounds(Point c, double phi, double width, double r0, double r1)
    {
        var box = Rect.Empty;
        for (int i = 0; i <= 24; i++)
        {
            double a = phi - width + 2 * width * i / 24;
            foreach (double r in new[] { r0, r1 })
                box.Union(new Point(c.X + r * Math.Sin(a), c.Y - r * Math.Cos(a)));
        }
        box.Inflate(1, 1);
        return box;
    }

    // ------------------------------------------------------------------ the record's surface

    /// <summary>The vinyl's brightness at a radius: the bevelled edge, the smooth lead-in, the grooves, the run-out.</summary>
    static double VinylAt(double r)
    {
        if (r > R - 0.9) return 0.19; // the bevelled edge, the record's outline on a dark desktop
        if (r > R - 1.7) return 0.085;
        if (r > R - 5.5) return 0.052;
        if (r > RunOutR)
        {
            // Each groove ring a shade of its own; two quiet bands between "tracks", smoother and darker.
            int k = (int)Math.Floor(r / 0.55);
            double groove = (Hash(k) - 0.5) * 0.020 + (Hash(k * 7 + 3) - 0.5) * 0.009;
            double band = Math.Min(1, Band(r, R * 0.80) + Band(r, R * 0.63));
            return 0.040 + groove * (1 - band) - 0.012 * band;
        }
        if (r > LabelR - 0.5) return 0.046 + Math.Exp(-Math.Pow((r - (RunOutR - 4)) / 0.35, 2)) * 0.06;
        return 0.03;
    }

    static double Band(double r, double at) => Math.Exp(-Math.Pow((r - at) / 0.8, 2));

    /// <summary>
    /// The lamp in the grooves at a radius and an angle off its line: a narrow bright streak and its soft spread,
    /// each groove ring catching it more or less (fine streaks), the smooth lead-in and run-out evenly.
    /// </summary>
    static double SheenAt(double r, double off, double line, double spread)
    {
        double radial = SmoothStep(RunOutR - 2, RunOutR + 26, r) * (1 - 0.45 * SmoothStep(R - 40, R - 2, r));
        double grain;
        if (r > R - 1.7) grain = 1.6;
        else if (r > R - 5.5) grain = 0.8;
        else if (r > RunOutR)
        {
            int k = (int)Math.Floor(r / 0.55);
            double band = Math.Min(1, Band(r, R * 0.80) + Band(r, R * 0.63));
            grain = (0.30 + 0.70 * Hash(k * 13 + 5)) * (0.75 + 0.5 * Hash(k / 7 * 31 + 11)) * (1 - band) + 1.3 * band;
        }
        else grain = 0.5;
        return radial * (grain * line * Math.Exp(-off * off / (0.075 * 0.075)) + spread * Math.Exp(-off * off / (0.2 * 0.2)));
    }

    static double Wrap(double a)
    {
        a %= 2 * Math.PI;
        if (a > Math.PI) a -= 2 * Math.PI;
        if (a < -Math.PI) a += 2 * Math.PI;
        return a;
    }

    static double SmoothStep(double a, double b, double x)
    {
        double t = Math.Clamp((x - a) / (b - a), 0, 1);
        return t * t * (3 - 2 * t);
    }

    static double Hash(int k)
    {
        uint x = (uint)k * 2654435761u;
        x ^= x >> 15;
        x *= 2246822519u;
        x ^= x >> 13;
        x *= 3266489917u;
        x ^= x >> 16;
        return (x & 0xFFFFFF) / 16777216.0;
    }

    /// <summary>A bitmap of a rectangle (DIPs) at a scale, each pixel the average of n×n samples of a shader.</summary>
    static BitmapSource Pixels(Rect rect, double scale, int n, Func<double, double, (double R, double G, double B, double A)> shade)
    {
        int w = Math.Max(1, (int)Math.Round(rect.Width * scale)), h = Math.Max(1, (int)Math.Round(rect.Height * scale));
        var px = new byte[w * h * 4];
        double step = 1.0 / (n * scale);
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                double r = 0, g = 0, b = 0, a = 0;
                for (int sy = 0; sy < n; sy++)
                    for (int sx = 0; sx < n; sx++)
                    {
                        double X = rect.X + x / scale + (sx + 0.5) * step, Y = rect.Y + y / scale + (sy + 0.5) * step;
                        var s = shade(X, Y);
                        r += s.R * s.A;
                        g += s.G * s.A;
                        b += s.B * s.A;
                        a += s.A;
                    }
                double k = 1.0 / (n * n);
                int i = (y * w + x) * 4;
                px[i] = ToByte(b * k);
                px[i + 1] = ToByte(g * k);
                px[i + 2] = ToByte(r * k);
                px[i + 3] = ToByte(a * k);
            }
        var bmp = BitmapSource.Create(w, h, 96 * scale, 96 * scale, PixelFormats.Pbgra32, null, px, w * 4);
        bmp.Freeze();
        return bmp;
    }

    static byte ToByte(double v) => (byte)Math.Clamp(Math.Round(v * 255), 0, 255);

    /// <summary>A rectangle grown out to whole device pixels, so a bitmap of it is drawn 1:1.</summary>
    static Rect Snap(Rect r, double scale)
    {
        double x0 = Math.Floor(r.X * scale), y0 = Math.Floor(r.Y * scale), x1 = Math.Ceiling(r.Right * scale), y1 = Math.Ceiling(r.Bottom * scale);
        return new Rect(x0 / scale, y0 / scale, (x1 - x0) / scale, (y1 - y0) / scale);
    }

    static BitmapSource Render(Visual visual, Rect rect, double scale)
    {
        var rtb = new RenderTargetBitmap(Math.Max(1, (int)Math.Round(rect.Width * scale)), Math.Max(1, (int)Math.Round(rect.Height * scale)),
            96 * scale, 96 * scale, PixelFormats.Pbgra32);
        rtb.Render(visual);
        rtb.Freeze();
        return rtb;
    }

    // ------------------------------------------------------------------ the label

    /// <summary>The centre label: the cover as a round label (or a printed one), and its title and artist round its edge.</summary>
    void MakeLabel(double scale)
    {
        var rect = new Rect(-LabelR, -LabelR, 2 * LabelR, 2 * LabelR);
        bool cover = _cover is BitmapSource { PixelWidth: > 1 } || _cover is DrawingImage;
        if (cover)
        {
            var dv = new DrawingVisual();
            RenderOptions.SetBitmapScalingMode(dv, BitmapScalingMode.HighQuality);
            using (var dc = dv.RenderOpen())
            {
                dc.PushTransform(new TranslateTransform(LabelR, LabelR));
                dc.PushClip(new EllipseGeometry(new Point(0, 0), LabelR, LabelR));
                double w = _cover!.Width, h = _cover.Height, k = 2 * LabelR / Math.Max(1e-6, Math.Min(w, h));
                dc.DrawImage(_cover, new Rect(-w * k / 2, -h * k / 2, w * k, h * k));
                // A darker ring at the edge, where the title runs.
                var ring = new RadialGradientBrush { RadiusX = 0.5, RadiusY = 0.5 };
                ring.GradientStops.Add(new GradientStop(Color.FromArgb(0, 0, 0, 0), 0.62));
                ring.GradientStops.Add(new GradientStop(Color.FromArgb(120, 0, 0, 0), 0.80));
                ring.GradientStops.Add(new GradientStop(Color.FromArgb(150, 0, 0, 0), 1));
                dc.DrawEllipse(ring, null, new Point(0, 0), LabelR, LabelR);
                // Round, so drawn here and turned with it at no cost: the edge pressed into the vinyl, the hole.
                dc.DrawEllipse(null, new Pen(new SolidColorBrush(Color.FromArgb(130, 0, 0, 0)), 1.2), new Point(0, 0), LabelR - 0.6, LabelR - 0.6);
                dc.DrawEllipse(new SolidColorBrush(Color.FromArgb(90, 0, 0, 0)), null, new Point(0, 0), 5.6, 5.6);
                dc.DrawEllipse(new SolidColorBrush(Color.FromArgb(210, 8, 8, 10)), null, new Point(0, 0), 4.6, 4.6);
                dc.Pop();
                dc.Pop();
            }
            _label = Render(dv, rect, scale);
        }
        else
        {
            // A printed label: coral paper, two thin printed rings.
            _label = Pixels(rect, scale, 2, (x, y) =>
            {
                double r = Math.Sqrt(x * x + y * y);
                if (r > LabelR) return (0, 0, 0, 0);
                double shade = 1 - 0.10 * SmoothStep(0, LabelR, r);
                double grain = (Hash((int)Math.Floor((x + 100) * 2.1) * 7919 + (int)Math.Floor((y + 100) * 2.1)) - 0.5) * 0.025;
                double ring = Math.Exp(-Math.Pow((r - (LabelR - 3)) / 0.35, 2)) + Math.Exp(-Math.Pow((r - (LabelR * 0.42)) / 0.3, 2));
                double cr = 0.91 * shade + grain, cg = 0.36 * shade + grain, cb = 0.33 * shade + grain;
                cr += (1.0 - cr) * ring * 0.55;
                cg += (0.93 - cg) * ring * 0.55;
                cb += (0.86 - cb) * ring * 0.55;
                // The edge pressed into the vinyl, and the hole round the spindle.
                double dark = (1 - 0.45 * SmoothStep(LabelR - 1.4, LabelR - 0.2, r)) * (r < 4.6 ? 0.12 : 1 - 0.35 * (1 - SmoothStep(4.6, 5.6, r)));
                return (cr * dark, cg * dark, cb * dark, 1);
            });
        }

        // Title and artist round the label's edge, opposite each other, in small spaced capitals.
        int sign = _above ? 1 : -1;
        var face = new Face(LabelFamily, FontWeights.Bold, LabelSize, 0.14);
        var ring2 = Ring.For(face, LabelR - (cover ? 4.2 : 6.2), _above);
        _labelInk = LabelText(face, _title, ring2, 0, sign);
        _labelInk2 = LabelText(face, _artist, ring2, Math.PI, sign);
        _labelBrush = Frozen(new SolidColorBrush(cover ? Color.FromArgb(240, 255, 255, 255) : Color.FromRgb(0xFF, 0xF4, 0xEA)));
        _labelBrush2 = Frozen(new SolidColorBrush(cover ? Color.FromArgb(190, 255, 255, 255) : Color.FromArgb(200, 0xFF, 0xF4, 0xEA)));
    }

    static Geometry? LabelText(Face face, string text, Ring ring, double centre, int sign)
    {
        if (text.Length == 0) return null;
        string upper = text.ToUpperInvariant();
        double max = 2.3 * ring.Space;
        var run = new Run();
        run.Add(face, upper, true);
        if (run.Width > max)
        {
            // Too long for the label: cut at a letter and end with an ellipsis.
            var e = StringInfo.ParseCombiningCharacters(upper.Normalize(NormalizationForm.FormC));
            string norm = upper.Normalize(NormalizationForm.FormC);
            for (int n = e.Length - 1; n > 0; n--)
            {
                run = new Run();
                run.Add(face, norm[..e[n]].TrimEnd() + "…", true);
                if (run.Width <= max) break;
            }
        }
        return Bend(run, 0, run.Letters.Count, centre - run.Width / 2 / ring.Space, ring, sign);
    }

    static T Frozen<T>(T f) where T : Freezable
    {
        f.Freeze();
        return f;
    }

    // ------------------------------------------------------------------ the tonearm

    /// <summary>The arm in the strip's DIPs: the pivot above the record's right shoulder, the headshell's joint, the stylus.</summary>
    readonly record struct Arm(Point Pivot, Point Joint, Point Tip, Point Back, double Sign);

    Arm ArmPoints()
    {
        var c = Centre;
        double s = _above ? 1 : -1;
        var pivot = new Point(c.X + R * 0.78, c.Y - s * (R + 19));
        var tip = new Point(c.X, c.Y - s * NeedleR);
        // The headshell lies along the groove (level at the top of the record); the arm comes down to it at an angle.
        var joint = new Point(c.X + 19, c.Y - s * (NeedleR + 0.4));
        var along = joint - pivot;
        along.Normalize();
        return new Arm(pivot, joint, tip, pivot - along * 30, s);
    }

    enum Part { Art, Base, Swing }

    /// <summary>
    /// The arm drawn once, with its shadows: resting (the shadow close, a glint where the stylus touches) and lifted
    /// (the shadow further off and softer), each one picture; and for the moment between, the arm with only its base's
    /// shadow, over the two shadows cross-faded by <see cref="_lift"/>.
    /// </summary>
    (BitmapSource Down, BitmapSource Up, BitmapSource Bare, Rect Rect) MakeArm(double scale)
    {
        var a = ArmPoints();
        var art = new DrawingGroup();
        using (var dc = art.Open()) DrawArm(dc, a, Part.Art);
        var bounds = art.Bounds;
        bounds.Inflate(14, 14);
        bounds.Intersect(new Rect(RenderSize));
        var rect = Snap(bounds, scale);
        var swing = Draw(rect, scale, dc => DrawArm(dc, a, Part.Swing));
        var baseShadow = Shadow(Draw(rect, scale, dc => DrawArm(dc, a, Part.Base)), scale, 3.0, 4.0, 2.6, 0.55);
        var down = Shadow(swing, scale, 2.2, 3.0, 1.3, 0.62);
        var up = Shadow(swing, scale, 7.5, 10.0, 4.2, 0.36);
        var glint = new RadialGradientBrush(Color.FromArgb(120, 255, 240, 225), Color.FromArgb(0, 255, 240, 225));
        var head = a.Tip - a.Joint;
        head.Normalize();
        void Glint(DrawingContext dc) => dc.DrawEllipse(glint, null, a.Tip + head * 1.2, 3.2, 3.2);
        var pictureDown = Draw(rect, scale, dc =>
        {
            dc.DrawImage(baseShadow, rect);
            dc.DrawImage(down, rect);
            Glint(dc);
            DrawArm(dc, a, Part.Art);
        });
        var pictureUp = Draw(rect, scale, dc =>
        {
            dc.DrawImage(baseShadow, rect);
            dc.DrawImage(up, rect);
            DrawArm(dc, a, Part.Art);
        });
        var bare = Draw(rect, scale, dc =>
        {
            dc.DrawImage(baseShadow, rect);
            DrawArm(dc, a, Part.Art);
        });
        using (var dc = _armDown.Open())
        {
            dc.DrawImage(down, rect);
            Glint(dc);
        }
        using (var dc = _armUp.Open()) dc.DrawImage(up, rect);
        _armDown.Opacity = 1 - _lift;
        _armUp.Opacity = _lift;
        return (pictureDown, pictureUp, bare, rect);
    }

    /// <summary>A soft shadow of a silhouette: its alpha moved by an offset and blurred (three box passes each way).</summary>
    static BitmapSource Shadow(BitmapSource silhouette, double scale, double dx, double dy, double blur, double opacity)
    {
        int w = silhouette.PixelWidth, h = silhouette.PixelHeight;
        var src = new byte[w * h * 4];
        silhouette.CopyPixels(src, w * 4, 0);
        var a = new float[w * h];
        int ox = (int)Math.Round(dx * scale), oy = (int)Math.Round(dy * scale);
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                int sx = x - ox, sy = y - oy;
                a[y * w + x] = sx >= 0 && sy >= 0 && sx < w && sy < h ? src[(sy * w + sx) * 4 + 3] / 255f : 0;
            }
        int radius = Math.Max(1, (int)Math.Round(blur * scale / 1.7));
        var tmp = new float[w * h];
        for (int pass = 0; pass < 3; pass++)
        {
            BoxBlur(a, tmp, w, h, radius, true);
            BoxBlur(tmp, a, w, h, radius, false);
        }
        var px = new byte[w * h * 4];
        for (int i = 0; i < w * h; i++) px[i * 4 + 3] = ToByte(a[i] * opacity);
        var bmp = BitmapSource.Create(w, h, 96 * scale, 96 * scale, PixelFormats.Pbgra32, null, px, w * 4);
        bmp.Freeze();
        return bmp;
    }

    static void BoxBlur(float[] from, float[] to, int w, int h, int r, bool horizontal)
    {
        int len = horizontal ? w : h, lines = horizontal ? h : w;
        float k = 1f / (2 * r + 1);
        for (int l = 0; l < lines; l++)
        {
            int Index(int i) => horizontal ? l * w + i : i * w + l;
            float sum = 0;
            for (int i = -r; i <= r; i++) sum += from[Index(Math.Clamp(i, 0, len - 1))];
            for (int i = 0; i < len; i++)
            {
                to[Index(i)] = sum * k;
                sum += from[Index(Math.Min(len - 1, i + r + 1))] - from[Index(Math.Max(0, i - r))];
            }
        }
    }

    /// <summary>
    /// The tonearm, seen from above and lit from the top left: a machined base with its bearing and cap, a polished
    /// arm with a knurled counterweight, a collar, the graphite headshell with its finger lift, and a coral cartridge
    /// whose stylus rests on the rim. <see cref="Part.Base"/> and <see cref="Part.Swing"/> draw only the silhouette of
    /// the still base or of the part that lifts, in black, for their shadows.
    /// </summary>
    static void DrawArm(DrawingContext dc, Arm arm, Part part)
    {
        bool art = part == Part.Art, swing = part != Part.Base, still = part != Part.Swing;
        var along = arm.Joint - arm.Pivot;
        along.Normalize();
        var head = arm.Tip - arm.Joint;
        head.Normalize();
        Vector Up(Vector d)
        {
            var n = new Vector(-d.Y, d.X);
            return n.Y > 0 ? -n : n;
        }
        Vector Out(Vector d)
        {
            var n = new Vector(-d.Y, d.X);
            return n.Y * arm.Sign > 0 ? -n : n;
        }
        Brush Paint(Brush b) => art ? b : Brushes.Black;
        Pen? Line(double t, byte alpha = 150) => art ? new Pen(new SolidColorBrush(Color.FromArgb(alpha, 12, 13, 16)), t) : null;
        // Metal across a bar: lit along its upper edge.
        Brush Metal(Point mid, Vector d, double w, params (double At, uint Rgb)[] stops)
        {
            var up = Up(d);
            var b = new LinearGradientBrush { MappingMode = BrushMappingMode.Absolute, StartPoint = mid + up * w / 2, EndPoint = mid - up * w / 2 };
            foreach (var (at, rgb) in stops) b.GradientStops.Add(new GradientStop(Color.FromRgb((byte)(rgb >> 16), (byte)(rgb >> 8), (byte)rgb), at));
            return b;
        }
        (double, uint)[] polished = [(0, 0xFFFFFF), (0.16, 0xF2F4F7), (0.42, 0xC6CBD2), (0.74, 0x8E959E), (1, 0x5C626B)];
        (double, uint)[] dark = [(0, 0x8A9099), (0.3, 0x5A6068), (1, 0x2A2D33)];

        // The base: a dark machined disc with a bright bevel toward the lamp, and a groove ring.
        if (still)
        {
            var plate = new RadialGradientBrush(Color.FromRgb(0x3A, 0x3D, 0x44), Color.FromRgb(0x15, 0x16, 0x19)) { GradientOrigin = new Point(0.38, 0.3), Center = new Point(0.45, 0.42) };
            dc.DrawEllipse(Paint(plate), Line(0.8, 190), arm.Pivot, 15.5, 15.5);
            if (art)
            {
                var bevel = new LinearGradientBrush(Color.FromArgb(150, 255, 255, 255), Color.FromArgb(0, 255, 255, 255), new Point(0.2, 0), new Point(0.6, 0.7));
                dc.DrawEllipse(null, new Pen(bevel, 1.0), arm.Pivot, 14.6, 14.6);
                dc.DrawEllipse(null, new Pen(new SolidColorBrush(Color.FromArgb(110, 0, 0, 0)), 0.7), arm.Pivot, 11.8, 11.8);
                var bearing = new LinearGradientBrush(Color.FromRgb(0xF4, 0xF5, 0xF7), Color.FromRgb(0x8C, 0x92, 0x9B), new Point(0.25, 0.1), new Point(0.75, 0.95));
                bearing.GradientStops.Insert(1, new GradientStop(Color.FromRgb(0xC9, 0xCD, 0xD3), 0.5));
                dc.DrawEllipse(bearing, Line(0.6), arm.Pivot, 9, 9);
            }
        }

        if (swing)
        {
            // The counterweight behind the pivot: a short stub, then a squat knurled drum with a polished face.
            var w0 = arm.Pivot - along * 13;
            var w1 = arm.Pivot - along * 24;
            dc.DrawGeometry(Paint(Metal(arm.Pivot - along * 7, along, 3.4, polished)), Line(0.6), Bar(arm.Pivot, arm.Pivot - along * 14, 3.4, 3.4));
            (double, uint)[] drum = [(0, 0xE9ECF0), (0.2, 0xB9BEC6), (0.6, 0x6E747D), (1, 0x3A3E45)];
            dc.DrawGeometry(Paint(Metal(w0 + (w1 - w0) / 2, along, 15, drum)), Line(0.8, 190), Bar(w0, w1, 15, 15, 2.4));
            if (art)
            {
                var up = Up(along);
                var knurl = new Pen(new SolidColorBrush(Color.FromArgb(80, 12, 13, 16)), 0.5);
                for (int i = 0; i < 5; i++)
                {
                    var at = arm.Pivot - along * (16.2 + i * 1.5);
                    dc.DrawLine(knurl, at + up * 7.0, at - up * 7.0);
                }
                // The polished face toward the pivot.
                dc.DrawGeometry(Metal(w0 - along * 1.1, along, 15, polished), null, Bar(w0 - along * 0.2, w0 - along * 2.2, 14.2, 14.2, 1.4));
            }

            // The arm, from the pivot to the collar, with a bright line where it catches the lamp.
            var from = arm.Pivot + along * 3;
            var collar = arm.Joint - along * 6.5;
            dc.DrawGeometry(Paint(Metal(from + (collar - from) / 2, along, 4.4, polished)), Line(0.7), Bar(from, collar, 4.4, 4.2));
            if (art)
            {
                var up = Up(along);
                dc.DrawLine(new Pen(new SolidColorBrush(Color.FromArgb(200, 255, 255, 255)), 0.7) { StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round },
                    from + along * 8 + up * 1.05, collar - along * 3 + up * 1.0);
            }
            dc.DrawGeometry(Paint(Metal(collar + (arm.Joint - collar) / 2, along, 5.8, dark)), Line(0.7), Bar(collar, arm.Joint + along * 0.5, 5.8, 5.8, 1));

            // The headshell, level along the groove, a little wider at the front, with its finger lift.
            var back = arm.Joint - head * 1.5;
            var front = arm.Tip + head * 4.5;
            var shell = Bar(back, front, 7.2, 8.8, 1.6);
            var graphite = Metal(back + (front - back) / 2, head, 8.8, (0, 0x5A5F67), (0.25, 0x3B3F46), (1, 0x17181B));
            var lift = new StreamGeometry();
            using (var ctx = lift.Open())
            {
                var outward = Out(head);
                ctx.BeginFigure(arm.Tip + head * 3.0 + outward * 4.2, false, false);
                ctx.BezierTo(arm.Tip + head * 6.0 + outward * 4.4, arm.Tip + head * 8.0 + outward * 5.2, arm.Tip + head * 9.0 + outward * 7.6, true, true);
            }
            dc.DrawGeometry(null, new Pen(art ? new SolidColorBrush(Color.FromArgb(150, 10, 11, 13)) : Brushes.Black, 2.1) { StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round }, lift);
            if (art)
                dc.DrawGeometry(null, new Pen(Metal(arm.Tip + head * 6 + Out(head) * 6, head, 7, dark), 1.1) { StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round }, lift);
            dc.DrawGeometry(Paint(graphite), Line(0.7, 200), shell);

            // The cartridge: a coral body over the stylus, its front at the stylus.
            var cartBack = arm.Tip - head * 11.5;
            var cartFront = arm.Tip + head * 1.6;
            dc.DrawGeometry(Paint(Metal(cartBack + (cartFront - cartBack) / 2, head, 6.8, (0, 0xFFA59C), (0.22, 0xFF7B72), (0.7, 0xE0514C), (1, 0xA93633))),
                Line(0.6, 170), Bar(cartBack, cartFront, 6.8, 6.8, 1.3));
            if (art)
            {
                // The stylus guard's line and the two mounting screws.
                var up = Up(head);
                dc.DrawLine(new Pen(new SolidColorBrush(Color.FromArgb(120, 60, 10, 10)), 0.6), cartFront - head * 2.4 + up * 3.0, cartFront - head * 2.4 - up * 3.0);
                var screw = new SolidColorBrush(Color.FromArgb(200, 0xD8, 0xDC, 0xE2));
                dc.DrawEllipse(screw, null, arm.Tip - head * 7.5 + up * 2.0, 0.75, 0.75);
                dc.DrawEllipse(screw, null, arm.Tip - head * 7.5 - up * 2.0, 0.75, 0.75);
            }
        }

        // The cap over the bearing, on top of the arm.
        if (art)
        {
            var cap = new RadialGradientBrush(Color.FromRgb(0xFF, 0xFF, 0xFF), Color.FromRgb(0x8E, 0x94, 0x9C)) { GradientOrigin = new Point(0.35, 0.3), Center = new Point(0.45, 0.4) };
            dc.DrawEllipse(cap, Line(0.6), arm.Pivot, 4.8, 4.8);
            dc.DrawEllipse(new SolidColorBrush(Color.FromArgb(200, 255, 255, 255)), null, arm.Pivot + new Vector(-1.5, -1.6), 1.0, 1.0);
        }
    }

    /// <summary>A bar from one point to another with rounded ends, its width changing along it.</summary>
    static Geometry Bar(Point from, Point to, double w0, double w1, double round = 0)
    {
        var d = to - from;
        d.Normalize();
        var p = new Vector(-d.Y, d.X);
        var g = new StreamGeometry();
        using (var ctx = g.Open())
        {
            if (round <= 0)
            {
                // Round ends: half circles.
                ctx.BeginFigure(from + p * w0 / 2, true, true);
                ctx.LineTo(to + p * w1 / 2, true, true);
                ctx.ArcTo(to - p * w1 / 2, new Size(w1 / 2, w1 / 2), 0, false, SweepDirection.Counterclockwise, true, true);
                ctx.LineTo(from - p * w0 / 2, true, true);
                ctx.ArcTo(from + p * w0 / 2, new Size(w0 / 2, w0 / 2), 0, false, SweepDirection.Counterclockwise, true, true);
            }
            else
            {
                // Square ends with rounded corners.
                double r0 = Math.Min(round, w0 / 2), r1 = Math.Min(round, w1 / 2);
                ctx.BeginFigure(from + p * w0 / 2 + d * r0, true, true);
                ctx.LineTo(to + p * w1 / 2 - d * r1, true, true);
                ctx.ArcTo(to + p * (w1 / 2 - r1), new Size(r1, r1), 0, false, SweepDirection.Counterclockwise, true, true);
                ctx.LineTo(to - p * (w1 / 2 - r1), true, true);
                ctx.ArcTo(to - p * w1 / 2 - d * r1, new Size(r1, r1), 0, false, SweepDirection.Counterclockwise, true, true);
                ctx.LineTo(from - p * w0 / 2 + d * r0, true, true);
                ctx.ArcTo(from - p * (w0 / 2 - r0), new Size(r0, r0), 0, false, SweepDirection.Counterclockwise, true, true);
                ctx.LineTo(from + p * (w0 / 2 - r0), true, true);
                ctx.ArcTo(from + p * w0 / 2 + d * r0, new Size(r0, r0), 0, false, SweepDirection.Counterclockwise, true, true);
            }
        }
        g.Freeze();
        return g;
    }
}

