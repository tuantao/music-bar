using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;
using MusicBar.Infrastructure;
using MusicBar.Models;

namespace MusicBar.Views;

/// <summary>
/// The lyrics as 9X karaoke above the taskbar (<see cref="AppSettings.LyricsAbove"/>): two staggered lines as on an
/// old karaoke disc, the upper one from the left, the lower one from the right, the next line waiting in white while
/// the current one fills with colour word by word behind a hard wipe; the song's title card in yellow with a red
/// outline before the singing starts, and four countdown dots before the first line of every part. A duet's tags
/// (Nam:, Nữ:, Song ca:) colour the fill and label the line (blue, pink, yellow); otherwise every line fills blue.
/// Worked out from the playback position each frame; only the fades carry from frame to frame.
/// </summary>
public sealed class LyricsKaraoke : Canvas, IAboveLyrics
{
    const double Margin0 = 26, RowGap = 8, TextSize = 30, MinTextSize = 21, TitleSize = 42, ByLineSize = 17;
    static readonly TimeSpan CountLead = TimeSpan.FromSeconds(2.6), Linger = TimeSpan.FromSeconds(1.2);

    static readonly Color Navy = Color.FromRgb(0x0B, 0x1B, 0x4D);
    static readonly Color Blue = Color.FromRgb(0x3D, 0x8B, 0xFF), Pink = Color.FromRgb(0xFF, 0x4D, 0x8D), Gold = Color.FromRgb(0xFF, 0xD2, 0x3F);
    static readonly Color TitleYellow = Color.FromRgb(0xFF, 0xE1, 0x4D), TitleRed = Color.FromRgb(0xB3, 0x12, 0x1A);

    enum Voice { Any, Him, Her, Both }

    /// <summary>A line as sung: its row (0 the upper, 1 the lower), when it shows and goes, who sings it.</summary>
    sealed record Turn(int Line, string Text, int Row, Voice Voice, TimeSpan ShowFrom, bool FirstOfPart)
    {
        public TimeSpan HideAt { get; set; }
    }

    sealed class Row
    {
        public required OutlinedText Text;
        public required Border Badge;
        public int Turn = -1;
        public double Fade;
    }

    readonly List<Turn> _turns = [];
    readonly Row[] _rows;
    readonly OutlinedText _title = new(), _byLine = new();
    readonly Ellipse[] _dots = new Ellipse[4];
    readonly ScaleTransform[] _dotScale = new ScaleTransform[4];
    SyncedLyrics? _lyrics;
    FontFamily _font = new("Segoe UI");
    bool _above = true, _tagged;
    string _songTitle = "", _songArtist = "";
    Color _fill = Blue;
    bool _showTitle = true, _showCountdown = true;
    double _titleFade, _countFade;
    long _lastTick;
    double _laidOutWidth = -1;

    public LyricsKaraoke()
    {
        IsHitTestVisible = false;
        _rows = new Row[2];
        for (int r = 0; r < 2; r++)
        {
            var badge = new Border
            {
                CornerRadius = new CornerRadius(3), Padding = new Thickness(6, 1, 6, 1), Opacity = 0,
                Child = new TextBlock { FontSize = 11, FontWeight = FontWeights.Black, Foreground = Brushes.White },
            };
            _rows[r] = new Row { Text = new OutlinedText { Opacity = 0 }, Badge = badge };
            Children.Add(badge);
            Children.Add(_rows[r].Text);
        }
        for (int i = 0; i < 4; i++)
        {
            _dotScale[i] = new ScaleTransform(1, 1);
            _dots[i] = new Ellipse
            {
                Width = 13, Height = 13, Fill = new SolidColorBrush(TitleYellow), Stroke = new SolidColorBrush(TitleRed), StrokeThickness = 2.2,
                RenderTransformOrigin = new Point(0.5, 0.5), RenderTransform = _dotScale[i], Opacity = 0,
            };
            Children.Add(_dots[i]);
        }
        _title.Opacity = _byLine.Opacity = 0;
        Children.Add(_title);
        Children.Add(_byLine);
    }

    /// <summary>Wide like a karaoke screen, at the middle of the screen.</summary>
    public Size Strip => new(1100, 152);

    public bool Centered => true;

    public bool HasLyrics => _lyrics != null;

    public void Configure(bool above, FontFamily font)
    {
        bool changed = above != _above || font.Source != _font.Source;
        _above = above;
        _font = font;
        if (changed) Restyle();
    }

