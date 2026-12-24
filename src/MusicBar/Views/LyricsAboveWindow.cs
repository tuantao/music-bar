using System;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using MusicBar.Interop;
using MusicBar.Models;

namespace MusicBar.Views;

/// <summary>
/// The lyrics' own strip above the taskbar (below it for a taskbar at the top): see-through and click-through, holding
/// the chosen way of showing them (<see cref="IAboveLyrics"/>). It fades while the pointer is on what is drawn, so
/// whatever is under it stays in reach; the overlay places and shows it (<see cref="TaskbarOverlay"/>).
/// </summary>
public sealed class LyricsAboveWindow : Window
{
    const double HoverOpacity = 0.22;
    IAboveLyrics? _view;
    double _fade = 1;
    long _lastTick;

    public LyricsAboveWindow()
    {
        Title = "MusicBar Lyrics Above";
        WindowStyle = WindowStyle.None;
        AllowsTransparency = true;
        Background = Brushes.Transparent;
        ResizeMode = ResizeMode.NoResize;
        ShowInTaskbar = false;
        ShowActivated = false;
        Topmost = true;
        Focusable = false;
        IsHitTestVisible = false;
        Left = Top = -20000;
        Width = 400;
        Height = 100;
        // On the CPU like the bar's other windows: read back from the graphics card every frame, a see-through window
        // costs far more memory (CpuRendering); the styles are drawn to be cheap there.
        CpuRendering.Use(this);
        UseLayoutRounding = true;
        SourceInitialized += (_, _) =>
        {
            Hwnd = new WindowInteropHelper(this).Handle;
            Native.AddExStyle(Hwnd, Native.WS_EX_TOOLWINDOW | Native.WS_EX_NOACTIVATE | Native.WS_EX_TRANSPARENT,
                Native.WS_EX_APPWINDOW);
        };
        IsVisibleChanged += (_, _) =>
        {
            if (IsVisible) return;
            _fade = 1;
            if (Content is UIElement e) e.Opacity = 1;
            _lastTick = 0;
        };
    }

    public IntPtr Hwnd { get; private set; }

    /// <summary>The way of showing the lyrics in the strip (the chat or the karaoke).</summary>
    public void SetView(IAboveLyrics view)
    {
        if (ReferenceEquals(view, _view)) return;
        if (Content is UIElement old) old.Opacity = 1;
        _view = view;
        Content = (UIElement)view;
        _fade = 1;
    }

    /// <summary>One frame at the lyrics' position, with the cover (the chat's avatar).</summary>
    public void Update(TimeSpan position, bool playing, ImageSource? cover)
    {
        if (_view is not { } view) return;
        view.Update(position, playing, cover);
        long now = Environment.TickCount64;
        double dt = _lastTick == 0 ? 1.0 / 60 : Math.Clamp((now - _lastTick) / 1000.0, 0.001, 0.25);
        _lastTick = now;
        bool over = false;
        if (Hwnd != IntPtr.Zero && Native.GetCursorPos(out var pt) && Native.ScreenToClient(Hwnd, ref pt))
        {
            var dpi = VisualTreeHelper.GetDpi(this);
            over = view.Covers(new Point(pt.X / dpi.DpiScaleX, pt.Y / dpi.DpiScaleY));
        }
        double target = over ? HoverOpacity : 1;
        _fade += (target - _fade) * (1 - Math.Exp(-dt * (over ? 16 : 9)));
        if (Math.Abs(_fade - target) < 0.003) _fade = target;
        var element = (UIElement)view;
        if (Math.Abs(element.Opacity - _fade) > 0.002) element.Opacity = _fade;
    }
}
