using System;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Threading;
using MusicBar.Interop;
using MusicBar.Services;

namespace MusicBar.Views;

/// <summary>
/// The part of a skin that rises above the taskbar: a skin saying "//! headroom: N" (fire off a sword lying on the
/// taskbar, sparks, a beam from above) draws up to N DIPs onto the desktop here. It is see-through and click-through,
/// fed every frame from the bar's own engine, so both halves keep the same time, sound and colours; the overlay
/// shows it only while nothing but the desktop is in that strip (never over a window, a game, the Start menu).
/// </summary>
public sealed class TaskbarHeadroomWindow : Window
{
    readonly SkinView _view = new();

    public TaskbarHeadroomWindow()
    {
        Title = "MusicBar Headroom";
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
        UseLayoutRounding = true;
        Content = _view;
        SourceInitialized += (_, _) =>
        {
            Hwnd = new WindowInteropHelper(this).Handle;
            Native.AddExStyle(Hwnd, Native.WS_EX_TOOLWINDOW | Native.WS_EX_NOACTIVATE | Native.WS_EX_TRANSPARENT,
                Native.WS_EX_APPWINDOW);
            CpuRendering.Set(this, SkinLibrary.IsDirect3D11(_view.Skin?.Bytecode));
        };
        _fadeTimer.Tick += (_, _) =>
        {
            if (IsVisible) UpdateHoverFade();
            else _fadeTimer.Stop();
        };
        IsVisibleChanged += (_, _) =>
        {
            if (IsVisible) return;
            _fadeTimer.Stop();
            _hovered = false;
            _fade = 1.0;
            _lastFadeTick = _lastFrame = _frameGap = 0;
            _view.Opacity = 1.0;
        };
    }

    public IntPtr Hwnd { get; private set; }

    const double HoverOpacity = 0.20; // Fade out by 80% when hovering over drawn headroom art
    // How far past the strip the pointer still fades the art: onto the desktop only, never onto the taskbar.
    const int Reach = 24;
    const int Near = 96;
    const long SlowFrames = 100;
    bool _hovered;
    bool _above = true;
    double _fade = 1.0;
    long _lastFadeTick, _lastFrame, _frameGap;
    readonly DispatcherTimer _fadeTimer = new(DispatcherPriority.Render);
    static readonly TimeSpan Fading = TimeSpan.FromMilliseconds(16), Watching = TimeSpan.FromMilliseconds(50);

    /// <summary>
    /// The skin to draw, the taskbar's thickness and the headroom's (DIPs), and whether the headroom is above the
    /// taskbar (a taskbar at the bottom) or below it (at the top).
    /// </summary>
    public void Configure(SkinInfo skin, double barHeight, double headroom, bool above)
    {
        _above = above;
        _view.SetSkin(skin);
        _view.SetHeadroom(headroom, isHeadroom: true, barHeight, above);
        // A WPF effect runs only on the graphics card; a Direct3D 11 skin arrives as a bitmap, fine on the CPU.
        CpuRendering.Set(this, SkinLibrary.IsDirect3D11(skin.Bytecode));
    }

    /// <summary>One frame, from the engine that keeps the bar's clock, audio and colours.</summary>
    public void Update(SeekRenderer engine)
    {
        long now = Environment.TickCount64;
        _frameGap = _lastFrame == 0 ? 0 : now - _lastFrame;
        _lastFrame = now;
        _view.Update(engine);
        UpdateHoverFade();
    }

    void UpdateHoverFade()
    {
        if (Hwnd == IntPtr.Zero) return;
        bool overArt = false, near = false;
        if (Native.GetCursorPos(out var pt) && Native.ScreenToClient(Hwnd, ref pt) && Native.GetClientRect(Hwnd, out var rc)
            && rc.Width > 0 && rc.Height > 0)
        {
            near = pt.X >= -Near && pt.X < rc.Width + Near && pt.Y >= -Near && pt.Y < rc.Height + Near;
            int top = _above ? -Reach : 0, bottom = _above ? rc.Height : rc.Height + Reach;
            if (pt.X >= -Reach && pt.X < rc.Width + Reach && pt.Y >= top && pt.Y < bottom)
            {
                int cy = Math.Clamp(pt.Y, 0, rc.Height - 1);
                var (avg, max) = _view.SampleAlphaAround(pt.X, cy, rc.Width, rc.Height, radius: _hovered ? 42 : 24);
                // Hysteresis: solid art density (avg >= 0.09) enters fade (ignoring stray falling petals);
                // stays faded while any drawn art remains within 42px so canopy gaps never flicker.
                overArt = _hovered ? (max >= 0.08) : (avg >= 0.09 && max >= 0.35);
            }
        }
        _hovered = overArt;
        long now = Environment.TickCount64;
        double gap = (now - _lastFadeTick) / 1000.0;
        double dt = _lastFadeTick == 0 || gap > 0.1 ? 1.0 / 60 : Math.Max(gap, 0.001);
        _lastFadeTick = now;
        double target = overArt ? HoverOpacity : 1.0;
        double speed = overArt ? 16.0 : 9.0;
        _fade += (target - _fade) * (1.0 - Math.Exp(-dt * speed));
        if (Math.Abs(_fade - target) < 0.003) _fade = target;
        if (Math.Abs(_view.Opacity - _fade) > 0.002) _view.Opacity = _fade;

        // Slow frames (paused music): watch the pointer near the strip and keep a fade moving between them.
        bool slow = _frameGap >= SlowFrames || now - _lastFrame >= SlowFrames;
        bool settled = _fade == target;
        if (slow && (near || !settled))
        {
            var interval = settled ? Watching : Fading;
            if (_fadeTimer.Interval != interval) _fadeTimer.Interval = interval;
            if (!_fadeTimer.IsEnabled) _fadeTimer.Start();
        }
        else if (_fadeTimer.IsEnabled) _fadeTimer.Stop();
    }
}
