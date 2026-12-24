using System;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;

namespace MusicBar.Views;

/// <summary>
/// A lyric style from a file in a small tile, standing on the tile's bottom edge and seen from close enough to read it.
/// Most of a style's stage is empty most of the time, and shown whole its letters would be a few pixels tall; so the
/// frame closes in on where things have been drawn, and eases back when something shows up further out.
/// </summary>
sealed class LyricsCloseUp : Canvas
{
    /// <summary>The least of the stage shown, in its own units: closer, and a short line would look like a giant one.</summary>
    const double Nearest = 360;

    readonly TranslateTransform _move = new();
    readonly ScaleTransform _zoom = new();
    readonly double _widest;
    Size _strip;
    Rect _seen = Rect.Empty;
    double _width, _left;
    long _looked, _moved;

    public LyricsSkinView View { get; }

    /// <param name="widest">How much of a style that asks for the whole screen is laid out.</param>
    public LyricsCloseUp(LyricsSkinView view, double widest)
    {
        View = view;
        _widest = widest;
        ClipToBounds = true;
        IsHitTestVisible = false;
        // A tile's worth of pixels: nine drawn at full size would cost what nine taskbars do.
        view.Detail = 0.75;
        view.RenderTransform = new TransformGroup { Children = { _move, _zoom } };
        Children.Add(view);
        FitStrip();
    }

    void FitStrip()
    {
        if (View.Strip == _strip) return;
        _strip = View.Strip;
        View.Width = Math.Min(_strip.Width, _widest);
        View.Height = _strip.Height;
        // The next look waits: until the view is laid out and drawn again, its frame is the old size's.
        (_seen, _width, _looked) = (Rect.Empty, 0, Environment.TickCount64);
    }

    /// <summary>After each of the view's updates: looks a few times a second where things are, and moves there.</summary>
    public void Follow()
    {
        FitStrip();
        double wide = ActualWidth, tall = ActualHeight, stage = View.Width;
        if (wide <= 0 || tall <= 0) return;
        long now = Environment.TickCount64;
        if (now - _looked >= 250)
        {
            _looked = now;
            if (View.Ink() is { IsEmpty: false } ink) _seen.Union(ink);
        }
        double toWidth = stage, toLeft = 0;
        if (!_seen.IsEmpty)
        {
            double high = (_strip.Height - _seen.Top + 6) * wide / tall;
            toWidth = Math.Min(Math.Max(Math.Max(_seen.Width + 44, high), Nearest), Math.Max(stage, high));
            toLeft = _seen.Left + _seen.Width / 2 - toWidth / 2;
            if (toWidth < stage) toLeft = Math.Clamp(toLeft, 0, stage - toWidth);
        }
        // The first look is a cut, the later ones a glide.
        double k = _width <= 0 ? 1 : 1 - Math.Exp(-Math.Min(0.1, (now - _moved) / 1000.0) * 6);
        _moved = now;
        _width += (toWidth - _width) * k;
        _left += (toLeft - _left) * k;
        if (_seen.IsEmpty) _width = 0;
        double shown = _width > 0 ? _width : toWidth, zoom = wide / shown;
        _move.X = _width > 0 ? -_left : 0;
        _move.Y = -_strip.Height;
        _zoom.ScaleX = _zoom.ScaleY = zoom;
        SetTop(View, tall);
    }
}
