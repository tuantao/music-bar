//! name: Đồng Cỏ Đom Đóm
//! author: MusicBar
//! kind: skin
//! daytime
//! headroom: 96
//! layer: fox.png back
//! bloom: 0.55 0.98
//! description: Đom đóm bay ra, cáo con ngủ khì dưới gốc cây đa; gió ru đồng cỏ, trăng rơi xuống ao, sáng trưa chiều tối theo đồng hồ nhà. Chỉ chạy Direct3D 11.

// Đồng Cỏ Đom Đóm: a meadow of tall silver feather grass along the taskbar, wind rolling through it in waves. Under a
// huge old tree a red fox sleeps curled up beside glowing blue mushrooms; a still pond holds the moon; hundreds of
// fireflies drift and blink. It keeps the PC's own clock: dawn mist, a breezy green day with butterflies, golden hour
// backlight through the grass tips, the blue hour when the first fireflies and mushrooms light up, and the moonlit
// night of the mockup.
//
// Layout (bottom taskbar, 96 DIP above it): the bar is the meadow (seven rows of grass, far to near, the pond in it at a
// quarter of the width); just over the bar's edge the far meadow, a misty tree line and, high at a quarter, the moon
// with its halo; the ancient tree stands at four fifths, its trunk and roots in the bar, its canopy spreading in the
// space above the taskbar. Above all that only light and objects are painted: the desktop shows through. With nothing
// shown above the taskbar (a settings tile, the gallery card, a window over it, a top taskbar) the whole scene shrinks
// into the bar, its own sky behind it.
//
// The fox is a sprite sheet (fox.png, drawn by atlas.py as SVG and rendered by Edge: the curled body and six heads:
// asleep, an ear flick, raised and sleepy, awake, a yawn, a look back), laid as a back layer inside the bar where this
// skin always paints, so the sheet itself never shows. The skin reads the parts with layerBack(), puts the head where
// the pose wants it, breathes the body, and lights it: moonlight or sun on the edges facing the sky, a cool rim from
// the mushrooms. Without the sheet (the gallery card runs skins without their files) it paints the fox itself.
//
// Music is a garnish: the fireflies glow a little more with the level and a beat sends a soft push through the grass
// tips. Rare events, one at a time every 60 to 100 s: the fox wakes up, yawns, looks around and curls up again; a big
// gust rolls through the meadow lifting a swirl of fireflies (petals by day); an owl glides out of the tree at night or
// a heron comes down to the pond by day; a shooting star, or by day dandelion seeds drifting by.
//
// Every clock in it repeats in 4096 s (the app wraps time there), so nothing jumps.
// Art and code: MusicBar, drawn for this skin. Chỉ chạy Direct3D 11.

#define SW 248
#define PROBE float2(245, 3)
// the fox sheet (design px, 32 tall): the body cell (x, width, anchor x, anchor y: the ground under its middle), the
// heads (x, width, skull centre x, y), the skull in fox space asleep and raised, the tail tip
static const float4 FBODY = float4(0, 68, 34, 31);
static const float4 FTAILF = float4(68, 24, 94.5, 31);
static const float4 FHEAD[6] = {
    float4(92, 25, 103.8, 17.6),
    float4(117, 25, 128.8, 17.6),
    float4(142, 25, 153.8, 17.6),
    float4(167, 25, 178.8, 17.6),
    float4(192, 25, 203.8, 17.6),
    float4(217, 25, 228.8, 17.6)
};
#define SKULL0 float2(-18.975, 15.525)
#define SKULL1 float2(-20.125, 22.425)
#define FTIP float2(-21.85, 5.29)
#define FOXS 1.15

#define HOUR_TEST -1.0      // test override: an hour 0..24, or -1 for the real clock
#define NOMUSIC 0           // 1: the calm inputs a decoration gets with nothing playing
#define TSHIFT 0.0          // seconds added to time (to look at another moment)
#define TOPTEST 0           // 1: pretend the taskbar is at the top (flip the render to look at it)
#define NOSHEET 0           // 1: pretend the fox sheet is missing
#define EVENT -1            // force a rare event: 0 fox wakes, 1 gust, 2 owl or heron, 3 shooting star or seeds
#define EVT 2.0             // the forced event's local time, s

float hourNow()
{
    if (HOUR_TEST >= 0.0) return HOUR_TEST;
#ifdef MUSICBAR_DAYTIME
    return daytime();
#else
    return 22.0;            // older apps and tools: the moonlit night of the mockup
#endif
}

// ---------------------------------------------------------------- basics

uint pcg(uint v)
{
    uint s = v * 747796405u + 2891336453u;
    uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
    return (w >> 22u) ^ w;
}
float hs(int a) { return float(pcg(asuint(a))) * (1.0 / 4294967296.0); }
float hs2(int a, int b) { return float(pcg(asuint(a) ^ pcg(asuint(b) + 0x9E3779B9u))) * (1.0 / 4294967296.0); }
float hs3(int a, int b, int c) { return float(pcg(asuint(a) ^ pcg(asuint(b) ^ pcg(asuint(c) + 0x7F4A7C15u)))) * (1.0 / 4294967296.0); }
int iw(int i, int P) { int a = i % P; return a < 0 ? a + P : a; }

float vn1(float x, int seed)
{
    float i = floor(x), f = x - i;
    f = f * f * (3.0 - 2.0 * f);
    return lerp(hs2((int)i, seed), hs2((int)i + 1, seed), f);
}
// The same, its lattice repeating every P cells (so a pattern flowing with time comes round seamlessly).
float vn1w(float x, int P, int seed)
{
    float i = floor(x), f = x - i;
    f = f * f * (3.0 - 2.0 * f);
    int a = iw((int)i, P);
    return lerp(hs2(a, seed), hs2(iw(a + 1, P), seed), f);
}
float vn2(float2 p, int seed)
{
    float2 i = floor(p), f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    int x = (int)i.x, y = (int)i.y;
    float a = hs3(x, y, seed), b = hs3(x + 1, y, seed), c = hs3(x, y + 1, seed), d = hs3(x + 1, y + 1, seed);
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}
float vn2w(float2 p, int P, int seed)
{
    float2 i = floor(p), f = p - i;
    f = f * f * (3.0 - 2.0 * f);
    int x = iw((int)i.x, P), x1 = iw(x + 1, P), y = (int)i.y;
    float a = hs3(x, y, seed), b = hs3(x1, y, seed), c = hs3(x, y + 1, seed), d = hs3(x1, y + 1, seed);
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

float3 HX(uint h) { return float3((h >> 16) & 255u, (h >> 8) & 255u, h & 255u) / 255.0; }
float4 over(float4 top, float4 under) { return top + under * (1.0 - top.a); }
float4 pm(float3 c, float a) { return float4(c * a, a); }
float lum(float3 c) { return dot(c, float3(0.299, 0.587, 0.114)); }
float sq(float x) { return x * x; }
float fadeOut(float a, float b, float x) { return 1.0 - smoothstep(a, b, x); }
float sdSeg(float2 p, float2 a, float2 b) { float2 pa = p - a, ba = b - a; return length(pa - ba * saturate(dot(pa, ba) / max(dot(ba, ba), 1e-6))); }
// A segment whose radius goes from ra to rb.
float sdTaper(float2 p, float2 a, float2 b, float ra, float rb)
{
    float2 pa = p - a, ba = b - a;
    float h = saturate(dot(pa, ba) / max(dot(ba, ba), 1e-6));
    return length(pa - ba * h) - lerp(ra, rb, h);
}
float sdBox(float2 p, float2 b) { float2 d = abs(p) - b; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0); }
float smin(float a, float b, float k) { float h = saturate(0.5 + 0.5 * (b - a) / k); return lerp(b, a, h) - k * h * (1.0 - h); }
float2 rot(float2 v, float a) { float c = cos(a), s = sin(a); return float2(c * v.x - s * v.y, s * v.x + c * v.y); }

// ---------------------------------------------------------------- frame state

static float g_t, g_k, g_px, g_W, g_Wpx, g_H, g_full, g_room, g_top;
static float g_lvl, g_beat, g_play, g_spec;
static float W_N, W_D, W_Y, W_G, W_B;          // night, dawn, day, golden hour, dusk: weights summing to 1
static float g_hour;
static float g_glowM, g_ff, g_mist, g_moonA, g_sunA, g_skyA, g_starA, g_bfly;
static float3 g_keyC, g_amb, g_skyUp, g_skyHz, g_fog, g_mistC;
static float2 g_keyDir;                       // towards the key light (moon or sun), scene x right, y up
static float2 g_moon, g_sun;
static float g_moonR;
static float g_xT, g_xF, g_xM, g_xP, g_wP, g_cs, g_yH, g_yF;
static float g_env;                           // the canopy's envelope here (for the sky behind it)
static float g_pond;                          // the pond's shape here (< 0 in the water)
static float g_beatPush, g_evGustX, g_evGustA;
static bool g_sheet;
static float g_mini;                          // sheet samples per screen pixel (1: crisp single taps)
static float g_fs;                            // fox: scene px per design px

// One step per frame in a cycle of n whole turns per 4096 s: sin(2 pi n t / 4096 + ph), seamless at the wrap.
float wsin(float n, float ph) { return sin(6.2831853 * frac(g_t * n / 4096.0) + ph); }
float wph(float n) { return frac(g_t * n / 4096.0); }

void dayWeights(float h)
{
    float d1 = smoothstep(5.0, 5.8, h);     // night to dawn
    float d2 = smoothstep(6.4, 7.4, h);     // dawn to day
    float d3 = smoothstep(15.5, 16.4, h);   // day to golden hour
    float d4 = smoothstep(17.4, 18.2, h);   // golden hour to dusk
    float d5 = smoothstep(18.9, 19.8, h);   // dusk to night
    W_D = d1 * (1.0 - d2);
    W_Y = d2 * (1.0 - d3);
    W_G = d3 * (1.0 - d4);
    W_B = d4 * (1.0 - d5);
    W_N = 1.0 - W_D - W_Y - W_G - W_B;
}
// A colour for each of the five states, blended by the hour.
float3 dc(uint n, uint d, uint y, uint g, uint b) { return HX(n) * W_N + HX(d) * W_D + HX(y) * W_Y + HX(g) * W_G + HX(b) * W_B; }
float dv(float n, float d, float y, float g, float b) { return n * W_N + d * W_D + y * W_Y + g * W_G + b * W_B; }

float cov(float d) { return saturate(0.5 - d / g_px); }

// ---------------------------------------------------------------- the sky (only near the moon, the sun and the tree
// above the taskbar; a whole sky inside the bar when the scene shrinks into it)

float4 sky(float2 p)
{
    float h01 = saturate((p.y - g_yH) / 80.0);
    float3 c = lerp(g_skyHz, g_skyUp, sqrt(h01));
    float dm = length(p - g_moon);
    float ds = length(p - g_sun);
    float mg = exp(-max(dm - g_moonR, 0.0) / 46.0) * g_moonA;
    float sg = exp(-max(ds - 9.0, 0.0) / 52.0) * g_sunA;
    c = lerp(c, dc(0x3A5C7C, 0xB8C4D8, 0x9CC4E4, 0xF2C08A, 0x4A6890), saturate(mg * 0.8));
    c = lerp(c, dc(0xF0D8B0, 0xFFD8A8, 0xE8F0F8, 0xFFC27A, 0xF0A070), saturate(sg * 0.9));
    float a = 1.0;
    float starRoom = 1.0;
    if (g_full > 0.5)
    {
        // the night only round the moon (a soft disc of sky, not a column), behind the leaves, a thin haze on the
        // horizon; the desktop everywhere else
        float aM = 0.82 * exp(-max(dm - g_moonR, 0.0) / 34.0) * g_moonA;
        float aS = 0.8 * sg;
        float aC = 0.8 * smoothstep(0.28, 0.58, g_env) * dv(1.0, 0.45, 0.22, 0.35, 0.9);
        float aH = 0.3 * fadeOut(g_yH + 4.0, g_yH + 28.0, p.y);
        a = 1.0 - (1.0 - aM) * (1.0 - aS) * (1.0 - aC) * (1.0 - aH);
        a *= g_skyA;
        starRoom = smoothstep(0.2, 0.5, a);
    }
    // stars: only where there is sky, fewer and fainter near the moon
    if (g_starA > 0.01 && starRoom > 0.01)
    {
        float2 cell = floor(p / 7.0);
        int cx = (int)cell.x, cy = (int)cell.y;
        float r = hs3(cx, cy, 401);
        if (r < (g_full > 0.5 ? 0.3 : 0.12))
        {
            float2 sp = (cell + 0.2 + 0.6 * float2(hs3(cx, cy, 402), hs3(cx, cy, 403))) * 7.0;
            float d = length(p - sp) / g_px;
            float tw = 0.6 + 0.4 * wsin(300.0 + floor(hs3(cx, cy, 404) * 900.0), r * 40.0);
            float b = (0.35 + 0.65 * hs3(cx, cy, 405)) * tw * g_starA * saturate(dm / 50.0 - 0.4) * starRoom;
            c += float3(0.85, 0.9, 1.0) * b * exp(-d * d * 1.6);
        }
    }
    return pm(c, a);
}

