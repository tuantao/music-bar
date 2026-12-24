using System;
using System.Collections.Generic;
using System.Linq;
using MusicBar.Models;

namespace MusicBar.Views;

/// <summary>
/// A song's lyrics as a lyric style sees them (<see cref="LyricsSkinView"/>): the lines with words in them, when each
/// comes on and goes off, and the spans with singing and without. Worked out once per song; everything after that is a
/// question of where the song is, so a seek shows exactly what playing through would.
/// </summary>
public sealed class LyricTimeline
{
    public sealed record Line(int Index, IReadOnlyList<SungWord> Words, IReadOnlyList<SungWord>? Sub, double Start, double SungEnd)
    {
        /// <summary>It comes on a moment before it is sung, in what room the line before leaves.</summary>
        public double On { get; internal set; }
        /// <summary>It goes off: when the next one comes on, or a little after it is sung when nothing follows for a while.</summary>
        public double Off { get; internal set; }
    }

    // A line stays this long after its last word when a pause follows, and a pause shorter than this isn't one.
    const double Linger = 2.2, ShortestBreak = 1.6;

    public IReadOnlyList<Line> Lines { get; }

    /// <summary>The spans with lyrics on, from the first line's coming on (a gap between two of them is a break).</summary>
    public IReadOnlyList<(double From, double To)> Singing { get; }

    public LyricTimeline(SyncedLyrics lyrics)
    {
        var lines = new List<Line>();
        var blanks = new List<double>();
        bool tagged = lyrics.Lines.Any(l => LyricsChat.DuetTag.IsMatch(l.Text));
        for (int i = 0; i < lyrics.Lines.Count; i++)
        {
            var line = lyrics.Lines[i];
            var text = line.Text.Trim();
            if (tagged && LyricsChat.DuetTag.Match(text) is { Success: true } tag) text = text[tag.Length..].Trim();
            double start = line.Start.TotalSeconds;
            if (text.Length == 0)
            {
                blanks.Add(start);
                continue;
            }
            var sub = string.IsNullOrWhiteSpace(line.Sub) ? null : Words(line, line.Sub.Trim());
            lines.Add(new Line(lines.Count, Words(line, text), sub, start, start + line.Sung.TotalSeconds));
        }
        for (int i = 0; i < lines.Count; i++)
        {
            double room = i == 0 ? 0.35 : lines[i].Start - lines[i - 1].SungEnd;
            lines[i].On = lines[i].Start - Math.Clamp(room, 0.06, 0.35);
        }
        var singing = new List<(double, double)>();
        double from = lines.Count > 0 ? lines[0].On : 0;
        for (int i = 0; i < lines.Count; i++)
        {
            double next = i + 1 < lines.Count ? lines[i + 1].On : double.PositiveInfinity;
            // A blank line in the file says where the singing stops; else a while after the last word.
            double blank = blanks.FirstOrDefault(b => b > lines[i].Start && b < next, double.PositiveInfinity);
            double off = Math.Min(lines[i].SungEnd + Linger, Math.Max(blank, lines[i].SungEnd + 0.6));
            if (next - off < ShortestBreak) off = next;
            lines[i].Off = off;
            if (off >= next) continue;
            singing.Add((from, off));
            if (i + 1 < lines.Count) from = lines[i + 1].On;
        }
        Lines = lines;
        Singing = singing;
    }

    /// <summary>The line that is on, or was on last (-1 before the first).</summary>
    public int At(double position)
    {
        int low = 0, high = Lines.Count - 1, found = -1;
        while (low <= high)
        {
            int middle = (low + high) / 2;
            if (Lines[middle].On <= position) (found, low) = (middle, middle + 1);
            else high = middle - 1;
        }
        return found;
    }

    /// <summary>
    /// A line's words with their times (word-synced ones their own, others shared out by length); a run of Chinese or
    /// Japanese with no spaces is parted into its characters, which is how it is sung.
    /// </summary>
    static IReadOnlyList<SungWord> Words(LyricLine line, string text)
    {
        var words = new List<SungWord>();
        foreach (var (word, from, to) in LyricsChat.Words(line, text))
        {
            double start = from.TotalSeconds, length = Math.Max(0.02, (to - from).TotalSeconds);
            if (!word.Any(LyricLayout.Ideographic))
            {
                words.Add(new SungWord(word, start, start + length));
                continue;
            }
            var parts = Parts(word);
            double total = parts.Count;
            for (int i = 0; i < parts.Count; i++)
                words.Add(new SungWord(parts[i], start + length * i / total, start + length * (i + 1) / total));
        }
        return words;
    }

    /// <summary>One character a part; letters of other scripts stay together, and marks, small kana and closing punctuation with the character before.</summary>
    static List<string> Parts(string word)
    {
        const string stays = "ぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮー、。，．！？」』）】〉》…・：；,.!?)";
        var parts = new List<string>();
        for (int i = 0; i < word.Length;)
        {
            int end = i + (char.IsHighSurrogate(word[i]) && i + 1 < word.Length ? 2 : 1);
            if (!LyricLayout.Ideographic(word[i]))
                while (end < word.Length && !LyricLayout.Ideographic(word[end])) end++;
            while (end < word.Length && (stays.Contains(word[end]) || char.IsWhiteSpace(word[end]))) end++;
            parts.Add(word[i..end]);
            i = end;
        }
        // Opening punctuation goes with what follows it.
        for (int i = parts.Count - 2; i >= 0; i--)
            if ("「『（【〈《(".Contains(parts[i][^1]))
            {
                parts[i] += parts[i + 1];
                parts.RemoveAt(i + 1);
            }
        return parts;
    }
}