    /// <summary>
    /// Its own options: the colour lines fill with (a duet's tagged lines keep blue, pink and yellow), the title card
    /// before the singing, the countdown dots before each part.
    /// </summary>
    public void SetOptions(string fillHex, bool titleCard, bool countdown)
    {
        _fill = ColorUtil.TryParse(fillHex, out var c) ? Color.FromRgb(c.R, c.G, c.B) : Blue;
        _showTitle = titleCard;
        _showCountdown = countdown;
        foreach (var row in _rows)
            if (row.Turn >= 0 && row.Turn < _turns.Count) Fill(row, _turns[row.Turn]);
    }

    public void SetTrack(string title, string artist)
    {
        _songTitle = title ?? "";
        _songArtist = artist ?? "";
        Restyle();
    }

    public void ShowLyrics(SyncedLyrics lyrics)
    {
        _lyrics = lyrics;
        _turns.Clear();
        var lines = lyrics.Lines;
        _tagged = lines.Any(l => LyricsChat.DuetTag.IsMatch(l.Text));
        Voice voice = Voice.Any;
        LyricLine? prev = null;
        int prevTurn = -1, row = 0;
        bool newPart = true;
        for (int i = 0; i < lines.Count; i++)
        {
            var line = lines[i];
            if (line.IsBlank)
            {
                newPart = true;
                continue;
            }
            if (prev != null && line.Start - (prev.Start + prev.Sung) > LyricsChat.LongBreak) newPart = true;
            string text = line.Text.Trim();
            var tag = LyricsChat.DuetTag.Match(text);
            if (tag.Success && text.Length > tag.Length)
            {
                string who = tag.Groups["who"].Value;
                voice = LyricsChat.IsBoth(who) ? Voice.Both : LyricsChat.IsHer(who) ? Voice.Her : Voice.Him;
                text = text[tag.Length..].Trim();
            }
            if (newPart) row = 0;
            // The first two lines of a part come up together with the countdown; after them, a line comes up on its row
            // when the line before it starts (the row frees up as the line two back is done).
            TimeSpan showFrom;
            if (newPart) showFrom = line.Start - CountLead;
            else if (prevTurn >= 0 && _turns[prevTurn].FirstOfPart) showFrom = _turns[prevTurn].ShowFrom;
            else showFrom = lines[_turns[prevTurn].Line].Start;
            _turns.Add(new Turn(i, text, row, _tagged ? voice : Voice.Any, showFrom, newPart) { HideAt = line.Start + line.Sung + Linger });
            // The line two back on this row gives way when this one comes up.
            if (_turns.Count >= 3 && !newPart && _turns[^3].Row == row) _turns[^3].HideAt = Min(_turns[^3].HideAt, showFrom);
            // The line just before gives way only to its own row's next line: it stays while this one is sung.
            prevTurn = _turns.Count - 1;
            row = 1 - row;
            newPart = false;
            prev = line;
        }
        // A part's last lines stay until the next part's countdown begins at the latest.
        for (int i = 0; i + 1 < _turns.Count; i++)
            if (_turns[i + 1].FirstOfPart) _turns[i].HideAt = Min(_turns[i].HideAt, _turns[i + 1].ShowFrom);
        foreach (var r in _rows) r.Turn = -1;
    }

    public void Clear()
    {
        _lyrics = null;
        _turns.Clear();
        foreach (var r in _rows)
        {
            r.Turn = -1;
            r.Fade = 0;
            r.Text.Opacity = 0;
            r.Badge.Opacity = 0;
        }
        _titleFade = _countFade = 0;
        _title.Opacity = _byLine.Opacity = 0;
        foreach (var d in _dots) d.Opacity = 0;
    }

    public bool Covers(Point p)
    {
        foreach (var r in _rows)
            if (r.Fade > 0.5 && Hit(r.Text, p)) return true;
        return (_titleFade > 0.5 && (Hit(_title, p) || Hit(_byLine, p)));
    }

    static bool Hit(FrameworkElement e, Point p)
    {
        double x = GetLeft(e), y = GetTop(e);
        return !double.IsNaN(x) && p.X >= x - 6 && p.X <= x + e.DesiredSize.Width + 6 && p.Y >= y - 6 && p.Y <= y + e.DesiredSize.Height + 6;
    }