// The moon: maria where the real ones are, a soft limb, a halo of light around it.
float4 moonDisc(float2 p, inout float3 light)
{
    float2 d = (p - g_moon) / g_moonR;
    float r = length(d);
    float outside = saturate((r - 1.0) * g_moonR / g_px + 0.5);
    light += dc(0x7894B8, 0xB0B8C8, 0x000000, 0x000000, 0x6A84AC) * g_moonA * (0.32 * exp(-max(r - 1.0, 0.0) * 1.6) + 0.12 * exp(-max(r - 1.0, 0.0) * 0.45)) * outside;
    if (r > 1.0 + 2.0 * g_px / g_moonR) return float4(0, 0, 0, 0);
    float mar = 0.0;
    mar += 0.55 * exp(-dot(d - float2(-0.32, 0.36), d - float2(-0.32, 0.36)) * 9.0);    // Imbrium
    mar += 0.5 * exp(-dot(d - float2(0.18, 0.3), d - float2(0.18, 0.3)) * 14.0);        // Serenitatis
    mar += 0.5 * exp(-dot(d - float2(0.34, 0.02), d - float2(0.34, 0.02)) * 10.0);      // Tranquillitatis
    mar += 0.45 * exp(-dot(d - float2(-0.55, -0.05), d - float2(-0.55, -0.05)) * 6.0);  // Procellarum
    mar += 0.35 * exp(-dot(d - float2(0.62, 0.32), d - float2(0.62, 0.32)) * 40.0);     // Crisium
    mar += 0.3 * exp(-dot(d - float2(0.05, -0.5), d - float2(0.05, -0.5)) * 12.0);      // Nubium
    mar = saturate(mar + (vn2(d * 6.0 + 3.0, 61) - 0.5) * 0.25);
    float3 c = lerp(HX(0xF2F5FF), HX(0x8E9CB0), mar * 0.85);
    c *= 1.0 - 0.18 * r * r;                                             // limb darkening
    float crater = smoothstep(0.75, 0.95, vn2(d * 14.0, 62)) * 0.12;
    c *= 1.0 - crater;
    c = lerp(c, dc(0xF4F6FF, 0xE8E2D8, 0xE8F0F8, 0xF4E0C8, 0xD8E0F0), 0.1);
    c *= 0.93;
    float a = saturate((1.0 - r) * g_moonR / g_px + 0.5) * g_moonA;
    return pm(c, a);
}

float4 sunDisc(float2 p, inout float3 light)
{
    float d = length(p - g_sun);
    float3 sc = dc(0xFFF0D0, 0xFFE2B0, 0xFFF6E0, 0xFFC878, 0xFF9A60);
    light += sc * g_sunA * (0.45 * exp(-max(d - 9.0, 0.0) / 10.0) + 0.18 * exp(-max(d - 9.0, 0.0) / 40.0));
    float a = cov(d - 9.0) * g_sunA;
    return pm(sc * 1.15, a);
}

// ---------------------------------------------------------------- far tree line and mist

// The far woods' top edge: crowns of mixed sizes from two grids, round and tall on the left as in the mockup, a lower
// band on the right, a leafy edge.
float treeLineTop(float x)
{
    float leftSide = fadeOut(0.2, 0.46, x / g_W);
    // a low band of far woods, its height wandering
    float h = g_yH + 1.0 + 4.0 * smoothstep(0.25, 0.85, vn1(x / 61.0, 71)) + 1.5 * vn1(x / 17.0, 70);
    // single round crowns standing out of it: tall and many on the left as in the mockup, few and low on the right
    [loop] for (int gi = 0; gi < 2; gi++)
    {
        float cw = gi == 0 ? 37.0 : 59.0;
        float ci = floor(x / cw);
        [loop] for (int j = -1; j <= 1; j++)
        {
            int c = (int)ci + j;
            int sd = 72 + gi * 5;
            if (hs2(c, sd + 4) > (gi == 0 ? 0.25 + 0.55 * leftSide : 0.15 + 0.5 * leftSide)) continue;
            float cx = (c + 0.5 + (hs2(c, sd) - 0.5) * 0.8) * cw;
            float r = (gi == 0 ? 7.0 + 9.0 * hs2(c, sd + 1) : 12.0 + 12.0 * hs2(c, sd + 1));
            float hc = (gi == 0 ? 5.0 + 9.0 * hs2(c, sd + 2) : 9.0 + 12.0 * hs2(c, sd + 2)) * (0.4 + 0.75 * leftSide);
            float u = (x - cx) / r;
            if (abs(u) < 1.0) h = max(h, g_yH + 1.5 + hc * pow(1.0 - u * u, 0.45));
        }
    }
    return h + (vn1(x / 2.2, 75) - 0.5) * 1.6 + (vn1(x / 5.5, 76) - 0.5) * 2.0;
}

float4 farTrees(float2 p)
{
    if (p.y > g_yH + 34.0) return float4(0, 0, 0, 0);
    float top = treeLineTop(p.x);
    float d = p.y - top;
    float a = saturate(0.5 - d / (1.6 * g_px));
    float3 c = dc(0x122C40, 0x6E7884, 0x4A6A64, 0x6A6048, 0x1C3450);
    c = lerp(c, dc(0x0A1C2A, 0x58626E, 0x3A5650, 0x50483A, 0x10243A), saturate((p.x / g_W - 0.3) * 2.0));
    float leaf = vn2(p / float2(2.6, 2.1), 77);
    c *= 0.88 + 0.24 * leaf;
    // lighter towards the top (the sky's light), and the mist at their feet
    c = lerp(c, g_skyHz, 0.18 * saturate((p.y - g_yH) / 16.0));
    c = lerp(c, g_mistC, 0.6 * fadeOut(g_yH, g_yH + 14.0, p.y) * saturate(g_mist));
    return pm(c, a);
}

// Low mist over the meadow and the tree line's feet, drifting with the wind.
float4 mistBand(float2 p, float lo, float hi, float amount, int seed)
{
    float m = vn2w(float2(p.x / 128.0 - g_t / 32.0, p.y / 9.0), 128, seed) * 0.65 + vn2w(float2(p.x / 48.0 - g_t / 12.0, p.y / 5.0), 341, seed + 1) * 0.35;
    float prof = smoothstep(lo - 6.0, lo + 2.0, p.y) * fadeOut(hi - 8.0, hi, p.y);
    float a = saturate((m - 0.3) * 1.6) * prof * amount;
    return pm(g_mistC, a);
}

// ---------------------------------------------------------------- the meadow ground and the pond

float pondShape(float2 p)
{
    // < 0 inside: a long lens with a wavy shore
    float2 q = (p - float2(g_xP, 22.5)) / float2(g_wP, 9.5);
    float d = length(q) - 1.0;
    d += (vn1(p.x / 23.0, 81) - 0.5) * 0.22 + (vn1(p.x / 7.0, 82) - 0.5) * 0.08;
    return d * 9.5;
}

float4 ground(float2 p)
{
    // the far meadow: flat, cool in the moonlight, streaked, darker towards us
    float3 c = g_fog;
    float near = saturate((g_yH - p.y) / 26.0);
    c = lerp(c, dc(0x1C3034, 0x5A6658, 0x4A6632, 0x6A5A30, 0x1E3038), near * 0.85);
    c *= 0.9 + 0.2 * vn2(float2(p.x / 9.0, p.y / 1.3), 83);
    return pm(c, cov(p.y - g_yH));
}

// The water: the sky and the far trees mirrored and squeezed, the moon or the sun as a long broken glade of light.
float4 pond(float2 p, inout float3 light)
{
    float sd = g_pond;
    if (sd > 2.0) return float4(0, 0, 0, 0);
    float yS = 29.6;
    float rip = vn2w(float2(p.x / 9.0 - g_t / 64.0, p.y * 1.3), 455, 84) - 0.5;
    float2 m = float2(p.x + rip * 3.0, yS + (yS - p.y) * 7.0 + rip * 2.0);
    float3 c = lerp(g_skyHz, g_skyUp, saturate((m.y - g_yH) / 70.0));
    // the far tree line mirrored at the top of the water
    float tl = treeLineTop(p.x + rip * 1.5) - g_yH;
    float inTrees = 1.0 - smoothstep(-0.6, 0.6, (yS - p.y) - (tl + 6.4) * 0.16);
    c = lerp(c, dc(0x0E2232, 0x6A7480, 0x4A6A5A, 0x5A4C3A, 0x12263A), inTrees * 0.85);
    c = lerp(c * dv(0.95, 0.9, 0.9, 0.88, 0.85), dc(0x2E5878, 0xC8B8B0, 0x9CC0DC, 0xC8A080, 0x3A5880), 0.25);
    // the moon (or the sun) laid on the water: a wide glade broken into ripples, brightest in its middle
    float bands = smoothstep(0.3, 0.7, vn2w(float2((p.x - g_moon.x) / 5.0 - g_t / 128.0, p.y * 1.25), 819, 85));
    float bands2 = smoothstep(0.35, 0.75, vn2w(float2((p.x - g_moon.x) / 2.5 + g_t / 96.0, p.y * 2.1 + 3.0), 1638, 87));
    float2 dmn = float2((p.x + rip * 2.5 - g_moon.x) / (g_moonR * 1.5), (p.y - 23.0) / (g_moonR * 0.55));
    float glade = exp(-max(length(dmn) - 0.7, 0.0) * 2.6) * g_moonA;
    float col = exp(-sq((p.x - g_moon.x) / (g_moonR * 0.8))) * smoothstep(13.0, 26.0, p.y) * 0.35 * g_moonA;
    c = lerp(c, HX(0xD8E6FF), saturate((glade * (0.45 + 0.55 * bands) + col * bands2) * 0.95));
    float2 dsn = float2((p.x + rip * 2.5 - g_sun.x) / 13.0, (p.y - 23.0) / 4.5);
    float so = exp(-max(length(dsn) - 0.6, 0.0) * 2.2) * g_sunA;
    c = lerp(c, dc(0xFFF0D0, 0xFFE0B0, 0xFFFFFF, 0xFFC070, 0xFF9A60), saturate(so * (0.35 + 0.65 * bands)) * 0.85);
    // sparkle on the ripples by day
    float glint = smoothstep(0.84, 0.98, vn2w(float2(p.x / 2.0 - g_t / 16.0, p.y * 2.3 + wph(40.0) * 6.0), 2048, 86));
    c += lerp(g_keyC, HX(0xFFFFFF), 0.4) * glint * (0.25 * W_Y + 0.35 * W_G + 0.2 * W_D);
    // a darker rim along the shore, the far edge lighter
    c *= lerp(0.6, 1.0, saturate(-sd / 1.8));
    c = lerp(c, g_fog, 0.12 * saturate((p.y - 24.0) / 6.0));
    return pm(c, saturate(0.5 - sd / g_px));
}

// ---------------------------------------------------------------- the great tree

