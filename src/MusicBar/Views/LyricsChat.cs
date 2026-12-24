using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Shapes;
using MusicBar.Infrastructure;
using MusicBar.Models;
using SkiaSharp;

namespace MusicBar.Views;

/// <summary>
/// The lyrics as a chat above the taskbar (<see cref="AppSettings.LyricsChat"/>): each line a message as it is sung,
/// the singer on the left with the cover as avatar and you on the right, turn by turn: the side changes with every
/// line. A line in brackets (backing vocals) is always your reply and takes no turn; a long break in the song starts
/// the next part from the singer again; a duet's tags (F:, M:, Nam:, Nữ:) decide the side when the lyrics have them.
/// Otherwise each side sends one to three lines before the other answers, as people chat, from the song's own dice
/// (the same song always chats the same way). "Typing" dots before each line, the sung part lit word by word, now and
/// then a reaction (Windows' colour emoji), "Seen" when a part ends; the bubbles' colours come from a palette. The last three messages stay; older ones float up and fade.
/// Everything on screen is worked out from the playback position alone each frame, so a seek or a pause never leaves
/// it wrong; only the motion (sliding, fading, the pop of a new message) carries from frame to frame.
/// </summary>
public sealed class LyricsChat : Canvas, IAboveLyrics
{
    const double Side = 4, AvatarSize = 26, AvatarGap = 7, MaxBubble = 380, Gap = 4, EdgeRoom = 22, FontSize0 = 14.5;
    const int Keep = 3;
    static readonly TimeSpan TypingLead = TimeSpan.FromSeconds(1.6), ReactAfter = TimeSpan.FromSeconds(0.8),
        SeenAfter = TimeSpan.FromSeconds(1.2), SeenBefore = TimeSpan.FromSeconds(3);

    /// <summary>A break in the song longer than this starts a new part (the chat: from the singer; karaoke: countdown).</summary>
    internal static readonly TimeSpan LongBreak = TimeSpan.FromSeconds(6);

    // Who sings a tagged line of a duet ("F: ...", "Nam: ...", "Song ca: ..."): the tag itself is not shown. Only these
    // words: a bracketed name would also catch section labels such as "[Chorus]".
    internal static readonly Regex DuetTag = new(@"^\s*(?<who>f|m|nữ|nu|nam|female|male|song ca|cả hai|both|女|男)\s*[:：]\s*",
        RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);

    /// <summary>Three messages and the room for "Seen", over the lyrics' place on the taskbar.</summary>
    public Size Strip => new(460, 196);

    public bool Centered => false;

    public void SetTrack(string title, string artist)
    {
    }

    static readonly Brush AvatarFallback = Frozen(new LinearGradientBrush(Color.FromRgb(0x3A, 0x4A, 0x7A), Color.FromRgb(0x8F, 0x7B, 0xD8), 45));
    const double ReactSize = 15;

    // Reactions, in Windows' own colour emoji: warm ones on a line heard before, any of them on the rest.
    static readonly string[] ChorusReacts = ["\u2764", "\U0001F525", "\U0001F60D", "\u2764"];
    static readonly string[] LineReacts = ["\U0001F602", "\U0001F62E", "\U0001F622", "\U0001F44D", "\u2764", "\U0001F525"];

    // The bubbles' colours (SetPalette): yours on the right, the singer's on the left, the text on each, the reaction's
    // little plate.
    Brush _mine = null!, _theirs = null!, _theirsEdge = null!, _badge = null!, _badgeEdge = null!;
    Color _mineText, _theirsText;

    static T Frozen<T>(T f) where T : Freezable
    {
        f.Freeze();
        return f;
    }

    /// <summary>A line of the lyrics as a message: its side, and the reaction it gets (now and then).</summary>
    sealed record Turn(int Line, bool Right, string? React, string Text, string? Sub);

    sealed class Msg
    {
        public required int Key;
        public required bool Right;
        public required Turn? Turn;
        public required FrameworkElement Root;
        public required Border Bubble;
        public required ScaleTransform Pop;
        public Ellipse? Avatar;
        public FrameworkElement? React;
        public ScaleTransform? ReactPop;
        public Ellipse[]? Dots;
        public readonly List<(SolidColorBrush Brush, double From, double To)> Words = [];
        public double Y = double.NaN, Fade, Age, Height, Width;
        public bool Leaving;
    }