    public void Update(TimeSpan position, bool playing, ImageSource? cover)
    {
        long now = Environment.TickCount64;
        double dt = _lastTick == 0 ? 1.0 / 60 : Math.Clamp((now - _lastTick) / 1000.0, 0.001, 0.25);
        _lastTick = now;
        if (_lyrics == null || _turns.Count == 0 || ActualWidth <= 0) return;
        if (Math.Abs(ActualWidth - _laidOutWidth) > 0.5) Restyle();
        var lines = _lyrics.Lines;

        // Each row: the line it holds now (the latest that has come up and not yet gone).
        for (int r = 0; r < 2; r++)
        {
            var row = _rows[r];
            int want = -1;
            for (int j = 0; j < _turns.Count; j++)
            {
                var turn = _turns[j];
                if (turn.Row != r || turn.ShowFrom > position) continue;
                if (position < turn.HideAt) want = j;
            }
            if (want != row.Turn)
            {
                row.Turn = want;
                if (want >= 0)
                {
                    Fill(row, _turns[want]);
                    row.Fade = Math.Min(row.Fade, 0.35);
                }
            }
            row.Fade = Approach(row.Fade, want >= 0 ? 1 : 0, dt, want >= 0 ? 14 : 9);
            row.Text.Opacity = row.Fade;
            row.Badge.Opacity = _tagged ? row.Fade : 0;
            if (want >= 0) row.Text.SetLit(Lit(row.Text, lines[_turns[want].Line], _turns[want].Text, position));
        }

        // The countdown before a part's first line, a dot gone every half second.
        int part = -1;
        for (int j = 0; j < _turns.Count; j++)
            if (_turns[j].FirstOfPart && position >= _turns[j].ShowFrom && position < lines[_turns[j].Line].Start) part = j;
        _countFade = Approach(_countFade, part >= 0 && _showCountdown ? 1 : 0, dt, 12);
        for (int i = 0; i < 4; i++)
        {
            bool gone = part < 0 || position >= lines[_turns[part].Line].Start - TimeSpan.FromSeconds(2.0 - i * 0.5);
            double s = Approach(_dotScale[i].ScaleX, gone ? 0 : 1, dt, 18);
            _dotScale[i].ScaleX = _dotScale[i].ScaleY = s;
            _dots[i].Opacity = _countFade;
        }

        // The title card, from the start of the song until the countdown of its first line.
        var first = lines[_turns[0].Line].Start;
        bool title = _showTitle && _songTitle.Length > 0 && position >= TimeSpan.Zero && position < _turns[0].ShowFrom - TimeSpan.FromSeconds(0.2)
                     && first >= TimeSpan.FromSeconds(4);
        _titleFade = Approach(_titleFade, title ? 1 : 0, dt, title ? 6 : 9);
        _title.Opacity = _byLine.Opacity = _titleFade;
    }

    /// <summary>A row takes a line: its text, its fill colour, its label for a duet, its place.</summary>
    void Fill(Row row, Turn turn)
    {
        var lit = turn.Voice switch { Voice.Her => Pink, Voice.Both => Gold, Voice.Him => Blue, _ => _fill };
        double room = Math.Max(200, ActualWidth - 2 * Margin0 - (_tagged ? 70 : 0));
        double size = TextSize;
        row.Text.Set(turn.Text, Face(FontWeights.Bold), size, Brushes.White, Navy, 2.3, lit, Colors.White, 1.9, Dpi);
        // A line too long for the screen is set smaller, never wider than the room.
        if (row.Text.TextWidth > room)
        {
            size = Math.Max(MinTextSize, size * room / row.Text.TextWidth);
            row.Text.Set(turn.Text, Face(FontWeights.Bold), size, Brushes.White, Navy, 2.3, lit, Colors.White, 1.9, Dpi);
        }
        var label = (TextBlock)row.Badge.Child;
        label.Text = turn.Voice switch { Voice.Her => Loc.T("Kara_Female"), Voice.Both => Loc.T("Kara_Both"), _ => Loc.T("Kara_Male") };
        label.FontFamily = _font;
        // Sized from the label itself: a badge measured before its new text would be too narrow for it.
        row.Badge.Width = Math.Ceiling(new FormattedText(label.Text, CultureInfo.CurrentUICulture, FlowDirection.LeftToRight,
            new Typeface(_font, FontStyles.Normal, FontWeights.Black, FontStretches.Normal), label.FontSize, Brushes.White, Dpi).Width) + 14;
        row.Badge.Background = new SolidColorBrush(lit);
        label.Foreground = turn.Voice == Voice.Both ? new SolidColorBrush(Color.FromRgb(0x2A, 0x1D, 0x00)) : Brushes.White;
        Place(row, turn.Row);
    }