// Roots and limbs as curves in trunk space (x from the trunk's middle, y the scene's): P0, P1 | P2, radius at P0, at P2.
static const float4 CVA[12] = {
    float4(-24, 18, -50, 8), float4(-12, 12, -26, 4), float4(22, 18, 52, 8), float4(11, 12, 24, 3),
    float4(-10, 50, -38, 80), float4(-120, 96, -230, 104), float4(-6, 60, -20, 92), float4(6, 60, 26, 92),
    float4(10, 50, 44, 82), float4(130, 95, 230, 102), float4(-70, 85, -110, 80), float4(80, 86, 120, 80)
};
static const float4 CVB[12] = {
    float4(-100, 5, 10, 1.8), float4(-46, 1, 8, 2.5), float4(108, 5, 10, 1.8), float4(42, 0, 8, 2.5),
    float4(-120, 96, 15, 7), float4(-360, 82, 7, 2.0), float4(-60, 116, 10, 2.6), float4(58, 117, 10, 2.6),
    float4(130, 95, 14, 6.5), float4(320, 82, 6.5, 2.0), float4(-150, 72, 4, 1.2), float4(160, 72, 4, 1.2)
};
// Leaf masses: centre (trunk space), radii: a wide crown of lobes, highest over the trunk, drooping at both ends,
// foliage hanging under the limbs, a few bumps on top.
#define NCLU 19
static const float4 CLU[NCLU] = {
    float4(-372, 74, 58, 16), float4(-272, 88, 70, 22), float4(-160, 98, 72, 22), float4(-52, 104, 70, 18),
    float4(58, 104, 66, 18), float4(166, 97, 70, 21), float4(274, 86, 60, 19), float4(340, 75, 32, 12),
    float4(-220, 76, 56, 13), float4(-110, 82, 56, 13), float4(110, 82, 54, 13), float4(222, 76, 50, 12),
    float4(-204, 112, 44, 8), float4(-92, 115, 44, 7), float4(16, 118, 40, 6), float4(118, 114, 42, 7),
    float4(228, 106, 38, 7), float4(-318, 98, 36, 8), float4(0, 88, 40, 10)
};

// x in trunk space, the far reach shortened on narrow bars.
float treeX(float x) { float ax = abs(x); return sign(x) * (min(ax, 40.0) + max(ax - 40.0, 0.0) * g_cs); }

struct Bark { float d; float2 n; float along; float across; };

// The bark: distance (merged smoothly), and for the nearest part its 2D normal scaled by how far across it is (for a
// round, cylinder-like shading) and a coordinate along it (for the fissures).
Bark bark(float2 q)
{
    Bark b;
    float y = q.y;
    float cx = 3.0 * sin(y * 0.06 + 0.5) - 0.05 * (y - 10.0);
    float hw = 19.0 + 32.0 * exp(-max(y - 4.0, 0.0) / 7.5) + 3.0 * sin(y * 0.13 + 1.0) * smoothstep(10.0, 30.0, y)
             + 14.0 * smoothstep(40.0, 66.0, y) + 1.8 * (vn1(y * 0.2, 91) - 0.5) * 2.0;
    float dT = max(abs(q.x - cx) - hw, max(y - 72.0, 1.0 - y));
    b.d = dT;
    b.along = y;
    b.across = q.x - cx;
    float bestD = dT;
    // normals blended over every part this point is in (weighted by how deep inside), so limbs grow out of the trunk
    // without a seam in the light
    float wT = exp(clamp(-dT, -8.0, 20.0) * 0.35);
    float2 nSum = float2(saturate(abs(q.x - cx) / hw) * sign(q.x - cx), 0.0) * wT;
    float wSum = wT;
    [loop] for (int i = 0; i < 12; i++)
    {
        float4 A = CVA[i], B = CVB[i];
        float2 P0 = float2(treeX(A.x), A.y), P1 = float2(treeX(A.z), A.w), P2 = float2(treeX(B.x), B.y);
        float2 lo = min(min(P0, P1), P2) - B.z - 3.0, hi = max(max(P0, P1), P2) + B.z + 3.0;
        if (q.x < lo.x || q.x > hi.x || q.y < lo.y || q.y > hi.y) continue;
        float2 prev = P0;
        [loop] for (int k = 1; k <= 4; k++)
        {
            float t = k / 4.0;
            float2 cur = lerp(lerp(P0, P1, t), lerp(P1, P2, t), t);
            float2 pa = q - prev, ba = cur - prev;
            float h = saturate(dot(pa, ba) / max(dot(ba, ba), 1e-6));
            float2 off = pa - ba * h;
            float l = length(off);
            float rad = lerp(B.z, B.w, (k - 1.0 + h) / 4.0);
            float d = l - rad;
            if (d < bestD)
            {
                bestD = d;
                b.along = (k - 1.0 + h) * length(ba) + i * 37.0;
                b.across = l * sign(ba.x * off.y - ba.y * off.x);
            }
            float w = exp(clamp(-d, -8.0, 20.0) * 0.35);
            nSum += off / max(rad, 0.1) * w;
            wSum += w;
            b.d = smin(b.d, d, i < 4 ? 6.0 : 4.0);
            prev = cur;
        }
    }
    b.n = nSum / max(wSum, 1e-4);
    return b;
}

// The crown's envelope here (> 0 inside), and the normal of the lobe it belongs to (for the light on the whole lobe).
static float2 g_lobeN;
float canopyEnv(float2 q)
{
    float e = -1.0;
    g_lobeN = float2(0, 1);
    [loop] for (int i = 0; i < NCLU; i++)
    {
        float4 c = CLU[i];
        float2 d = (q - float2(treeX(c.x), c.y)) / float2(c.z * max(g_cs, 0.55), c.w);
        float v = 1.0 - length(d);
        if (v > e) { e = v; g_lobeN = d; }
    }
    return e;
}

// Leaf clumps, two sizes, each a small dome lit from the key light, with a leafy edge; gaps show the sky.
float4 leaves(float2 q, float env)
{
    float3 L = normalize(float3(g_keyDir.x * 0.8, max(g_keyDir.y, 0.3), 0.75));
    float3 dark = dc(0x0C1A16, 0x2A3A32, 0x22401C, 0x223018, 0x0F1C22);
    float3 litc = dc(0x4E6E62, 0xB0A888, 0x7EA848, 0x9CA444, 0x45646C);
    float3 hiC = dc(0x8EB0A4, 0xE0D8B8, 0xBCD878, 0xF4D27A, 0x7894A0);
    float bestZ = -9.0;
    float3 col = float3(0, 0, 0);
    float aMax = 0.0;
    float edge = vn2(q / 1.5, 120) * 0.7 + vn2(q / 0.8, 122) * 0.3;
    [loop] for (int sc = 0; sc < 2; sc++)
    {
        float cell = sc == 0 ? 10.0 : 6.0;
        float2 g = floor(q / cell);
        [loop] for (int oy = -1; oy <= 1; oy++)
        [loop] for (int ox = -1; ox <= 1; ox++)
        {
            int cx = (int)g.x + ox, cy = (int)g.y + oy;
            int sd = 130 + sc * 10;
            float r1 = hs3(cx, cy, sd), r2 = hs3(cx, cy, sd + 1), r3 = hs3(cx, cy, sd + 2), r4 = hs3(cx, cy, sd + 3);
            float dens = smoothstep(-0.1, 0.5, env + (r4 - 0.5) * 0.35) * (sc == 0 ? 0.92 : 0.8);
            if (r1 > dens) continue;
            float2 ctr = (float2(cx, cy) + 0.15 + 0.7 * float2(r2, r3)) * cell;
            ctr += float2(0.45 * wsin(380.0 + r2 * 200.0, r3 * 6.28), 0.3 * wsin(470.0 + r3 * 150.0, r2 * 6.28));
            float rad = (sc == 0 ? lerp(4.8, 7.6, r2) : lerp(2.6, 4.2, r2)) * (0.72 + 0.28 * saturate(env * 2.0 + 0.4));
            float2 v = q - ctr;
            float dist = length(v);
            float leafy = rad * (0.62 + 0.55 * edge);
            float cv = saturate((leafy - dist) / g_px + 0.5);
            // little holes inside the clump: leaves, not a ball
            cv *= smoothstep(0.18, 0.34, vn2(q / 1.25 + float2(r2, r3) * 17.0, 123) + 0.25 * (1.0 - dist / max(leafy, 0.1)));
            if (cv <= 0.0) continue;
            aMax = max(aMax, cv);
            float z = r3 + sc * 0.5 + r4 * 0.3;
            if (z > bestZ)
            {
                bestZ = z;
                // the light is the lobe's (a big soft dome); the clump only nudges it, so it reads as foliage, not beads
                float2 n2 = v / max(leafy, 0.1);
                float nz = sqrt(saturate(1.0 - dot(n2, n2)));
                float dClump = dot(float3(n2, nz), L);
                float2 ln = g_lobeN;
                float lz = sqrt(saturate(1.0 - dot(ln, ln)));
                float dLobe = dot(normalize(float3(ln, lz + 0.15)), L);
                float diff = saturate(0.72 * dLobe + 0.28 * dClump);
                float lowShade = lerp(0.5, 1.0, saturate((ctr.y - 62.0) / 46.0));
                float3 c = lerp(dark, litc, smoothstep(0.25, 0.95, diff) * 0.85) * (0.82 + 0.26 * r2) * lowShade;
                float spk = smoothstep(0.62, 0.9, vn2(q / 1.05 + float2(r1 * 9.0, wph(150.0) * 2.0), 121)) * smoothstep(0.45, 0.85, diff);
                c = lerp(c, hiC, spk * 0.55);
                col = c;
            }
        }
    }
    return pm(col, aMax);
}

float4 bigTree(float2 p, inout float3 light)
{
    float2 q = float2(p.x - g_xT, p.y);
    float L = treeX(-430.0) - 10.0, R = treeX(360.0) + 10.0;
    if (q.x < L || q.x > R || p.y > 126.0) return float4(0, 0, 0, 0);
    float4 acc = float4(0, 0, 0, 0);
    // -- bark: trunk, roots, limbs, shaded round, fissured along their length, moonlit on the sky side
    Bark b = bark(q);
    if (b.d < 2.0 * g_px)
    {
        float s2 = saturate(dot(b.n, b.n));
        float3 n3 = float3(b.n, sqrt(1.0 - s2));
        float3 L3 = normalize(float3(g_keyDir.x, max(g_keyDir.y, 0.2), 0.55));
        float diff = saturate(dot(n3, L3));
        // fissures: long ridges along the wood, wandering, broken now and then
        float2 bw = float2(b.across + 3.0 * vn1(b.along * 0.03, 96), b.along);
        float fr = vn2(float2(bw.x * 0.6, bw.y * 0.055), 95) * 0.62 + vn2(float2(bw.x * 1.5, bw.y * 0.16), 98) * 0.38;
        float brk = vn2(float2(bw.x * 0.3, bw.y * 0.02), 97);
        float ridge = saturate(smoothstep(0.32, 0.68, fr) * (0.6 + 0.4 * brk));
        float3 dark = dc(0x0A0C0F, 0x26221E, 0x2A221C, 0x281C14, 0x0A0E12);
        float3 litc = dc(0x3E454C, 0x86786A, 0x7A6A56, 0xA8744A, 0x323E48);
        float3 c = lerp(dark, litc, saturate(diff * diff * diff * (0.35 + 0.75 * ridge)));
        c *= 0.6 + 0.5 * ridge;
        // knots and burls: darker hollows here and there on the trunk
        float knot = smoothstep(0.78, 0.92, vn2(q / float2(7.0, 9.0), 99)) * step(q.y, 70.0);
        c *= 1.0 - 0.45 * knot;
        // moss on the roots and the foot, faces up
        float moss = smoothstep(0.52, 0.78, vn2(q / 4.5, 98)) * fadeOut(12.0, 28.0, q.y) * saturate(0.4 + b.n.y);
        c = lerp(c, dc(0x1E2C1E, 0x52644A, 0x4E6C30, 0x5E5E26, 0x1A2824) * (0.6 + 0.6 * diff), moss * 0.7);
        // the edge facing the light catches it
        float rim = smoothstep(0.78, 0.98, sqrt(s2)) * saturate(dot(normalize(b.n + 1e-4), normalize(L3.xy)));
        c = lerp(c, lerp(litc, g_keyC, 0.5) * 1.25, rim * (0.35 + 0.4 * ridge));
        // the mushrooms' cool light on the foot
        float dm = length(p - float2(g_xM, 14.0));
        c += HX(0x5FD6FF) * g_glowM * 0.6 * exp(-dm / 20.0) * (0.35 + 0.65 * ridge) * saturate(0.5 - b.n.x);
        acc = pm(c, cov(b.d));
    }
    // -- leaves over it
    float env = g_env > -0.99 ? g_env : canopyEnv(q);
    g_env = env;
    if (env > -0.2 && p.y > 50.0) acc = over(leaves(q, env), acc);
    return acc;
}