    readonly List<Turn> _turns = [];
    readonly Dictionary<int, Msg> _items = [];
    readonly List<Msg> _order = [];
    readonly FrameworkElement _seen;
    SyncedLyrics? _lyrics;
    FontFamily _font = new("Segoe UI Variable Text, Segoe UI");
    ImageSource? _cover;
    ImageBrush? _coverBrush;
    bool _above = true;
    TimeSpan? _last;
    long _lastTick;
    double _seenFade;

    public LyricsChat()
    {
        ClipToBounds = false;
        IsHitTestVisible = false;
        _seen = SeenMark();
        _seen.Opacity = 0;
        Children.Add(_seen);
        SetPalette(ChatPalette.Coral, "", "", default);
    }

    /// <summary>
    /// The bubbles' colours: a made set, the cover's colour (<paramref name="accent"/>), or yours and the singer's picked
    /// by hand (hex). The text on each bubble is white or near black, whichever reads on it.
    /// </summary>
    public void SetPalette(ChatPalette palette, string mineHex, string theirsHex, Color accent)
    {
        var dark = Color.FromArgb(242, 48, 50, 56);
        var coral = (Color.FromRgb(0xFF, 0x6B, 0x6B), Color.FromRgb(0xFF, 0x8E, 0x53));
        var (a, b) = palette switch
        {
            ChatPalette.Ocean => (Color.FromRgb(0x0A, 0x7C, 0xFF), Color.FromRgb(0x8E, 0x3D, 0xFF)),
            ChatPalette.Mint => (Color.FromRgb(0x10, 0xB9, 0x81), Color.FromRgb(0x06, 0xB6, 0xD4)),
            ChatPalette.Sunset => (Color.FromRgb(0xFF, 0x5F, 0x6D), Color.FromRgb(0xFF, 0xC3, 0x71)),
            ChatPalette.Cover when accent.A > 0 => (Opaque(accent), Shade(Opaque(accent), 0.8)),
            ChatPalette.Custom when ColorUtil.TryParse(mineHex, out var mine) => (Opaque(mine), Shade(Opaque(mine), 0.86)),
            _ => coral,
        };
        var theirs = palette switch
        {
            ChatPalette.Sunset => Color.FromArgb(242, 58, 47, 63),
            ChatPalette.Light => Color.FromArgb(246, 242, 242, 245),
            ChatPalette.Custom when ColorUtil.TryParse(theirsHex, out var other) => Color.FromArgb(242, other.R, other.G, other.B),
            _ => dark,
        };
        _mine = Frozen(new LinearGradientBrush(a, b, new Point(0, 0), new Point(1, 1)));
        _mineText = Readable(Lerp(a, b, 0.5));
        _theirs = Frozen(new SolidColorBrush(theirs));
        _theirsText = Readable(theirs);
        bool light = _theirsText != Colors.White;
        _theirsEdge = Frozen(new SolidColorBrush(light ? Color.FromArgb(40, 0, 0, 0) : Color.FromArgb(22, 255, 255, 255)));
        _badge = Frozen(new SolidColorBrush(light ? Color.FromArgb(250, 250, 250, 252) : Color.FromArgb(250, 40, 42, 48)));
        _badgeEdge = Frozen(new SolidColorBrush(light ? Color.FromArgb(70, 0, 0, 0) : Color.FromArgb(230, 20, 20, 24)));
        Reset();
    }

    static Color Opaque(Color c) => Color.FromRgb(c.R, c.G, c.B);

    static Color Shade(Color c, double k) => Color.FromRgb((byte)(c.R * k), (byte)(c.G * k), (byte)(c.B * k));

    /// <summary>White text, or near black on a light bubble (by its luminance).</summary>
    static Color Readable(Color c)
    {
        static double Lin(byte v) => Math.Pow(v / 255.0, 2.2);
        double l = 0.2126 * Lin(c.R) + 0.7152 * Lin(c.G) + 0.0722 * Lin(c.B);
        return l > 0.42 ? Color.FromRgb(0x14, 0x16, 0x1A) : Colors.White;
    }

