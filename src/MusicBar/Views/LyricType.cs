using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows;
using HarfBuzzSharp;
using MusicBar.Infrastructure;
using MusicBar.Services;
using SkiaSharp;
using Buffer = HarfBuzzSharp.Buffer;

namespace MusicBar.Views;

/// <summary>
/// One typeface set up for both of the text engine's libraries: HarfBuzz works out which glyphs a word needs and where
/// they go (kerning, Vietnamese marks, Thai, Arabic), Skia draws them. The tables HarfBuzz asks for come from Skia, so a
/// big Chinese font is never read whole; the widths too, which is what keeps a variable font's bold as wide as it is drawn.
/// </summary>
public sealed class LyricFace
{
    /// <summary>HarfBuzz works in whole numbers: this many to the em.</summary>
    public const int Em = 1 << 16;

    static readonly ConcurrentDictionary<SKTypeface, LyricFace> Faces = new(ReferenceEqualityComparer.Instance as IEqualityComparer<SKTypeface>);
    static readonly object Gate = new();

    readonly Font _font;
    readonly SKFont _measure;
    readonly Dictionary<uint, int> _advances = [];

    LyricFace(SKTypeface typeface)
    {
        Typeface = typeface;
        _measure = new SKFont(typeface, 1024) { LinearMetrics = true, Hinting = SKFontHinting.None, Subpixel = true };
        Color = typeface.FamilyName.Contains("Emoji", StringComparison.OrdinalIgnoreCase);
        var face = new HarfBuzzSharp.Face((_, tag) => Table(typeface, tag)) { UnitsPerEm = typeface.UnitsPerEm };
        _font = new Font(face);
        _font.SetScale(Em, Em);
        var functions = new FontFunctions();
        functions.SetNominalGlyphDelegate((Font _, object _, uint unicode, out uint glyph) =>
        {
            glyph = _measure.GetGlyph((int)unicode);
            return glyph != 0;
        });
        functions.SetHorizontalGlyphAdvanceDelegate((_, _, glyph) => Advance(glyph));
        functions.MakeImmutable();
        _font.SetFontFunctions(functions);
    }

    public SKTypeface Typeface { get; }

    /// <summary>Its glyphs carry their own colours (emoji): they are drawn as they are, with no outline or gradient.</summary>
    public bool Color { get; }

    /// <summary>How tall its capitals are, as a share of the size: what a line is centred on.</summary>
    public float CapHeight => _measure.Metrics.CapHeight > 0 ? _measure.Metrics.CapHeight / _measure.Size : 0.7f;

    public bool Has(int letter) => _measure.ContainsGlyph(letter);
    public bool Has(string text) => _measure.ContainsGlyphs(text);

    public static LyricFace Of(SKTypeface typeface) => Faces.GetOrAdd(typeface, t => new LyricFace(t));

    static Blob Table(SKTypeface typeface, Tag tag)
    {
        if (!typeface.TryGetTableData(tag, out var bytes) || bytes.Length == 0) return Blob.Empty;
        var memory = Marshal.AllocHGlobal(bytes.Length);
        Marshal.Copy(bytes, 0, memory, bytes.Length);
        return new Blob(memory, bytes.Length, MemoryMode.ReadOnly, () => Marshal.FreeHGlobal(memory));
    }

    int Advance(uint glyph)
    {
        if (_advances.TryGetValue(glyph, out int known)) return known;
        var width = _measure.GetGlyphWidths([(ushort)glyph])[0];
        return _advances[glyph] = (int)Math.Round(width / _measure.Size * Em);
    }

    /// <summary>The glyphs of a piece of text, left to right as they are drawn (a line's words are shaped one at a time).</summary>
    public (GlyphInfo[] Glyphs, GlyphPosition[] Places) Shape(string text, int start, int length, bool rightToLeft, bool ligatures)
    {
        lock (Gate)
        {
            using var buffer = new Buffer { ClusterLevel = ClusterLevel.MonotoneGraphemes };
            buffer.AddUtf16(text, start, length);
            buffer.GuessSegmentProperties();
            buffer.Direction = rightToLeft ? Direction.RightToLeft : Direction.LeftToRight;
            // Letters that move by themselves can't be joined to the next one.
            if (ligatures) _font.Shape(buffer);
            else _font.Shape(buffer, new Feature(new Tag('l', 'i', 'g', 'a'), 0), new Feature(new Tag('c', 'l', 'i', 'g'), 0));
            return (buffer.GlyphInfos, buffer.GlyphPositions);
        }
    }
}