    void Place(Row row, int index)
    {
        row.Text.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
        row.Badge.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
        double w = ActualWidth, h = ActualHeight, th = row.Text.DesiredSize.Height;
        // Rows from the taskbar's side outward: the upper row (0) farther from it for a bottom taskbar.
        double lowerTop = _above ? h - 8 - th : 8 + th + RowGap;
        double upperTop = _above ? lowerTop - th - RowGap : 8;
        double top = index == 0 ? upperTop : lowerTop;
        double badge = _tagged ? row.Badge.DesiredSize.Width + 8 : 0;
        double x = index == 0 ? Margin0 + badge : w - Margin0 - badge - row.Text.DesiredSize.Width;
        SetLeft(row.Text, x);
        SetTop(row.Text, top);
        SetLeft(row.Badge, index == 0 ? Margin0 : w - Margin0 - row.Badge.DesiredSize.Width);
        SetTop(row.Badge, top + (th - row.Badge.DesiredSize.Height) / 2);
        if (index == 0)
        {
            // The countdown dots sit just past the upper row, on the side away from the taskbar.
            double dy = _above ? top - 13 : lowerTop + th + 6;
            for (int i = 0; i < 4; i++)
            {
                SetLeft(_dots[i], Margin0 + 4 + i * 21);
                SetTop(_dots[i], dy);
            }
        }
    }

    /// <summary>Song title and singer, sized and placed again (a new song, a new width, a new font).</summary>
    void Restyle()
    {
        _laidOutWidth = ActualWidth;
        if (ActualWidth <= 0) return;
        _title.Set(_songTitle.ToUpper(CultureInfo.CurrentCulture), Face(FontWeights.Black), TitleSize, new SolidColorBrush(TitleYellow), TitleRed, 3.4, null, Colors.Transparent, 0, Dpi);
        if (_title.TextWidth > ActualWidth - 2 * Margin0)
            _title.Set(_songTitle.ToUpper(CultureInfo.CurrentCulture), Face(FontWeights.Black), Math.Max(24, TitleSize * (ActualWidth - 2 * Margin0) / _title.TextWidth),
                new SolidColorBrush(TitleYellow), TitleRed, 3.4, null, Colors.Transparent, 0, Dpi);
        _byLine.Set(_songArtist.Length > 0 ? string.Format(Loc.T("Kara_By"), _songArtist) : "", Face(FontWeights.Bold), ByLineSize, Brushes.White, Navy, 2.0, null, Colors.Transparent, 0, Dpi);
        _title.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
        _byLine.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
        double block = _title.DesiredSize.Height + _byLine.DesiredSize.Height;
        double top = _above ? ActualHeight - 10 - block : 10;
        SetLeft(_title, (ActualWidth - _title.DesiredSize.Width) / 2);
        SetTop(_title, top);
        SetLeft(_byLine, (ActualWidth - _byLine.DesiredSize.Width) / 2);
        SetTop(_byLine, top + _title.DesiredSize.Height - 2);
        for (int r = 0; r < 2; r++)
            if (_rows[r].Turn >= 0 && _rows[r].Turn < _turns.Count) Fill(_rows[r], _turns[_rows[r].Turn]);
    }

    Typeface Face(FontWeight weight) => new(_font, FontStyles.Normal, weight, FontStretches.Normal);

    double Dpi => VisualTreeHelper.GetDpi(this).PixelsPerDip;

    /// <summary>How far the fill has come along the text, in DIPs: each word lit over its own time.</summary>
    static double Lit(OutlinedText text, LyricLine line, string shown, TimeSpan position)
    {
        double x = 0;
        int at = 0;
        foreach (var (word, from, to) in LyricsChat.Words(line, shown))
        {
            double p = to > from ? Math.Clamp((position - from).TotalSeconds / (to - from).TotalSeconds, 0, 1) : position >= from ? 1 : 0;
            double x0 = text.XAt(at), x1 = text.XAt(at + word.TrimEnd().Length);
            if (p <= 0) return x;
            x = x0 + (x1 - x0) * p;
            at += word.Length;
            if (p < 1) return x;
        }
        return text.TextWidth + 4;
    }