    double Dpi => VisualTreeHelper.GetDpi(this).PixelsPerDip;

    /// <summary>Where the taskbar is (the chat stacks away from it) and the lyrics' font.</summary>
    public void Configure(bool above, FontFamily font)
    {
        bool changed = above != _above || font.Source != _font.Source;
        _above = above;
        _font = font;
        if (changed) Reset();
    }

    public bool HasLyrics => _lyrics != null;

    /// <summary>Song by song: who sends each line, and which lines were heard before.</summary>
    public void ShowLyrics(SyncedLyrics lyrics)
    {
        _lyrics = lyrics;
        _turns.Clear();
        var lines = lyrics.Lines;
        bool tagged = lines.Any(l => DuetTag.IsMatch(l.Text));
        // The song's own dice: the same song always chats the same way, however it is sought or replayed.
        var dice = new Random(Seed(lines));
        bool runRight = false, tagRight = false, partStart = true;
        int runLeft = 0, sinceReact = 4;
        LyricLine? prev = null;
        var heard = new Dictionary<string, int>();
        for (int i = 0; i < lines.Count; i++)
        {
            var line = lines[i];
            if (line.IsBlank)
            {
                // A gap the lyrics mark (an instrumental part): the next part starts from the singer.
                partStart = true;
                prev = null;
                continue;
            }
            if (prev != null && line.Start - (prev.Start + prev.Sung) > LongBreak) partStart = true;
            string text = line.Text.Trim();
            bool side;
            var tag = DuetTag.Match(text);
            if (tag.Success && text.Length > tag.Length)
            {
                tagRight = IsHer(tag.Groups["who"].Value);
                text = text[tag.Length..].Trim();
                side = tagRight;
            }
            else if (IsBacking(text)) side = true;
            else if (tagged) side = tagRight;
            else
            {
                // A conversation, not ping-pong: each side sends one to three lines before the other answers.
                if (partStart || runLeft == 0)
                {
                    runRight = !partStart && !runRight;
                    double roll = dice.NextDouble();
                    runLeft = roll < 0.45 ? 1 : roll < 0.8 ? 2 : 3;
                }
                side = runRight;
                runLeft--;
                partStart = false;
            }
            string key = Key(text);
            int times = heard.GetValueOrDefault(key) + 1;
            heard[key] = times;
            // A reaction now and then: likelier on a line heard before, never two close together.
            string? react = null;
            double chance = dice.NextDouble();
            if (sinceReact >= 4 && chance < (times >= 2 ? 0.3 : 0.06))
            {
                var set = times >= 2 ? ChorusReacts : LineReacts;
                react = set[dice.Next(set.Length)];
                sinceReact = 0;
            }
            else sinceReact++;
            _turns.Add(new Turn(i, side, react, text, line.Sub));
            prev = line;
        }
        Reset();
    }

    /// <summary>No lyrics to chat (a message such as the track title shows elsewhere).</summary>
    public void Clear()
    {
        _lyrics = null;
        _turns.Clear();
        Reset();
    }

    void Reset()
    {
        foreach (var m in _order) Children.Remove(m.Root);
        _order.Clear();
        _items.Clear();
        _last = null;
        _seenFade = 0;
        _seen.Opacity = 0;
    }

    /// <summary>Whether a point (in this element's DIPs) is on a message: the window fades while the pointer is.</summary>
    public bool Covers(Point p)
    {
        foreach (var m in _order)
        {
            if (m.Leaving || m.Fade < 0.5 || double.IsNaN(m.Y)) continue;
            double x = GetLeft(m.Root);
            if (p.X >= x - 6 && p.X <= x + m.Width + 6 && p.Y >= m.Y - 6 && p.Y <= m.Y + m.Height + 6) return true;
        }
        return false;
    }