/// <summary>The typefaces of a lyric style: the user's lyric font, one that ships with MusicBar, one in the style's own folder, or an installed one.</summary>
public static class LyricFonts
{
    /// <summary>The bundled fonts by the start of their file's name, and the weights there are.</summary>
    static readonly Dictionary<string, (string File, int[] Weights)> Bundled = new(StringComparer.OrdinalIgnoreCase)
    {
        ["bevietnampro"] = ("BeVietnamPro", [400, 700]),
        ["lexend"] = ("Lexend", [400, 600, 700]),
        ["montserrat"] = ("Montserrat", [400, 600, 700]),
        ["quicksand"] = ("Quicksand", [400, 600, 700]),
        ["nunito"] = ("Nunito", [400, 600, 700]),
        ["comfortaa"] = ("Comfortaa", [400, 600, 700]),
        ["playfairdisplay"] = ("PlayfairDisplay", [400, 600, 700]),
        ["lora"] = ("Lora", [400, 600, 700]),
        ["dancingscript"] = ("DancingScript", [400, 600, 700]),
        ["pacifico"] = ("Pacifico", [400]),
        ["ibmplexmono"] = ("IBMPlexMono", [500]),
    };

    // The app's own files, read past WPF: two texts asking for the same font at once, each on its pool thread, broke
    // Application.GetResourceStream (it isn't made for that), and the style came out in another font.
    static readonly System.Resources.ResourceManager Packed = new("MusicBar.g", typeof(LyricFonts).Assembly);

    static readonly ConcurrentDictionary<string, SKTypeface?> Known = new(StringComparer.OrdinalIgnoreCase);
    static readonly ConcurrentDictionary<(int Letter, int Weight, string Language), SKTypeface?> Substitutes = new();

    static string Key(string name) => name.Replace(" ", "").Replace("-", "").Replace("_", "").ToLowerInvariant();

    /// <param name="font">As the style says it: "user", a font's name (dashes for its spaces), or a file in <paramref name="folder"/>.</param>
    /// <param name="user">The family the user picked for the lyrics.</param>
    public static LyricFace Resolve(string font, int weight, bool italic, string user, string folder)
    {
        string name = font.Equals("user", StringComparison.OrdinalIgnoreCase) || font.Length == 0 ? user : font;
        string id;
        if (LyricSkinSpec.IsFontFile(name))
        {
            var path = Path.Combine(folder, Path.GetFileName(name));
            long written = File.Exists(path) ? File.GetLastWriteTimeUtc(path).Ticks : 0;
            id = $"{path}|{written}|{weight}";
            if (Known.GetOrAdd(id, _ => FromFile(path, weight)) is { } own) return LyricFace.Of(own);
            // Gone or not a font: the user's own stands in, so the words still show.
            name = user;
        }
        id = $"{name}|{weight}|{italic}";
        return LyricFace.Of(Known.GetOrAdd(id, _ => FromName(name, weight, italic)) ?? SKTypeface.Default);
    }

    static SKTypeface? FromFile(string path, int weight)
    {
        try
        {
            if (!File.Exists(path)) return null;
            var typeface = SKTypeface.FromData(SKData.CreateCopy(File.ReadAllBytes(path)));
            if (typeface == null) return null;
            // A font file with every weight in it (a variable font) is set to the one asked for.
            foreach (var axis in typeface.VariationDesignParameters ?? [])
                if (axis.Tag == WeightAxis)
                    return typeface.Clone([new SKFontVariationPositionCoordinate { Axis = axis.Tag, Value = Math.Clamp(weight, axis.Min, axis.Max) }]) ?? typeface;
            return typeface;
        }
        catch (Exception ex)
        {
            Log.Error($"The lyric style's font '{Path.GetFileName(path)}' could not be read", ex);
            return null;
        }
    }

    const uint WeightAxis = ('w' << 24) | ('g' << 16) | ('h' << 8) | 't';

    static SKTypeface? FromName(string name, int weight, bool italic)
    {
        if (Bundled.TryGetValue(Key(name), out var font))
        {
            int nearest = font.Weights.MinBy(w => Math.Abs(w - weight));
            try
            {
                using var stream = Packed.GetStream($"assets/fonts/{font.File}-{nearest}.ttf".ToLowerInvariant(), CultureInfo.InvariantCulture)
                    ?? throw new FileNotFoundException("Not in the app", font.File);
                using var copy = new MemoryStream();
                stream.CopyTo(copy);
                return SKTypeface.FromData(SKData.CreateCopy(copy.ToArray()));
            }
            catch (Exception ex)
            {
                Log.Error($"The bundled font {font.File} could not be read", ex);
            }
        }
        var slant = italic ? SKFontStyleSlant.Italic : SKFontStyleSlant.Upright;
        return SKTypeface.FromFamilyName(name, weight, 5, slant) ?? SKTypeface.FromFamilyName(name.Replace('-', ' '), weight, 5, slant)
            ?? SKTypeface.FromFamilyName("Segoe UI", weight, 5, slant);
    }

