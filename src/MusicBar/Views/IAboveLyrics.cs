using System;
using System.Windows;
using System.Windows.Media;
using MusicBar.Models;

namespace MusicBar.Views;

/// <summary>
/// A way of showing the lyrics above the taskbar (<see cref="AppSettings.LyricsAbove"/>): the chat
/// (<see cref="LyricsChat"/>) or the karaoke (<see cref="LyricsKaraoke"/>). Each lays itself out from the playback
/// position alone every frame; the window (<see cref="LyricsAboveWindow"/>) and the overlay place it and say when.
/// </summary>
public interface IAboveLyrics
{
    /// <summary>It has synced lyrics to show.</summary>
    bool HasLyrics { get; }

    /// <summary>Its strip in DIPs, from the taskbar's edge outward.</summary>
    Size Strip { get; }

    /// <summary>Placed at the middle of the screen; otherwise over the lyrics' place on the taskbar.</summary>
    bool Centered { get; }

    /// <summary>Which side the taskbar is on (above: a taskbar at the bottom) and the lyrics' font.</summary>
    void Configure(bool above, FontFamily font);

    /// <summary>The song playing, for a title card.</summary>
    void SetTrack(string title, string artist);

    void ShowLyrics(SyncedLyrics lyrics);

    /// <summary>No lyrics to show: the song's message shows on the taskbar instead.</summary>
    void Clear();

    /// <summary>One frame at the lyrics' position.</summary>
    void Update(TimeSpan position, bool playing, ImageSource? cover);

    /// <summary>Whether a point (DIPs, in the strip) is on what is drawn: the window fades while the pointer is.</summary>
    bool Covers(Point p);
}