// ---------------------------------------------------------------- glowing mushrooms

// Four of them at the trunk's foot as in the mockup: a tall one, one to its right, a short wide one on the left, a
// small one in front. Caps glow from inside: deep cyan in the middle, a bright translucent rim along the lower edge,
// pale stems, the gills lit underneath. By day they are only pale mushrooms.
float4 mushrooms(float2 p, inout float3 light)
{
    float2 q = p - float2(g_xM, 9.0);
    float dl = length(q - float2(0.0, 7.0));
    light += HX(0x4FC8FF) * g_glowM * (0.3 * exp(-dl / 6.0) + 0.14 * exp(-dl / 26.0));
    if (abs(q.x) > 16.0 || q.y > 22.0 || q.y < -2.0) return float4(0, 0, 0, 0);
    float4 acc = float4(0, 0, 0, 0);
    // (x of the foot, cap height, cap radius, lean)
    float4 M[4] = { float4(-7.0, 7.5, 4.4, -0.14), float4(0.8, 12.0, 5.4, 0.06), float4(8.0, 8.8, 3.8, 0.16), float4(-1.6, 4.6, 2.9, -0.06) };
    float g = g_glowM;
    [loop] for (int i = 0; i < 4; i++)
    {
        float4 m = M[i];
        float pulse = 0.85 + 0.15 * wsin(220.0 + i * 37.0, i * 2.1);
        float2 top = float2(m.x + m.w * m.y, m.y);
        float stem = sdTaper(q, float2(m.x, -1.0), top, 0.9 + 0.1 * m.z, 0.55 + 0.08 * m.z);
        float2 cq = q - top;
        cq.y -= 0.15 * m.z * sq(cq.x / m.z);                                  // a cap that curls down at its edge
        float capE = length(cq / float2(m.z, m.z * 0.66)) - 1.0;
        float cap = max(capE, -cq.y / m.z - 0.05) * m.z * 0.66;
        float h01 = saturate(cq.y / (m.z * 0.66));                            // 0 at the rim, 1 at the top
        float rimBand = saturate(1.0 - h01 * 3.2);
        // glowing colours (HDR: the bright parts bloom) and daylight ones
        float3 glowCap = lerp(HX(0x1E88D0), HX(0x5FD6FF), smoothstep(0.0, 0.7, h01)) * (0.75 + 0.55 * g * pulse);
        glowCap = lerp(glowCap, HX(0xC8F4FF) * (1.0 + 0.8 * g * pulse), rimBand * 0.85);
        glowCap += HX(0x9FE8FF) * smoothstep(0.75, 1.0, h01) * 0.25 * (1.0 - abs(cq.x) / m.z);
        float spots = smoothstep(0.7, 0.85, vn2(cq * 1.6 + i * 7.0, 150 + i)) * 0.25;
        glowCap *= 1.0 - spots;
        float3 dayCap = dc(0x8AB0C0, 0xC8D4D8, 0xD6E0E2, 0xE6CCAA, 0x7A9CB0) * (0.72 + 0.32 * h01) * (1.0 - spots * 0.5);
        float3 cc = lerp(dayCap, glowCap, saturate(g * 1.3));
        float3 glowStem = lerp(HX(0x7ED8F8), HX(0xD8F8FF), saturate((q.y - m.y + 3.0) / 3.0)) * (0.7 + 0.6 * g * pulse);
        float3 dayStem = dc(0x7A98A4, 0xC0C8C8, 0xD0D6D2, 0xD0BCA0, 0x6A8898);
        float3 sc = lerp(dayStem, glowStem, saturate(g * 1.3));
        float4 ms = pm(sc, cov(stem));
        float4 mc = pm(cc, cov(cap));
        // the gills under the cap: a thin lit band
        float gill = abs(cq.y + 0.2) - 0.35;
        mc.rgb = lerp(mc.rgb, mc.a * HX(0x3FA8E0) * (0.6 + 0.6 * g), saturate(0.5 - gill / g_px) * step(cq.y, 0.5) * 0.6);
        acc = over(mc, over(ms, acc));
    }
    return acc;
}

// ---------------------------------------------------------------- grass

// Wind: gusts rolling along the bar from left to right (one flow coordinate, 32 px/s), a smaller ripple riding on them.
float gustAt(float x)
{
    float f = x - 32.0 * g_t;
    float g = smoothstep(0.25, 0.9, vn1w(f / 256.0, 512, 11));
    float r = vn1w(f / 64.0, 2048, 12);
    return saturate(0.78 * g + 0.3 * r);
}

float bendAt(float x, float li, float gust)
{
    float flutter = 0.045 * wsin(1380.0 + li * 97.0, x * 0.19 + li * 1.7);
    float ev = g_evGustA * exp(-sq((x - g_evGustX) / 230.0));
    return 0.1 + 0.62 * gust * gust + 0.12 * gust + flutter + 0.85 * ev + g_beatPush;
}

// Grass rows: root height, spacing, shortest and tallest blade (scene px); blade width, share of plumes, distance
// (0 near .. 1 far), seed.
static const float4 GLA[7] = {
    float4(25.0, 1.15, 3.0, 8.0), float4(19.5, 1.55, 4.0, 11.0), float4(13.5, 2.1, 6.0, 15.0), float4(7.5, 2.7, 8.0, 19.0),
    float4(1.5, 3.3, 10.0, 23.0), float4(-5.0, 4.2, 13.0, 28.0), float4(-13.0, 5.6, 17.0, 35.0)
};
static const float4 GLB[7] = {
    float4(0.5, 0.1, 0.84, 21.0), float4(0.6, 0.12, 0.68, 22.0), float4(0.72, 0.16, 0.5, 23.0), float4(0.85, 0.2, 0.33, 24.0),
    float4(1.0, 0.24, 0.2, 25.0), float4(1.2, 0.26, 0.09, 26.0), float4(1.5, 0.28, 0.0, 27.0)
};

// How tall the grass may grow at x for a row: lower around the fox (its bed), the mushrooms, and the near bank of the
// pond (so the water shows); none in the pond.
float grassRoom(float x, float yR, int li, float r)
{
    float k = 1.0;
    if (li >= 3)
    {
        float fx = abs(x - g_xF) - 31.0 * g_fs;
        k *= lerp(0.34 + 0.08 * (li - 3), 1.0, smoothstep(-8.0, 10.0, fx));
        float mx = abs(x - g_xM) - 9.0;
        k *= lerp(0.4, 1.0, smoothstep(-2.0, 8.0, mx));
    }
    if (li >= 2)
    {
        float px = abs(x - g_xP) - g_wP * 0.85;
        float tallOne = step(0.88, r);                             // a few plumes still stand in front of the water
        k *= lerp(lerp(0.3 + 0.04 * li, 1.0, tallOne), 1.0, smoothstep(-10.0, 40.0, px));
    }
    if (li < 2 && length((float2(x, yR) - float2(g_xP, 22.5)) / float2(g_wP + 3.0, 10.5)) < 1.0) k = 0.0;
    return k;
}

// The fox's and the trunk's shade on the grass round their feet.
float footShade(float2 p)
{
    float f = 0.5 * exp(-sq((p.x - g_xF) / (34.0 * g_fs))) * exp(-sq((p.y - g_yF - 1.0) / 6.0));
    float t = 0.4 * exp(-sq((p.x - g_xT) / 70.0)) * exp(-sq((p.y - 8.0) / 9.0));
    return 1.0 - max(f, t);
}

float4 grassRow(float2 p, int li, inout float3 light)
{
    float4 A = GLA[li], B = GLB[li];
    float yR = A.x, s = A.y, h0 = A.z, h1 = A.w;
    float top = yR + h1 * 1.12 + 3.0;
    if (p.y > top) return float4(0, 0, 0, 0);
    float dy = p.y - yR;
    float fsh = footShade(p);
    float3 shade = dc(0x0B1512, 0x222C24, 0x1E3618, 0x2E2A12, 0x0C161A) * fsh;
    float3 mid = dc(0x24392F, 0x48583E, 0x3E6A26, 0x5A5A2A, 0x203640) * fsh;
    float3 tipc = dc(0x5E7A6E, 0xB8A488, 0x8CB04A, 0xE0B060, 0x4C6874);
    float3 plume = dc(0xA2B4B2, 0xD0BCA6, 0xE4E6C4, 0xFFD48C, 0x8296A8);
    float fog = B.z;
    float4 acc = float4(0, 0, 0, 0);
    // the dense bases of this row hide what is behind them (not over the pond)
    bool water = li < 3 && g_pond < -0.3;
    if (dy < h0 * 0.4 && !water)
    {
        float t = saturate(1.0 - dy / (h0 * 0.4));
        float3 bc = lerp(shade * 0.85, g_fog * 0.8, fog * 0.7);
        if (dy < -0.5) return pm(bc, 1.0);
        acc = pm(bc, saturate(t * 1.3) * 0.94);
    }
    float hRef = 0.5 * (h0 + h1);
    float gust = gustAt(p.x + li * 7.0);
    float Bd = bendAt(p.x, li, gust);
    float dd = max(dy, 0.0);
    float xw = p.x - Bd * dd * dd / hRef;
    float slope = Bd * 2.0 * dd / hRef;
    float cf = xw / s;
    float ci = floor(cf);
    int seed = (int)B.w;
    [loop] for (int j = 0; j < 3; j++)
    {
        float cc = ci + (j == 0 ? -1.0 : (j == 1 ? 1.0 : 0.0));
        int cid = (int)cc;
        float r1 = hs2(cid, seed), r2 = hs2(cid, seed + 100), r3 = hs2(cid, seed + 200), r4 = hs2(cid, seed + 300);
        float bx = (cc + 0.5 + (r1 - 0.5) * 0.9) * s;
        float room = grassRoom(bx, yR, li, r4);
        float h = lerp(h0, h1, r2 * (0.35 + 0.65 * r2)) * room;
        if (h < 0.5) continue;
        float u = dy / h;
        bool isPlume = r3 < B.y && room > 0.6;
        if (u < 0.0 || u > (isPlume ? 1.08 : 1.0)) continue;
        // its own lean on top of the wind
        float lean = (r3 - 0.5) * 0.3 * (1.0 - B.z);
        float x0 = bx + lean * dd * dd / h;
        float sl = slope + lean * 2.0 * dd / h;
        float sec = sqrt(1.0 + sl * sl);
        float w0 = B.x * (0.7 + 0.5 * r4);
        float wd;
        float pl = 0.0;
        if (isPlume)
        {
            pl = smoothstep(0.45, 0.6, u);
            float spindle = sin(3.14159 * saturate((u - 0.46) / 0.62));
            wd = lerp(w0 * 0.3, w0 * (0.75 + 0.35 * r4) * sqrt(max(spindle, 0.0)), pl);
        }
        else
        {
            wd = w0 * pow(max(1.0 - u, 0.0), 0.7);
        }
        float dx = (xw - x0) / sec;
        float d = abs(dx) - wd;
        float a = saturate(0.5 - d / max(g_px, 0.35));
        if (a < 0.003) continue;
        // light: dark at the root, lit tips, the side facing the key light, a sheen where the gust bends it over
        float side = saturate(0.5 - 0.5 * dx / max(wd, 0.2) * sign(g_keyDir.x + 1e-4));
        float sheen = gust * smoothstep(0.3, 1.0, u);
        float3 c = lerp(shade, mid, smoothstep(0.05, 0.75, u));
        c = lerp(c, tipc, smoothstep(0.55, 1.0, u) * (0.3 + 0.45 * side) + 0.4 * sheen);
        c *= 0.8 + 0.4 * r4;
        if (isPlume)
        {
            float strands = vn2(float2(dx * 2.5 / max(g_px, 0.4), u * 24.0 + r1 * 30.0), seed + 400);
            float lit = 0.34 + 0.2 * strands + 0.85 * sheen * sheen + 0.15 * side;
            float3 pc = plume * lit;
            c = lerp(c, pc, pl);
            a *= lerp(1.0, 0.7 + 0.3 * strands, pl);
            // golden hour: the low sun shining through the plumes
            c += plume * W_G * 0.3 * pl * (0.5 + sheen);
        }
        // the mushrooms' light on nearby grass
        float dm = length(float2(x0 + Bd * dd * dd / hRef, p.y) - float2(g_xM, 13.0));
        c += HX(0x5FD6FF) * g_glowM * 0.55 * exp(-dm / 16.0) * (0.25 + 0.75 * u);
        // wildflowers on a few mid rows
        if (li >= 2 && li <= 4 && r4 > 0.94 && !isPlume)
        {
            float fl = length(float2(dx, (u - 1.0) * h)) - 0.85;
            float3 fc = r1 > 0.5 ? dc(0x9A98AC, 0xF0E8F0, 0xFFFFFF, 0xFFE8C8, 0x7C7A98) : dc(0x7E72A0, 0xC8A8D8, 0xC890E0, 0xE8A0A0, 0x6A6290);
            c = lerp(c, fc, saturate(0.5 - fl / g_px));
        }
        c = lerp(c, g_fog, fog * 0.7);
        // dew at dawn: a drop near some blade tips catches the low sun and twinkles
        float dew = (W_D + 0.25 * W_Y) * step(0.78, r2) * step(li, 5.5);
        if (dew > 0.01)
        {
            float dd2 = length(float2(dx, (u - 0.93) * h)) / max(g_px, 0.4);
            float tw = 0.5 + 0.5 * wsin(floor(900.0 + r1 * 1400.0), r3 * 6.28);
            c += HX(0xFFF6E0) * exp(-dd2 * dd2 * 1.8) * tw * tw * dew * 0.8;
        }
        acc = over(pm(c, a), acc);
    }
    return acc;
}