    /// <summary>
    /// A font with the letters another one hasn't (Korean in Lexend, an emoji in anything), as Windows would pick it;
    /// the language settles which country's shapes a Chinese character gets.
    /// </summary>
    public static LyricFace Substitute(LyricFace face, int letter, int weight, string language)
    {
        var found = Substitutes.GetOrAdd((letter, weight, language), key =>
        {
            var segoe = Known.GetOrAdd($"Segoe UI|{weight}|False", _ => FromName("Segoe UI", weight, false));
            if (segoe != null && LyricFace.Of(segoe).Has(key.Letter)) return segoe;
            return SKFontManager.Default.MatchCharacter("Segoe UI", weight, 5, SKFontStyleSlant.Upright, language.Length > 0 ? [language] : null, key.Letter);
        });
        if (found == null) return face;
        // Windows hands back a new object for the same font again and again: one of each is kept.
        return LyricFace.Of(Known.GetOrAdd($"sub|{found.FamilyName}|{found.FontWeight}|{found.PostScriptName}", _ => found)!);
    }

    /// <summary>The family's plain name in a WPF font ("./Assets/Fonts/#Lexend, Segoe UI" is Lexend).</summary>
    public static string NameOf(System.Windows.Media.FontFamily family)
    {
        var first = family.Source.Split(',')[0].Trim();
        int hash = first.LastIndexOf('#');
        return hash >= 0 ? first[(hash + 1)..] : first;
    }
}

/// <summary>A word (or a syllable, or one Chinese character) as the singing goes: its text with the space after it, and when it is sung (seconds).</summary>
public readonly record struct SungWord(string Text, double From, double To);

/// <summary>One letter as laid out: its glyphs, where it is on its line, whose word it is, and when it is sung.</summary>
public sealed class LaidLetter
{
    public int Word;
    public int Row;
    /// <summary>Its left edge and width, from the text's anchor point (DIPs).</summary>
    public double X, Width;
    public double From, To;
    public List<(LyricFace Face, ushort Id, float X, float Y)> Glyphs = [];
}

/// <summary>
/// Words laid out for a text of a style: shaped, broken into at most as many rows as it allows (as even as they come),
/// made smaller when they still don't fit. Everything is measured from the text's anchor: x from the side it is aligned
/// by, y from its middle. No drawing here; <see cref="LyricPicture"/> does that.
/// </summary>
public sealed class LyricLayout
{
    public required IReadOnlyList<LaidLetter> Letters { get; init; }
    public required IReadOnlyList<SungWord> Words { get; init; }
    /// <summary>Each row's left and right ends and its baseline.</summary>
    public required IReadOnlyList<(double Left, double Right, double Baseline, bool RightToLeft)> Rows { get; init; }
    /// <summary>The size it came out at (smaller than asked when it had to shrink).</summary>
    public required double Size { get; init; }
    public required double CapHeight { get; init; }

    public double Left => Rows.Count == 0 ? 0 : Rows.Min(r => r.Left);
    public double Right => Rows.Count == 0 ? 0 : Rows.Max(r => r.Right);
    public double Top => Rows.Count == 0 ? 0 : Rows[0].Baseline - CapHeight;
    public double Bottom => Rows.Count == 0 ? 0 : Rows[^1].Baseline;

    static readonly CultureInfo Vietnamese = CultureInfo.GetCultureInfo("vi-VN");

    sealed class Piece
    {
        public List<LaidLetter> Letters = [];
        public double Width, Space;
        public bool BreakAfter, RightToLeft;
        public SungWord Word;
    }

