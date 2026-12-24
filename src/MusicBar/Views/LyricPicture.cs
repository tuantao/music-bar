using System;
using System.Collections.Generic;
using System.Linq;
using MusicBar.Services;
using SkiaSharp;

namespace MusicBar.Views;

/// <summary>The three colours from the song's cover a lyric style can name (A, B, C).</summary>
public readonly record struct LyricPalette(uint A, uint B, uint C)
{
    public SKColor Of(LyricColor color) => color.Cover switch
    {
        'A' => ((SKColor)A).WithAlpha((byte)(color.Argb >> 24)),
        'B' => ((SKColor)B).WithAlpha((byte)(color.Argb >> 24)),
        'C' => ((SKColor)C).WithAlpha((byte)(color.Argb >> 24)),
        _ => (SKColor)color.Argb,
    };
}

/// <summary>
/// A laid-out text drawn once, cut into the pieces that move or light by themselves (the line, its words or its letters):
/// for each piece what lies under the letters (shadow, glow, outline) and the letters, in each look it takes (not sung,
/// sung, being sung). A frame then only places pieces, so blurs and outlines cost nothing while the song plays.
/// </summary>
public sealed class LyricPicture : IDisposable
{
    public const int Plain = 0, Sung = 1, Now = 2;

    /// <summary>A piece in the picture, and where its corner sits, in pixels from the text's anchor (empty: nothing to draw).</summary>
    public readonly record struct Cell(SKRectI Source, int X, int Y)
    {
        public bool Empty => Source.Width == 0;
    }

    public sealed class Unit
    {
        public int Row, Word, Letter;
        /// <summary>Its box (DIPs from the anchor) and when it is sung.</summary>
        public double Left, Right, From, To;
        public readonly Cell[] Under = new Cell[3], Fill = new Cell[3];
        public double Middle => (Left + Right) / 2;
        internal List<LaidLetter> Letters = [];
        internal SKRect Ink;
    }

    public required LyricLayout Layout { get; init; }
    public required IReadOnlyList<Unit> Units { get; init; }
    public required SKImage? Image { get; init; }
    /// <summary>What lies under the letters changes too when they are sung (another outline or glow), not only their colour.</summary>
    public required bool UnderChanges { get; init; }
    /// <summary>The sung look covers the plain one whole, so it can be laid over it; otherwise the plain one has to go.</summary>
    public required bool Covers { get; init; }
    public int WordCount { get; private init; }
    public int LetterCount { get; private init; }