// ---------------------------------------------------------------- fireflies (and the golden hour's floating motes)

// Rows: cell width, lowest and highest home, size; brightness, seed.
static const float4 FFA[3] = { float4(11.0, 18.0, 44.0, 0.85), float4(16.0, 6.0, 58.0, 1.2), float4(27.0, -6.0, 104.0, 1.6) };
static const float2 FFB[3] = { float2(0.75, 31.0), float2(1.05, 32.0), float2(1.35, 33.0) };

float3 fireflies(float2 p, int li, out float coreA)
{
    coreA = 0.0;
    float amt = g_ff * (g_full > 0.5 ? 1.0 : 0.6);
    float motes = W_G * 0.6 + W_Y * 0.0;
    if (amt + motes < 0.02) return float3(0, 0, 0);
    float4 A = FFA[li];
    float cw = A.x;
    if (p.y < A.y - 14.0 || p.y > A.z + 16.0) return float3(0, 0, 0);
    float3 sum = float3(0, 0, 0);
    int seed = (int)FFB[li].y;
    float ci = floor(p.x / cw);
    float lvl = g_play * saturate(g_lvl - 0.1);
    [loop] for (int j = -1; j <= 1; j++)
    {
        int c = (int)ci + j;
        float r1 = hs2(c, seed), r2 = hs2(c, seed + 1), r3 = hs2(c, seed + 2), r4 = hs2(c, seed + 3), r5 = hs2(c, seed + 4);
        // how many are out: all at night, a third at dusk, a few at dawn
        if (r5 > amt && r5 > motes) continue;
        float y0 = A.y + (A.z - A.y) * pow(r2, 2.2);
        // near the tree and the mushrooms more of them float up
        float2 home = float2((c + 0.5) * cw, y0);
        float nx = floor(300.0 + r1 * 500.0), ny = floor(260.0 + r3 * 520.0);
        float2 pos = home + float2(cw * 0.9 * wsin(nx, r4 * 6.28) + cw * 0.35 * wsin(nx * 2.0 + 13.0, r2 * 6.28),
                                   (5.0 + 7.0 * r3) * wsin(ny, r1 * 6.28) + 2.5 * wsin(ny * 2.0 + 7.0, r5 * 6.28));
        // the gust event lifts and swirls them
        float ev = g_evGustA * exp(-sq((pos.x - g_evGustX) / 160.0));
        pos += ev * float2(26.0 * wsin(900.0, r1 * 6.28), 18.0 + 14.0 * wsin(780.0, r2 * 6.28));
        float2 dv = (p - pos) / g_px;
        float d2 = dot(dv, dv);
        float rr = A.w;
        if (d2 > 140.0 * rr * rr) continue;
        // its own blink: a soft flash every few seconds, an ember between
        float per = floor(680.0 + r4 * 960.0);
        float ph = frac(g_t * per / 4096.0 + r1);
        float dur = 0.14 + 0.2 * r3;
        float flash = smoothstep(0.0, 0.05, ph) * fadeOut(0.05, 0.05 + dur, ph);
        float b = FFB[li].x * (0.1 + 0.08 * lvl + flash * (0.9 + 0.6 * lvl));
        float core = exp(-d2 / (rr * rr * 0.7));
        float halo = exp(-sqrt(d2) / (rr * 3.2));
        float3 fc = lerp(HX(0xD8FF6A), HX(0xF6FFD0), core * flash);
        float isFly = step(r5, amt);
        float3 mc = lerp(HX(0xFFE0A0), HX(0xFFFFFF), core);
        float mb = (1.0 - isFly) * 0.5 * (0.6 + 0.4 * wsin(per * 0.2, r2 * 6.28)) * FFB[li].x;
        sum += isFly * fc * (core * 2.6 + halo * 0.42) * b + mc * (core * 1.4 + halo * 0.25) * mb * motes;
        coreA = max(coreA, core * saturate(b * 2.0 * isFly + mb * motes));
    }
    return sum;
}

// Butterflies by day: a few, wandering over the meadow, wings flapping.
float4 butterflies(float2 p)
{
    if (g_bfly < 0.02 || p.y > 70.0 || p.y < -4.0) return float4(0, 0, 0, 0);
    float4 acc = float4(0, 0, 0, 0);
    float cw = 260.0;
    float ci = floor(p.x / cw);
    [loop] for (int j = -1; j <= 1; j++)
    {
        int c = (int)ci + j;
        if (hs2(c, 51) > 0.7) continue;
        float r1 = hs2(c, 52), r2 = hs2(c, 53), r3 = hs2(c, 54);
        float2 pos = float2((c + 0.5) * cw + 110.0 * wsin(floor(90.0 + r1 * 80.0), r2 * 6.28) + 40.0 * wsin(floor(230.0 + r2 * 90.0), r3 * 6.28),
                            22.0 + 14.0 * r3 + 9.0 * wsin(floor(150.0 + r3 * 120.0), r1 * 6.28) + 3.0 * wsin(floor(900.0 + r1 * 200.0), 0.0));
        float2 q = (p - pos) / max(g_fs, 0.5);
        if (dot(q, q) > 60.0) continue;
        float flap = abs(wsin(floor(40000.0 + r1 * 8000.0), r2 * 6.28));
        float wx = 0.4 + 2.6 * flap;
        float2 wq = float2(abs(q.x) / wx * 2.6, q.y);
        float wing = min(length((wq - float2(1.4, 0.9)) / float2(1.5, 1.4)) - 1.0, length((wq - float2(1.2, -0.8)) / float2(1.2, 1.0)) - 1.0);
        float3 col = r1 > 0.6 ? HX(0xF8F4E0) : (r1 > 0.3 ? HX(0xF6D860) : HX(0xF0A050));
        float a = saturate(0.5 - wing * 1.3 / (g_px / max(g_fs, 0.5))) * g_bfly;
        float body = length(q / float2(0.45, 1.6)) - 1.0;
        acc = over(pm(HX(0x3A3020), saturate(0.5 - body / (g_px / max(g_fs, 0.5))) * g_bfly), over(pm(col, a), acc));
    }
    return acc;
}

// ---------------------------------------------------------------- the fox

// Fox space: design px, x right, y up, 0 on the ground under the middle of the curled body. The head poses:
// 0 asleep, 1 asleep with an ear flicked, 2 raised and sleepy, 3 awake, 4 yawning, 5 looking back.
struct FoxPose { int hi; float2 skull; float ang; float breath; float tw; float mouth; };

float4 sheetAt(float2 a)
{
    return layerBack(float2(0.5 + (a.x - SW * 0.5) * (g_H / 32.0) / g_Wpx, a.y / 32.0));
}
float4 sheetTap(float2 a)
{
    if (g_mini < 1.25) return sheetAt(a);
    float o = 0.25 * g_mini / (g_H / 32.0);
    return 0.25 * (sheetAt(a + float2(-o, -o)) + sheetAt(a + float2(o, -o)) + sheetAt(a + float2(-o, o)) + sheetAt(a + float2(o, o)));
}
// Only the coverage, one tap (for the rim tests): where the fox is, in its pose.
float sheetCell(float2 a, float4 cell)
{
    if (a.x < cell.x + 0.3 || a.x > cell.x + cell.y - 0.3 || a.y < 0.3 || a.y > 31.7) return 0.0;
    return sheetAt(a).a;
}
float foxSheetA(float2 f, int hi, float2 skull, float ang)
{
    float b = sheetCell(float2(FBODY.z + f.x, FBODY.w - f.y), FBODY);
    float2 h = rot(f - skull, -ang);
    float4 cell = FHEAD[hi];
    float a = sheetCell(float2(cell.z + h.x, cell.w - h.y), cell);
    return a + b * (1.0 - a);
}

float4 foxBodySheet(float2 f, FoxPose fp)
{
    float m = exp(-sq((f.x - 5.0 * FOXS) / (13.0 * FOXS))) * smoothstep(4.0, 18.0, f.y);
    float2 g = f;
    g.y = f.y / (1.0 + 0.05 * fp.breath * m);
    float2 dt = f - FTIP;
    g -= float2(fp.tw * 1.3, abs(fp.tw) * 0.5) * exp(-dot(dt, dt) / 10.0);
    float2 a = float2(FBODY.z + g.x, FBODY.w - g.y);
    if (a.x < FBODY.x + 0.3 || a.x > FBODY.x + FBODY.y - 0.3 || a.y < 0.3 || a.y > 31.7) return float4(0, 0, 0, 0);
    return sheetTap(a);
}
float4 foxHeadSheet(float2 f, FoxPose fp)
{
    float2 h = rot(f - fp.skull, -fp.ang);
    float4 cell = FHEAD[fp.hi];
    float2 a = float2(cell.z + h.x, cell.w - h.y);
    if (a.x < cell.x + 0.3 || a.x > cell.x + cell.y - 0.3 || a.y < 0.3 || a.y > 31.7) return float4(0, 0, 0, 0);
    return sheetTap(a);
}
// The front of the tail again (over a raised head's neck, which goes down behind it), breathing like the body.
float4 foxTailSheet(float2 f, FoxPose fp)
{
    float2 dt = f - FTIP;
    float2 g = f - float2(fp.tw * 1.3, abs(fp.tw) * 0.5) * exp(-dot(dt, dt) / 10.0);
    float2 a = float2(FTAILF.z + g.x, FTAILF.w - g.y);
    if (a.x < FTAILF.x + 0.3 || a.x > FTAILF.x + FTAILF.y - 0.3 || a.y < 0.3 || a.y > 31.7) return float4(0, 0, 0, 0);
    return sheetTap(a);
}
float4 foxSheet(float2 f, FoxPose fp)
{
    float4 s = over(foxHeadSheet(f, fp), foxBodySheet(f, fp));
    if (fp.hi >= 2) s = over(foxTailSheet(f, fp), s);
    return s;
}