    static TimeSpan Min(TimeSpan a, TimeSpan b) => a < b ? a : b;

    static double Approach(double v, double target, double dt, double speed)
    {
        v += (target - v) * (1 - Math.Exp(-dt * speed));
        return Math.Abs(v - target) < 0.004 ? target : v;
    }

    /// <summary>
    /// Text drawn as karaoke draws it: an outline outside the letters (the outline first, the fill over it), a hard
    /// shadow under them, and a lit copy in other colours clipped at how far the singing has come.
    /// </summary>
    sealed class OutlinedText : FrameworkElement
    {
        const double Pad = 6;
        Geometry? _shape;
        Brush _fill = Brushes.White;
        Pen? _pen, _shadowPen, _litPen, _litRing;
        Brush? _litFill;
        double[] _xs = [];
        double _lit = -1;
        Size _size;

        public double TextWidth { get; private set; }

        /// <summary>The x (DIPs) where the text's character <paramref name="index"/> begins.</summary>
        public double XAt(int index) => _xs.Length == 0 ? 0 : _xs[Math.Clamp(index, 0, _xs.Length - 1)];

        public void Set(string text, Typeface face, double size, Brush fill, Color outline, double outlineWidth,
            Color? lit, Color litOutline, double litOutlineWidth, double pixelsPerDip)
        {
            var ft = new FormattedText(text, CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, face, size, Brushes.White, pixelsPerDip);
            _shape = text.Length == 0 ? null : ft.BuildGeometry(new Point(Pad, Pad));
            _shape?.Freeze();
            TextWidth = ft.WidthIncludingTrailingWhitespace;
            _size = new Size(TextWidth + 2 * Pad, ft.Height + 2 * Pad);
            // Where each character starts: the width of the text before it.
            _xs = new double[text.Length + 1];
            for (int i = 1; i <= text.Length; i++)
                _xs[i] = new FormattedText(text[..i], CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, face, size, Brushes.White, pixelsPerDip).WidthIncludingTrailingWhitespace;
            _fill = fill;
            _pen = outlineWidth > 0 ? Frozen(new Pen(new SolidColorBrush(outline), outlineWidth * 2) { LineJoin = PenLineJoin.Round }) : null;
            _shadowPen = outlineWidth > 0 ? Frozen(new Pen(new SolidColorBrush(Color.FromArgb(110, 0, 0, 0)), outlineWidth * 2 + 2) { LineJoin = PenLineJoin.Round }) : null;
            _litFill = lit is { } c ? Frozen(new SolidColorBrush(c)) : null;
            _litPen = lit != null && litOutlineWidth > 0 ? Frozen(new Pen(new SolidColorBrush(litOutline), litOutlineWidth * 2) { LineJoin = PenLineJoin.Round }) : null;
            // A thin dark ring round the lit copy's light outline: the sung words read over a white window too.
            _litRing = _litPen != null ? Frozen(new Pen(new SolidColorBrush(outline), litOutlineWidth * 2 + 2.2) { LineJoin = PenLineJoin.Round }) : null;
            _lit = -1;
            InvalidateMeasure();
            InvalidateVisual();
        }

        /// <summary>How far the lit copy reaches (DIPs from the text's start); redrawn only when it moved.</summary>
        public void SetLit(double x)
        {
            if (Math.Abs(x - _lit) < 0.25) return;
            _lit = x;
            InvalidateVisual();
        }

        protected override Size MeasureOverride(Size available) => _size;

        protected override void OnRender(DrawingContext dc)
        {
            if (_shape == null) return;
            dc.PushTransform(new TranslateTransform(0, 2.5));
            if (_shadowPen != null) dc.DrawGeometry(null, _shadowPen, _shape);
            dc.Pop();
            if (_pen != null) dc.DrawGeometry(null, _pen, _shape);
            dc.DrawGeometry(_fill, null, _shape);
            if (_litFill == null || _lit <= 0) return;
            dc.PushClip(new RectangleGeometry(new Rect(0, 0, Pad + _lit, _size.Height)));
            if (_litRing != null) dc.DrawGeometry(null, _litRing, _shape);
            if (_litPen != null) dc.DrawGeometry(null, _litPen, _shape);
            dc.DrawGeometry(_litFill, null, _shape);
            dc.Pop();
        }

        static T Frozen<T>(T f) where T : Freezable
        {
            f.Freeze();
            return f;
        }
    }
}