    public static LyricPicture Of(LyricLayout layout, LyricTextSpec spec, double scale, LyricPalette palette)
    {
        var units = Cut(layout, spec.Grain);
        float size = (float)(layout.Size * scale);
        var fonts = new Dictionary<LyricFace, SKFont>();
        SKFont FontOf(LyricFace face)
        {
            if (fonts.TryGetValue(face, out var font)) return font;
            return fonts[face] = new SKFont(face.Typeface, size)
            {
                Subpixel = true, Hinting = SKFontHinting.None, LinearMetrics = true, Edging = SKFontEdging.Antialias,
                SkewX = spec.Italic && face.Typeface.FontSlant == SKFontStyleSlant.Upright ? -0.2f : 0,
            };
        }

        // Everything about the look, at the size it came out at: an outline shrinks with letters that had to.
        float k = (float)(layout.Size / spec.Size * scale);
        bool lights = spec.Lights;
        var looks = new Look[3];
        looks[Plain] = new Look(spec.Color, spec.Outline, spec.Glow, spec.Shadow, palette, k);
        if (lights) looks[Sung] = new Look(spec.Sung, spec.SungOutline, spec.SungGlow, spec.Shadow, palette, k);
        if (lights && !spec.Now.Equals(spec.Sung)) looks[Now] = new Look(spec.Now, spec.SungOutline, spec.SungGlow, spec.Shadow, palette, k);
        bool underChanges = lights && !looks[Sung]!.SameUnder(looks[Plain]!);

        // Where each piece's ink is, then a place for every look of it in one picture.
        foreach (var unit in units)
        {
            var ink = SKRect.Empty;
            foreach (var letter in unit.Letters)
                foreach (var group in letter.Glyphs.GroupBy(g => g.Face))
                {
                    var ids = group.Select(g => g.Id).ToArray();
                    FontOf(group.Key).GetGlyphWidths(ids, out var bounds, null);
                    int i = 0;
                    foreach (var glyph in group)
                    {
                        var box = bounds[i++];
                        if (box.Width <= 0 || box.Height <= 0) continue;
                        box.Offset((float)((letter.X + glyph.X) * scale), (float)((layout.Rows[letter.Row].Baseline + glyph.Y) * scale));
                        ink = ink.IsEmpty ? box : SKRect.Union(ink, box);
                    }
                }
            unit.Ink = ink;
        }
        const int shelfWidth = 2048;
        int x = 0, y = 0, shelf = 0, widest = 0;
        Cell Place(SKRect box)
        {
            int left = (int)Math.Floor(box.Left), top = (int)Math.Floor(box.Top);
            int w = Math.Min(8192, (int)Math.Ceiling(box.Right) - left), h = (int)Math.Ceiling(box.Bottom) - top;
            if (x > 0 && x + w > shelfWidth) (x, y, shelf) = (0, y + shelf + 1, 0);
            var cell = new Cell(new SKRectI(x, y, x + w, y + h), left, top);
            x += w + 1;
            shelf = Math.Max(shelf, h);
            widest = Math.Max(widest, x);
            return cell;
        }
        foreach (var unit in units)
        {
            if (unit.Ink.IsEmpty) continue;
            for (int look = 0; look < 3; look++)
            {
                if (looks[look] is not { } l) continue;
                if (l.Under && (look == Plain || underChanges))
                {
                    var box = unit.Ink;
                    var pad = l.Reach;
                    unit.Under[look] = Place(new SKRect(box.Left - pad.Left, box.Top - pad.Top, box.Right + pad.Right, box.Bottom + pad.Bottom));
                }
                if (!l.Paint.Clear)
                {
                    var box = unit.Ink;
                    box.Inflate(1.5f, 1.5f);
                    unit.Fill[look] = Place(box);
                }
            }
        }

        SKImage? image = null;
        if (widest > 0)
        {
            using var bitmap = new SKBitmap(new SKImageInfo(widest, y + shelf + 1, SKColorType.Bgra8888, SKAlphaType.Premul));
            using (var canvas = new SKCanvas(bitmap))
            {
                canvas.Clear(SKColors.Transparent);
                foreach (var unit in units)
                {
                    if (unit.Ink.IsEmpty) continue;
                    var runs = Runs(unit, layout, scale, FontOf);
                    float baseline = (float)(layout.Rows[unit.Row].Baseline * scale), cap = (float)(layout.CapHeight * scale);
                    var ends = new SKRect((float)(layout.Left * scale), baseline - cap * 1.12f, (float)(layout.Right * scale), baseline + size * 0.16f);
                    for (int look = 0; look < 3; look++)
                    {
                        if (looks[look] is not { } l) continue;
                        if (!unit.Under[look].Empty) Into(canvas, unit.Under[look], () => l.DrawUnder(canvas, runs));
                        if (!unit.Fill[look].Empty) Into(canvas, unit.Fill[look], () => l.DrawFill(canvas, runs, ends));
                    }
                    foreach (var (blob, _) in runs) blob.Dispose();
                }
                canvas.Flush();
            }
            bitmap.SetImmutable();
            image = SKImage.FromBitmap(bitmap);
        }
        foreach (var font in fonts.Values) font.Dispose();
        return new LyricPicture
        {
            Layout = layout, Units = units, Image = image, UnderChanges = underChanges,
            Covers = !lights || looks[Sung]!.Paint.Stops.All(s => s.Argb >> 24 == 255),
            WordCount = layout.Words.Count, LetterCount = layout.Letters.Count,
        };
    }

    static void Into(SKCanvas canvas, Cell cell, Action draw)
    {
        canvas.Save();
        canvas.ClipRect(cell.Source);
        canvas.Translate(cell.Source.Left - cell.X, cell.Source.Top - cell.Y);
        draw();
        canvas.Restore();
    }

    static List<Unit> Cut(LyricLayout layout, LyricBy grain)
    {
        var units = new List<Unit>();
        Unit? unit = null;
        int order = 0;
        foreach (var letter in layout.Letters)
        {
            bool same = unit != null && unit.Row == letter.Row && (grain == LyricBy.All || (grain == LyricBy.Word && unit.Word == letter.Word));
            if (!same)
            {
                unit = new Unit { Row = letter.Row, Word = letter.Word, Letter = order, Left = letter.X, Right = letter.X + letter.Width, From = letter.From, To = letter.To };
                units.Add(unit);
            }
            unit!.Letters.Add(letter);
            unit.Left = Math.Min(unit.Left, letter.X);
            unit.Right = Math.Max(unit.Right, letter.X + letter.Width);
            unit.From = Math.Min(unit.From, letter.From);
            unit.To = Math.Max(unit.To, letter.To);
            order++;
        }
        return units;
    }

    static List<(SKTextBlob Blob, bool Color)> Runs(Unit unit, LyricLayout layout, double scale, Func<LyricFace, SKFont> fontOf)
    {
        var runs = new List<(SKTextBlob, bool)>();
        foreach (var group in unit.Letters.SelectMany(l => l.Glyphs.Select(g => (Letter: l, Glyph: g))).GroupBy(p => p.Glyph.Face))
        {
            var ids = group.Select(p => p.Glyph.Id).ToArray();
            var places = group.Select(p => new SKPoint((float)((p.Letter.X + p.Glyph.X) * scale),
                (float)((layout.Rows[p.Letter.Row].Baseline + p.Glyph.Y) * scale))).ToArray();
            using var builder = new SKTextBlobBuilder();
            builder.AddPositionedRun(ids, fontOf(group.Key), places);
            if (builder.Build() is { } blob) runs.Add((blob, group.Key.Color));
        }
        return runs;
    }