    /// <summary>Every frame: the messages for this moment of the song, and their motion toward it.</summary>
    public void Update(TimeSpan pos, bool playing, ImageSource? cover)
    {
        if (!ReferenceEquals(cover, _cover))
        {
            _cover = cover;
            _coverBrush = cover != null ? new ImageBrush(cover) { Stretch = Stretch.UniformToFill } : null;
            _coverBrush?.Freeze();
            foreach (var m in _order)
                if (m.Avatar != null) m.Avatar.Fill = (Brush?)_coverBrush ?? AvatarFallback;
        }
        long now = Environment.TickCount64;
        double dt = _lastTick == 0 ? 1.0 / 60 : Math.Clamp((now - _lastTick) / 1000.0, 0.001, 0.25);
        _lastTick = now;
        if (_lyrics == null || _turns.Count == 0 || ActualWidth <= 0)
        {
            Reset();
            return;
        }
        // A seek (or the first frame): everything appears in place, without the motion of a new message.
        bool snap = _last is not { } last || pos < last - TimeSpan.FromMilliseconds(250) || pos - last > TimeSpan.FromSeconds(1.5);
        _last = pos;
        if (snap) Reset();
        _last = pos;

        var lines = _lyrics.Lines;
        int k = LastStarted(pos);
        var target = new List<int>(Keep + 1);
        for (int i = Math.Max(0, k - Keep + 1); i <= k; i++) target.Add(i);
        // "Typing" for the next line, once the current one is sung and the next is close.
        int typingFor = -1;
        if (k + 1 < _turns.Count)
        {
            var next = lines[_turns[k + 1].Line];
            bool sung = k < 0 || pos >= lines[_turns[k].Line].Start + lines[_turns[k].Line].Sung;
            if (sung && next.Start > pos && next.Start - pos <= TypingLead) typingFor = k + 1;
        }
        if (typingFor >= 0) target.Add(TypingKey(typingFor));
        while (target.Count > Keep) target.RemoveAt(0);

        // Those no longer wanted leave; the new ones come in (at once after a seek).
        foreach (var m in _order)
            if (!m.Leaving && !target.Contains(m.Key)) m.Leaving = true;
        foreach (int key in target)
        {
            if (_items.TryGetValue(key, out var have))
            {
                have.Leaving = false;
                continue;
            }
            var m = key >= 0 ? MakeMessage(key) : MakeTyping(-key - 1);
            if (snap)
            {
                m.Fade = 1;
                m.Age = 10;
            }
            _items[key] = m;
            _order.Add(m);
            Children.Add(m.Root);
        }

        Group(target);
        Place(target, dt, snap);
        Light(pos, playing, now);

        // "Seen": a part has ended and the singer is quiet for a while (bottom taskbar only).
        bool seen = _above && k >= 0 && typingFor < 0 && pos >= lines[_turns[k].Line].Start + lines[_turns[k].Line].Sung + SeenAfter
                    && (k + 1 >= _turns.Count || lines[_turns[k + 1].Line].Start - pos > SeenBefore);
        _seenFade = Approach(_seenFade, seen ? 1 : 0, dt, 8);
        _seen.Opacity = _seenFade;
        if (_seenFade > 0)
        {
            _seen.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
            SetLeft(_seen, ActualWidth - Side - _seen.DesiredSize.Width);
            SetTop(_seen, ActualHeight - EdgeRoom + 4);
        }
    }

    int LastStarted(TimeSpan pos)
    {
        var lines = _lyrics!.Lines;
        int lo = 0, hi = _turns.Count - 1, found = -1;
        while (lo <= hi)
        {
            int mid = (lo + hi) / 2;
            if (lines[_turns[mid].Line].Start <= pos)
            {
                found = mid;
                lo = mid + 1;
            }
            else hi = mid - 1;
        }
        return found;
    }

    static int TypingKey(int turn) => -turn - 1;

    // ------------------------------------------------------------------ messages