    public static LyricLayout Of(LyricTextSpec spec, IReadOnlyList<SungWord> words, LyricFace face, double maxWidth, bool byLetter)
    {
        string language = LanguageOf(words);
        bool ligatures = !byLetter && spec.Spacing == 0;
        var pieces = new List<Piece>(words.Count);
        for (int i = 0; i < words.Count; i++)
        {
            var piece = Shape(spec, words[i], face, language, ligatures);
            foreach (var letter in piece.Letters) letter.Word = i;
            pieces.Add(piece);
        }
        bool rightToLeft = pieces.FirstOrDefault(p => p.Letters.Count > 0)?.RightToLeft ?? false;

        // As few rows as fit at the size asked; when even the most allowed don't, that many and smaller letters.
        double size = spec.Size;
        List<List<Piece>> rows = [pieces];
        for (int count = 1; count <= spec.Lines; count++)
        {
            rows = Break(pieces, count);
            if (rows.Max(WidthOf) * size <= maxWidth) break;
        }
        double widest = rows.Count == 0 ? 0 : rows.Max(WidthOf) * size;
        if (widest > maxWidth) size *= Math.Max(0.28, maxWidth / widest);

        double cap = face.CapHeight * size, step = spec.Size * spec.Leading * 1.18 * (size / spec.Size);
        double first = -(rows.Count - 1) * step / 2 + cap / 2;
        var letters = new List<LaidLetter>();
        var ends = new List<(double, double, double, bool)>();
        for (int r = 0; r < rows.Count; r++)
        {
            double width = WidthOf(rows[r]) * size;
            double left = spec.Align < 0 ? 0 : spec.Align > 0 ? -width : -width / 2, x = left;
            var order = rightToLeft ? Enumerable.Reverse(rows[r]).ToList() : rows[r];
            for (int i = 0; i < order.Count; i++)
            {
                var piece = order[i];
                // Read right to left, a word's space is on its left.
                if (rightToLeft && i > 0) x += piece.Space * size;
                foreach (var letter in piece.Letters)
                {
                    letter.Row = r;
                    letter.X = x + letter.X * size;
                    letter.Width *= size;
                    for (int g = 0; g < letter.Glyphs.Count; g++)
                    {
                        var glyph = letter.Glyphs[g];
                        letter.Glyphs[g] = glyph with { X = (float)(glyph.X * size), Y = (float)(glyph.Y * size) };
                    }
                    letters.Add(letter);
                }
                x += piece.Width * size + (rightToLeft ? 0 : piece.Space * size);
            }
            ends.Add((left, left + width, first + r * step, rightToLeft));
        }
        return new LyricLayout { Letters = letters, Words = words, Rows = ends, Size = size, CapHeight = cap };

        static double WidthOf(List<Piece> row)
        {
            double width = 0;
            for (int i = 0; i < row.Count; i++) width += row[i].Width + (i < row.Count - 1 ? row[i].Space : 0);
            return width;
        }

        // The words in so many rows, the longest row as short as it can be (a line breaks after a space, or between Chinese characters).
        static List<List<Piece>> Break(List<Piece> pieces, int count)
        {
            if (count <= 1 || pieces.Count < 2) return [pieces];
            double low = 0, high = WidthOf(pieces);
            List<List<Piece>>? best = null;
            for (int step = 0; step < 18; step++)
            {
                double most = (low + high) / 2;
                if (Fill(pieces, most) is { } rows && rows.Count <= count) (best, high) = (rows, most);
                else low = most;
            }
            return best ?? [pieces];
        }

        static List<List<Piece>>? Fill(List<Piece> pieces, double most)
        {
            var rows = new List<List<Piece>>();
            var row = new List<Piece>();
            int from = 0;
            while (from < pieces.Count)
            {
                // Pieces that can't be parted go down together.
                int to = from;
                while (to < pieces.Count - 1 && !pieces[to].BreakAfter) to++;
                var group = pieces.GetRange(from, to - from + 1);
                if (WidthOf(group) > most) return null;
                if (row.Count > 0 && WidthOf([.. row, .. group]) > most)
                {
                    rows.Add(row);
                    row = [];
                }
                row.AddRange(group);
                from = to + 1;
            }
            if (row.Count > 0) rows.Add(row);
            return rows;
        }
    }