// The fox painted in shapes (no sheet: the app's gallery card runs skins without their files): the same pose and
// proportions as the sheet, a soft dome of fur lit from above, the hip, a thick tail with a white tip round the front,
// the head with orange ears tipped black, a white cheek, a black nose.
float4 foxDrawn(float2 f, FoxPose fp, out float ao)
{
    ao = 0.0;
    float4 acc = float4(0, 0, 0, 0);
    // drawn in the sheet's drawing units (the sheet is FOXS design px per unit)
    f /= FOXS;
    fp.skull /= FOXS;
    float px = g_px / g_fs / FOXS;
    float3 fur = HX(0xC8622A), furL = HX(0xE8904E), furH = HX(0xF2B070), furD = HX(0x7A3418), white = HX(0xF2E8DA), black = HX(0x1E120C);
    float grain = vn2(f * float2(1.6, 0.9), 160) - 0.5;
    // body: a mound, breathing
    float br = 1.0 + 0.05 * fp.breath;
    float2 bq = (f - float2(6.0, 10.5)) / float2(21.5, 13.8 * br);
    float body = max((length(bq) - 1.0) * 13.0, -f.y);
    float3 bc = lerp(furD, fur, smoothstep(-0.9, 0.1, bq.y));
    bc = lerp(bc, furL, smoothstep(0.1, 0.8, bq.y - 0.2 * bq.x));
    bc = lerp(bc, furH, smoothstep(0.65, 0.95, bq.y) * 0.5);
    float thigh = length((f - float2(14.5, 11.0)) / float2(9.8, 8.0)) - 1.0;
    bc = lerp(bc, furL, saturate(1.0 - abs(thigh + 0.06) * 9.0) * step(11.0, f.y) * 0.6);
    bc = lerp(bc, furD, saturate(1.0 - abs(thigh - 0.04) * 9.0) * step(f.y, 10.0) * step(f.x, 14.0) * 0.5);
    bc *= 1.0 + grain * 0.18;
    acc = over(pm(bc, saturate(0.5 - body / px)), acc);
    // tail: thick round the front, its tip white, twitching
    float2 P0 = float2(26.0, 6.4), P1 = float2(14.0, 6.0), P2 = float2(0.0, 5.6), P3 = float2(-15.5 + fp.tw * 1.2, 4.6 + abs(fp.tw) * 0.4);
    float tail = min(min(sdTaper(f, P0, P1, 5.6, 6.0), sdTaper(f, P1, P2, 6.0, 5.6)), sdTaper(f, P2, P3, 5.6, 4.2));
    tail = max(tail, -f.y - 0.2);
    float tipW = fadeOut(-15.5, -13.5, f.x - fp.tw);
    float3 tc = lerp(furD, furL, smoothstep(0.5, 11.0, f.y));
    tc *= 1.0 + (vn2(float2(f.x * 0.5, f.y * 1.8), 161) - 0.5) * 0.25;
    tc = lerp(tc, lerp(HX(0xC4B4A2), white, smoothstep(1.0, 7.0, f.y)), tipW);
    acc = over(pm(tc, saturate(0.5 - tail / px)), acc);
    // head (raised poses: a neck rising from behind the tail; look back: the head mirrored)
    float2 hq = rot(f - fp.skull, -fp.ang);
    if (fp.hi == 5) hq.x = -hq.x;
    if (fp.hi >= 2)
    {
        float neck = sdTaper(f, fp.skull + float2(2.0, -3.0), float2(-12.0, 8.0), 5.0, 6.5);
        float throat = sdTaper(f, fp.skull + float2(-2.5, -4.0), float2(-17.0, 8.0), 2.2, 3.0);
        acc = over(pm(fur, saturate(0.5 - neck / px)), acc);
        acc = over(pm(white, saturate(0.5 - throat / px)), acc);
        // the front of the tail stays over the neck
        float tf = sdTaper(f, P2, P3, 5.6, 4.2);
        acc = over(pm(lerp(tc, lerp(HX(0xC4B4A2), white, smoothstep(1.0, 7.0, f.y)), tipW), saturate(0.5 - tf / px) * step(f.x, 0.0)), acc);
    }
    bool raised = fp.hi >= 2;
    float flick = fp.hi == 1 ? 1.0 : 0.0;
    float2 earBt = raised ? float2(-7.2, 14.2) : float2(-9.0, 13.6);
    float2 earFt = (raised ? float2(4.2, 14.8) : float2(3.6, 14.6)) + float2(2.8, -2.2) * flick;
    float earBk = sdTaper(hq, float2(-4.8, 5.0), earBt, 2.8, 0.25);
    float earF = sdTaper(hq, float2(2.4, 5.6), earFt, 3.0, 0.25);
    float3 earC = lerp(fur, black, smoothstep(0.45, 0.85, (hq.y - 5.0) / 9.0));
    acc = over(pm(earC * 0.8, saturate(0.5 - earBk / px)), acc);
    float skull = length((hq - float2(0.4, 0.2)) / float2(6.6, 5.9)) - 1.0;
    float2 mzA = raised ? float2(-3.0, 0.5) : float2(-2.5, -1.5);
    float2 mzB = raised ? float2(-8.0, -2.4) : float2(-6.6, -6.9);
    float muzzle = sdTaper(hq, mzA, mzB, 3.6, 1.3);
    float head = min(skull * 5.9, muzzle);
    float3 hc = lerp(fur, furH, saturate(0.45 + hq.y / 9.0));
    float cheek = raised ? length((hq - float2(0.5, -3.6)) / float2(6.0, 2.4)) - 1.0 : length((hq - float2(-0.5, -5.0)) / float2(5.8, 2.8)) - 1.0;
    hc = lerp(hc, white, saturate(-cheek * 4.0) * 0.92);
    hc *= 1.0 + grain * 0.12;
    acc = over(pm(hc, saturate(0.5 - head / px)), acc);
    acc = over(pm(earC, saturate(0.5 - earF / px)), acc);
    float inner = sdTaper(hq, float2(2.5, 6.6), earFt - float2(0.6, 1.8), 1.6, 0.2);
    acc = over(pm(HX(0xE6D2BA), saturate(0.5 - inner / px) * 0.85), acc);
    // nose, eye, mouth
    float2 nc = raised ? float2(-8.2, -2.4) : float2(-6.9, -7.2);
    acc = over(pm(black, saturate(0.5 - (length(hq - nc) - 1.05) / px)), acc);
    bool open = fp.hi == 3 || fp.hi == 5;
    float2 ec = raised ? float2(-3.2, 0.9) : float2(-3.0, 0.4);
    float eye = open ? length((hq - ec) / float2(1.15, 0.9)) - 1.0 : max(abs(hq.y - ec.y + 0.12 * sq(hq.x - ec.x)) - 0.28, abs(hq.x - ec.x) - 1.6);
    acc = over(pm(open ? HX(0x3A2408) : black, saturate(0.5 - eye / px) * 0.95), acc);
    if (open) acc = over(pm(HX(0xE0A030), saturate(0.5 - (length(hq - ec) - 0.55) / px)), acc);
    if (fp.hi == 4)
    {
        float mouth = length((hq - float2(-5.5, -3.8)) / float2(2.6, 0.6 + 1.6 * fp.mouth)) - 1.0;
        acc = over(pm(HX(0x7A2228), saturate(0.5 - mouth / px)), acc);
    }
    ao = saturate(1.0 - body / 6.0);
    return acc;
}

// The drawn fox's outline only (for the rim tests): body, tail, skull and muzzle, ears.
float foxDrawnA(float2 f, FoxPose fp)
{
    f /= FOXS;
    float2 sk = fp.skull / FOXS;
    float px = g_px / g_fs / FOXS;
    float2 bq = (f - float2(6.0, 10.5)) / float2(21.5, 13.8 * (1.0 + 0.05 * fp.breath));
    float d = max((length(bq) - 1.0) * 13.0, -f.y);
    d = min(d, sdTaper(f, float2(26.0, 6.4), float2(0.0, 5.6), 5.8, 5.6));
    d = min(d, sdTaper(f, float2(0.0, 5.6), float2(-15.5, 4.6), 5.6, 4.2));
    float2 hq = rot(f - sk, -fp.ang);
    if (fp.hi == 5) hq.x = -hq.x;
    d = min(d, (length((hq - float2(0.4, 0.2)) / float2(6.6, 5.9)) - 1.0) * 5.9);
    d = min(d, sdTaper(hq, float2(-2.5, -1.5), fp.hi >= 2 ? float2(-8.0, -2.4) : float2(-6.6, -6.9), 3.6, 1.3));
    d = min(d, min(sdTaper(hq, float2(-4.8, 5.0), float2(-9.0, 13.6), 2.8, 0.25), sdTaper(hq, float2(2.4, 5.6), float2(3.6, 14.6), 3.0, 0.25)));
    if (fp.hi >= 2) d = min(d, sdTaper(f, sk + float2(2.0, -3.0), float2(-12.0, 8.0), 5.0, 6.5));
    return saturate(0.5 - d / px);
}

float foxAlpha(float2 f, FoxPose fp)
{
    if (g_sheet) return foxSheetA(f, fp.hi, fp.skull, fp.ang);
    return foxDrawnA(f, fp);
}

float4 fox(float2 p, FoxPose fp, inout float3 light)
{
    float2 f = (p - float2(g_xF, g_yF)) / g_fs;
    if (f.x < -38.0 || f.x > 38.0 || f.y < -2.0 || f.y > 44.0) return float4(0, 0, 0, 0);
    float4 s;
    if (g_sheet) s = foxSheet(f, fp);
    else { float ao; s = foxDrawn(f, fp, ao); }
    if (s.a < 0.004) return float4(0, 0, 0, 0);
    float3 c = s.rgb / s.a;
    // rims: this pixel inside, the one towards the light outside (two distances: a crisp edge and a softer band)
    float st = max(1.2, 1.2 * g_px / g_fs);
    float2 kd = normalize(float2(g_keyDir.x, max(g_keyDir.y, 0.35)));
    float2 md = normalize(float2(g_xM, 12.0) - (float2(g_xF, g_yF) + f * g_fs));
    float rimK = max(saturate((s.a - foxAlpha(f + kd * st, fp)) * 1.4), 0.55 * saturate(s.a - foxAlpha(f + kd * st * 2.6, fp)));
    float rimM = max(saturate((s.a - foxAlpha(f + md * st, fp)) * 1.4), 0.6 * saturate(s.a - foxAlpha(f + md * st * 2.6, fp)));
    // the light here: the time of day's tint on the fur, the sky's rim, the mushrooms' cool rim and fill
    float3 tint = dc(0x786470, 0xD0C0B8, 0xFFF4E8, 0xF0C8A0, 0x6C7088);
    float3 col = c * tint;
    float dm = length(float2(g_xF, g_yF) + f * g_fs - float2(g_xM, 12.0));
    float near = exp(-dm / 34.0);
    float side = smoothstep(-16.0, 32.0, f.x);
    col += lum(c) * HX(0x5FD6FF) * g_glowM * (0.18 + 0.32 * side) * near;
    col = lerp(col, lerp(g_keyC, HX(0xB0C8E8), 0.5) * dv(0.7, 1.05, 1.1, 1.3, 0.65), saturate(rimK * dv(0.16, 0.45, 0.3, 0.8, 0.2)));
    col = lerp(col, HX(0x9AEAFF) * 1.15, saturate(rimM * g_glowM * (0.55 + 0.45 * near)));
    return pm(col, s.a);
}