    Msg MakeMessage(int index)
    {
        var turn = _turns[index];
        var line = _lyrics!.Lines[turn.Line];
        var text = new TextBlock
        {
            FontFamily = _font, FontSize = FontSize0, TextWrapping = TextWrapping.Wrap, MaxWidth = MaxBubble - 24,
            LineHeight = FontSize0 * 1.32, LineStackingStrategy = LineStackingStrategy.BlockLineHeight,
        };
        var msg = NewMsg(index, turn.Right, turn, text, out var stack);
        var ink = turn.Right ? _mineText : _theirsText;
        if (turn.Sub is { Length: > 0 } sub)
            stack.Children.Add(new TextBlock
            {
                Text = sub, FontFamily = _font, FontSize = 12, Foreground = new SolidColorBrush(Color.FromArgb(185, ink.R, ink.G, ink.B)),
                TextWrapping = TextWrapping.Wrap, MaxWidth = MaxBubble - 24, Margin = new Thickness(0, 1, 0, 0),
            });
        // The words, each lit as it is sung: by the lyrics' own word times, or spread by letters over the sung part.
        foreach (var (word, from, to) in Words(line, turn.Text))
        {
            var brush = new SolidColorBrush(Unsung(turn.Right));
            text.Inlines.Add(new Run(word) { Foreground = brush });
            msg.Words.Add((brush, from.TotalSeconds, to.TotalSeconds));
        }
        if (turn.React is { } react && Emoji.Picture(react, ReactSize, Dpi) is { } picture)
        {
            var face = new Image { Source = picture, Width = ReactSize, Height = ReactSize };
            RenderOptions.SetBitmapScalingMode(face, BitmapScalingMode.HighQuality);
            var badge = new Border
            {
                Background = _badge, BorderBrush = _badgeEdge, BorderThickness = new Thickness(1.5), CornerRadius = new CornerRadius(12),
                Padding = new Thickness(3), Opacity = 0, Child = face,
                HorizontalAlignment = turn.Right ? HorizontalAlignment.Left : HorizontalAlignment.Right,
                VerticalAlignment = VerticalAlignment.Bottom, Margin = turn.Right ? new Thickness(-8, 0, 0, -12) : new Thickness(0, 0, -8, -12),
            };
            msg.ReactPop = new ScaleTransform(0.4, 0.4);
            badge.RenderTransformOrigin = new Point(0.5, 0.5);
            badge.RenderTransform = msg.ReactPop;
            ((Grid)msg.Bubble.Parent).Children.Add(badge);
            ((Grid)msg.Bubble.Parent).Margin = new Thickness(0, 0, 0, 11);
            msg.React = badge;
        }
        Fit(msg);
        return msg;
    }