    /// <summary>A word's letters at size 1, from its left end.</summary>
    static Piece Shape(LyricTextSpec spec, SungWord word, LyricFace face, string language, bool ligatures)
    {
        var text = word.Text.Normalize(NormalizationForm.FormC);
        text = spec.Case switch { > 0 => text.ToUpper(Vietnamese), < 0 => text.ToLower(Vietnamese), _ => text };
        var trimmed = text.TrimEnd();
        var piece = new Piece { Word = word, BreakAfter = trimmed.Length < text.Length || (trimmed.Length > 0 && Ideographic(trimmed[^1])) };
        double spacing = spec.Spacing / spec.Size;
        // The letters stay as far apart across a space (or two words with none between them) as inside a word.
        piece.Space = trimmed.Length < text.Length ? SpaceWidth(face) + spacing * 2 : spacing;
        if (trimmed.Length == 0) return piece;

        // The letters as people count them (a base with its marks is one), each with the font that has it.
        var starts = StringInfo.ParseCombiningCharacters(trimmed);
        var faces = new LyricFace[starts.Length];
        var rtl = new bool[starts.Length];
        for (int i = 0; i < starts.Length; i++)
        {
            int end = i + 1 < starts.Length ? starts[i + 1] : trimmed.Length;
            faces[i] = FaceFor(trimmed[starts[i]..end], face, spec.Weight, language);
            rtl[i] = RightToLeftLetter(char.ConvertToUtf32(trimmed, starts[i]));
        }
        // A comma or a digit goes the way of the letters it is with.
        bool mostly = rtl.Any(r => r);
        for (int i = 0; i < starts.Length; i++)
            if (!rtl[i] && mostly && !char.IsLetterOrDigit(trimmed, starts[i])) rtl[i] = true;
        piece.RightToLeft = mostly;

        var runs = new List<(int From, int To)>();
        for (int from = 0; from < starts.Length;)
        {
            int to = from + 1;
            while (to < starts.Length && ReferenceEquals(faces[to], faces[from]) && rtl[to] == rtl[from]) to++;
            runs.Add((from, to));
            from = to;
        }
        if (mostly) runs.Reverse();
        double x = 0;
        foreach (var (from, to) in runs)
        {
            int start = starts[from], end = to < starts.Length ? starts[to] : trimmed.Length;
            var (glyphs, places) = faces[from].Shape(trimmed, start, end - start, rtl[from], ligatures);
            LaidLetter? letter = null;
            int current = -1;
            for (int g = 0; g < glyphs.Length; g++)
            {
                int index = Array.BinarySearch(starts, (int)glyphs[g].Cluster);
                if (index < 0) index = ~index - 1;
                if (index != current || letter == null)
                {
                    if (letter != null) x += spacing;
                    current = index;
                    letter = new LaidLetter { X = x, Word = index };
                    piece.Letters.Add(letter);
                }
                letter.Glyphs.Add((faces[from], (ushort)glyphs[g].Codepoint,
                    (float)(x - letter.X + (double)places[g].XOffset / LyricFace.Em), (float)(-(double)places[g].YOffset / LyricFace.Em)));
                double advance = (double)places[g].XAdvance / LyricFace.Em;
                letter.Width += advance;
                x += advance;
            }
            if (letter != null) x += spacing;
        }
        piece.Width = Math.Max(0, x - spacing);

        // Each letter's share of the word's time, in the order it is read (Word holds that order until here).
        int count = starts.Length;
        double length = Math.Max(0.01, word.To - word.From);
        foreach (var letter in piece.Letters)
        {
            int order = letter.Word;
            letter.From = word.From + length * order / count;
            letter.To = word.From + length * (order + 1) / count;
        }
        return piece;
    }

    /// <summary>The space's width is the font's own, whatever font its neighbours came from.</summary>
    static double SpaceWidth(LyricFace face)
    {
        var (_, places) = face.Shape(" ", 0, 1, false, true);
        return places.Length > 0 ? (double)places[0].XAdvance / LyricFace.Em : 0.28;
    }

    static LyricFace FaceFor(string letter, LyricFace face, int weight, string language)
    {
        // Emoji go to the emoji font even when the text font has a plain drawing of them.
        int first = char.ConvertToUtf32(letter, 0);
        bool emoji = first >= 0x1F000 || letter.Contains('\uFE0F');
        if (!emoji && face.Has(letter)) return face;
        foreach (var rune in letter.EnumerateRunes())
            if (emoji || !face.Has(rune.Value)) return LyricFonts.Substitute(face, rune.Value, weight, language);
        return face;
    }

    public static bool Ideographic(char c) => c is >= '\u3040' and <= '\u30FF' or >= '\u3400' and <= '\u4DBF' or >= '\u4E00' and <= '\u9FFF' or >= '\uF900' and <= '\uFAFF';

    static bool RightToLeftLetter(int c) => c is >= 0x0590 and <= 0x08FF or >= 0xFB1D and <= 0xFDFF or >= 0xFE70 and <= 0xFEFF;

    static string LanguageOf(IReadOnlyList<SungWord> words)
    {
        bool han = false;
        foreach (var word in words)
            foreach (char c in word.Text)
            {
                if (c is >= '\u3040' and <= '\u30FF') return "ja";
                if (c is >= '\uAC00' and <= '\uD7AF') return "ko";
                if (Ideographic(c)) han = true;
            }
        return han ? "zh-Hans" : "";
    }
}