// The pose now: breathing, ear flicks, tail tip twitches, and the waking event.
FoxPose foxPose(int evKind, float et)
{
    FoxPose fp;
    fp.hi = 0;
    fp.skull = SKULL0;
    fp.ang = 0.0;
    fp.mouth = 0.0;
    float br = 0.5 + 0.5 * wsin(1300.0, 0.0);
    fp.breath = br * br * (3.0 - 2.0 * br);
    // ear flicks every few seconds, now and then
    float ec = floor(g_t * 450.0 / 4096.0);
    float et0 = frac(g_t * 450.0 / 4096.0) * (4096.0 / 450.0);
    float ew = 1.0 + hs((int)ec + 500) * 6.0;
    if (hs((int)ec + 501) < 0.75 && et0 > ew && et0 < ew + 0.16) fp.hi = 1;
    if (hs((int)ec + 502) < 0.35 && et0 > ew + 0.42 && et0 < ew + 0.56) fp.hi = 1;
    // the tail tip twitches
    float tc = floor(g_t * 300.0 / 4096.0);
    float tt = frac(g_t * 300.0 / 4096.0) * (4096.0 / 300.0) - (2.0 + hs((int)tc + 510) * 8.0);
    fp.tw = hs((int)tc + 511) < 0.6 ? sin(saturate(tt / 0.7) * 6.2832 * 1.5) * fadeOut(0.3, 0.7, tt) * step(0.0, tt) : 0.0;
    if (evKind == 0)
    {
        // 0.6 s lift, awake, yawn, look ahead, look back at the mushrooms, look ahead, lie down again at 7.2 s
        float lift = smoothstep(0.6, 1.7, et) * fadeOut(7.1, 8.3, et);
        float2 arc = float2(-1.5, 2.0) * sin(3.14159 * saturate(lift));
        fp.skull = lerp(SKULL0, SKULL1, lift) + arc * (1.0 - lift) * lift * 2.0;
        fp.hi = et < 0.15 ? 1 : (et < 0.75 ? 0 : (et < 1.9 ? 2 : (et < 2.4 ? 3 : (et < 3.8 ? 4 : (et < 4.6 ? 3 : (et < 6.2 ? 5 : (et < 7.2 ? 3 : (et < 8.0 ? 2 : 0))))))));
        float yawn = smoothstep(2.4, 2.8, et) * fadeOut(3.4, 3.8, et);
        fp.ang = -0.18 * yawn + 0.05 * sin(et * 2.0) * lift * (1.0 - yawn);
        fp.mouth = yawn;
        if (et > 8.0 && et < 9.4) fp.breath = 0.5 + 0.5 * sin((et - 8.0) / 1.4 * 3.14159);   // a sigh as it settles
        if (et > 0.15 && et < 0.3) fp.hi = 0;
    }
    return fp;
}

// ---------------------------------------------------------------- rare events

// A barn owl gliding out of the tree across the meadow at night, pale in the moonlight; its path crosses the moon,
// where it turns into a dark silhouette. Seen from the side, flying left: a round head with a pale face, a broad wing
// that beats a few times and then holds, the far wing darker behind.
float4 owl(float2 p, float et)
{
    float s = saturate(et / 9.0);
    float2 from = float2(g_xT - 70.0, 92.0), to = float2(g_W * 0.1, 98.0);
    float2 pos = lerp(from, to, s * (0.85 + 0.15 * s)) + float2(0.0, -22.0 * sin(3.14159 * s) + 1.5 * sin(et * 1.7));
    float K = 1.8 * max(g_fs, 0.6);
    float2 q = (p - pos) / K;
    if (dot(q, q) > 220.0) return float4(0, 0, 0, 0);
    q.x = -q.x;                                         // its front is +x: flying left
    float a = fadeOut(8.2, 9.0, et) * smoothstep(0.0, 0.6, et);
    float px = g_px / K;
    // wing angle: a few deep beats leaving the tree, a glide, two beats halfway, a glide out
    float beat = (et < 2.2 || (et > 4.6 && et < 5.8)) ? 1.0 : 0.0;
    float ang = lerp(0.12 + 0.05 * sin(et * 1.3), 0.95 * sin(et * 7.5), beat);
    float2 sh = float2(0.6, 0.8);
    float2 wdir = float2(-sin(ang) * 0.35, cos(ang));     // the wing reaches up (ang > 0) or down
    float wingN = sdTaper(q, sh, sh + float2(-2.6, 0.0) + wdir * 9.5, 2.6, 1.6);
    float wingF = sdTaper(q, sh + float2(0.8, 0.2), sh + float2(-1.6, 0.4) + float2(-wdir.x, -wdir.y * 0.55) * 7.0, 2.0, 1.2);
    float body = length((q - float2(-0.4, 0.0)) / float2(4.2, 2.3)) - 1.0;
    float tail = sdTaper(q, float2(-3.5, 0.2), float2(-6.2, 0.6), 1.3, 0.9);
    float head = length(q - float2(3.6, 0.9)) - 2.2;
    float3 buff = HX(0xD8C4A0), pale = HX(0xF2ECE0), dark = HX(0x3A3024);
    float4 acc = float4(0, 0, 0, 0);
    acc = over(pm(lerp(buff * 0.55, dark, 0.3), saturate(0.5 - wingF / px)), acc);
    acc = over(pm(lerp(buff, pale, saturate(-q.y * 0.4 + 0.3)), saturate(0.5 - min(body * 2.3, tail) / px)), acc);
    float3 wc = lerp(buff, pale, saturate(0.5 - dot(q - sh, wdir) * 0.06));
    wc = lerp(wc, buff * 0.7, smoothstep(6.0, 9.5, dot(q - sh, wdir)));          // darker flight feathers
    acc = over(pm(wc, saturate(0.5 - wingN / px)), acc);
    float face = length((q - float2(4.3, 0.6)) / float2(1.3, 1.7)) - 1.0;
    acc = over(pm(buff, saturate(0.5 - head / px)), acc);
    acc = over(pm(pale, saturate(0.5 - face / px)), acc);
    acc = over(pm(dark, saturate(0.5 - (length(q - float2(4.9, 1.0)) - 0.45) / px)), acc);
    // night light: moonlit, and a silhouette in front of the moon
    float onMoon = saturate((g_moonR + 2.0 - length(p - g_moon)) / 3.0) * g_moonA;
    acc.rgb = lerp(acc.rgb * dc(0x9AA4B8, 0xE0D8D0, 0xFFFFFF, 0xF8D8B8, 0x8C98B0), acc.a * HX(0x10141C), onMoon * 0.9);
    return acc * a;
}

// A grey heron comes down to the pond by day, stands at the near shore a while, and flies off.
float4 heron(float2 p, float et)
{
    float K = 1.6 * max(g_fs, 0.6);
    float2 stand = float2(g_xP + g_wP * 0.5, 15.5);
    float2 pos;
    float fly;
    if (et < 4.0) { float s = et / 4.0; pos = lerp(float2(stand.x + 460.0, 86.0), stand + float2(0, 4), s * (2.0 - s)); fly = 1.0 - smoothstep(3.4, 4.0, et); }
    else if (et < 9.5) { pos = stand; fly = 0.0; }
    else { float s = (et - 9.5) / 3.5; pos = lerp(stand + float2(0, 4), float2(stand.x - 520.0, 96.0), s * s); fly = smoothstep(9.5, 9.9, et); }
    float2 q = (p - pos) / K;
    if (dot(q, q) > 420.0) return float4(0, 0, 0, 0);
    float a = smoothstep(0.0, 0.6, et) * fadeOut(12.4, 13.0, et);
    float px = g_px / K;
    if (et <= 9.5) q.x = -q.x;                          // arriving from the right facing left, leaving to the left
    else q.x = -q.x;
    float3 grey = HX(0x8E969E), dark = HX(0x2A2E34), white = HX(0xF0F2F2), bill = HX(0xE0B040);
    float4 acc = float4(0, 0, 0, 0);
    if (fly > 0.5)
    {
        // neck folded back, legs trailing, broad bowed wings with slow deep beats
        float flap = sin(et * 4.2);
        float body = length(q / float2(3.6, 1.4)) - 1.0;
        float neck = sdTaper(q, float2(2.4, 0.4), float2(3.6, 1.2), 1.2, 1.0);
        float head = length(q - float2(4.0, 1.3)) - 1.0;
        float bk = sdTaper(q, float2(4.8, 1.2), float2(7.6, 0.8), 0.45, 0.1);
        float legs = sdSeg(q, float2(-3.0, -0.2), float2(-8.0, -0.6)) - 0.35;
        float wingF = sdTaper(q, float2(0.4, 0.3), float2(-1.0, -7.0 * flap + 1.0), 2.4, 1.3);
        float wingN = sdTaper(q, float2(0.6, 0.6), float2(-1.6, 9.0 * flap + 0.5), 2.8, 1.4);
        acc = over(pm(grey * 0.6, saturate(0.5 - wingF / px)), acc);
        acc = over(pm(grey, saturate(0.5 - min(min(body * 1.4, neck), legs) / px)), acc);
        acc = over(pm(white, saturate(0.5 - head / px)), acc);
        acc = over(pm(bill, saturate(0.5 - bk / px)), acc);
        float3 wc = lerp(grey, dark, smoothstep(4.0, 8.5, abs(q.y - 0.5)));
        acc = over(pm(wc, saturate(0.5 - wingN / px)), acc);
    }
    else
    {
        // standing in the shallows: S-necked, a dagger bill, a black crest, long legs
        float body = length(rot(q - float2(0.0, 8.0), -0.5) / float2(3.4, 1.8)) - 1.0;
        float neck = min(sdTaper(q, float2(1.6, 9.0), float2(3.0, 12.0), 1.0, 0.8), sdTaper(q, float2(3.0, 12.0), float2(2.4, 15.0), 0.8, 0.75));
        float head = length(q - float2(2.8, 15.6)) - 1.05;
        float bk = sdTaper(q, float2(3.6, 15.6), float2(6.8, 15.0), 0.45, 0.08);
        float legs = min(sdSeg(q, float2(-0.4, 7.0), float2(-0.7, 0.0)), sdSeg(q, float2(0.6, 7.0), float2(1.1, 0.0))) - 0.3;
        float crest = sdTaper(q, float2(2.3, 16.3), float2(-0.6, 16.9), 0.35, 0.1);
        float wingDk = length(rot(q - float2(-1.2, 7.6), -0.5) / float2(2.4, 1.0)) - 1.0;
        acc = over(pm(HX(0xB8A890), saturate(0.5 - legs / px)), acc);
        acc = over(pm(grey, saturate(0.5 - body / px)), acc);
        acc = over(pm(dark * 1.4, saturate(0.5 - wingDk / px)), acc);
        acc = over(pm(lerp(grey, white, 0.75), saturate(0.5 - neck / px)), acc);
        acc = over(pm(white, saturate(0.5 - head / px)), acc);
        acc = over(pm(dark, saturate(0.5 - crest / px)), acc);
        acc = over(pm(bill, saturate(0.5 - bk / px)), acc);
        // its reflection and ripples in the water under it
    }
    acc.rgb *= dc(0x8890A0, 0xE8D8C8, 0xFFFFFF, 0xFFE0C0, 0x8C98B0);
    return acc * a;
}

float3 shootingStar(float2 p, float et)
{
    float s = saturate(et / 1.4);
    float2 a0 = float2(g_W * 0.42, 118.0), a1 = float2(g_W * 0.28, 84.0);
    float2 head = lerp(a0, a1, s);
    float2 tail = lerp(a0, a1, max(s - 0.25, 0.0));
    float2 pa = p - tail, ba = head - tail;
    float h = saturate(dot(pa, ba) / max(dot(ba, ba), 1e-4));
    float d = length(pa - ba * h) / g_px;
    float b = exp(-d * d * 0.8) * h * h * sin(3.14159 * s) * 1.6;
    return HX(0xE8F0FF) * b * g_starA;
}

// Dandelion seeds drifting along on the breeze (the shooting star's turn by day): a dozen soft white tufts, each a
// little parachute (a fluffy head on a short stalk) bobbing as it floats, catching the sun.
float3 seeds(float2 p, float et)
{
    float3 sum = float3(0, 0, 0);
    float s = et / 9.0;
    float env = smoothstep(0.0, 0.12, s) * fadeOut(0.82, 1.0, s);
    [loop] for (int i = 0; i < 12; i++)
    {
        float r1 = hs(i + 600), r2 = hs(i + 610), r3 = hs(i + 620);
        float2 pos = float2(g_W * (0.04 + 0.4 * r1) + s * 560.0 * (0.7 + 0.5 * r2) + 16.0 * sin(et * (0.8 + r3) + i),
                            14.0 + 56.0 * r2 + 10.0 * sin(et * 0.6 + i * 1.3) + s * 20.0);
        float2 d = (p - pos) / max(g_px, 0.6);
        float head = length(d / float2(1.0, 0.8));
        float tuft = exp(-head * head * 0.55) * 0.9 + exp(-head * 0.9) * 0.15;
        float stalk = exp(-sq(d.x * 1.8)) * smoothstep(-3.2, -0.6, d.y) * fadeOut(-0.6, 0.0, d.y) * 0.35;
        sum += HX(0xFFFFF4) * (tuft + stalk);
    }
    return sum * env * (W_Y + W_G + W_D * 0.7);
}