    Msg MakeTyping(int index)
    {
        var turn = _turns[index];
        var dots = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(1, 5, 1, 4) };
        var made = new Ellipse[3];
        for (int i = 0; i < 3; i++)
        {
            made[i] = new Ellipse { Width = 7, Height = 7, Fill = new SolidColorBrush(Faded(turn.Right ? _mineText : _theirsText, 200)), Margin = new Thickness(i == 0 ? 0 : 4, 0, 0, 0), RenderTransform = new TranslateTransform() };
            dots.Children.Add(made[i]);
        }
        var msg = NewMsg(TypingKey(index), turn.Right, null, dots, out _);
        msg.Dots = made;
        Fit(msg);
        return msg;
    }

    Msg NewMsg(int key, bool right, Turn? turn, FrameworkElement content, out StackPanel stack)
    {
        stack = new StackPanel();
        stack.Children.Add(content);
        var pop = new ScaleTransform(0.86, 0.86);
        var bubble = new Border
        {
            Background = right ? _mine : _theirs, BorderBrush = right ? null : _theirsEdge, BorderThickness = new Thickness(right ? 0 : 1),
            CornerRadius = new CornerRadius(18), Padding = new Thickness(12, 7, 12, 8), Child = stack,
            RenderTransformOrigin = new Point(right ? 1 : 0, 1), RenderTransform = pop,
        };
        var holder = new Grid();
        holder.Children.Add(bubble);
        var row = new StackPanel { Orientation = Orientation.Horizontal };
        Ellipse? avatar = null;
        if (!right)
        {
            avatar = new Ellipse
            {
                Width = AvatarSize, Height = AvatarSize, Fill = (Brush?)_coverBrush ?? AvatarFallback, VerticalAlignment = VerticalAlignment.Bottom,
                Margin = new Thickness(0, 0, AvatarGap, 0), Stroke = new SolidColorBrush(Color.FromArgb(60, 0, 0, 0)), StrokeThickness = 1,
            };
            row.Children.Add(avatar);
        }
        row.Children.Add(holder);
        return new Msg { Key = key, Right = right, Turn = turn, Root = row, Bubble = bubble, Pop = pop, Avatar = avatar, Fade = 0 };
    }

    static void Fit(Msg m)
    {
        m.Root.Measure(new Size(MaxBubble + AvatarSize + AvatarGap + 20, double.PositiveInfinity));
        m.Width = m.Root.DesiredSize.Width;
        m.Height = m.Root.DesiredSize.Height;
    }

    /// <summary>Messages in a row from the same side: rounder ends, the avatar only by the last of them.</summary>
    void Group(List<int> target)
    {
        for (int i = 0; i < target.Count; i++)
        {
            var m = _items[target[i]];
            bool sameBefore = i > 0 && _items[target[i - 1]].Right == m.Right;
            bool sameAfter = i + 1 < target.Count && _items[target[i + 1]].Right == m.Right;
            // Stacked away from the taskbar, the newest nearest it: "before" is above for a bottom taskbar.
            bool joinTop = _above ? sameBefore : sameAfter, joinBottom = _above ? sameAfter : sameBefore;
            const double round = 18, tight = 5;
            m.Bubble.CornerRadius = m.Right
                ? new CornerRadius(round, joinTop ? tight : round, joinBottom ? tight : round, round)
                : new CornerRadius(joinTop ? tight : round, round, round, joinBottom ? tight : round);
            if (m.Avatar != null) m.Avatar.Visibility = sameAfter ? Visibility.Hidden : Visibility.Visible;
        }
    }

    /// <summary>Where each message goes (stacked from the taskbar's side), and its slide and fade toward it.</summary>
    void Place(List<int> target, double dt, bool snap)
    {
        double w = ActualWidth, h = ActualHeight;
        // From the taskbar outward: newest first.
        double edge = _above ? h - EdgeRoom : EdgeRoom - 8;
        var placed = new HashSet<Msg>();
        for (int i = target.Count - 1; i >= 0; i--)
        {
            var m = _items[target[i]];
            double y = _above ? edge - m.Height : edge;
            edge = _above ? y - Gap : edge + m.Height + Gap;
            Settle(m, y, dt, snap);
            placed.Add(m);
        }
        for (int i = _order.Count - 1; i >= 0; i--)
        {
            var m = _order[i];
            if (placed.Contains(m)) continue;
            // Leaving: drifts away from the taskbar and fades; gone once faded.
            double y = (double.IsNaN(m.Y) ? 0 : m.Y) + (_above ? -14 : 14) * dt * 4;
            m.Fade = Approach(m.Fade, 0, dt, 10);
            m.Y = y;
            if (m.Fade <= 0.02)
            {
                Children.Remove(m.Root);
                _order.RemoveAt(i);
                if (_items.TryGetValue(m.Key, out var same) && ReferenceEquals(same, m)) _items.Remove(m.Key);
                continue;
            }
            Show(m, w);
        }
        foreach (var m in placed) Show(m, w);
    }

    void Settle(Msg m, double y, double dt, bool snap)
    {
        if (double.IsNaN(m.Y) || snap) m.Y = y + (snap ? 0 : (_above ? 10 : -10));
        m.Y += (y - m.Y) * (1 - Math.Exp(-dt * 14));
        if (Math.Abs(m.Y - y) < 0.2) m.Y = y;
        m.Fade = Approach(m.Fade, 1, dt, 9);
        m.Age += dt;
        // The pop of a new message: a quick overshoot to full size.
        double s = m.Age >= 0.35 ? 1 : 1 - 0.14 * Math.Exp(-m.Age * 9) * Math.Cos(m.Age * 14);
        m.Pop.ScaleX = m.Pop.ScaleY = Math.Clamp(s, 0.8, 1.05);
    }

    void Show(Msg m, double w)
    {
        SetLeft(m.Root, m.Right ? w - Side - m.Width : Side);
        SetTop(m.Root, Math.Round(m.Y));
        m.Root.Opacity = m.Fade;
    }

    /// <summary>The sung words lit, the hearts popped in, the typing dots bobbing.</summary>
    void Light(TimeSpan pos, bool playing, long now)
    {
        double t = pos.TotalSeconds;
        foreach (var m in _order)
        {
            if (m.Turn is { } turn)
            {
                var line = _lyrics!.Lines[turn.Line];
                foreach (var (brush, from, to) in m.Words)
                {
                    double p = to > from ? Math.Clamp((t - from) / (to - from), 0, 1) : t >= from ? 1 : 0;
                    var c = Lerp(Unsung(m.Right), m.Right ? _mineText : _theirsText, p);
                    if (brush.Color != c) brush.Color = c;
                }
                if (m.React is { } badge && m.ReactPop is { } pop)
                {
                    // Dropped on a moment after the line comes: a quick pop past full size, then settled.
                    double since = t - (line.Start + ReactAfter).TotalSeconds;
                    badge.Opacity = Math.Clamp(since / 0.12, 0, 1);
                    double s = since <= 0 ? 0.4 : since >= 0.45 ? 1 : 1 + 0.32 * Math.Sin(since / 0.45 * Math.PI) * (1 - since / 0.45) + (since < 0.1 ? -0.6 * (0.1 - since) / 0.1 : 0);
                    pop.ScaleX = pop.ScaleY = Math.Clamp(s, 0.3, 1.3);
                }
            }
            if (m.Dots is { } dots)
            {
                double phase = playing ? now / 1000.0 : 0;
                for (int i = 0; i < dots.Length; i++)
                {
                    double b = Math.Max(0, Math.Sin((phase - i * 0.15) * Math.PI * 2 / 1.1));
                    ((TranslateTransform)dots[i].RenderTransform).Y = -3.5 * b;
                    dots[i].Opacity = 0.5 + 0.5 * b;
                }
            }
        }
    }

    Color Unsung(bool right) => Faded(right ? _mineText : _theirsText, right ? (byte)165 : (byte)125);

    static Color Faded(Color c, byte alpha) => Color.FromArgb(alpha, c.R, c.G, c.B);

    /// <summary>A song's lyrics as a number (FNV-1a): the seed of its dice.</summary>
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

    /// <summary>Windows' colour emoji as small pictures (WPF draws emoji in one colour), drawn with Skia, once each.</summary>
    static class Emoji
    {
        static readonly Dictionary<(string, int), BitmapSource?> Made = [];

        public static ImageSource? Picture(string emoji, double dips, double pixelsPerDip)
        {
            int px = Math.Max(8, (int)Math.Ceiling(dips * pixelsPerDip));
            if (Made.TryGetValue((emoji, px), out var made)) return made;
            BitmapSource? picture = null;
            try
            {
                using var face = SKTypeface.FromFamilyName("Segoe UI Emoji");
                using var font = new SKFont(face, px * 0.9f);
                using var paint = new SKPaint { IsAntialias = true };
                using var bitmap = new SKBitmap(new SKImageInfo(px, px, SKColorType.Bgra8888, SKAlphaType.Premul));
                using (var canvas = new SKCanvas(bitmap))
                {
                    canvas.Clear(SKColors.Transparent);
                    font.MeasureText(emoji, out var bounds, paint);
                    canvas.DrawText(emoji, px / 2f - bounds.MidX, px / 2f - bounds.MidY, SKTextAlign.Left, font, paint);
                }
                picture = BitmapSource.Create(px, px, 96 * pixelsPerDip, 96 * pixelsPerDip, PixelFormats.Pbgra32, null, bitmap.Bytes, bitmap.RowBytes);
                picture.Freeze();
            }
            catch (Exception ex)
            {
                Log.Error("Drawing a reaction emoji failed", ex);
            }
            Made[(emoji, px)] = picture;
            return picture;
        }
    }

    static Color Lerp(Color a, Color b, double p) => Color.FromArgb(
        (byte)Math.Round(a.A + (b.A - a.A) * p), (byte)Math.Round(a.R + (b.R - a.R) * p),
        (byte)Math.Round(a.G + (b.G - a.G) * p), (byte)Math.Round(a.B + (b.B - a.B) * p));

    static double Approach(double v, double target, double dt, double speed)
    {
        v += (target - v) * (1 - Math.Exp(-dt * speed));
        return Math.Abs(v - target) < 0.004 ? target : v;
    }

    /// <summary>
    /// The words of a line with when each is sung: the lyrics' own word times when the line was synced word by word
    /// (and shown as written), otherwise the sung part (<see cref="LyricLine.Sung"/>) spread over the words by letters.
    /// </summary>
    internal static IEnumerable<(string Word, TimeSpan From, TimeSpan To)> Words(LyricLine line, string text)
    {
        var end = line.Start + line.Sung;
        if (line.Words is { Count: > 0 } words && string.Concat(words.Select(w => w.Text)).Trim() == text)
        {
            for (int i = 0; i < words.Count; i++)
            {
                var to = i + 1 < words.Count ? words[i + 1].Start : (end > words[i].Start ? end : words[i].Start + TimeSpan.FromSeconds(0.4));
                yield return (words[i].Text, words[i].Start, to);
            }
            yield break;
        }
        var parts = Regex.Split(text, @"(?<=\s)");
        double total = parts.Sum(p => Math.Max(1, p.Trim().Length));
        double at = line.Start.TotalSeconds, span = (end - line.Start).TotalSeconds;
        foreach (var p in parts)
        {
            if (p.Length == 0) continue;
            double d = span * Math.Max(1, p.Trim().Length) / total;
            yield return (p, TimeSpan.FromSeconds(at), TimeSpan.FromSeconds(at + d));
            at += d;
        }
    }

    /// <summary>A whole line in brackets: backing vocals, your reply.</summary>
    static bool IsBacking(string text) => text.Length > 2 && ((text[0] == '(' && text[^1] == ')') || (text[0] == '（' && text[^1] == '）'));

    internal static bool IsHer(string who) => who.Trim().ToLowerInvariant() is "f" or "nữ" or "nu" or "female" or "女";

    internal static bool IsBoth(string who) => who.Trim().ToLowerInvariant() is "song ca" or "cả hai" or "both";

    /// <summary>A line as heard: letters and digits only, lower case, so "Em ơi!" and "em ơi" are the same line.</summary>
    static string Key(string text)
    {
        var sb = new StringBuilder(text.Length);
        foreach (char c in text.ToLowerInvariant())
            if (char.IsLetterOrDigit(c)) sb.Append(c);
            else if (char.IsWhiteSpace(c) && sb.Length > 0 && sb[^1] != ' ') sb.Append(' ');
        return sb.ToString().Trim();
    }

    /// <summary>"Seen", with MusicBar's face: under the last message when a part ends.</summary>
    FrameworkElement SeenMark()
    {
        var face = new Canvas { Width = 18, Height = 18 };
        face.Children.Add(new Ellipse { Width = 18, Height = 18, Fill = new LinearGradientBrush(Color.FromRgb(0x2A, 0x2D, 0x38), Color.FromRgb(0x16, 0x18, 0x1F), 90) });
        foreach (double x in new[] { 4.2, 9.6 })
        {
            var eye = new Ellipse { Width = 4.6, Height = 6, Fill = new SolidColorBrush(Color.FromRgb(0xFF, 0xFD, 0xF6)) };
            SetLeft(eye, x);
            SetTop(eye, 4);
            face.Children.Add(eye);
            var pupil = new Ellipse { Width = 2.2, Height = 2.2, Fill = new SolidColorBrush(Color.FromRgb(0x15, 0x17, 0x1E)) };
            SetLeft(pupil, x + 1.5);
            SetTop(pupil, 6.2);
            face.Children.Add(pupil);
        }
        var mouth = new Path
        {
            Data = Geometry.Parse("M5.4,11.6 Q9,14.6 12.6,11.6"), Stroke = new SolidColorBrush(Color.FromRgb(0xFF, 0xFD, 0xF6)),
            StrokeThickness = 1.3, StrokeStartLineCap = PenLineCap.Round, StrokeEndLineCap = PenLineCap.Round,
        };
        face.Children.Add(mouth);
        var label = new TextBlock
        {
            Text = Loc.T("Chat_Seen"), FontSize = 11, Foreground = new SolidColorBrush(Color.FromArgb(215, 255, 255, 255)),
            VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(5, 0, 0, 0),
            Effect = new System.Windows.Media.Effects.DropShadowEffect { ShadowDepth = 0, BlurRadius = 3, Opacity = 0.9, Color = Colors.Black },
        };
        return new StackPanel { Orientation = Orientation.Horizontal, Children = { face, label }, IsHitTestVisible = false };
    }
}