    /// <summary>One look of the letters (not sung, sung, being sung), at the picture's own scale.</summary>
    sealed class Look(LyricPaint paint, LyricEdge? outline, LyricEdge? glow, LyricShadow? shadow, LyricPalette palette, float k)
    {
        public LyricPaint Paint => paint;

        // Letters with no colour of their own show only an outline, hollow; with none of that either, nothing at all.
        bool Hollow => paint.Clear && Edge;
        bool Edge => outline is { Size: > 0 } && !outline.Color.Clear;
        bool Glows => glow is { Size: > 0 } && !glow.Color.Clear && (Edge || !paint.Clear);
        bool Shades => shadow != null && !shadow.Color.Clear && !paint.Clear;
        public bool Under => Edge || Glows || Shades;

        public bool SameUnder(Look other) => Under == other.Under && Hollow == other.Hollow && Edge == other.Edge && Glows == other.Glows
            && (!Edge || outline == other.OutlineOf) && (!Glows || glow == other.GlowOf) && paint.Clear == other.Paint.Clear;

        LyricEdge? OutlineOf => outline;
        LyricEdge? GlowOf => glow;

        public SKRect Reach
        {
            get
            {
                float edge = Edge ? (float)outline!.Size * k : 0, out_ = edge + 2;
                if (Glows) out_ = Math.Max(out_, edge + (float)glow!.Size * k * 1.6f + 2);
                float left = out_, top = out_, right = out_, bottom = out_;
                if (Shades)
                {
                    float blur = edge + (float)shadow!.Blur * k * 1.6f + 2, x = (float)shadow.X * k, y = (float)shadow.Y * k;
                    (left, top, right, bottom) = (Math.Max(left, blur - x), Math.Max(top, blur - y), Math.Max(right, blur + x), Math.Max(bottom, blur + y));
                }
                return new SKRect(left, top, right, bottom);
            }
        }

        public void DrawUnder(SKCanvas canvas, List<(SKTextBlob Blob, bool Color)> runs)
        {
            float edge = Edge ? (float)outline!.Size * k : 0;
            void Shape(SKPaint p, float x = 0, float y = 0)
            {
                foreach (var (blob, color) in runs)
                    if (!color) canvas.DrawText(blob, x, y, p);
            }
            if (Shades) using (var p = Solid(palette.Of(shadow!.Color), edge, (float)shadow.Blur * k * 0.5f)) Shape(p, (float)shadow.X * k, (float)shadow.Y * k);
            if (Glows)
            {
                // A wide soft light and a tighter one inside it, as a lit tube has.
                var light = palette.Of(glow!.Color);
                using (var p = Solid(light, edge, (float)glow.Size * k * 0.55f)) Shape(p);
                using (var p = Solid(light.WithAlpha((byte)(light.Alpha * 0.75)), edge, (float)glow.Size * k * 0.2f)) Shape(p);
            }
            if (Edge)
                using (var p = Solid(palette.Of(outline!.Color), edge, 0)) Shape(p);
            // See-through letters would show what is under them: that is cut away, leaving it round them only.
            if (!paint.Clear && paint.Stops.All(s => s.Argb >> 24 == 255)) return;
            if (!Edge && !Glows) return;
            using var cut = new SKPaint { IsAntialias = true, BlendMode = SKBlendMode.DstOut, Color = SKColors.Black };
            Shape(cut);
        }

        static SKPaint Solid(SKColor color, float edge, float blur) => new()
        {
            IsAntialias = true, Color = color, StrokeWidth = edge * 2, StrokeJoin = SKStrokeJoin.Round, StrokeCap = SKStrokeCap.Round,
            Style = edge > 0 ? SKPaintStyle.StrokeAndFill : SKPaintStyle.Fill,
            MaskFilter = blur > 0.2f ? SKMaskFilter.CreateBlur(SKBlurStyle.Normal, blur) : null,
        };

        public void DrawFill(SKCanvas canvas, List<(SKTextBlob Blob, bool Color)> runs, SKRect box)
        {
            using var p = new SKPaint { IsAntialias = true, Color = palette.Of(paint.Stops[0]) };
            if (paint.Stops.Count > 1)
            {
                p.Color = SKColors.White;
                p.Shader = SKShader.CreateLinearGradient(new SKPoint(box.Left, box.Top),
                    paint.Across ? new SKPoint(box.Right, box.Top) : new SKPoint(box.Left, box.Bottom),
                    paint.Stops.Select(palette.Of).ToArray(), SKShaderTileMode.Clamp);
            }
            using var own = new SKPaint { IsAntialias = true, Color = SKColors.White.WithAlpha((byte)(paint.Stops[0].Argb >> 24)) };
            foreach (var (blob, color) in runs) canvas.DrawText(blob, 0, 0, color ? own : p);
            p.Shader?.Dispose();
        }
    }

    public void Dispose() => Image?.Dispose();
}