// Petals in the big gust by day: pale pink and cream flakes tumbling along the front of the wave.
float3 petals(float2 p)
{
    if (g_evGustA < 0.01) return float3(0, 0, 0);
    float cw = 19.0;
    float ci = floor(p.x / cw);
    float3 sum = float3(0, 0, 0);
    [loop] for (int j = -1; j <= 1; j++)
    {
        int c = (int)ci + j;
        float r1 = hs2(c, 61), r2 = hs2(c, 62), r3 = hs2(c, 63);
        if (r1 > 0.75) continue;
        float cx = (c + 0.5) * cw;
        float front = exp(-sq((cx - g_evGustX) / 200.0));
        float2 pos = float2(cx + 34.0 * wsin(700.0, r1 * 6.28), 8.0 + 66.0 * r2 * front + 9.0 * wsin(500.0, r3 * 6.28));
        float2 d = (p - pos) / max(g_px, 0.6);
        float spin = wph(900.0 + r3 * 300.0) * 6.2832 + r1 * 6.28;
        d = rot(d, spin);
        float flake = length(d / float2(1.5, 0.55 + 0.5 * abs(sin(spin))));
        float e = g_evGustA * exp(-sq((pos.x - g_evGustX) / 180.0));
        sum += (r3 > 0.5 ? HX(0xFFC8D8) : HX(0xFFF2DC)) * exp(-flake * flake * 0.9) * e;
    }
    return sum * (1.0 - W_N) * (1.0 - W_B * 0.7);
}

// ---------------------------------------------------------------- main

float4 main(float2 uv : TEXCOORD) : COLOR
{
    g_t = time + TSHIFT;
    float uvy = TOPTEST ? 1.0 - uv.y : uv.y;
    bool bottom = TOPTEST ? false : bottomEdge > 0.5;
    g_room = headroom();
    g_full = (bottom && g_room > 20.0) ? 1.0 : 0.0;
    g_H = size.y;
    g_Wpx = size.x;
    float yb = (1.0 - uvy) * g_H;               // screen px up from the bar's lower edge
    float xpx = uv.x * g_Wpx;
    bool inBar = uvy >= 0.0 && uvy <= 1.0;

    // -- layout
    float2 p;
    if (g_full > 0.5)
    {
        g_k = g_room / 96.0;
        p = float2(xpx / g_k, (yb - g_H) / g_k + 32.0);
    }
    else
    {
        g_k = 0.6 * g_H / 32.0;
        p = float2(xpx / g_k, yb / g_k + 4.0);
    }
    g_px = 1.0 / g_k;
    g_W = g_Wpx / g_k;
    g_top = g_full > 0.5 ? 32.0 + g_room / g_k : 4.0 + g_H / g_k;
    g_yH = 36.0;
    g_xT = min(0.8 * g_W, g_W - 110.0);
    g_cs = clamp(g_W / 1500.0, 0.3, 1.0);
    g_xF = round((g_xT - 104.0) * g_k) / g_k;   // on a whole screen pixel: the sheet stays sharp
    g_yF = 7.0;
    g_xM = g_xT - 52.0;
    g_xP = 0.235 * g_W;
    g_wP = min(0.09 * g_W, 170.0);
    g_fs = 1.0;
    g_mini = g_H / 32.0 / g_k;

    // -- the hour
    g_hour = hourNow();
    dayWeights(g_hour);
    g_moonR = g_full > 0.5 ? 14.0 : 8.5;
    g_moon = float2(0.25 * g_W, g_full > 0.5 ? 90.0 : 4.0 + g_H / g_k - 12.0);
    g_moonA = saturate(W_N + 0.7 * W_B + 0.45 * W_D);
    float sunU = saturate((g_hour - 5.4) / 12.9);
    g_sun = float2(lerp(0.08, 0.56, sunU) * g_W, g_yH - 4.0 + sin(3.14159 * sunU) * (g_full > 0.5 ? 110.0 : 60.0));
    g_sunA = saturate(W_D * 0.9 + W_G + 0.3 * W_B) * fadeOut(g_top - 30.0, g_top - 10.0, g_sun.y) * smoothstep(g_yH - 6.0, g_yH + 6.0, g_sun.y);
    g_keyC = dc(0xB8CCE8, 0xFFE0B8, 0xFFF4DC, 0xFFC27A, 0x8CA4D0);
    float2 lightPos = lerp(g_moon, g_sun, saturate(W_D + W_Y + W_G + 0.4 * W_B));
    g_keyDir = W_Y > 0.5 ? normalize(float2(-0.35, 1.0)) : normalize(lightPos - float2(g_xT, 40.0));
    g_amb = dc(0x5A6A80, 0xB0A8A0, 0xE0E8E8, 0xD8B898, 0x4A5878);
    g_skyUp = dc(0x0B1E33, 0x7C90B4, 0x7FB0DA, 0xC4A8A0, 0x23365C);
    g_skyHz = dc(0x2A4A66, 0xF0C8A8, 0xC8DCEC, 0xF2B884, 0x5A6E96);
    g_fog = dc(0x3D5C67, 0x8E8C86, 0x8AA8A0, 0xC8A070, 0x3A5272);
    g_mistC = dc(0x3A6078, 0xD0C4C0, 0xC8DCE4, 0xE8C8A0, 0x50688C);
    g_mist = dv(0.7, 0.65, 0.2, 0.3, 0.6);
    g_glowM = dv(1.0, 0.3, 0.0, 0.06, 0.75);
    g_ff = dv(1.0, 0.12, 0.0, 0.0, 0.4);
    g_skyA = dv(1.0, 0.8, 0.55, 0.75, 0.95);
    g_starA = dv(1.0, 0.1, 0.0, 0.0, 0.45);
    g_bfly = dv(0.0, 0.25, 1.0, 0.6, 0.0);
    g_env = -1.0;
    g_pond = (abs(p.x - g_xP) < g_wP + 12.0 && p.y > 10.0 && p.y < 35.0) ? pondShape(p) : 99.0;

    // -- music (a decoration: only a garnish)
#if NOMUSIC
    g_play = 0.0; g_lvl = 0.16 + 0.03 * sin(time * 0.8); g_beat = 0.0; g_spec = 0.15;
#else
    g_play = playing; g_lvl = saturate(level); g_beat = saturate(beat); g_spec = spectrum(0.1);
#endif
    g_beatPush = 0.09 * sqrt(g_beat) * g_play;

    // -- rare events: one every 79 s (52 a wrap), at a moment drawn from the cycle, in turn
    float P = 4096.0 / 52.0;
    float cyc = floor(g_t / P);
    float evStart = 6.0 + hs((int)cyc + 700) * 18.0;
    float et = g_t - cyc * P - evStart;
    int ek = iw((int)cyc, 4);
    float edur = ek == 0 ? 9.6 : (ek == 1 ? 7.5 : (ek == 2 ? (W_Y + W_G + W_D > 0.5 ? 13.0 : 9.0) : (W_N + W_B > 0.5 ? 1.6 : 9.0)));
    if (et < 0.0 || et > edur) ek = -1;
    if (EVENT >= 0) { ek = EVENT; et = EVT; }
    g_evGustA = ek == 1 ? smoothstep(0.0, 1.0, et) * fadeOut(5.5, 7.5, et) : 0.0;
    g_evGustX = -300.0 + et * (g_W + 600.0) / 7.0;

    // -- the sheet
    g_sheet = NOSHEET ? false : sheetAt(PROBE).a > 0.5;
    FoxPose fp = foxPose(ek, et);

    // -- paint, far to near
    float3 light = float3(0, 0, 0);
    float4 acc = float4(0, 0, 0, 0);
    bool sky0 = p.y > g_yH - 8.0;
    if (sky0)
    {
        if (p.x > g_xT - 470.0 && p.y > 46.0) g_env = canopyEnv(float2(p.x - g_xT, p.y));
        acc = sky(p);
        acc = over(sunDisc(p, light), acc);
        acc = over(moonDisc(p, light), acc);
        acc.rgb += light; light = float3(0, 0, 0);
        if (ek == 3 && W_N + W_B > 0.5) acc.rgb += shootingStar(p, et);
        acc = over(farTrees(p), acc);
        acc = over(mistBand(p, g_yH - 2.0, g_yH + 22.0, g_mist * 0.75, 101), acc);
    }
    acc = over(ground(p), acc);
    acc = over(pond(p, light), acc);
    acc = over(mistBand(p, 18.0, g_yH + 4.0, g_mist * 0.5, 103), acc);
    float ca;
    acc = over(grassRow(p, 0, light), acc);
    acc = over(grassRow(p, 1, light), acc);
    float3 ff0 = fireflies(p, 0, ca);
    acc.rgb += ff0;
    acc = over(grassRow(p, 2, light), acc);
    acc = over(bigTree(p, light), acc);
    acc = over(mushrooms(p, light), acc);
    acc.rgb += light; light = float3(0, 0, 0);
    acc = over(grassRow(p, 3, light), acc);
    acc = over(fox(p, fp, light), acc);
    float3 ff1 = fireflies(p, 1, ca);
    acc.rgb += ff1;
    acc = over(grassRow(p, 4, light), acc);
    acc = over(grassRow(p, 5, light), acc);
    acc = over(grassRow(p, 6, light), acc);
    if (ek == 2) acc = over((W_Y + W_G + W_D > 0.5) ? heron(p, et) : owl(p, et), acc);
    acc = over(butterflies(p), acc);
    float3 ff2 = fireflies(p, 2, ca);
    acc.rgb += ff2;
    acc.rgb += petals(p);
    if (ek == 3 && W_N + W_B <= 0.5) acc.rgb += seeds(p, et);
    acc = over(mistBand(p, -10.0, 16.0, g_mist * 0.18 * W_D, 105), acc);
    acc.rgb += light;

    // -- post
    float ends = smoothstep(0.0, 110.0, xpx) * smoothstep(0.0, 110.0, g_Wpx - xpx);
    float a;
    float3 col;
    if (inBar)
    {
        col = acc.rgb + (1.0 - acc.a) * dc(0x1A2A2A, 0x5A6458, 0x4A6430, 0x5A4A28, 0x1A2832);
        col *= lerp(0.78, 1.0, ends);
        a = 1.0;
    }
    else if (g_full > 0.5)
    {
        a = saturate(max(acc.a, max(acc.r, max(acc.g, acc.b))));
        col = acc.rgb / max(a, 1e-4);
        a *= fadeOut(g_top - 9.0, g_top - 1.0, p.y) * lerp(0.75, 1.0, ends);
    }
    else
    {
        // a top taskbar: a few fireflies drift below it at night
        float2 q = float2(xpx, -yb) / max(g_H / 32.0, 0.5);
        float cA;
        g_k = g_H / 32.0; g_px = 1.0 / g_k;
        float3 f = fireflies(float2(q.x, 60.0 - q.y), 1, cA) * fadeOut(0.05, 0.45, -yb / max(g_room, 1.0)) * 0.7;
        a = saturate(max(f.r, max(f.g, f.b)));
        col = f / max(a, 1e-4);
    }
    // grade: a touch of contrast, cool shadows and warm lights, soft roll-off of the brightest
    float l = lum(col);
    col = lerp(float3(l, l, l), col, 1.06);
    col = col / (1.0 + 0.1 * max(col - 0.85, 0.0));
    col += (hs3((int)(uv.x * 4096.0), (int)(uvy * 512.0 + 2048.0), (int)(frac(g_t * 7.0) * 64.0)) - 0.5) * 0.02;
    return paint(max(col, 0.0), a);
}
