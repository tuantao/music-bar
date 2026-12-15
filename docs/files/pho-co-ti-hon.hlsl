//! name: Phố Cổ Tí Hon
//! author: MusicBar
//! kind: skin
//! daytime
//! headroom: 96
//! layer: people.png back
//! bloom: 0.38 0.9
//! description: Phố cổ tí hon mà đèn lồng chẳng tí nào: chiều xuống là phố lên đèn, thuyền trôi lững thững, ngồi làm việc mà hồn cứ lạc về Hội An (chỉ chạy Direct3D 11).

// Pho Co Ti Hon: a tiny Vietnamese old town (the Hoi An feeling) along the taskbar, like a tilt-shift model. The
// riverside street runs along the bar, the river glitters below it, a row of yellow shophouses with dark tiled roofs
// stands above the taskbar; tiny people walk and cycle both ways, and a sampan with a lantern drifts along the river.
// The day is the real one: dawn mist, a bright warm noon, orange walls at golden hour, the lanterns lighting up one by
// one at the blue hour, a deep blue night with every lantern glowing and its light trailing in the river.
//
// What is where (a taskbar at the bottom with its 96 DIP above it): the river is the bottom of the bar, the stone
// embankment and the paved street the top of it; the houses stand on the street's far edge, their ground floors just
// above the taskbar, roofs up to about 100 DIP; behind them the rest of the town, out of focus. Every house is a
// variation (width, floors, roof, balcony, shutters, shopfront, lanterns, the wall's shade), with alleys, two squares,
// bougainvillea trees, a Chinese assembly hall and the covered bridge. With nothing shown above the taskbar the scene
// lays itself out again inside the bar (the street, the river and the ground floors with their lanterns, smaller).
// Under a taskbar at the top, strings of lanterns hang from its edge.
//
// How it is drawn: everything but the people is painted here in "design px" (the scene as it is on a 32 px taskbar
// with 96 DIP above it), scaled to the bar. The people (walk and pedal cycles of 8 frames) are one picture,
// people.png, laid as a back layer inside the bar where the skin always paints solid street, so the sheet itself never
// shows; the skin reads frames out of it with layerBack(). Without the sheet (the gallery's preview runs a skin
// without its files) they are drawn as plain shapes.
//
// Music (a garnish): the lanterns sway a little more and glow a touch brighter with the level, the spectrum flickers
// the strings of lanterns band by band, a beat sends a ripple through the reflections. Rare events (one at a time,
// every 50 to 100 s): a passing shower (umbrellas open, the street turns glossy), kids racing on bicycles, a cat on a
// roof ridge, flower lanterns set on the river at night (a kite above the roofs by day).
// Needs Direct3D 11. Art and code: MusicBar, drawn for this skin.

#define NOMUSIC 0          // 1: the no-music case (playing 0, a calm level, no beat, a low spectrum)
#define HOUR_TEST -1.0     // test override: an hour 0..24, or -1 for the real clock
#define TSHIFT 0.0         // seconds added to the clock (test renders)
#define EVENT -1           // force a rare event: 0 shower, 1 kids racing, 2 the cat, 3 flower lanterns or a kite
#define EVTIME 4.0         // the forced event's local time (s)
#define BOATX -1.0         // >= 0: the boat at this fraction of the view (test renders)

#define TX0 -800
#define TL 3520
#define NH 48
#define NT 10
// The houses: (x0, width, ground floor, upper floor or 0); (roof height, roof kind, eave overhang, seed);
// (wall, shutters, windows, balcony); (shopfront kind, lanterns, lantern radius, festoon).
static const float4 H0[48] = {
    float4(-800, 53.105, 21.244, 21.265),
    float4(-742.781, 56.748, 26.408, 0),
    float4(-686.033, 63.356, 21.623, 20.752),
    float4(-622.677, 74.447, 23.075, 21.949),
    float4(-548.229, 60.364, 21.763, 21.35),
    float4(-481.072, 61.106, 22.817, 21.195),
    float4(-419.966, 89.966, 23.988, 21.98),
    float4(-268, 85.467, 22.99, 20.59),
    float4(-176.927, 83.656, 23.91, 19.252),
    float4(-87.519, 56.957, 26.27, 0),
    float4(-30.562, 72.039, 23.707, 20.848),
    float4(46.826, 89.455, 22.364, 21.19),
    float4(136.282, 59.683, 21.301, 20.964),
    float4(195.965, 65.286, 21.03, 20.854),
    float4(261.251, 52.3, 24.589, 0),
    float4(313.551, 53.224, 21.214, 19.899),
    float4(366.776, 53.224, 22.35, 21.247),
    float4(494, 84.509, 26.089, 0),
    float4(583.855, 71.506, 23.16, 18.896),
    float4(655.362, 82.581, 22.533, 18.441),
    float4(737.942, 72.044, 22.871, 18.518),
    float4(809.986, 85.512, 23.961, 20.272),
    float4(899.692, 85.348, 25.085, 0),
    float4(985.04, 71.477, 21.525, 21.754),
    float4(1056.517, 69.821, 21.602, 18.029),
    float4(1126.338, 49.662, 21.757, 21.112),
    float4(1179, 86, 26, 0),
    float4(1268, 72.599, 21.069, 20.568),
    float4(1340.599, 61.804, 21.594, 21.73),
    float4(1402.403, 64.817, 25.502, 0),
    float4(1467.22, 83.705, 21.049, 20.633),
    float4(1550.924, 79.203, 25.866, 0),
    float4(1636, 104, 13, 7),
    float4(1740, 76.304, 22.349, 21.836),
    float4(1816.304, 66.272, 22.183, 19.608),
    float4(1887.032, 62.598, 26.985, 0),
    float4(1949.63, 59.344, 23.078, 20.565),
    float4(2008.974, 65.162, 22.572, 21.556),
    float4(2074.136, 65.976, 26.97, 0),
    float4(2140.112, 72.595, 23.527, 20.766),
    float4(2212.707, 58.647, 23.377, 20.549),
    float4(2271.353, 58.647, 23.493, 20.111),
    float4(2333, 80, 26, 0),
    float4(2416, 70.348, 23.05, 21.494),
    float4(2486.348, 60.279, 22.348, 21.35),
    float4(2546.627, 60.404, 21.728, 20.55),
    float4(2607.031, 51.635, 23.974, 20.044),
    float4(2663.515, 51.862, 25.284, 0)
};
static const float4 H1[48] = {
    float4(17.366, 0, 3.421, 0.723),
    float4(21.309, 1, 3.454, 0.314),
    float4(19.018, 0, 3.59, 0.509),
    float4(18.046, 0, 3.265, 0.364),
    float4(19.397, 0, 2.665, 0.429),
    float4(22.124, 1, 3.064, 0.918),
    float4(18.481, 0, 3.825, 0.766),
    float4(19.509, 0, 3.333, 0.697),
    float4(22.924, 0, 3.849, 0.576),
    float4(24.051, 0, 3.781, 0.973),
    float4(19.2, 0, 3.469, 0.009),
    float4(21.366, 0, 3.338, 0.587),
    float4(20.628, 1, 2.893, 0.821),
    float4(19.361, 0, 3.468, 0.462),
    float4(22.434, 0, 2.86, 0.461),
    float4(17.851, 1, 2.593, 0.499),
    float4(20.777, 0, 2.582, 0.997),
    float4(21.999, 0, 2.682, 0.854),
    float4(20.96, 0, 3.845, 0.496),
    float4(18.72, 1, 3.062, 0.962),
    float4(17.483, 1, 2.683, 0.565),
    float4(20.07, 0, 2.594, 0.415),
    float4(24.588, 0, 2.683, 0.709),
    float4(21.721, 1, 3.96, 0.335),
    float4(20.772, 1, 2.513, 0.685),
    float4(19.803, 1, 3.941, 0.79),
    float4(30, 2, 6, 0.942),
    float4(21.585, 1, 3.951, 0.179),
    float4(17.679, 0, 2.754, 0.222),
    float4(25.069, 1, 2.555, 0.431),
    float4(20.704, 0, 2.604, 0.465),
    float4(21.566, 1, 3.095, 0.067),
    float4(20, 3, 3, 0.964),
    float4(17.438, 1, 3.589, 0.872),
    float4(20.736, 1, 3.258, 0.916),
    float4(24.454, 0, 3.406, 0.779),
    float4(20.947, 0, 3.629, 0.553),
    float4(19.67, 0, 3.693, 0.629),
    float4(21.145, 0, 3.731, 0.754),
    float4(19.194, 0, 2.937, 0.3),
    float4(20.314, 1, 2.917, 0.237),
    float4(20.725, 0, 3.468, 0.856),
    float4(30, 2, 6, 0.85),
    float4(18.635, 0, 3.546, 0.423),
    float4(21.709, 0, 2.585, 0.497),
    float4(21.989, 0, 2.727, 0.445),
    float4(22.409, 1, 3.642, 0.913),
    float4(23.911, 1, 3.137, 0.524)
};
static const float4 H2[48] = {
    float4(0, 3, 1, 0),
    float4(3, 1, 0, 0),
    float4(4, 1, 1, 0),
    float4(2, 1, 3, 0),
    float4(5, 0, 2, 0),
    float4(6, 0, 2, 1),
    float4(0, 0, 2, 0),
    float4(5, 0, 2, 1),
    float4(8, 1, 3, 1),
    float4(0, 0, 0, 0),
    float4(3, 0, 2, 1),
    float4(4, 1, 3, 1),
    float4(2, 1, 2, 1),
    float4(3, 1, 1, 0),
    float4(6, 1, 0, 0),
    float4(0, 4, 2, 1),
    float4(4, 0, 3, 1),
    float4(2, 1, 0, 0),
    float4(5, 1, 2, 0),
    float4(8, 0, 2, 0),
    float4(1, 1, 2, 0),
    float4(4, 3, 3, 1),
    float4(0, 0, 0, 0),
    float4(2, 1, 2, 1),
    float4(6, 0, 2, 0),
    float4(0, 3, 2, 0),
    float4(7, 3, 0, 0),
    float4(4, 2, 3, 0),
    float4(2, 2, 1, 0),
    float4(3, 2, 0, 0),
    float4(5, 0, 2, 1),
    float4(2, 0, 0, 0),
    float4(8, 3, 0, 0),
    float4(0, 2, 2, 1),
    float4(8, 1, 3, 0),
    float4(2, 1, 0, 0),
    float4(5, 2, 2, 0),
    float4(4, 1, 2, 0),
    float4(0, 2, 0, 0),
    float4(4, 0, 2, 0),
    float4(8, 1, 1, 1),
    float4(2, 2, 3, 0),
    float4(7, 3, 0, 0),
    float4(6, 4, 3, 1),
    float4(4, 1, 1, 0),
    float4(2, 0, 3, 0),
    float4(5, 2, 2, 0),
    float4(0, 2, 0, 0)
};
static const float4 H3[48] = {
    float4(0, 2, 3.247, 1),
    float4(2, 3, 3.59, 1),
    float4(1, 3, 3.688, 0),
    float4(0, 4, 3.42, 1),
    float4(1, 3, 3.691, 1),
    float4(3, 4, 3.441, 0),
    float4(2, 5, 3.365, 0),
    float4(0, 3, 3.872, 0),
    float4(2, 5, 3.723, 1),
    float4(0, 2, 3.804, 1),
    float4(2, 3, 3.856, 0),
    float4(0, 4, 3.183, 1),
    float4(0, 4, 3.271, 0),
    float4(2, 3, 3.592, 1),
    float4(2, 2, 3.103, 0),
    float4(2, 4, 3.192, 0),
    float4(0, 2, 3.116, 0),
    float4(0, 4, 3.856, 0),
    float4(0, 2, 3.41, 0),
    float4(3, 5, 3.223, 0),
    float4(0, 4, 3.19, 0),
    float4(1, 5, 3.656, 0),
    float4(3, 5, 3.52, 0),
    float4(2, 3, 3.132, 1),
    float4(1, 2, 3.552, 0),
    float4(2, 2, 3.89, 1),
    float4(5, 4, 3.3, 0),
    float4(0, 2, 3.234, 1),
    float4(2, 3, 3.325, 0),
    float4(1, 3, 3.303, 0),
    float4(0, 3, 3.468, 0),
    float4(0, 5, 3.255, 1),
    float4(6, 3, 2.6, 0),
    float4(1, 4, 3.689, 0),
    float4(2, 3, 3.53, 0),
    float4(0, 3, 3.748, 0),
    float4(0, 3, 3.884, 0),
    float4(0, 4, 3.516, 1),
    float4(0, 2, 3.857, 0),
    float4(1, 2, 3.516, 0),
    float4(2, 3, 3.611, 0),
    float4(3, 4, 3.195, 1),
    float4(5, 4, 3.3, 0),
    float4(0, 3, 3.429, 0),
    float4(0, 2, 3.689, 0),
    float4(0, 4, 3.655, 0),
    float4(3, 4, 3.86, 1),
    float4(1, 2, 3.551, 1)
};
// The trees: (x, kind: 0 bougainvillea, 1 green, 2 the square's big banyan, size, seed).
static const float4 TR[10] = {
    float4(-299, 2, 1, 0.859),
    float4(-120, 0, 0.85, 0.978),
    float4(178, 1, 0.8, 0.675),
    float4(457, 2, 1, 0.897),
    float4(706, 0, 1, 0.182),
    float4(1046, 1, 0.85, 0.353),
    float4(1498, 0, 0.9, 0.136),
    float4(1934, 1, 0.9, 0.004),
    float4(2120, 0, 0.95, 0.829),
    float4(2520, 1, 0.85, 0.716)
};
static const float4 WALLC[9] = {
    float4(0.863, 0.643, 0.255, 0),
    float4(0.788, 0.549, 0.188, 0),
    float4(0.894, 0.706, 0.314, 0),
    float4(0.91, 0.839, 0.675, 0),
    float4(0.824, 0.612, 0.227, 0),
    float4(0.737, 0.557, 0.298, 0),
    float4(0.663, 0.761, 0.722, 0),
    float4(0.706, 0.286, 0.18, 0),
    float4(0.847, 0.69, 0.439, 0)
};
static const float4 SHUTC[5] = {
    float4(0.29, 0.18, 0.11, 0),
    float4(0.243, 0.478, 0.471, 0),
    float4(0.302, 0.455, 0.282, 0),
    float4(0.431, 0.196, 0.125, 0),
    float4(0.227, 0.392, 0.533, 0)
};
static const float4 LANC[6] = {
    float4(0.878, 0.251, 0.18, 0),
    float4(0.949, 0.702, 0.239, 0),
    float4(0.247, 0.627, 0.416, 0),
    float4(0.212, 0.471, 0.706, 0),
    float4(0.91, 0.376, 0.604, 0),
    float4(0.941, 0.478, 0.165, 0)
};
#define AW 1768.75
#define SU 3.125
#define PROBE float2(885.16, 52.34)
// The people's cells: (x of frame 0, cell width, anchor x in the cell, ground y in the sheet); frames side by side.
#define NK 9
static const float4 SK[9] = {
    float4(3.125, 31.25, 13.125, 48),
    float4(256.25, 50, 25, 48),
    float4(659.375, 31.25, 13.125, 48),
    float4(912.5, 31.25, 13.125, 48),
    float4(1165.625, 28.125, 11.812, 48),
    float4(3.125, 53.125, 22.312, 98),
    float4(431.25, 53.125, 22.312, 98),
    float4(859.375, 68.75, 28.875, 98),
    float4(1412.5, 43.75, 18.375, 98)
};
// Per kind: (stride a walk or pedal cycle in design px, height in design px, light x, light y; 0 0 no light).
static const float4 SK2[9] = {
    float4(8.4, 13.4, 0, 0),
    float4(7.6, 13.4, 0, 0),
    float4(8.8, 13.4, 0, 0),
    float4(7.2, 13.2, 0, 0),
    float4(6.4, 10, 2.898, 7.79),
    float4(15.4, 13.2, 0, 0),
    float4(15.4, 12.6, 0, 0),
    float4(14.4, 12.4, 0, 0),
    float4(12.3, 10.6, 0, 0)
};

#define PI 3.14159265
#define HX(c) (float3(((c) >> 16) & 255, ((c) >> 8) & 255, (c) & 255) / 255.0)
#define YH 31.0            // design y of the houses' foot (the street's far edge)
#define YK 17.5            // the street's near edge (the embankment's kerb)
#define YW 14.0            // the waterline at the embankment
#define BOATY 5.0          // the boat's waterline
#define BS 1.25            // the boat's scale (its own units are 27 a half length)

// The street's lanes, far to near: (feet y, direction, speed, spacing); walkers in the two far ones, riders near.
// The fifth is the kids' race (its speed set from the view).
static const float4 LANES[5] = {
    float4(29.0, -1.0, 8.6, 92.0), float4(26.1, 1.0, 9.4, 104.0), float4(22.7, -1.0, 18.5, 168.0),
    float4(19.7, 1.0, 20.5, 186.0), float4(18.9, 1.0, 100.0, 13.0)
};

static float g_t, g_h, g_beat, g_level, g_play, g_beatR;
static float g_sp[8];
static float4 g_wt;
static float g_wn;
static float3 g_skyT, g_skyL, g_amb, g_key, g_warm, g_waterC, g_waterSky, g_fog;
static float g_lamp, g_lampK, g_sunEl, g_sunX, g_mist, g_rain, g_wet;
static bool g_sheet;
static float g_half, g_vl, g_vr, g_k;
static int g_ev;
static float g_evT, g_evX;
static float g_boatX, g_boatS, g_rowPh, g_rowAmt;

// ---------------------------------------------------------------- basics

float hash11(float p) { p = frac(p * 0.1031); p *= p + 33.33; p *= p + p; return frac(p); }
float hash12(float2 p) { float3 q = frac(p.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return frac((q.x + q.y) * q.z); }
float vnoise(float2 p)
{
    float2 i = floor(p), f = frac(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    float a = hash12(i), b = hash12(i + float2(1.0, 0.0)), c = hash12(i + float2(0.0, 1.0)), d = hash12(i + 1.0);
    return lerp(lerp(a, b, u.x), lerp(c, d, u.x), u.y);
}
float vnoise1(float x) { float i = floor(x), f = frac(x); return lerp(hash11(i), hash11(i + 1.0), f * f * (3.0 - 2.0 * f)); }
float fill(float d, float w) { return saturate(0.5 - d / w); }
float sdBox(float2 p, float2 b) { float2 d = abs(p) - b; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0); }
float sdSeg(float2 p, float2 a, float2 b) { float2 pa = p - a, ba = b - a; float h = saturate(dot(pa, ba) / max(dot(ba, ba), 1e-6)); return length(pa - ba * h); }
float sdCaps(float2 p, float2 a, float2 b, float r) { return sdSeg(p, a, b) - r; }
// A trapezoid: bottom y0 from xl0 to xr0, top y1 from xl1 to xr1.
float sdTrap(float2 q, float y0, float y1, float xl0, float xr0, float xl1, float xr1)
{
    float t = saturate((q.y - y0) / (y1 - y0));
    float sl = (xl1 - xl0) / (y1 - y0), sr = (xr1 - xr0) / (y1 - y0);
    float dl = (lerp(xl0, xl1, t) - q.x) / sqrt(1.0 + sl * sl);
    float dr = (q.x - lerp(xr0, xr1, t)) / sqrt(1.0 + sr * sr);
    return max(max(dl, dr), max(y0 - q.y, q.y - y1));
}
// An isosceles triangle, apex up: base at y0 with half width b, apex at ya.
float sdTri(float2 q, float y0, float ya, float b) { float s = (ya - y0) / b; return max(y0 - q.y, (abs(q.x) * s + q.y - ya) / sqrt(1.0 + s * s)); }
float lum(float3 c) { return dot(c, float3(0.299, 0.587, 0.114)); }
float4 over(float4 top, float4 under) { return top + under * (1.0 - top.a); }
float4 pm(float3 c, float a) { return float4(c * a, a); }
float glowK(float d, float r) { return exp(-max(d, 0.0) / r); }
float2 rot2(float2 p, float a) { float c = cos(a), s = sin(a); return float2(c * p.x + s * p.y, -s * p.x + c * p.y); }
float band(float x) { int i = (int)clamp(x * 8.0, 0.0, 7.0); return g_sp[i]; }
// A lantern's silk, mostly warm as in Hoi An (and the mockup): red, yellow, orange, then green, pink, a few blue.
float3 lanCol(float h)
{
    int i = h < 0.3 ? 0 : (h < 0.52 ? 1 : (h < 0.7 ? 5 : (h < 0.81 ? 2 : (h < 0.9 ? 4 : 3))));
    return LANC[i].rgb;
}

// ---------------------------------------------------------------- the real day

float hourNow()
{
    if (HOUR_TEST >= 0.0) return HOUR_TEST;
#ifdef MUSICBAR_DAYTIME
    return daytime();
#else
    return 18.6;                       // older apps and tools: the blue hour of the mockup
#endif
}

float3 look(float3 night, float3 dawn, float3 day, float3 gold, float3 dusk)
{
    return night * g_wn + dawn * g_wt.x + day * g_wt.y + gold * g_wt.z + dusk * g_wt.w;
}
float lookf(float night, float dawn, float day, float gold, float dusk)
{
    return night * g_wn + dawn * g_wt.x + day * g_wt.y + gold * g_wt.z + dusk * g_wt.w;
}

// Five looks blended through the day (each change takes about an hour, so every minute between is also a look):
// dawn peaks at 6:00, day 7:20 to 15:30, golden hour at 17:00, the blue hour at 18:40, night from 19:50 to 4:50.
void dayLook(float h)
{
    float dawn = smoothstep(4.9, 6.0, h) * (1.0 - smoothstep(6.0, 7.4, h));
    float day = smoothstep(6.0, 7.4, h) * (1.0 - smoothstep(15.5, 16.9, h));
    float gold = smoothstep(15.5, 16.9, h) * (1.0 - smoothstep(17.1, 18.5, h));
    float dusk = smoothstep(17.1, 18.5, h) * (1.0 - smoothstep(18.8, 19.9, h));
    g_wt = float4(dawn, day, gold, dusk);
    g_wn = saturate(1.0 - dawn - day - gold - dusk);
    g_skyT = look(HX(0x0C1832), HX(0x8C90BC), HX(0x5E9ED8), HX(0x7EA0C6), HX(0x587EA4));
    g_skyL = look(HX(0x1E2E4E), HX(0xF0BCA2), HX(0xC6E0F2), HX(0xFFC892), HX(0x98B0C8));
    g_amb = look(float3(0.14, 0.18, 0.30), float3(0.68, 0.62, 0.74), float3(0.60, 0.64, 0.72), float3(0.50, 0.44, 0.48), float3(0.30, 0.35, 0.48));
    g_key = look(float3(0.02, 0.03, 0.05), float3(0.52, 0.36, 0.26), float3(0.64, 0.58, 0.48), float3(0.98, 0.54, 0.22), float3(0.0, 0.0, 0.0));
    g_waterC = look(HX(0x07131D), HX(0x56648A), HX(0x24525C), HX(0x2E4C60), HX(0x163048));
    g_waterSky = look(HX(0x15284A), HX(0xD4ACA8), HX(0x7EAABC), HX(0xD8A880), HX(0x4A6C8C));
    g_fog = look(HX(0x1A2844), HX(0xC4B0C4), HX(0xA4BED4), HX(0xE4BC9C), HX(0x6886A6));
    // The lanterns: lit in the evening one by one (17:10 to 18:55), out again at dawn (5:00 to 6:20).
    g_lamp = max(smoothstep(17.1, 18.9, h), 1.0 - smoothstep(5.0, 6.3, h));
    g_lampK = lookf(2.1, 1.3, 1.0, 1.4, 1.8);
    g_warm = float3(1.0, 0.56, 0.2) * lookf(0.9, 0.45, 0.0, 0.4, 0.95);
    g_mist = g_wt.x * 0.9 + g_wt.z * 0.12;
    // The sun: up at 6:10, down at 17:25 (December in Hoi An); from the right in the morning, the left at evening.
    float su = saturate((h - 6.15) / 11.25);
    g_sunEl = sin(PI * su) * step(6.15, h) * step(h, 17.4);
    g_sunX = cos(PI * su);
}

float lanOn(float id)
{
    float th = 0.03 + 0.92 * hash11(id * 7.13 + 2.0);
    return smoothstep(th, th + 0.012, g_lamp);
}
// Windows: lit a little after the lanterns, some go dark late at night (people go to bed), a few early at dawn.
float winOn(float id)
{
    float a = hash11(id * 3.17 + 5.0), b = hash11(id * 1.91 + 8.0);
    float h = g_h;
    float eve = smoothstep(17.4 + 1.4 * a, 17.5 + 1.4 * a, h) * (1.0 - smoothstep(21.5 + 3.0 * b, 21.6 + 3.0 * b, h));
    float late = (b > 0.7) ? step(h, 2.0 + 4.0 * a) : 0.0;
    float early = (a > 0.6) ? smoothstep(4.9 + b, 5.0 + b, h) * (1.0 - smoothstep(6.3, 6.6, h)) : 0.0;
    return saturate(eve + late + early);
}

// Light on a surface: the sky (ambient, with occlusion), the sun on faces that see it, the warm light of the street
// at night.
float3 litC(float3 alb, float sun, float ao, float night)
{
    return alb * (g_amb * ao + g_key * sun + g_warm * night);
}

// ---------------------------------------------------------------- lanterns

// A round silk lantern hanging from a hook: string, brass caps, ribbed silk, tassel. Lit, the silk glows from the
// inside (hot in the middle, saturated at the rim) and throws a halo into the air.
float4 lantern(float2 q, float2 hook, float len, float r, float3 lc, float on, float ang, float w, inout float3 glow)
{
    float2 dir = float2(sin(ang), -cos(ang));
    float2 c = hook + dir * (len + r * 1.05);
    float2 l = rot2(q - c, -ang);
    float4 acc = float4(0, 0, 0, 0);
    float rr = length(q - c);
    if (rr > r * 7.0 + 2.0 && length(q - hook) > len + 2.0) return acc;
    float k = lerp(1.0, g_lampK, on);
    glow += on * k * lc * (0.26 * glowK(rr - r, r * 1.0) + 0.06 * glowK(rr - r, r * 4.0));
    // string
    float ds = sdSeg(q, hook, c - dir * r * 0.9);
    acc = over(pm(float3(0.08, 0.05, 0.04), fill(ds - 0.18, w) * 0.8), acc);
    // tassel
    float dt = sdSeg(l, float2(0.0, -r * 1.05), float2(0.0, -r * 1.05 - r * 0.8));
    float3 tc = lerp(lc * 0.6, lc * k * 0.8, on);
    acc = over(pm(tc, fill(dt - 0.22, w)), acc);
    // the silk body, a little taller than wide
    float2 e = l / float2(r, r * 1.06);
    float d = (length(e) - 1.0) * r;
    float body = fill(d, w);
    float m = saturate(1.0 - dot(e, e));
    float rib = 0.5 + 0.5 * cos(e.x * 9.0);
    float ribK = saturate(r / max(w, 1e-3) * 0.25 - 0.6);
    float3 silk = litC(lc, 0.6 + 0.4 * e.y, 0.85 + 0.15 * e.y, 0.0) * (0.55 + 0.45 * sqrt(m)) * (1.0 - 0.12 * rib * ribK);
    float3 emis = lc * (0.55 + 0.75 * m) * k + (lc * 0.5 + 0.5) * (m * m * m * m) * 0.35 * k;
    emis *= 1.0 - 0.1 * rib * ribK;
    acc = over(pm(lerp(silk, emis, on), body), acc);
    // caps
    float dc = min(sdBox(l - float2(0.0, r * 1.0), float2(r * 0.42, r * 0.13)), sdBox(l + float2(0.0, r * 1.0), float2(r * 0.36, r * 0.12)));
    float3 brass = litC(float3(0.55, 0.38, 0.16), 0.8, 1.0, 0.3) + on * lc * 0.25;
    acc = over(pm(brass, fill(dc, w)), acc);
    return acc;
}

// ---------------------------------------------------------------- the riverside row

int houseAt(float x)
{
    int lo = 0, hi = NH - 1;
    [unroll] for (int s = 0; s < 7; s++)
    {
        int mid = (lo + hi + 1) >> 1;
        if (H0[mid].x <= x) lo = mid; else hi = mid - 1;
    }
    return lo;
}

float3 roofAlb(float seed, float2 q)
{
    float3 a = lerp(HX(0x3C2C24), HX(0x4A3E36), hash11(seed * 13.0));
    float lich = smoothstep(0.62, 0.82, vnoise(q * 0.28 + seed * 30.0));
    a = lerp(a, HX(0x5C5A48), lich * 0.45);
    a *= 0.85 + 0.25 * vnoise(q * float2(0.5, 0.9) + seed * 11.0);
    return a;
}

// A tiled roof seen a little from above: the front slope as a trapezoid, courses of tiles, mortar-white trims down the
// hips (the mockup's pale edges), a ridge, a dark eave line. ex: an upturned eave at the ends (assembly hall, bridge).
float4 roof(float2 q, float w, float y0, float y1, float xl, float xr, float inset, float seed, float up)
{
    float4 acc = float4(0, 0, 0, 0);
    if (q.y < y0 - 1.0 || q.y > y1 + 3.0 || q.x < xl - 2.0 || q.x > xr + 2.0) return acc;
    float2 qq = q;
    // upturned eaves: the bottom edge curls up near the ends
    float endD = min(q.x - xl, xr - q.x);
    float curl = up * (1.0 - smoothstep(0.0, (xr - xl) * 0.22, endD));
    float yb = y0 + curl * curl * 3.2;
    float d = sdTrap(float2(q.x, q.y), y0, y1, xl, xr, xl + inset, xr - inset);
    d = max(d, yb - q.y);
    float a = fill(d, w);
    if (a <= 0.0) return acc;
    float3 alb = roofAlb(seed, q);
    // courses: a shadow under each row of tiles
    float c = frac((q.y - yb) / 2.1);
    float course = 0.74 + 0.26 * smoothstep(0.0, 0.4, c);
    float ck = saturate(2.2 / max(w, 1e-3) - 0.8);
    alb *= lerp(0.88, course, ck);
    // tile channels, only where they are big enough to see
    float ch = 0.5 + 0.5 * cos(6.2832 * q.x / 1.7);
    alb *= 1.0 - 0.14 * ch * saturate(1.7 / max(w, 1e-3) - 1.0);
    // the slope faces the sky and the sun
    float sun = saturate(0.25 + g_sunEl * 1.2);
    float3 col = litC(alb, sun, 1.05, 0.12 * (1.0 - saturate((q.y - y0) / 8.0)));
    // pale trims along the hips and a ridge cap
    float t = saturate((q.y - y0) / (y1 - y0));
    float sl = inset / (y1 - y0);
    float dl = (q.x - (xl + inset * t)) / sqrt(1.0 + sl * sl);
    float dr = ((xr - inset * t) - q.x) / sqrt(1.0 + sl * sl);
    float trim = 1.0 - smoothstep(0.55, 0.55 + w, min(dl, dr));
    float ridge = smoothstep(y1 - 1.5 - w * 0.5, y1 - 1.5, q.y);
    float3 mortar = litC(HX(0xA8A090), saturate(0.4 + g_sunEl), 1.1, 0.1);
    col = lerp(col, mortar * 0.92, saturate(trim * 0.85 + ridge * 0.75));
    // the eave: a lit row of tile ends over a dark line
    float eave = 1.0 - smoothstep(yb + 0.6, yb + 0.6 + w, q.y);
    col = lerp(col, col * 0.45, eave);
    float ends = smoothstep(yb + 0.6, yb + 0.9, q.y) * (1.0 - smoothstep(yb + 1.3, yb + 1.3 + w, q.y));
    col += ends * 0.07 * (g_amb + g_key);
    // ridge end ornaments (small upturned tips)
    float2 tl = q - float2(xl + inset, y1), tr = q - float2(xr - inset, y1);
    float tip = min(sdTri(float2(tl.x + 0.3, tl.y), -0.3, 1.6, 0.9), sdTri(float2(tr.x - 0.3, tr.y), -0.3, 1.6, 0.9));
    float at = fill(tip, w);
    float3 tipC = mortar * 0.8;
    acc = pm(col, a);
    acc = over(pm(tipC, at), acc);
    return acc;
}

// The night light on a house front: a warm wash from the street, strongest low down, and its lanterns.
float frontNight(float2 q, float g, float Wd, float n, float seed, float lr)
{
    float L = (0.5 - 0.24 * g_wn) + (0.3 - 0.08 * g_wn) * exp(-max(q.y - 2.0, 0.0) / 12.0);
    if (n > 0.5)
    {
        float j = clamp(floor(q.x / Wd * n), 0.0, n - 1.0);
        [loop] for (int k = -1; k <= 1; k++)
        {
            float jj = j + k;
            if (jj < 0.0 || jj > n - 1.0) continue;
            float2 c = float2(Wd * (jj + 0.5) / n, g - 2.0 - lr * 1.6);
            float id = seed * 97.0 + jj;
            float on = lanOn(id);

            L += on * 0.75 * exp(-length((q - c) * float2(1.0, 1.3)) / 6.5);
        }
    }
    return L;
}

// A window of the upper floor: a pale plaster surround, a dark wooden frame, and either shutters closed or open
// (leaves folded back, dark inside by day, warm when someone is home at night).
float4 window(float2 q, float2 c, float2 hs, float w, float id, int sh, float nightL, float sunF)
{
    float4 acc = float4(0, 0, 0, 0);
    float2 wq = q - c;
    float open = step(0.45, hash11(id * 1.7));
    float leaf = hs.x * 0.62;
    if (abs(wq.x) > hs.x + 1.6 + leaf * open + 1.0 || abs(wq.y) > hs.y + 2.0) return acc;
    float3 shut = SHUTC[sh].rgb;
    // surround and sill
    float dS = sdBox(wq - float2(0.0, -0.3), hs + float2(1.3, 1.6));
    float3 pale = litC(HX(0xE2CC9A), sunF, 0.95, nightL);
    acc = over(pm(pale, fill(dS, w) * 0.55), acc);
    float dSill = sdBox(wq - float2(0.0, -hs.y - 1.2), float2(hs.x + 1.6, 0.45));
    acc = over(pm(pale * 1.05, fill(dSill, w)), acc);
    // folded-back leaves of an open window
    if (open > 0.5)
    {
        float dL = sdBox(float2(abs(wq.x) - (hs.x + 0.9 + leaf * 0.5), wq.y), float2(leaf * 0.5, hs.y));
        float3 lcol = litC(shut, sunF * 0.8, 0.85, nightL * 0.5);
        float sl = 0.82 + 0.18 * step(0.5, frac(wq.y / 1.25)) * saturate(1.2 / max(w, 1e-3) - 0.6);
        acc = over(pm(lcol * sl, fill(dL, w)), acc);
    }
    // frame
    float dF = sdBox(wq, hs + 0.75);
    acc = over(pm(litC(HX(0x3A2416), sunF * 0.6, 0.8, 0.2), fill(dF, w)), acc);
    float dO = sdBox(wq, hs);
    float ao = fill(dO, w);
    float3 inside;
    if (open > 0.5)
    {
        float on = winOn(id);
        float3 dark = litC(HX(0x2A1A10), 0.15, 0.5, 0.0) * (0.7 + 0.3 * smoothstep(-hs.y, hs.y, wq.y));
        float3 warm = float3(1.0, 0.62, 0.28) * (1.25 + 0.35 * vnoise(wq * 0.6 + id)) * lerp(1.0, 0.75, smoothstep(0.0, hs.y, -wq.y));
        inside = lerp(dark, warm, on);
        // a curtain on one side, mullions
        float cur = 1.0 - smoothstep(0.0, 0.2, (wq.x * (hash11(id) > 0.5 ? 1.0 : -1.0)) / hs.x + 0.35);
        inside = lerp(inside, inside * float3(0.9, 0.55, 0.45) + 0.03, cur * 0.6);
        float mull = min(abs(wq.x), abs(wq.y - hs.y * 0.25));
        inside = lerp(inside, HX(0x24160C), (1.0 - smoothstep(0.25, 0.25 + w, mull)) * 0.85);
    }
    else
    {
        float sl = 0.8 + 0.2 * smoothstep(0.0, 0.5, frac(wq.y / 1.25)) * saturate(1.2 / max(w, 1e-3) - 0.6);
        inside = litC(shut, sunF * 0.75, 0.85, nightL * 0.5) * sl;
        inside *= 1.0 - 0.5 * (1.0 - smoothstep(0.15, 0.15 + w, abs(wq.x)));
        // a crack of light at night through closed shutters
        inside += float3(1.0, 0.6, 0.25) * winOn(id + 9.0) * 0.6 * (1.0 - smoothstep(0.1, 0.1 + w, abs(wq.x)));
    }
    acc = over(pm(inside, ao), acc);
    return acc;
}

// The ground floor's shopfront: pillars, a lintel, and between them an open shop (goods on shelves, warm at night),
// closed plank doors, a cafe, or a lantern shop hung with a crowd of small lanterns.
float4 shopfront(float2 q, float w, float Wd, float top, int kind, float seed, float nightL, float sunF, float shade, inout float3 glow)
{
    float4 acc = float4(0, 0, 0, 0);
    float nb = clamp(floor(Wd / 24.0 + 0.5), 2.0, 4.0);
    float bay = Wd / nb;
    float bi = clamp(floor(q.x / bay), 0.0, nb - 1.0);
    float bx = q.x - bay * (bi + 0.5);
    float lit = winOn(seed * 53.0 + bi);
    float hOpen = top - 2.2;
    float2 oq = float2(bx, q.y - (1.2 + hOpen) * 0.5);
    float2 ohs = float2(bay * 0.5 - 1.6, (hOpen - 1.2) * 0.5);
    float dO = sdBox(oq, ohs);
    float ao = fill(dO, w);
    float nightAmt = nightL;
    float3 inside;
    int k = kind;
    if (k == 2 && bi == nb - 1.0) k = 0;
    if (k == 0 || k == 2)
    {
        // an open shop: a dark room, a lamp hanging inside throwing a pool of warm light on the back wall, two
        // shelves of goods (jars, bolts of silk) catching it, a counter in front
        // by day the room is lit by the street (a dim warm brown, brighter toward the front)
        float3 dark = litC(HX(0x5A3A22), 0.18 * sunF, 0.55, 0.0) * (0.65 + 0.35 * (1.0 - smoothstep(1.0, hOpen, q.y)));
        float on = max(lit, g_lamp * 0.25);
        float2 lc0 = float2(bay * 0.12 * (hash11(seed * 3.0 + bi) - 0.5), top - 4.5);
        float pool = exp(-length((float2(bx, q.y) - lc0) / float2(bay * 0.33, 5.5)));
        float3 warm = float3(0.95, 0.5, 0.18);
        inside = dark + warm * on * (0.12 + 0.75 * pool);
        float sy = frac((q.y - 3.0) / 4.0);
        float shelfRow = step(3.0, q.y) * step(q.y, hOpen - 1.5);
        float shelf = (1.0 - smoothstep(0.08, 0.2, sy)) * shelfRow;
        float2 cell = floor(float2(bx / 1.3, (q.y - 3.0) / 4.0));
        float hg = hash12(cell + seed * 9.0);
        float item = step(0.3, sy) * step(sy, 0.3 + 0.55 * hash12(cell + 2.0)) * step(0.35, hg) * shelfRow;
        float3 goods = lerp(HX(0xB08850), lanCol(hg), step(0.62, hg) * 0.7);
        float gk = saturate(1.6 / max(w, 1e-3) - 0.5);
        inside = lerp(inside, goods * (0.08 + 0.9 * on * (0.25 + pool)), item * gk * 0.85);
        inside = lerp(inside, HX(0x6A4428) * (0.1 + on * (0.3 + pool)), shelf * gk);
        // the counter
        float ctr = step(q.y, 4.2) * step(1.2, q.y);
        inside = lerp(inside, HX(0x4A2C18) * (g_amb * 0.6 + on * 0.35), ctr * 0.9);

    }
    else if (k == 1)
    {
        // plank doors
        float3 wood = lerp(HX(0x5A3A24), SHUTC[(int)(hash11(seed * 7.0) * 4.999)].rgb, 0.4);
        float plank = smoothstep(0.0, 0.18, abs(frac(bx / 2.3) - 0.5) - 0.38);
        inside = litC(wood, sunF * 0.5 * (1.0 - shade), 0.7, nightAmt * 0.5) * (0.85 + 0.15 * vnoise(float2(bx * 2.0, q.y * 0.2) + seed));
        inside *= lerp(1.0, 0.6, (1.0 - plank) * saturate(1.5 / max(w, 1e-3) - 0.5));
        inside += float3(1.0, 0.6, 0.25) * lit * 0.5 * (1.0 - plank) * saturate(1.5 / max(w, 1e-3) - 0.5);
    }
    else
    {
        // a lantern shop: rows of small lanterns hanging in the doorway and inside, every colour
        // three strings of small lanterns hung across the doorway, a deep room behind them
        float3 dark = litC(HX(0x4A2E1A), 0.15 * sunF, 0.5, 0.0) * (0.6 + 0.4 * (1.0 - smoothstep(1.0, hOpen, q.y)));
        float on = max(lit, g_lamp);
        inside = dark + float3(0.9, 0.48, 0.18) * on * 0.25;
        float ry = (hOpen - 1.0 - q.y) / 4.2;
        float ri = floor(ry);
        float rf = (frac(ry) - 0.42) * 4.2;
        float off = (ri - 1.0) * 1.4;
        float cxl = frac((bx + off) / 3.0) * 3.0 - 1.5;
        float li = floor((bx + off) / 3.0);
        float hl = hash12(float2(li, ri) + seed * 17.0);
        float3 lc = lanCol(hl);
        float dl = length(float2(cxl, rf) / float2(1.15, 1.3)) - 1.0;
        float la = fill(dl, w) * step(0.0, ri) * step(ri, 2.0) * step(0.12, hl);
        float strg = (1.0 - smoothstep(0.1, 0.1 + w, abs(frac(ry) * 4.2 - 0.2))) * step(0.0, ri) * step(ri, 2.0);
        inside = lerp(inside, HX(0x2A1A10), strg * 0.6);
        float m = saturate(1.0 - dot(float2(cxl, rf) / 1.2, float2(cxl, rf) / 1.2));
        float3 lcol = lerp(litC(lc, 0.35, 0.8, 0.0) * (0.6 + 0.4 * m), lc * (0.6 + 0.6 * m) * 1.2, on);
        inside = lerp(inside, lcol, la);
        glow += on * lc * la * 0.06;
    }
    acc = over(pm(inside * lerp(1.0, 0.8, shade * (1.0 - g_lamp)), ao), acc);
    // pillars and the lintel
    float px = abs(frac(q.x / bay + 0.5) - 0.5) * bay;
    float dP = px - 0.95;
    dP = max(dP, -q.y);
    float dLin = abs(q.y - (top - 1.0)) - 1.0;
    float pil = max(fill(dP, w) * step(q.y, top), fill(dLin, w) * step(-0.5, q.x) * step(q.x, Wd + 0.5));
    float3 wood = litC(HX(0x4E2A1A), sunF * 0.7 * (1.0 - shade), 0.75, nightAmt * 0.7);
    wood *= 0.85 + 0.25 * (1.0 - smoothstep(-0.4, 0.95, px));
    acc = over(pm(wood, pil), acc);
    return acc;
}

// A sign board between the floors: dark lacquer, a gold border and gold strokes.
float4 signboard(float2 q, float2 c, float hw, float w, float seed)
{
    float2 s = q - c;
    float d = sdBox(s, float2(hw, 1.35));
    if (d > 1.5) return float4(0, 0, 0, 0);
    float3 lac = litC(HX(0x2A1410), 0.4, 0.8, 0.2);
    float3 gold = litC(HX(0xD8A848), 0.8, 1.0, 0.5) + float3(0.3, 0.18, 0.05) * g_lamp;
    float border = 1.0 - smoothstep(-0.35, -0.35 + w, d);
    float gi = floor((s.x + hw) / 2.6);
    float gx = frac((s.x + hw) / 2.6) * 2.6 - 1.3;
    float stroke = step(abs(gx), 0.75) * step(abs(s.y), 0.75) * step(0.3, hash11(gi + seed * 19.0)) * step(abs(s.x), hw - 1.0);
    float3 c0 = lerp(lac, gold, saturate(border * 0.0 + stroke * 0.85 * saturate(1.4 / max(w, 1e-3) - 0.3)));
    c0 = lerp(c0, gold * 0.8, saturate(1.0 - smoothstep(0.0, w, abs(d + 0.25)) ));
    return pm(c0, fill(d, w));
}

// One shophouse. p: the design point; xoff: the town's repeat offset. Its lanterns are drawn here too.
float4 house(int i, float xoff, float2 p, float w, float wr, inout float3 glow)
{
    float4 A = H0[i], Bq = H1[i], C = H2[i], D = H3[i];
    float2 q = float2(p.x - (A.x + xoff), p.y - YH);
    float Wd = A.y, g = A.z, u = A.w;
    float He = g + u;
    float rh = Bq.x, ov = Bq.z, seed = Bq.w;
    int rt = (int)(Bq.y + 0.5);
    float top = He + rh;
    float4 acc = float4(0, 0, 0, 0);
    if (q.y > top + 4.0 || q.x < -ov - 3.0 || q.x > Wd + ov + 3.0 || q.y < -1.0) return acc;
    bool two = u > 0.5;
    float sunF = smoothstep(0.0, 0.2, g_sunEl) * (0.75 + 0.25 * g_sunEl);
    // shadow depths under the roof eave and the awning (high sun: deep shadow; low sun: light reaches in)
    float sd = 0.4 + 2.2 * g_sunEl;
    float n = D.y, lr = D.z;
    float nightL = frontNight(q, g, Wd, n, seed, lr);
    // up to two roofs a building: (y0, y1, x left, x right) and (inset, seed, upturn, on)
    float4 R0 = float4(0, 1, 0, 1), Q0 = float4(0, 0, 0, 0), R1 = float4(0, 1, 0, 1), Q1 = float4(0, 0, 0, 0);
    float wy0 = 0.0, wy1 = 1.0;

    if (rt == 2)
    {
        // ---- the Chinese assembly hall: red ochre walls, a gate of three doors, a two-tier roof with upturned ends
        float3 wa = WALLC[(int)C.x].rgb * (0.86 + 0.18 * vnoise(q * 0.25 + seed * 40.0));
        float dW = sdBox(q - float2(Wd * 0.5, g * 0.5), float2(Wd * 0.5, g * 0.5));
        float shE = smoothstep(g - ov * sd - 1.0, g - ov * sd * 0.3, q.y);
        acc = pm(litC(wa, sunF * (1.0 - shE), 1.0 - 0.3 * shE, nightL), fill(dW, w));
        // three doors with round tops, the middle one taller; dark red lacquer doors, gold studs
        [loop] for (int k = -1; k <= 1; k++)
        {
            float dx = Wd * 0.5 + k * Wd * 0.3;
            float hw = (k == 0) ? 6.0 : 4.2;
            float hh = (k == 0) ? 13.0 : 10.5;
            float2 dq = q - float2(dx, 0.0);
            float dd = min(sdBox(dq - float2(0.0, hh * 0.5), float2(hw, hh * 0.5)), length(dq - float2(0.0, hh)) - hw);
            float3 door = litC(HX(0x6A1810), sunF * 0.4, 0.6, nightL * 0.7);
            door *= 0.8 + 0.2 * smoothstep(0.0, 0.5, abs(frac(dq.x / 2.0) - 0.5));
            float frameD = abs(dd + 0.5) - 0.5;
            acc = over(pm(door, fill(dd, w)), acc);
            acc = over(pm(litC(HX(0xC89040), 0.6, 0.9, 0.6), fill(frameD, w) * 0.9), acc);
        }
        // a plaque over the middle door
        acc = over(signboard(q, float2(Wd * 0.5, g - 3.2), 7.5, w, seed), acc);
        // pillars at the ends
        float dPl = min(abs(q.x - 1.2), abs(q.x - Wd + 1.2)) - 1.2;
        acc = over(pm(litC(HX(0x8A2418), sunF * 0.7, 0.8, nightL), fill(dPl, w) * step(q.y, g)), acc);
        // the roofs (drawn below): the lower wide one, a frieze, the upper narrower one
        R0 = float4(g - 0.6, g + 8.5, -ov, Wd + ov); Q0 = float4(3.0, seed, 1.0, 1.0);
        R1 = float4(g + 9.0, top, 4.0, Wd - 4.0); Q1 = float4(5.5, seed + 0.3, 1.0, 1.0);
    }
    else if (rt == 3)
    {
        // ---- the covered bridge (seen from the side): stone piers, an arched deck over the canal, red wooden
        // walls with openings, a tiled roof with upturned ends, the little temple roof rising in the middle
        float arc = sin(PI * saturate(q.x / Wd));
        float deck = 10.0 + 2.8 * arc;
        // stone abutments and the arch: the shadow under the deck, the canal's water at the bottom
        float2 aq = (q - float2(Wd * 0.5, -2.0)) / float2(Wd * 0.34, 11.0);
        float inA = length(aq) - 1.0;
        float3 stone = litC(HX(0x9C9282), sunF * 0.85, 0.9, nightL * 0.6) * (0.8 + 0.2 * vnoise(q * float2(0.7, 1.3)));
        float course = step(0.86, frac(q.y / 2.2)) * saturate(1.5 / max(w, 1e-3) - 0.5);
        stone *= 1.0 - 0.22 * course;
        float ring = 1.0 - smoothstep(0.0, 0.12, abs(inA + 0.06));
        stone = lerp(stone, stone * 1.18, ring);
        float3 water = lerp(lerp(g_waterSky, g_waterC, 0.55) * 0.75, HX(0x0E1216), smoothstep(0.5, 6.0, q.y)) + g_warm * nightL * 0.12 * (1.0 - smoothstep(0.0, 5.0, q.y));
        float dBody = max(sdBox(q - float2(Wd * 0.5, deck * 0.5), float2(Wd * 0.5 - 1.0, deck * 0.5 + 0.2)), q.y - deck);
        acc = pm(lerp(stone, water, fill(inA * 7.0, w)), fill(dBody, w));
        wy0 = deck;
        wy1 = deck + 7.8;
        // the temple behind the middle: a pale yellow wall under its own taller roof (first roof), then the gallery
        // on the deck and its long curved roof (second)
        float dTw = sdBox(q - float2(Wd * 0.5, 22.0), float2(10.5, 6.0));
        acc = over(pm(litC(HX(0xD8B060), sunF, 0.85, nightL), fill(dTw, w)), acc);
        R0 = float4(27.5, top + 6.0, Wd * 0.5 - 14.0, Wd * 0.5 + 14.0); Q0 = float4(5.5, seed + 0.4, 1.0, 1.0);
        R1 = float4(wy1 - 0.5, wy1 + 6.5, -ov, Wd + ov); Q1 = float4(1.5, seed, 1.0, 1.0);
        n = 3.0;
        g = wy1 + 0.5;
        lr = 2.5;
    }
    else
    {
        // ---- a shophouse
        float3 wa = WALLC[(int)C.x].rgb;
        float n1 = vnoise(q * 0.21 + seed * 40.0), n2 = vnoise(q * float2(0.8, 0.09) + seed * 17.0);
        float stain = smoothstep(0.58, 0.88, n2) * 0.22;
        wa *= (0.82 + 0.24 * n1) * (1.0 - stain) * (0.84 + 0.16 * smoothstep(0.0, 6.0, q.y));
        float dW = sdBox(q - float2(Wd * 0.5, He * 0.5), float2(Wd * 0.5, He * 0.5));
        // shadow under the roof eave
        float shR = smoothstep(He - ov * sd - 1.2, He - ov * sd * 0.2, q.y);
        float shA = 0.0;
        float aw0 = g - 1.6, aw1 = g + 3.0;
        if (two) shA = smoothstep(aw0 - 3.5 * sd - 1.2, aw0 - 3.5 * sd * 0.2, q.y) * step(q.y, aw0 + 0.1);
        float sh = max(shR, shA);
        float3 wcol = litC(wa, sunF * (1.0 - sh), 1.0 - 0.32 * sh, nightL * (1.0 - 0.25 * sh));
        acc = pm(wcol, fill(dW, w));
        // the shopfront on the ground floor (a single-storey house: under its own eave)
        float sfTop = two ? aw0 : He - 0.8;
        acc = over(shopfront(q, w, Wd, sfTop, (int)(D.x + 0.5), seed, nightL, sunF, max(shA, shR * (two ? 0.0 : 1.0)), glow), acc);
        // a plinth
        float dPl = sdBox(q - float2(Wd * 0.5, 0.55), float2(Wd * 0.5 + 0.3, 0.75));
        acc = over(pm(litC(HX(0x9A8C78), sunF, 0.9, nightL), fill(dPl, w)), acc);
        // the facade's own touches: pale pilasters at the edges, a moulded cornice under the eave, a panel of
        // green ceramic vent tiles between the windows
        float st = hash11(seed * 41.0);
        if (two && q.y > g + 3.0)
        {
            float3 pale = litC(lerp(wa, HX(0xF0DEB0), 0.45), sunF * (1.0 - shR), 1.0 - 0.3 * shR, nightL);
            if (st < 0.4)
            {
                float dPi = min(abs(q.x - 1.3), abs(q.x - Wd + 1.3)) - 1.1;
                acc = over(pm(pale, fill(dPi, w) * step(q.y, He)), acc);
            }
            if (st > 0.3 && st < 0.75)
            {
                float dCo = abs(q.y - (He - 1.6)) - 0.55;
                acc = over(pm(pale * 1.05, fill(dCo, w)), acc);
                acc = over(pm(pale * 0.6, fill(abs(q.y - (He - 2.4)) - 0.22, w) * 0.6), acc);
            }
            if (st > 0.8 && abs(C.z - 2.0) < 0.5)
            {
                float2 vq = q - float2(Wd * 0.5, g + (He - g) * 0.55);
                float dV = sdBox(vq, float2(2.6, 2.4));
                float2 vc = frac(vq / 1.3) - 0.5;
                float tile = 1.0 - smoothstep(0.25, 0.25 + w / 1.3, abs(length(vc) - 0.3));
                float3 cer = litC(HX(0x3E8A6A), sunF, 0.85, nightL) * (0.7 + 0.5 * tile * saturate(1.3 / max(w, 1e-3) - 0.6));
                acc = over(pm(cer, fill(dV, w)), acc);
            }
        }
        if (two)
        {
            // upper floor: windows (or balcony doors), a balcony, maybe a sign
            float nW = C.z;
            bool bal = C.w > 0.5;
            if (nW > 0.5 && q.y > g)
            {
                float kw = clamp(floor(q.x / Wd * nW), 0.0, nW - 1.0);
                float cxw = Wd * (kw + 0.5) / nW;
                float hw = clamp(Wd / nW * 0.5 - 4.4, 2.6, 4.8);
                float yb = bal ? g + 4.0 : g + 5.6, yt = He - 3.4;
                acc = over(window(q, float2(cxw, (yb + yt) * 0.5), float2(hw, (yt - yb) * 0.5), w, seed * 71.0 + kw, (int)C.y, nightL, sunF * (1.0 - shR)), acc);
            }
            if (bal)
            {
                float y0 = g + 3.3, y1 = g + 8.2;
                float dSl = sdBox(q - float2(Wd * 0.5, y0), float2(Wd * 0.5 - 0.6, 0.6));
                float dRl = sdBox(q - float2(Wd * 0.5, y1), float2(Wd * 0.5 - 0.6, 0.45));
                float bars = (1.0 - smoothstep(0.22, 0.22 + w, abs(frac(q.x / 1.6) - 0.5) * 1.6));
                float barK = saturate(1.6 / max(w, 1e-3) - 0.9);
                float inB = step(y0, q.y) * step(q.y, y1) * step(1.0, q.x) * step(q.x, Wd - 1.0);
                float3 wood = litC(HX(0x3E2618), sunF * 0.7, 0.8, nightL * 0.8);
                acc = over(pm(wood, inB * lerp(0.45, bars, barK)), acc);
                acc = over(pm(wood * 1.15, fill(dRl, w)), acc);
                acc = over(pm(litC(HX(0xB8A890), sunF, 0.9, nightL), fill(dSl, w)), acc);
            }
            else if (hash11(seed * 23.0) > 0.45)
            {
                acc = over(signboard(q, float2(Wd * (0.3 + 0.4 * hash11(seed * 5.0)), g + 5.0 - (nW > 0.5 ? 1.4 : 0.0) + 0.6), min(7.0, Wd * 0.16), w, seed), acc);
            }
            // the awning over the ground floor: a short tiled lean-to (first roof)
            R0 = float4(aw0, aw1, -1.6, Wd + 1.6); Q0 = float4(0.0, seed + 0.6, 0.0, 1.0);
        }
        // the main roof (second)
        float inset = (rt == 1) ? rh * 0.95 : rh * 0.42;
        R1 = float4(He - 0.6, top, -ov, Wd + ov); Q1 = float4(inset, seed, 0.0, 1.0);
    }

    // ---- the roofs, with what sits between them (the hall's frieze, the bridge's gallery)
    [loop] for (int r = 0; r < 2; r++)
    {
        if (r == 1)
        {
            if (rt == 2)
            {
                float dFr = sdBox(q - float2(Wd * 0.5, g + 8.9), float2(Wd * 0.5 - 4.5, 1.4));
                acc = over(pm(litC(HX(0x5A2014), 0.4, 0.7, 0.3) + float3(0.1, 0.06, 0.0) * g_lamp, fill(dFr, w)), acc);
            }
            else if (rt == 3)
            {
                // the gallery on the deck: lacquered posts, a balustrade, arched openings (dark, warm after dusk)
                float inW = step(wy0, q.y) * step(q.y, wy1) * step(0.6, q.x) * step(q.x, Wd - 0.6);
                float cxo = (frac(q.x / 6.4) - 0.5) * 6.4;
                float yo0 = wy0 + 3.2, yo1 = wy1 - 1.3;
                float dOp = min(sdBox(float2(cxo, q.y - (yo0 + yo1 - 2.0) * 0.5), float2(2.0, (yo1 - yo0 - 2.0) * 0.5)), length(float2(cxo, q.y - (yo1 - 2.0))) - 2.0);
                float3 red = litC(HX(0x7E2C1C), sunF * 0.8, 0.85, nightL) * (0.85 + 0.15 * smoothstep(wy0, wy1, q.y));
                float3 opening = lerp(litC(HX(0x24160E), 0.0, 0.45, 0.0), float3(1.0, 0.58, 0.25) * 0.85, g_lamp * 0.85);
                float balu = 1.0 - smoothstep(0.18, 0.18 + w, abs(frac(q.x / 1.6) - 0.5) * 1.6);
                float3 wc = lerp(red, opening, fill(dOp, w));
                wc = lerp(wc, red * 0.7, step(q.y, wy0 + 2.6) * balu * saturate(1.6 / max(w, 1e-3) - 0.8));
                wc = lerp(wc, litC(HX(0xB06A3A), sunF, 0.9, nightL), (1.0 - smoothstep(0.4, 0.4 + w, abs(q.y - (wy0 + 2.8)))));
                acc = over(pm(wc, inW), acc);
            }
        }
        float4 RP = r == 0 ? R0 : R1;
        float4 RQ = r == 0 ? Q0 : Q1;
        if (RQ.w > 0.5) acc = over(roof(q, wr, RP.x, RP.y, RP.z, RP.w, RQ.x, RQ.y, RQ.z), acc);
    }
    if (rt == 2)
    {
        // the hall's ridge: a pearl and curled dragons' tails
        float dPe = length(q - float2(Wd * 0.5, top + 1.4)) - 1.3;
        float dCurl = min(length(q - float2(10.1, top + 1.6)) - 1.0, length(q - float2(Wd - 10.1, top + 1.6)) - 1.0);
        acc = over(pm(litC(HX(0xC89848), 0.8, 1.0, 0.4) + float3(0.25, 0.15, 0.04) * g_lamp, max(fill(dPe, w), fill(dCurl, w))), acc);
    }

    // ---- the lanterns under the eave (or the awning), swaying in the breeze
    if (n > 0.5 && q.y < g + 2.0 && q.y > g - 16.0)
    {
        float j = clamp(floor(q.x / Wd * n), 0.0, n - 1.0);
        [loop] for (int k = -1; k <= 1; k++)
        {
            float jj = j + k;
            if (jj < 0.0 || jj > n - 1.0) continue;
            float id = seed * 97.0 + jj;
            float xl = Wd * (jj + 0.5) / n;
            float on = lanOn(id);
            float3 lc = lanCol(hash11(id * 3.3));
            float sw = (0.05 + 0.05 * g_level * g_play) * sin(g_t * (0.9 + 0.3 * hash11(id)) + id) + 0.02 * sin(g_t * 2.3 + id * 1.7);
            float rl = lr * (0.9 + 0.2 * hash11(id * 5.1));
            float br = 1.0 + 0.12 * g_level * g_play;
            float4 lc4 = lantern(q, float2(xl, (rt == 3) ? 17.4 + 2.8 * sin(PI * saturate(xl / Wd)) : (two ? g - 1.6 : g - 1.0)), 1.2 + 1.5 * hash11(id * 2.2), rl, lc, on * br, sw, w, glow);
            acc = over(lc4, acc);
        }
    }
    // ---- a festoon of small lanterns across the upper floor
    if (D.w > 0.5 && two)
    {
        float yf = 33.0;
        float t = saturate(q.x / Wd);
        float ys = yf - 2.6 * 4.0 * t * (1.0 - t);
        if (abs(q.y - ys) < 6.0 && q.x > -0.5 && q.x < Wd + 0.5)
        {
            float dS = abs(q.y - ys) - 0.14;
            acc = over(pm(float3(0.06, 0.04, 0.03), fill(dS, w) * 0.85), acc);
            float nf = max(2.0, floor(Wd / 6.2));
            float jf = clamp(floor(q.x / Wd * nf), 0.0, nf - 1.0);
            float xf = Wd * (jf + 0.5) / nf;
            float tf = xf / Wd;
            float yh = yf - 2.6 * 4.0 * tf * (1.0 - tf);
            float id = seed * 61.0 + jf + 300.0;
            float on = lanOn(id);
            float3 lc = lanCol(hash11(id * 2.7));
            float sp = 1.0 + 0.3 * (band(frac((A.x + xf) / 480.0)) - 0.15) * g_play;
            float sw = 0.06 * sin(g_t * 1.1 + id);
            acc = over(lantern(q, float2(xf, yh), 0.4, 1.9, lc, on * sp, sw, w, glow), acc);
        }
    }
    return acc;
}

// The row at x: the house there and, near its edges, the neighbours' eaves; a taller neighbour goes in front.
float4 houses(float2 p, float w, float wr, float tx, inout float3 glow)
{
    int i = houseAt(tx);
    float shift = p.x - tx;
    float x0 = H0[i].x;
    float xe = H0[i].x + H0[i].y;
    int ir0 = i + 1 >= NH ? 0 : i + 1;
    float xn = (ir0 == 0) ? H0[0].x + TL : H0[ir0].x;
    float hi = H0[i].z + H0[i].w + H1[i].x;
    float4 acc = float4(0, 0, 0, 0);
    [loop] for (int k = 0; k < 3; k++)
    {
        int j = i;
        float off = shift;
        if (k == 1)
        {
            if (tx - x0 >= 7.0) continue;
            j = i - 1;
            if (j < 0) { j = NH - 1; off -= TL; }
        }
        else if (k == 2)
        {
            if (xn - tx >= 7.0 && tx <= xe - 0.5) continue;
            j = ir0;
            if (j == 0) off += TL;
        }
        float4 c = house(j, off, p, w, wr, glow);
        float hh = H0[j].z + H0[j].w + H1[j].x;
        acc = (k == 0 || hh > hi) ? over(c, acc) : over(acc, c);
    }
    return acc;
}

// ---------------------------------------------------------------- trees

// A bougainvillea leaning over a house front (magenta flowers among small leaves), a green tree, the square's big
// banyan with its round seat. s: size.
float4 tree(float2 p, float w, float4 T, inout float3 glow)
{
    float4 acc = float4(0, 0, 0, 0);
    int kind = (int)(T.y + 0.5);
    float s = T.z, seed = T.w;
    float2 q = float2(p.x - T.x, p.y - YH + 0.5);
    float R = (kind == 2 ? 33.0 : (kind == 0 ? 17.5 : 14.0)) * s;
    float H = (kind == 2 ? 36.0 : (kind == 0 ? 29.0 : 35.0)) * s;
    if (abs(q.x) > R * 1.5 + 4.0 || q.y > H + R + 4.0 || q.y < -2.0) return acc;
    float nightL = 0.5 + 0.4 * exp(-max(q.y, 0.0) / 14.0);
    // the trunk: a leaning, forking line
    float lean = (hash11(seed * 7.0) - 0.5) * 6.0 * s;
    float2 a = float2(0.0, 0.0), b = float2(lean, H * 0.55), c1 = float2(lean - 5.0 * s, H * 0.85), c2 = float2(lean + 6.0 * s, H * 0.8);
    float tw = (kind == 2 ? 2.6 : 1.1) * s;
    float dT = min(sdSeg(q, a, b) - tw * (1.0 - 0.3 * saturate(q.y / H)), min(sdSeg(q, b, c1), sdSeg(q, b, c2)) - tw * 0.6);
    float3 bark = litC(HX(0x4A3426), 0.4 + 0.4 * g_sunEl, 0.8, nightL);
    bark *= 0.8 + 0.3 * smoothstep(-tw, tw, q.x - lerp(a.x, b.x, saturate(q.y / b.y)));
    if (kind == 2)
    {
        // the square: a round brick seat around the banyan, and its hanging roots
        float dSeat = sdBox(q - float2(0.0, 1.3), float2(R * 0.55, 1.4));
        float3 brick = litC(HX(0x9A5A3A), g_sunEl, 0.9, nightL);
        acc = over(pm(brick, fill(dSeat, w)), acc);
        float roots = step(0.6, vnoise(float2(q.x * 0.9, 3.0))) * step(H * 0.35, q.y) * step(q.y, H * 0.9) * step(abs(q.x), R * 0.8);
        acc = over(pm(bark * 0.8, roots * saturate(1.2 / max(w, 1e-3) - 0.5) * 0.6), acc);
    }
    acc = over(pm(bark, fill(dT, w)), acc);
    // the crown: clusters around a few centres, ragged edge
    float d = 1e3;
    float hgt = 0.0;
    [loop] for (int k = 0; k < 6; k++)
    {
        float hk = hash11(seed * 31.0 + k * 1.7), hj = hash11(seed * 17.0 + k * 2.9);
        float2 cc = float2(lean + (hk - 0.5) * R * 1.5, H + (hj - 0.35) * R * 0.75);
        float rr = R * (0.45 + 0.25 * hash11(seed * 5.0 + k));
        d = min(d, length((q - cc) * float2(1.0, 1.15)) - rr);
    }
    float edge = vnoise(q * (kind == 2 ? 0.35 : 0.55) + seed * 9.0);
    d += (edge - 0.5) * 3.5;
    float a1 = fill(d, w * 1.2);
    if (a1 > 0.0)
    {
        float2 cq = q - float2(lean, H);
        float top = saturate(0.5 + cq.y / (R * 1.2));
        float leaves = vnoise(q * 0.8 + seed * 3.0);
        float3 green = lerp(HX(0x2E5A22), HX(0x5A8A34), leaves);
        if (kind == 1) green = lerp(HX(0x264E1E), HX(0x4E8030), leaves);
        if (kind == 2) green = lerp(HX(0x203E18), HX(0x46702A), leaves);
        float3 col = litC(green, (0.35 + 0.65 * top) * (0.5 + 0.5 * g_sunEl), 0.55 + 0.45 * top, nightL * 0.8);
        if (kind == 0)
        {
            // flowers: magenta clusters, densest on the outside and the top
            float fl = vnoise(q * 0.65 + seed * 13.0) * 0.6 + vnoise(q * 1.6 + seed * 7.0) * 0.4;
            float fk = smoothstep(0.42, 0.6, fl + 0.12 * top - 0.08 * saturate(-d / 4.0));
            float3 pink = lerp(HX(0xA81E5E), HX(0xE8489A), vnoise(q * 1.3 + 2.0));
            float3 fcol = litC(pink, (0.4 + 0.6 * top) * (0.5 + 0.5 * g_sunEl), 0.65 + 0.35 * top, nightL);
            col = lerp(col, fcol, fk);
        }
        // holes of shade inside the crown and a darker underside
        col *= 0.75 + 0.25 * smoothstep(0.3, 0.6, vnoise(q * 0.45 + seed));
        col *= 0.7 + 0.3 * smoothstep(-R * 0.5, R * 0.3, cq.y);
        acc = over(pm(col, a1), acc);
    }
    return acc;
}

float4 trees(float2 p, float w, float tx, inout float3 glow)
{
    float4 acc = float4(0, 0, 0, 0);
    float shift = p.x - tx;
    [loop] for (int i = 0; i < NT; i++)
    {
        float4 T = TR[i];
        float dx = tx - T.x;
        if (dx > TL * 0.5) T.x += TL;
        if (dx < -TL * 0.5) T.x -= TL;
        if (abs(tx - T.x) > 58.0) continue;
        T.x += shift;
        acc = over(tree(p, w, T, glow), acc);
    }
    return acc;
}

// ---------------------------------------------------------------- the town behind, out of focus

float4 farTown(float2 p, float w, inout float3 glow)
{
    float y = p.y - YH;
    if (y > 100.0 || y < -2.0) return float4(0, 0, 0, 0);
    float wb = max(w, 3.0);
    float cell = 36.0;
    float c0 = floor(p.x / cell);
    float dB = 1e3, dTr = 1e3;
    float eaveAt = 0.0;
    [loop] for (int k = -1; k <= 1; k++)
    {
        float c = c0 + k;
        float h1 = hash11(c * 3.71 + 1.3), h2 = hash11(c * 1.97 + 7.1), h3 = hash11(c * 5.13 + 2.2);
        float xc = (c + 0.5 + (h1 - 0.5) * 0.6) * cell;
        float hw = 13.0 + 10.0 * h2, e = 30.0 + 14.0 * h3, r = e + 11.0 + 8.0 * h1;
        float dWall = sdBox(float2(p.x - xc, y - e * 0.5), float2(hw, e * 0.5));
        float dRf = sdTrap(float2(p.x - xc, y), e - 0.5, r, -hw - 2.0, hw + 2.0, -hw * 0.45, hw * 0.45);
        float db = min(dWall, dRf);
        if (db < dB) { dB = db; eaveAt = e; }
        if (h3 > 0.7)
        {
            float2 tc = float2(xc + (h2 - 0.5) * cell, 50.0 + 16.0 * h1);
            float2 tq = float2(p.x, y) - tc;
            float rr = 9.0 + 5.0 * h2;
            float dt = length(tq * float2(0.8, 1.15)) - rr + (vnoise(float2(p.x, y) * 0.16 + c * 3.0) - 0.5) * 9.0;
            dt = max(dt, -tq.y - rr * 0.9);
            dTr = min(dTr, dt);
        }
        else if (h1 > 0.72)
        {
            // a coconut palm: a thin leaning trunk and a crown of drooping fronds, swaying a little
            float ph = 62.0 + 14.0 * h2;
            float lean = (h3 - 0.5) * 10.0;
            float2 tq = float2(p.x - xc - lean * saturate(y / ph) * saturate(y / ph), y);
            float dPt = max(abs(tq.x) - 0.9 * (1.0 - 0.3 * saturate(y / ph)), max(-y, y - ph));
            float2 top = float2(0.0, ph);
            float dFr = 1e3;
            float sw = 0.06 * sin(g_t * 0.7 + c);
            [loop] for (int f = 0; f < 6; f++)
            {
                float a = -0.15 + f * 0.66 + sw;
                float2 d1 = float2(cos(a), sin(a));
                float2 mid = top + d1 * 5.0 + float2(0.0, 1.2);
                float2 tip = top + d1 * 9.5 - float2(0.0, 3.5 + 2.0 * abs(d1.x));
                dFr = min(dFr, min(sdSeg(tq, top, mid), sdSeg(tq, mid, tip)) - 0.9);
            }
            dTr = min(dTr, min(dPt, dFr));
        }
    }
    float aB = fill(dB, wb), aT = fill(dTr, wb * 1.2);
    float3 wallC = litC(HX(0xA88048), 0.7 * smoothstep(0.0, 0.2, g_sunEl), 0.8, 0.5);
    float3 roofC = litC(HX(0x3E3430), 0.6 * g_sunEl + 0.2, 1.0, 0.1);
    float3 bc = lerp(wallC, roofC, smoothstep(eaveAt - 2.0, eaveAt + 1.5, y));
    float3 tcol = litC(HX(0x2E5028), 0.5 * g_sunEl + 0.15, 0.7, 0.2);
    float fa = lookf(0.5, 0.62, 0.4, 0.45, 0.58);
    float4 acc = pm(lerp(bc, g_fog, fa), aB);
    acc = over(pm(lerp(tcol, g_fog, fa * 0.7), aT), acc);
    // blurred lights in the windows after dusk (the mockup's bokeh)
    float2 bq = float2(p.x / 15.0, y / 11.0);
    float2 bi = floor(bq);
    float hb = hash12(bi + 3.0);
    float2 bc2 = (bi + 0.25 + 0.5 * float2(hash12(bi + 7.0), hash12(bi + 11.0))) * float2(15.0, 11.0);
    float rb = 2.0 + 1.8 * hash12(bi + 5.0);
    float db2 = length(float2(p.x, y) - bc2) - rb;
    float onb = step(0.62, hb) * step(y, 40.0) * smoothstep(0.1 + 0.8 * hash12(bi + 13.0), 0.15 + 0.8 * hash12(bi + 13.0), g_lamp);
    float3 bk = lerp(float3(1.0, 0.7, 0.35), lanCol(hash12(bi + 17.0)), 0.4) * 0.7 * onb;
    float ab = fill(db2, max(w, 2.2)) * acc.a;
    acc.rgb += bk * ab;
    glow += bk * 0.08 * glowK(db2, 4.0) * acc.a;
    // the far roofs and crowns thin out upwards (above the taskbar they melt into the desktop)
    acc *= 1.0 - smoothstep(62.0, 96.0, y);
    return acc;
}

// ---------------------------------------------------------------- the riverside lights (for the paving and the river)

// The warm light the row throws forward at x: each lantern on its own (narrow spread: reflections) or as a wash.
float3 frontLight(float tx, float spread, float shopK)
{
    int i = houseAt(tx);
    float3 L = float3(0, 0, 0);
    [loop] for (int k = -1; k <= 1; k++)
    {
        int j = i + k;
        float xo = 0.0;
        if (j < 0) { j += NH; xo = -TL; }
        else if (j >= NH) { j -= NH; xo = TL; }
        float4 A = H0[j], D = H3[j];
        float x0 = A.x + xo, Wd = A.y, n = D.y;
        float seed = H1[j].w;
        if (n > 0.5)
        {
            float jj = clamp(floor((tx - x0) / Wd * n), 0.0, n - 1.0);
            [loop] for (int m = -1; m <= 1; m++)
            {
                float jm = jj + m;
                if (jm < 0.0 || jm > n - 1.0) continue;
                float xl = x0 + Wd * (jm + 0.5) / n;
                float id = seed * 97.0 + jm;
                float on = lanOn(id);
                float3 lc = lanCol(hash11(id * 3.3));
                L += on * (lc * 0.8 + float3(0.28, 0.18, 0.08)) * exp(-abs(tx - xl) / spread);
            }
        }
        // the open shops' light
        float lit = winOn(seed * 53.0 + floor((tx - x0) / max(Wd / 3.0, 1.0)));
        float shop = (D.x < 0.5 || (D.x > 1.5 && D.x < 3.5) || D.x > 4.5) ? 1.0 : 0.3;
        L += shopK * float3(1.0, 0.58, 0.25) * max(lit, g_lamp * 0.5) * shop * smoothstep(0.0, 3.0, tx - x0) * smoothstep(0.0, 3.0, x0 + Wd - tx);
    }
    return L;
}

// ---------------------------------------------------------------- the sampan (the hero)

// A tiny rower in a conical hat standing at the stern, working a long oar. r: units from her feet (facing +x).
float4 rower(float2 r, float w, float ph, float amt, float3 light, out float2 hand)
{
    float4 acc = float4(0, 0, 0, 0);
    float a = amt * 0.24 * sin(6.2832 * ph);
    float2 hip = float2(0.0, 4.6);
    float2 sh = hip + rot2(float2(0.0, 3.7), a);
    float2 head = hip + rot2(float2(0.15, 5.0), a);
    hand = sh + float2(2.0 + 1.3 * amt * sin(6.2832 * ph), -1.2 + 0.4 * amt * cos(6.2832 * ph));
    if (abs(r.x) > 9.0 || r.y < -1.0 || r.y > 14.0) return acc;
    float3 trou = litC(HX(0x2C2A30), 0.6, 0.8, 0.0) + light * 0.3;
    float3 blouse = litC(HX(0x5A78A8), 0.7, 0.9, 0.0) + light * HX(0x5A78A8);
    float3 skin = litC(HX(0xC8946A), 0.8, 0.9, 0.0) + light * 0.6;
    float3 straw = litC(HX(0xE0CC90), 0.9, 1.0, 0.0) + light * 0.7;
    // legs (one a little forward)
    float dl = min(sdCaps(r, hip + float2(-0.3, 0.0), float2(-0.9, 0.2), 0.62), sdCaps(r, hip + float2(0.3, 0.0), float2(1.0, 0.2), 0.62));
    acc = over(pm(trou, fill(dl, w)), acc);
    // the far arm, behind the body
    float da2 = sdCaps(r, sh + float2(-0.2, -0.2), hand + float2(-0.3, 0.2), 0.42);
    acc = over(pm(blouse * 0.75, fill(da2, w)), acc);
    // torso: a blouse a little wider at the hem
    float dt = sdCaps(r, hip + rot2(float2(0.0, 0.3), a), sh, 0.95);
    float3 bl = blouse * (0.8 + 0.25 * saturate(dot(normalize(r - hip + 1e-3), float2(0.3, 0.9))));
    acc = over(pm(bl, fill(dt, w)), acc);
    // near arm in front
    float da = sdCaps(r, sh + float2(0.2, 0.0), hand, 0.45);
    acc = over(pm(blouse * 1.05, fill(da, w)), acc);
    float dh = length(r - hand) - 0.45;
    acc = over(pm(skin, fill(dh, w)), acc);
    // head and the hat (wide, flat, lit on top, a dark rim underneath)
    float dhd = length(r - head) - 0.85;
    acc = over(pm(skin * 0.9, fill(dhd, w)), acc);
    float2 hq = rot2(r - head - float2(0.0, 0.4), a * 0.6);
    float dHat = sdTri(hq, 0.0, 2.3, 3.1);
    float side = saturate(0.5 + hq.x * 0.25);
    float3 hat = straw * lerp(0.7, 1.08, side) * (0.85 + 0.15 * saturate(1.0 - hq.y / 2.3));
    hat = lerp(hat, hat * 0.55, 1.0 - smoothstep(0.0, 0.35 + w, hq.y));
    acc = over(pm(hat, fill(dHat, w)), acc);
    return acc;
}

// The sampan seen a little from above (its inside shows, as in the mockup): a dark tarred hull with a faded blue
// strake and an eye at the bow, warm planks and thwarts inside, a lantern on a pole near the bow, the rower at the
// stern. b: units from the waterline under the middle, bow toward +x.
float4 boat(float2 b, float w, inout float3 glow, bool refl)
{
    float4 acc = float4(0, 0, 0, 0);
    if (b.x < -42.0 || b.x > 34.0 || b.y < -2.0 || b.y > 24.0) return acc;
    float L = 27.0;
    float u = clamp(b.x / L, -1.3, 1.3);
    float au = abs(u);
    float sheer = 2.4 + (u > 0.0 ? 3.6 : 2.3) * au * au * au;
    float beam = 3.6 * saturate(1.0 - au * au) * saturate(1.0 - au * au);
    float farG = sheer + beam;
    float endB = u > 0.0 ? 1.0 : 0.95;
    float bot = lerp(-0.6 + 2.6 * au * au * au * au, sheer, smoothstep(0.8, 1.0, au / endB));
    // the lantern's light on the boat (and the rower)
    float on = lanOn(777.0);
    float2 lp = float2(L * 0.55 + 0.3, 18.2);
    float3 lcol = HX(0xF2B33D);
    float3 light = on * g_lampK * float3(1.0, 0.66, 0.3) * 0.75 * exp(-length(b - lp) / 9.0);
    // the hull side
    float inLen = endB - au;
    float dSide = max(max(bot - b.y, b.y - sheer), -inLen * L);
    float aS = fill(dSide, w);
    float3 tar = HX(0x2E2018) * (0.8 + 0.3 * smoothstep(bot, sheer + 0.05, b.y));
    float3 strake = HX(0x3A6E8A);
    float stk = smoothstep(sheer - 1.7, sheer - 1.5, b.y) * (1.0 - smoothstep(sheer - 0.9, sheer - 0.7, b.y));
    float3 side = lerp(tar, strake * 0.8, stk * 0.8);
    // planks along the hull, following the sheer: thin seams, a lit edge on each
    float sv = (sheer - b.y) / 1.05;
    float seam = (1.0 - smoothstep(0.0, 0.16 + w, abs(frac(sv) - 0.5) - 0.34)) * step(1.2, sheer - b.y) * saturate(1.2 / max(w, 1e-3) - 0.4);
    side *= 1.0 - 0.35 * seam;
    side *= 0.9 + 0.2 * (1.0 - smoothstep(0.0, 0.5, frac(sv)));
    float3 sideC = litC(side, 0.5 + 0.5 * g_sunEl, 0.8, 0.0) + light * side * 1.5;
    // the eye at the bow
    float2 eq = b - float2(L * 0.8, sheer - 1.3 - 0.5 * au);
    float dEye = length(eq / float2(1.0, 0.6)) - 0.7;
    sideC = lerp(sideC, litC(HX(0xE8E0D0), 0.7, 1.0, 0.0), fill(dEye, w) * 0.9);
    sideC = lerp(sideC, HX(0x101010), fill(length(eq - float2(0.15, 0.0)) - 0.3, w));
    acc = over(pm(sideC, aS), acc);
    // the inside: planks lit from above (and by the lantern), shadow under the near gunwale, thwarts across
    float dIn = max(max(sheer - b.y, b.y - farG), -inLen * L + 0.5);
    float aI = fill(dIn, w);
    if (aI > 0.0)
    {
        float v = saturate((b.y - sheer) / max(beam, 0.1));
        float3 plank = HX(0xA8703C) * (0.85 + 0.15 * step(0.5, frac(v * 3.0)));
        float th = 1.0 - smoothstep(0.5, 0.5 + w, min(min(abs(u + 0.45), abs(u - 0.02)), abs(u - 0.4)) * L);
        plank = lerp(plank, HX(0xA87A48), th * 0.8);
        float3 ic = litC(plank, 0.6 * g_sunEl + 0.25, 0.65 + 0.45 * v, 0.0) + light * plank * 3.0;
        ic *= 0.55 + 0.45 * smoothstep(0.0, 0.5, v);
        acc = over(pm(ic, aI), acc);
    }
    // gunwales: the far one's rail, the near one's lit top edge
    float dFar = max(abs(b.y - farG) - 0.35, -inLen * L);
    float3 rail = litC(HX(0x6A4428), 0.5 + 0.5 * g_sunEl, 0.9, 0.0) + light * 0.6;
    acc = over(pm(rail * 0.85, fill(dFar, w) * step(0.02, beam)), acc);
    float dNear = max(abs(b.y - sheer + 0.15) - 0.32, -inLen * L);
    acc = over(pm(rail * 1.15 + 0.03, fill(dNear, w)), acc);
    // the rower at the stern
    float2 hand;
    float2 feet = float2(-L * 0.64, 2.9);
    float4 rw = rower(b - feet, w, g_rowPh, g_rowAmt, light * 1.2, hand);
    // the oar: from her hands over the stern into the water
    float2 piv = float2(-L * 0.93, 4.2);
    float2 hw = feet + hand;
    float2 tipO = piv + (piv - hw) * 1.35;
    float dO = sdSeg(b, hw, tipO) - 0.32;
    float3 oarC = litC(HX(0x8A6238), 0.7, 0.9, 0.0) + light * 0.4;
    float4 oar = pm(oarC, fill(dO, w) * step(-0.3, b.y));
    acc = over(rw, over(oar, acc));
    // the lantern on its pole
    float dPole = max(abs(b.x - lp.x + 0.3) - 0.28, max(b.y - lp.y, sheer + beam * 0.4 - b.y));
    acc = over(pm(litC(HX(0x3A2818), 0.5, 0.8, 0.0) + light * 0.3, fill(dPole, w)), acc);
    float sw = 0.05 * sin(g_t * 1.3);
    float3 gl = float3(0, 0, 0);
    float4 lan = lantern(b, lp + float2(0.0, 2.6), 0.3, 2.1, lcol, on, sw, w, gl);
    if (!refl) glow += gl;
    acc = over(lan, acc);
    return acc;
}

// ---------------------------------------------------------------- people

float density(float h)
{
    // night few (but kids with lanterns), dawn the vendors, day the most
    float d = lookf(0.3, 0.28, 0.78, 0.72, 0.58);
    return d * (1.0 - 0.25 * smoothstep(22.5, 24.0, h)) * (1.0 - 0.3 * (1.0 - smoothstep(0.0, 4.0, h)));
}

// Walkers: 0 a girl in ao dai and conical hat, 1 a vendor with a shoulder pole, 2 a tourist, 3 a man in a pith helmet,
// 4 a child with a paper lantern. Riders: 5 a girl on a bicycle with flowers, 6 a man on a bicycle, 7 a cyclo with a
// passenger, 8 a kid on a small bicycle.
int walkerKind(float hk, float h)
{
    float night = lookf(1.0, 0.0, 0.0, 0.0, 0.6);
    float dawn = g_wt.x;
    if (hk < 0.22 * night) return 4;
    if (hk < 0.22 * night + 0.35 * dawn) return 1;
    float r = frac(hk * 7.31);
    return r < 0.3 ? 0 : (r < 0.48 ? 1 : (r < 0.78 ? 2 : 3));
}
int riderKind(float hk) { return hk < 0.4 ? 5 : (hk < 0.75 ? 6 : 7); }

// The plain-shape people (no sheet): readable silhouettes, shaded, the same kinds.
float4 plainPerson(int kind, float2 q, float w, float ph, float seed, out float lightK)
{
    float4 acc = float4(0, 0, 0, 0);
    lightK = 0.0;
    float sw = sin(6.2832 * ph);
    float3 skin = litC(HX(0xC8946A), 0.7, 0.9, 0.4);
    float3 dark = litC(HX(0x2A2626), 0.5, 0.8, 0.3);
    float3 straw = litC(HX(0xE2CE92), 0.9, 1.0, 0.4);
    if (kind >= 5)
    {
        // a bicycle (or a cyclo): wheels, frame, the rider pedalling
        bool cyclo = kind == 7;
        float sc = kind == 8 ? 0.8 : 1.0;
        q /= sc;
        float wr = 2.6;
        float2 w1 = float2(-4.6, wr), w2 = float2(4.6, wr);
        if (cyclo) { w1 = float2(-6.5, wr); w2 = float2(3.5, wr); }
        float dW = min(abs(length(q - w1) - wr + 0.3) - 0.35, abs(length(q - w2) - wr + 0.3) - 0.35);
        acc = over(pm(dark * 0.8, fill(dW, w)), acc);
        float3 fc = kind == 5 ? litC(HX(0x2E6E8A), 0.8, 0.9, 0.3) : litC(HX(0x7A2A20), 0.8, 0.9, 0.3);
        float2 crank = float2(cyclo ? -1.5 : -0.5, wr);
        float dF = min(min(sdSeg(q, w1, crank), sdSeg(q, crank, w2 + float2(-0.8, 3.6))), sdSeg(q, w1 + float2(1.2, 3.6), w2 + float2(-0.8, 3.6))) - 0.35;
        acc = over(pm(fc, fill(dF, w)), acc);
        if (cyclo)
        {
            // the passenger's seat in front with a hood, a passenger in a sun hat
            float dSeat = sdBox(q - float2(4.2, 6.2), float2(2.6, 2.0)) - 0.4;
            acc = over(pm(litC(HX(0x8A2A22), 0.8, 0.9, 0.3), fill(dSeat, w)), acc);
            float dHood = sdBox(q - float2(4.4, 9.6), float2(2.2, 1.6)) - 0.5;
            acc = over(pm(litC(HX(0x3A3A36), 0.7, 0.8, 0.3), fill(max(dHood, -(q.x - 4.6)), w)), acc);
            float dP = min(sdCaps(q, float2(4.8, 7.0), float2(4.8, 9.5), 0.95), length(q - float2(5.0, 10.6)) - 0.85);
            acc = over(pm(litC(HX(0xE8E4D8), 0.8, 0.9, 0.3), fill(dP, w)), acc);
        }
        // the rider: pedalling legs, body, head, hat
        float2 seat = cyclo ? float2(-2.5, 8.2) : float2(-1.2, 7.2);
        float2 ped = crank + 1.3 * float2(cos(6.2832 * ph), sin(6.2832 * ph));
        float2 ped2 = crank - 1.3 * float2(cos(6.2832 * ph), sin(6.2832 * ph));
        float3 cloth = kind == 5 ? litC(HX(0xF0ECE4), 0.8, 0.95, 0.4) : (kind == 8 ? litC(HX(0xD84A3A), 0.8, 0.9, 0.4) : litC(HX(0x5A7A5A), 0.8, 0.9, 0.4));
        float dL = min(sdCaps(q, seat, lerp(seat, ped, 0.5) + float2(1.0, 0.6), 0.55), sdCaps(q, lerp(seat, ped, 0.5) + float2(1.0, 0.6), ped, 0.45));
        float dL2 = min(sdCaps(q, seat, lerp(seat, ped2, 0.5) + float2(1.0, 0.6), 0.55), sdCaps(q, lerp(seat, ped2, 0.5) + float2(1.0, 0.6), ped2, 0.45));
        acc = over(pm(dark * 0.7, fill(dL2, w)), acc);
        float2 shd = seat + float2(1.6, 3.6);
        float dB = sdCaps(q, seat + float2(0.0, 0.3), shd, 1.0);
        float dA = sdCaps(q, shd, w2 + float2(-0.8, 3.8), 0.4);
        acc = over(pm(kind == 5 ? dark : dark * 0.9, fill(dL, w)), acc);
        acc = over(pm(cloth, fill(min(dB, dA), w)), acc);
        float2 hd = shd + float2(0.4, 1.6);
        acc = over(pm(skin, fill(length(q - hd) - 0.85, w)), acc);
        if (kind == 5) acc = over(pm(straw, fill(sdTri(q - hd - float2(0.0, 0.4), 0.0, 2.1, 2.8), w)), acc);
        else acc = over(pm(dark, fill(sdBox(q - hd - float2(0.2, 0.7), float2(1.0, 0.35)) - 0.2, w)), acc);
        if (kind == 5)
        {
            // flowers in the front basket
            float dBk = length(q - (w2 + float2(-0.4, 4.6))) - 1.3;
            acc = over(pm(litC(HX(0xE8507A), 0.8, 1.0, 0.4), fill(dBk, w)), acc);
        }
        return acc;
    }
    float sc = kind == 4 ? 0.72 : 1.0;
    q /= sc;
    float2 hip = float2(0.0, 5.4);
    float2 f1 = float2(1.7 * sw, 0.3 + 0.5 * max(0.0, -cos(6.2832 * ph))), f2 = float2(-1.7 * sw, 0.3 + 0.5 * max(0.0, cos(6.2832 * ph)));
    float bob = 0.25 * abs(cos(6.2832 * ph));
    hip.y += bob;
    float2 sh = hip + float2(0.25, 4.0);
    float2 hd = sh + float2(0.2, 1.5);
    float3 top = kind == 0 ? litC(HX(0xF2EEE6), 0.85, 0.95, 0.4) : (kind == 1 ? litC(HX(0x7A5A3A), 0.8, 0.9, 0.4) :
                 (kind == 2 ? litC(HX(0x3A7AA8), 0.8, 0.9, 0.4) : (kind == 3 ? litC(HX(0x4E6A44), 0.8, 0.9, 0.4) : litC(HX(0xE0503A), 0.8, 0.9, 0.4))));
    float3 legC = kind == 2 ? litC(HX(0xC8B48A), 0.8, 0.9, 0.4) : dark;
    float dL2 = sdCaps(q, hip, f2, 0.6);
    acc = over(pm(legC * 0.75, fill(dL2, w)), acc);
    float dL1 = sdCaps(q, hip, f1, 0.6);
    acc = over(pm(legC, fill(dL1, w)), acc);
    float dB = sdCaps(q, hip + float2(0.0, 0.2), sh, 1.05);
    if (kind == 0)
    {
        // the ao dai's long panels flutter behind and in front
        float2 hem = float2(-0.6 - 0.8 * sw, 1.6);
        dB = min(dB, sdTri(float2(q.x - 0.2, q.y), 1.4 + bob, 7.2 + bob, 1.7));
        dB = min(dB, sdCaps(q, hip + float2(-0.5, 0.0), hem, 0.55));
    }
    acc = over(pm(top, fill(dB, w)), acc);
    float2 hand = sh + float2(0.4 - 1.2 * sw, -3.0);
    acc = over(pm(top * 0.9, fill(sdCaps(q, sh, hand, 0.4), w)), acc);
    acc = over(pm(skin, fill(length(q - hd) - 0.9, w)), acc);
    if (kind == 0 || kind == 1)
        acc = over(pm(straw, fill(sdTri(q - hd - float2(0.0, 0.4), 0.0, 2.3, 3.0), w)), acc);
    else if (kind == 3)
        acc = over(pm(litC(HX(0x6A7A4A), 0.8, 0.9, 0.4), fill(length((q - hd - float2(0.0, 0.5)) / float2(1.5, 1.0)) - 1.0, w)), acc);
    else if (kind == 2)
        acc = over(pm(litC(HX(0xE8E0C8), 0.8, 0.9, 0.4), fill(sdBox(q - hd - float2(0.3, 0.8), float2(1.1, 0.35)) - 0.2, w)), acc);
    if (kind == 1)
    {
        // the shoulder pole and two baskets, bouncing
        float b2 = 0.4 * sin(12.566 * ph);
        float2 pa = sh + float2(-5.5, 0.4 + b2), pb = sh + float2(5.5, 0.4 - b2);
        acc = over(pm(litC(HX(0x8A6A3A), 0.8, 0.9, 0.3), fill(sdSeg(q, pa, pb) - 0.3, w)), acc);
        float dk = min(sdBox(q - (pa + float2(0.0, -5.0)), float2(1.6, 1.3)) - 0.4, sdBox(q - (pb + float2(0.0, -5.0)), float2(1.6, 1.3)) - 0.4);
        float ds = min(min(sdSeg(q, pa, pa + float2(-1.4, -4.0)), sdSeg(q, pa, pa + float2(1.4, -4.0))), min(sdSeg(q, pb, pb + float2(-1.4, -4.0)), sdSeg(q, pb, pb + float2(1.4, -4.0)))) - 0.12;
        acc = over(pm(dark, fill(ds, w) * 0.8), acc);
        float3 fruit = lerp(litC(HX(0xB88A40), 0.8, 0.9, 0.4), litC(HX(0xE87A30), 0.8, 1.0, 0.4), step(0.0, q.x - sh.x));
        acc = over(pm(fruit, fill(dk, w)), acc);
    }
    if (kind == 4)
    {
        // a paper star or round lantern on a stick
        float2 st = hand + float2(1.6, 2.8);
        acc = over(pm(dark, fill(sdSeg(q, hand, st) - 0.2, w)), acc);
        lightK = 1.0;
    }
    return acc;
}

// One person of a lane: from the sheet when it is there, else plain shapes. q in design px from the feet (y up),
// facing +x; s the person's scale; w a screen px in design px.
float4 person(int kind, float2 q, float s, float w, float ph, float seed, inout float3 glow)
{
    float2 qd = q / s;
    float wd = w / s;
    float4 c = float4(0, 0, 0, 0);
    float lightK = 0.0;
    bool done = false;
#ifndef NOSHEET
    if (g_sheet)
    {
        float4 K = SK[kind];
        float f = floor(frac(ph) * 8.0);
        float x0 = K.x + f * K.y;
        if (x0 >= AW * 0.5 - g_half && x0 + K.y <= AW * 0.5 + g_half)
        {
            float2 a = float2(x0 + K.z + qd.x * SU, K.w - qd.y * SU);
            if (a.x > x0 + 0.5 && a.x < x0 + K.y - 0.5 && a.y > K.w - 49.0 && a.y < K.w + 1.5)
            {
                // one read where a screen pixel is no bigger than a pixel of the sheet (sharp), four when smaller
                float e = 0.25 * wd * SU;
                float2 base = float2(0.5 - AW * 0.5 * size.y / (100.0 * size.x), 0.0);
                float2 sc = float2(size.y / (100.0 * size.x), 0.01);
                if (wd * SU * size.y < 112.0) c = layerBack(base + a * sc);
                else c = 0.25 * (layerBack(base + (a + float2(-e, -e)) * sc) + layerBack(base + (a + float2(e, -e)) * sc)
                               + layerBack(base + (a + float2(-e, e)) * sc) + layerBack(base + (a + float2(e, e)) * sc));
                // the sheet is drawn in flat daylight colours: light it like the scene
                float3 lit = g_amb * 1.05 + g_key * 0.8 + g_warm * 0.55;
                c.rgb *= lit;
            }
            float4 K2 = SK2[kind];
            lightK = (K2.z != 0.0 || K2.w != 0.0) ? 1.0 : 0.0;
            done = true;
        }
    }
#endif
    if (!done) c = plainPerson(kind, qd, wd, ph, seed, lightK);
    if (lightK > 0.0)
    {
        // a child's paper lantern: lit after dusk
        float2 lp = kind == 4 ? float2(2.6, 9.0) : float2(0.0, 0.0);
#ifndef NOSHEET
        if (done) lp = SK2[kind].zw;
#endif
        float on = max(g_lamp, 0.2);
        float3 lc = lanCol(seed);
        float d = length(qd - lp) - 1.2;
        float a = fill(d, wd);
        c = over(pm(lerp(litC(lc, 0.7, 0.9, 0.2), lc * 1.8, on), a), c);
        glow += on * lc * (0.5 * glowK(d, 1.4) + 0.12 * glowK(d, 5.0)) * 1.4;
    }
    return c;
}

// A lane of the street: slots that move at one speed, one direction; a person in a slot or not (the density at the
// moment they came on screen, so nobody pops in as the hour turns).
void lane(inout float4 acc, inout float3 glow, float2 p, float w, float4 L, float seed, bool riders, bool kids)
{
    float yl = L.x, dir = L.y, speed = L.z, spacing = L.w;
    float s = kids ? 0.95 : lerp(1.0, 0.84, saturate((yl - 19.5) / 10.0));
    float hgt = riders ? 15.0 : 14.0;
    if (p.y < yl - 3.0 || p.y > yl + hgt * s) return;
    float travel = kids ? speed * g_evT : g_t * speed;
    float base = g_vl - 40.0 + travel;
    float n0 = kids ? floor((base - p.x) / spacing + 0.5) : floor((p.x - dir * travel) / spacing);
    [loop] for (int k = -1; k <= 1; k++)
    {
        float n = n0 + k;
        float hA = hash11(n * 1.37 + seed), hB = hash11(n * 2.91 + seed * 1.7), hC = hash11(n * 4.17 + seed * 2.3);
        float xw;
        int kind;
        if (kids)
        {
            if (n < 0.0 || n > 3.0) continue;
            xw = base - n * spacing - 4.0 * hB;
            kind = 8;
        }
        else
        {
            xw = (n + 0.2 + 0.6 * hB) * spacing + dir * travel;
            if (abs(p.x - xw) > 16.0 * s) continue;
            float age = max((xw - (dir > 0.0 ? g_vl - 30.0 : g_vr + 30.0)) * dir, 0.0) / speed;
            float hE = g_h - age / 3600.0;
            if (hA > density(hE)) continue;
            kind = riders ? riderKind(hC) : walkerKind(hC, hE);
        }
        if (abs(p.x - xw) > 16.0 * s) continue;
        float2 q = float2((p.x - xw) * dir, p.y - yl);
        float stride = riders ? 15.0 : 9.6;
#ifndef NOSHEET
        stride = SK2[kind].x;
#endif
        float ph = kids ? frac(g_evT * 3.2 + hB) : frac((travel + hB * 53.0) / (stride * s));
        if (kids && n == 0.0)
        {
            // the leader rings the bell: two small arcs by the handlebar, on and off
            float ring = step(0.5, frac(g_evT * 1.3));
            float da = abs(length(q - float2(5.5, 9.5)) - 1.6) - 0.2;
            glow += float3(1.0, 0.9, 0.5) * ring * fill(da, w) * step(5.8, q.x) * step(abs(q.y - 9.5), 1.4) * 0.8;
        }
        // contact shadow
        float dsh = length(q / float2(4.2 * s, 0.9 * s)) - 1.0;
        acc = over(pm(float3(0.0, 0.0, 0.0), fill(dsh, w * 2.0) * 0.28 * (1.0 - 0.6 * g_lamp)), acc);
        // with a low sun, a long shadow on the paving, falling away from it (up the street toward the houses)
        float shK = smoothstep(0.0, 0.06, g_sunEl) * (1.0 - smoothstep(0.35, 0.6, g_sunEl)) * (1.0 - g_rain) * step(p.y, YH - 0.5);
        float4 c = float4(0, 0, 0, 0);
        [loop] for (int sp = 0; sp < 2; sp++)
        {
            float2 qq = q;
            float ws = w;
            if (sp == 0)
            {
                if (shK <= 0.0 || q.y < 0.0) continue;
                float tanE = max(g_sunEl, 0.04) / sqrt(max(1.0 - g_sunEl * g_sunEl, 0.01));
                float Ly = min(0.3 / tanE, 0.85), Lx = min(abs(g_sunX) * 0.7 / tanE, 2.3);
                float hh = q.y / Ly;
                qq = float2(q.x + dir * sign(g_sunX + 1e-4) * hh * Lx, hh);
                ws = w * 2.0;
            }
            float3 gl = float3(0, 0, 0);
            float4 cc = person(kind, qq, s, ws, ph, frac(hC * 13.7), gl);
            if (sp == 0) acc = over(pm(float3(0.05, 0.03, 0.06), cc.a * 0.42 * shK * saturate(lum(g_key) * 1.6)), acc);
            else { c = cc; glow += gl; }
        }
        // an umbrella in the shower
        if (g_ev == 0 && !riders)
        {
            float op = saturate((g_evT - 1.2 - 2.2 * hB) / 0.45) * (1.0 - saturate((g_evT - 19.0 - 2.0 * hB) / 0.5));
            op = op * (1.0 + 2.2 * (op - 1.0) * (op - 1.0) * 0.0);
            if (op > 0.0)
            {
                float2 uq = (q / s - float2(0.6, 13.2)) / max(op, 0.05);
                float du = max(length(uq / float2(5.2, 2.9)) - 1.0, -uq.y) * 2.6;
                float dhd = max(abs(q.x / s - 0.6) - 0.15, max(q.y / s - 12.8, 8.0 - q.y / s));
                float3 uc = lanCol(hA) * (0.7 + 0.3 * saturate(uq.y / 2.6));
                float4 um = pm(uc * (g_amb * 0.9 + g_key * 0.6 + 0.18) + uc * g_warm * 0.4, fill(du * op, w));
                c = over(um, over(pm(float3(0.1, 0.08, 0.06), fill(dhd * s, w)), c));
            }
        }
        acc = over(c, acc);
    }
}

// ---------------------------------------------------------------- things along the house fronts

// Cafe tables with low plastic stools and a customer, potted plants by the doors, a bicycle parked against a wall.
float4 props(float2 p, float w, float tx)
{
    float4 acc = float4(0, 0, 0, 0);
    if (p.y < YH - 2.2 || p.y > YH + 7.5) return acc;
    int i = houseAt(tx);
    float4 A = H0[i];
    float Wd = A.y, seed = H1[i].w;
    float qx = tx - A.x;
    if (qx > Wd + 1.0 || H1[i].y > 1.5) return acc;
    float2 q = float2(qx, p.y - (YH - 1.4));
    int kind = (int)(H3[i].x + 0.5);
    float nl = 0.75;
    float sun = 0.8 * smoothstep(0.0, 0.2, g_sunEl);
    if (kind == 2)
    {
        [loop] for (int t = 0; t < 2; t++)
        {
            float cx = Wd * (0.28 + 0.42 * t);
            float2 tq = q - float2(cx, 0.0);
            if (abs(tq.x) > 5.0) continue;
            float hs = hash11(seed * 11.0 + t);
            // shadow, table, stools
            acc = over(pm(float3(0, 0, 0), fill(length(tq / float2(4.2, 0.6)) - 1.0, w * 1.5) * 0.25), acc);
            float dT = min(sdBox(tq - float2(0.0, 2.5), float2(1.7, 0.28)), sdBox(tq - float2(0.0, 1.2), float2(0.22, 1.2)));
            acc = over(pm(litC(HX(0x6A4A2E), sun, 0.8, nl), fill(dT, w)), acc);
            float3 stc = hs > 0.5 ? HX(0xC83A2E) : HX(0x2E6AB8);
            float dS = min(sdBox(tq - float2(-2.8, 0.75), float2(0.75, 0.75)), sdBox(tq - float2(2.8, 0.75), float2(0.75, 0.75)));
            acc = over(pm(litC(stc, sun, 0.85, nl), fill(dS, w)), acc);
            if (hs > 0.3)
            {
                // someone on the left stool, sipping now and then
                float sip = smoothstep(0.85, 0.95, frac(g_t / (7.0 + 3.0 * hs) + hs));
                float2 hip = float2(-2.8, 1.7);
                float dB = sdCaps(tq, hip, hip + float2(0.35, 2.9), 0.82);
                float dLg = sdCaps(tq, hip + float2(0.3, 0.0), float2(-1.0, 1.4), 0.5);
                float2 hd = hip + float2(0.5, 3.9);
                float dH = length(tq - hd) - 0.78;
                float2 hand = lerp(float2(-1.1, 2.9), hd + float2(0.7, -0.6), sip);
                float dA = sdCaps(tq, hip + float2(0.4, 2.6), hand, 0.33);
                float3 shirt = litC(lerp(HX(0xE8E2D2), HX(0x5A7AA0), step(0.6, hs)), sun, 0.85, nl);
                acc = over(pm(litC(HX(0x2C2A30), sun, 0.8, nl), fill(dLg, w)), acc);
                acc = over(pm(shirt, fill(min(dB, dA), w)), acc);
                acc = over(pm(litC(HX(0xC8946A), sun, 0.9, nl), fill(dH, w)), acc);
                if (hs > 0.55) acc = over(pm(litC(HX(0xE2CE92), sun + 0.2, 1.0, nl), fill(sdTri(tq - hd - float2(0.0, 0.35), 0.0, 1.9, 2.5), w)), acc);
                else acc = over(pm(HX(0x1E1614), fill(length(tq - hd - float2(-0.25, 0.15)) - 0.8, w) * 0.9), acc);
            }
        }
    }
    // a potted plant by the door
    float hp = hash11(seed * 29.0);
    if (hp > 0.35)
    {
        float px = hp > 0.7 ? 2.0 : Wd - 2.0;
        float2 pq = q - float2(px, 0.0);
        float dPot = sdTrap(pq, 0.0, 1.9, -0.75, 0.75, -1.0, 1.0);
        float dLeaf = length((pq - float2(0.0, 3.3)) / float2(1.0, 1.25)) - 1.6 + (vnoise(pq * 1.4 + seed * 9.0) - 0.5) * 0.9;
        acc = over(pm(litC(lerp(HX(0x2E5A22), HX(0x5A8A34), vnoise(pq * 1.1)), sun * 0.9, 0.85, nl), fill(dLeaf, w)), acc);
        acc = over(pm(litC(HX(0xA8583A), sun, 0.9, nl), fill(dPot, w)), acc);
    }
    // a bicycle leaning on a closed shop
    if (kind == 1 && hash11(seed * 37.0) > 0.4)
    {
        float2 bq = q - float2(Wd * 0.5, 0.0);
        float dw = min(abs(length(bq - float2(-2.4, 1.6)) - 1.45) - 0.22, abs(length(bq - float2(2.4, 1.6)) - 1.45) - 0.22);
        float df = min(min(sdSeg(bq, float2(-2.4, 1.6), float2(0.0, 1.6)), sdSeg(bq, float2(0.0, 1.6), float2(1.6, 3.6))),
                       min(sdSeg(bq, float2(-0.8, 3.7), float2(1.6, 3.6)), sdSeg(bq, float2(1.6, 3.6), float2(2.4, 1.6)))) - 0.2;
        acc = over(pm(litC(HX(0x2A2828), 0.5, 0.8, nl * 0.5), fill(dw, w)), acc);
        acc = over(pm(litC(HX(0x2E6E8A), sun, 0.85, nl), fill(df, w)), acc);
    }
    return acc;
}

// ---------------------------------------------------------------- the ground: street, embankment, river

float4 ground(float2 p, float w, float tx, inout float3 glow)
{
    float3 col;
    // the row's light at this x, read once: a broad wash for the paving and the kerb, each lantern apart (and moved
    // by the ripples) for the river
    float t = g_t;
    float vR = saturate((YW - p.y) / YW);
    float blur = smoothstep(0.55, 1.0, vR);
    float r1 = vnoise(float2(p.x * 0.05 + t * 0.03, p.y * 0.9 - t * 0.3));
    float r2 = vnoise(float2(p.x * 0.12 - t * 0.05, p.y * 1.7 - t * 0.55 + 7.0));
    float dx = 0.0;
    float FLs = 7.5, FLk = 0.9;
    if (p.y < YW)
    {
        float amp = 0.7 + 1.6 * g_beatR;
        dx = amp * sin(p.y * 2.1 - t * 1.9 + p.x * 0.07) + 0.8 * (r2 - 0.5);
        FLs = lerp(1.7, 3.2, blur);
        FLk = 0.35;
    }
    else if (p.y < YK) { FLs = 7.0; FLk = 0.4; }
    float3 FL = frontLight(tx + dx, FLs, FLk);
    if (p.y >= YK)
    {
        // ---- the paved riverside street, seen a little from above
        float v = saturate((p.y - YK) / (YH - YK));
        float rowH = lerp(3.4, 2.4, v);
        float ry = (p.y - YK) / rowH;
        float ri = floor(ry);
        float sx = (p.x + ri * 4.3) / 8.5;
        float si = floor(sx);
        float hs = hash12(float2(si, ri));
        float3 alb = lerp(HX(0x8E8274), HX(0x9E907E), hs) * (0.9 + 0.1 * vnoise(p * 0.4));
        float jk = saturate(1.6 / max(w, 1e-3) - 0.5);
        float joint = max(1.0 - smoothstep(0.0, 0.12, frac(ry)), 1.0 - smoothstep(0.0, 0.07, frac(sx)));
        alb *= 1.0 - 0.18 * joint * jk;
        // the step up to the house fronts
        float kerb = smoothstep(YH - 1.6, YH - 1.4, p.y);
        alb = lerp(alb, HX(0xA89A86), kerb * 0.6);
        float riser = smoothstep(YH - 2.2, YH - 1.6, p.y) * (1.0 - kerb);
        float wet = g_wet;
        alb *= 1.0 - 0.32 * wet;
        float3 night = FL * (0.85 * exp(-(YH - p.y) / 5.5) + 0.1);
        col = alb * (g_amb * (1.0 - 0.3 * riser) + g_key * (0.55 + 0.45 * g_sunEl) + night * 0.5);
        // the eaves' shadow along the house fronts
        col *= 1.0 - 0.25 * smoothstep(YH - 4.0, YH - 0.5, p.y) * smoothstep(0.0, 0.3, g_sunEl);
        // after the shower: a glossy street with the lights in it
        if (wet > 0.0)
        {
            float3 refl = FL * 0.6 * smoothstep(0.35, 0.75, vnoise(float2(p.x * 0.4 + 0.6 * sin(p.y * 3.1 + g_t * 3.0), p.y * 1.7 - g_t)));
            col += wet * (refl * 0.55 * (0.4 + 0.6 * v) + g_skyL * 0.12 * (1.0 - v));
        }
        // bollards along the kerb
        float bx = frac(p.x / 58.0) * 58.0 - 29.0;
        float bh = hash11(floor(p.x / 58.0) * 3.3);
        float dBo = sdBox(float2(bx, p.y - (YK + 1.9)), float2(0.85, 1.7)) - 0.35;
        float aBo = fill(dBo, w) * step(0.3, bh);
        float3 iron = HX(0x2A2622) * (g_amb + g_key * 0.6 + night * 0.4) * (0.7 + 0.5 * smoothstep(0.0, 1.0, p.y - YK - 2.6));
        col = lerp(col, col * 0.7, fill(length(float2(bx + 1.2 * g_sunX, (p.y - YK - 0.6) * 2.0)) - 1.6, w * 2.0) * step(0.3, bh));
        col = lerp(col, iron, aBo);
        // a beaded drain along the kerb
        float kE = 1.0 - smoothstep(YK + 0.0, YK + 0.9, p.y);
        col = lerp(col, HX(0xB0A492) * (g_amb + g_key * 0.7 + night * 0.5), kE * 0.8);
    }
    else if (p.y >= YW)
    {
        // ---- the embankment: a lit kerb, then the dark stone face down to the water
        float kerb = smoothstep(YK - 1.3, YK - 1.1, p.y);
        float3 face = lerp(HX(0x2E2A26), HX(0x3A4030), (1.0 - smoothstep(YW, YW + 1.6, p.y)));
        float3 kc = HX(0xA49884);
        float jn = step(0.9, frac(p.x / 6.0)) * saturate(1.5 / max(w, 1e-3) - 0.5);
        float3 night = FL * 0.12;
        col = lerp(face * (g_amb * 1.1 + g_key * 0.3 + night * 1.5 + g_warm * 0.25) * 1.3, kc * (g_amb + g_key * 0.8 + night * 2.0) * (1.0 - 0.2 * jn), kerb);
        col *= 0.85 + 0.15 * vnoise(p * float2(0.5, 2.0));
    }
    else
    {
        // ---- the river: sky in it far off, dark near; lights trailing as broken streaks; the bottom out of focus
        float v = vR;
        float3 base = lerp(g_waterSky, g_waterC, smoothstep(0.0, 0.8, v));
        // the embankment's dark reflection just under it
        base *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.22, v));
        float rip = lerp(r1 * 0.6 + r2 * 0.4, r1, blur);
        base *= 0.88 + lerp(0.24, 0.14, g_lamp) * rip;
        // glints of sky on the ripples
        float gl = smoothstep(0.68, 0.86, r2) * (1.0 - blur) * (1.0 - 0.6 * v);
        base += gl * g_waterSky * 0.1;
        // the lights of the row, trailing down (a beat sends a ripple through them)
        float3 Lr = FL;
        float dash = smoothstep(0.22, 0.66, vnoise(float2(p.x * 0.22 + 1.5 * sin(p.y * 0.9 + t * 0.4), p.y * 2.3 - t * 0.8)));
        dash = lerp(dash, 0.55, blur);
        base += Lr * float3(1.0, 0.85, 0.65) * dash * (0.9 - 0.45 * v);
        // the row's colours mirrored, broken into bands by the ripples (the yellow walls by day, warm after dusk)
        {
            int ih = houseAt(tx + dx * 1.5);
            float4 A = H0[ih];
            float inH = smoothstep(0.0, 2.0, tx - A.x) * smoothstep(0.0, 2.0, A.x + A.y - tx);
            float3 wc = WALLC[(int)H2[ih].x].rgb * (g_amb + g_key * smoothstep(0.0, 0.2, g_sunEl) + g_warm * 0.6);
            float3 rc = lerp(g_fog * 0.7, wc, inH);
            float band2 = smoothstep(0.25, 0.7, vnoise(float2(p.x * 0.18, p.y * 1.3 - t * 0.6)));
            base = lerp(base, rc * 0.8, (0.28 + 0.12 * band2) * (1.0 - smoothstep(0.1, 0.65, v)) * (1.0 - blur));
        }
        // music: on each beat a soft ring of lantern light spreads on the water around the sampan
        if (g_play > 0.5)
        {
            float age = -0.12 * log(max(g_beat, 1e-3));
            if (age < 1.0)
            {
                float2 rq = float2(p.x - g_boatX, (p.y - BOATY + 0.8) * 3.6);
                float R = 8.0 + 46.0 * age;
                float ring = exp(-abs(length(rq) - R) / 1.4) * (1.0 - age) * (1.0 - age);
                base += ring * 0.3 * (g_waterSky * 0.4 + float3(1.0, 0.7, 0.35) * (0.3 + 0.7 * g_lamp));
            }
        }
        // dawn mist on the water
        float mist = g_mist * (0.45 + 0.35 * vnoise(float2(p.x * 0.02 - t * 0.04, p.y * 0.15)));
        base = lerp(base, g_fog, mist * 0.6);
        // tilt-shift: the near water darker and soft
        base *= 1.0 - 0.22 * blur;
        // rain on the river
        if (g_ev == 0)
        {
            float2 rc = floor(p * float2(0.25, 0.9));
            float2 rf = frac(p * float2(0.25, 0.9)) - 0.5;
            float rt = frac(t * 1.3 + hash12(rc));
            float ring = abs(length(rf * float2(1.0, 0.28)) - rt * 0.45) - 0.03;
            base += g_rain * 0.25 * (1.0 - rt) * (1.0 - smoothstep(0.0, 0.06, ring)) * step(0.55, hash12(rc + 5.0)) * g_skyL;
        }
        col = base;
    }
    return float4(col, 1.0);
}

// ---------------------------------------------------------------- rare events

float2 schedule()
{
    // one slot every 80 s, the event starting in its first 36 s (so 44 to 116 s apart, one at a time); the kind
    // from the slot's hash, never the same as the slot before
    float P = 80.0;
    float n = floor(g_t / P);
    float st = n * P + hash11(n * 1.13 + 4.0) * 36.0;
    float tt = g_t - st;
    float kind = floor(hash11(n * 2.71 + 9.0) * 4.0);
    float prev = floor(hash11((n - 1.0) * 2.71 + 9.0) * 4.0);
    if (kind == prev) kind = kind > 2.5 ? 0.0 : kind + 1.0;
    return float2(kind, tt);
}

// The cat on a roof ridge: walks in, sits and swishes its tail, walks on. c: units from its feet on the ridge.
float4 cat(float2 c, float w, float t, float walk)
{
    float4 acc = float4(0, 0, 0, 0);
    if (abs(c.x) > 8.0 || c.y < -1.0 || c.y > 7.0) return acc;
    float3 fur = litC(HX(0xC8762E), 0.6 + 0.4 * g_sunEl, 0.9, 0.3);
    float3 dk = fur * 0.6;
    float sit = 1.0 - walk;
    float ph = t * 2.2;
    // body: long when walking, upright when sitting
    float2 bc = lerp(float2(0.0, 2.6), float2(-0.6, 2.4), sit);
    float2 be = lerp(float2(3.6, 1.0), float2(1.4, 2.4), sit);
    float dBd = length((c - bc) / be) - 1.0;
    dBd *= min(be.x, be.y);
    float2 hc = lerp(float2(3.6, 3.8), float2(0.4, 5.2), sit);
    float dHd = length(c - hc) - 1.25;
    float dE = min(sdTri(c - hc - float2(-0.6, 0.8), 0.0, 1.0, 0.45), sdTri(c - hc - float2(0.5, 0.8), 0.0, 1.0, 0.45));
    // legs
    float dL = 1e3;
    if (walk > 0.5)
    {
        [loop] for (int k = 0; k < 4; k++)
        {
            float lx = (k < 2 ? 2.4 : -2.3) + (k % 2 == 0 ? 0.3 : -0.3);
            float sw2 = 0.9 * sin(ph * 6.2832 + k * 1.6);
            dL = min(dL, sdCaps(c, float2(lx, 1.6), float2(lx + sw2, 0.0), 0.38));
        }
    }
    else dL = sdCaps(c, float2(0.8, 1.6), float2(0.9, 0.0), 0.4);
    // tail: curled up when sitting, swishing
    float sw = sin(t * 1.7) * 0.8;
    float2 t0 = lerp(float2(-3.3, 2.8), float2(-1.8, 0.8), sit);
    float2 t1 = t0 + lerp(float2(-1.6, 2.2 + sw * 0.5), float2(-2.4, 0.2), sit);
    float2 t2 = t1 + lerp(float2(0.6 + sw, 1.6), float2(-0.6, 1.4 + sw), sit);
    float dT = min(sdSeg(c, t0, t1), sdSeg(c, t1, t2)) - 0.36;
    float d = min(min(dBd, dHd), min(dE, min(dL, dT)));
    acc = pm(lerp(dk, fur, saturate(0.5 + c.y * 0.12)), fill(d, w));
    // eyes catch the lantern light at night
    float de = length(c - hc - float2(0.55, 0.1)) - 0.28;
    acc = over(pm(float3(0.6, 1.0, 0.5) * (0.4 + g_lamp), fill(de, w) * g_lamp), acc);
    return acc;
}

// A paper lotus with a candle, drifting on the water. l: units from its middle.
float4 lotus(float2 l, float w, float t, float id, inout float3 glow)
{
    float4 acc = float4(0, 0, 0, 0);
    if (abs(l.x) > 10.0 || abs(l.y) > 10.0) return acc;
    float fl = 0.85 + 0.15 * sin(t * 9.0 + id) * sin(t * 5.3 + id * 2.0);
    float dPet = 1e3;
    [loop] for (int k = 0; k < 5; k++)
    {
        float a = (k - 2.0) * 0.42;
        float2 pc = float2(sin(a) * 1.4, 0.5 + cos(a) * 0.8);
        dPet = min(dPet, length(rot2(l - pc, a) / float2(0.55, 1.1)) - 1.0);
    }
    float3 pink = litC(HX(0xF08AB0), 0.6, 0.9, 0.2) + float3(1.0, 0.6, 0.4) * 0.6 * fl;
    acc = pm(pink * lerp(0.75, 1.1, saturate(l.y * 0.5 + 0.3)), fill(dPet * 0.7, w));
    float df = length((l - float2(0.0, 2.3)) / float2(0.35, 0.65)) - 1.0;
    acc = over(pm(float3(1.6, 1.15, 0.6) * fl, fill(df * 0.4, w)), acc);
    glow += float3(1.0, 0.62, 0.3) * fl * (0.28 * glowK(length(l - float2(0.0, 2.0)) - 0.6, 1.0) + 0.06 * glowK(length(l) - 1.0, 4.0));
    return acc;
}

// ---------------------------------------------------------------- top taskbar: lanterns hanging under it

float4 hanging(float X, float Yd, float w, inout float3 glow)
{
    // Yd: design units below the bar's edge (positive downwards)
    float4 acc = float4(0, 0, 0, 0);
    float sp = 96.0;
    float c = floor(X / sp);
    float xr = X - c * sp;
    float t = xr / sp;
    float sag = 7.0 + 3.0 * hash11(c);
    float ys = 2.0 + sag * 4.0 * t * (1.0 - t);
    float2 q = float2(xr, -Yd);
    acc = over(pm(float3(0.06, 0.04, 0.03), fill(abs(q.y + ys) - 0.15, w) * 0.9), acc);
    float nl = 5.0;
    float j = clamp(floor(t * nl), 0.0, nl - 1.0);
    float xl = sp * (j + 0.5) / nl;
    float tl = xl / sp;
    float yh = -(2.0 + sag * 4.0 * tl * (1.0 - tl));
    float id = c * 13.0 + j;
    float3 lc = lanCol(hash11(id * 2.1));
    float on = max(g_lamp, 0.0);
    float sw = 0.07 * sin(g_t * 1.0 + id);
    acc = over(lantern(q, float2(xl, yh), 1.5 + 5.0 * hash11(id), 3.6 + 0.8 * hash11(id * 3.0), lc, lanOn(id + 0.5), sw, w, glow), acc);
    return acc;
}

// ---------------------------------------------------------------- main

float4 main(float2 uv : TEXCOORD) : COLOR
{
    g_t = time + TSHIFT;
    g_play = playing;
    g_level = saturate(level);
    g_beat = saturate(beat);
    [unroll] for (int i = 0; i < 8; i++) g_sp[i] = spectrum((i + 0.5) / 8.0);
    if (NOMUSIC > 0)
    {
        g_play = 0.0;
        g_level = 0.16 + 0.03 * sin(time * 0.8);
        g_beat = 0.0;
        [unroll] for (int j = 0; j < 8; j++) g_sp[j] = 0.15;
    }
    g_beatR = g_beat * g_play;
    g_h = hourNow();
    dayLook(g_h);

    float B = size.y, W = size.x, R = headroom();
    bool up = bottomEdge > 0.5;
    float X = uv.x * W;
    float Y = (1.0 - uv.y) * B;
    float pxd = max(abs(ddx(X)) + abs(ddy(X)), 1e-4);
    g_half = 50.0 * W / B;
#ifndef NOSHEET
    g_sheet = layerBack(float2(0.5 + (PROBE.x - AW * 0.5) * B / (100.0 * W), PROBE.y * 0.01)).a > 0.5;
#else
    g_sheet = false;
#endif

    // The layout: with the part above the taskbar, one scale for the whole scene (128 design px tall); inside the bar
    // alone, a window on the river, the street and the ground floors (the whole houses on a tall bar).
    bool full = up && R > 0.4 * B;
    float k, y0;
    if (full) { k = clamp((B + R) / 128.0, 0.3, 4.0); y0 = 0.0; }
    else
    {
        float Hd = lerp(50.0, 100.0, saturate((B - 32.0) / 52.0));
        k = B / Hd;
        y0 = 3.0;
    }
    g_k = k;
    float vis = W / k;
    float cx = lerp(720.0, 960.0, saturate((vis - 700.0) / 900.0));
    float2 p = float2(cx + (X - 0.5 * W) / k, y0 + Y / k);
    float w = pxd / k;
    g_vl = cx - 0.5 * vis;
    g_vr = cx + 0.5 * vis;
    float tx = TX0 + frac((p.x - TX0) / TL) * TL;

    // rare events
    float2 ev = schedule();
    g_ev = (int)ev.x;
    g_evT = ev.y;
    if (EVENT >= 0) { g_ev = EVENT; g_evT = EVTIME; }
    float evLen = g_ev == 0 ? 24.0 : (g_ev == 1 ? 14.0 : (g_ev == 2 ? 22.0 : 24.0));
    if (g_evT < 0.0 || g_evT > evLen + 6.0) g_ev = -1;
    g_rain = (g_ev == 0) ? smoothstep(0.0, 3.0, g_evT) * (1.0 - smoothstep(evLen - 5.0, evLen, g_evT)) : 0.0;
    g_wet = (g_ev == 0) ? smoothstep(1.0, 6.0, g_evT) * (1.0 - smoothstep(evLen - 2.0, evLen + 6.0, g_evT)) : 0.0;
    // the shower greys the light
    g_amb = lerp(g_amb, lum(g_amb) * float3(0.85, 0.9, 1.0) * 0.8, g_rain * 0.6);
    g_key *= 1.0 - 0.85 * g_rain;

    // the boat's long journey along the view: there and back with a turn at each end
    {
        float xa = g_vl + 50.0, xb = g_vr - 50.0;
        float Tl = max((xb - xa) / 3.6, 20.0), Tt = 7.0;
        float C = 2.0 * (Tl + Tt);
        float s = frac(g_t / C + 0.37) * C;
        float x, sc;
        if (s < Tl) { float e = s / Tl; x = lerp(xa, xb, e); sc = 1.0; }
        else if (s < Tl + Tt) { x = xb; sc = cos(PI * (s - Tl) / Tt); }
        else if (s < 2.0 * Tl + Tt) { float e = (s - Tl - Tt) / Tl; x = lerp(xb, xa, e); sc = -1.0; }
        else { x = xa; sc = -cos(PI * (s - 2.0 * Tl - Tt) / Tt); }
        if (BOATX >= 0.0) { x = lerp(g_vl, g_vr, BOATX); sc = 1.0; }
        g_boatX = x;
        g_boatS = sc;
        // she rows in a steady rhythm and rests now and then, the boat gliding on
        float rest = smoothstep(0.0, 1.5, frac(g_t / 41.0) * 41.0 - 30.0) * (1.0 - smoothstep(36.0, 37.5, frac(g_t / 41.0) * 41.0));
        g_rowAmt = (1.0 - rest) * smoothstep(0.15, 0.6, abs(sc));
        g_rowPh = frac(g_t / 2.7);
    }

    float3 glow = float3(0, 0, 0);
    float4 acc = float4(0, 0, 0, 0);

    if (!up && Y < 0.0)
    {
        // under a taskbar at the top: strings of lanterns hanging from its edge
        float kh = B / 32.0;
        float4 hg = hanging(X / kh, -Y / kh, pxd / kh, glow);
        float3 c = hg.rgb / max(hg.a, 1e-4) + glow;
        float a = saturate(max(hg.a, lum(glow) * 1.2)) * (1.0 - smoothstep(0.75, 1.0, -Y / max(R, 1.0)));
        return paint(c, a);
    }

    // ---- the town above the street
    float wr = w * (1.0 + 2.0 * smoothstep(80.0, 110.0, p.y));
    if (p.y >= YH - 1.5)
    {
        acc = farTown(p, w, glow);
        acc = over(houses(p, w, wr, tx, glow), acc);
        acc = over(trees(p, w, tx, glow), acc);
    }
    // ---- the street, the embankment and the river in front
    if (p.y < YH + 0.6)
    {
        float4 gr = ground(p, w, tx, glow);
        gr *= fill(p.y - YH, w);
        acc = over(gr, acc);
    }
    acc = over(props(p, w, tx), acc);
    // ---- people, far lanes first (the fifth "lane" is the kids' race)
    if (p.y > YK - 2.0 && p.y < YH + 14.0)
    {
        [loop] for (int ln = 0; ln < 5; ln++)
        {
            if (ln == 4 && g_ev != 1) break;
            float4 L = LANES[ln];
            if (ln == 4) L.z = (vis + 160.0) / 12.0;
            lane(acc, glow, p, w, L, ln + 1.0, ln >= 2, ln == 4);
        }
    }
    // ---- the boat: first its reflection, then the boat itself
    {
        float2 b = float2((p.x - g_boatX), p.y - BOATY - 0.3 * sin(g_t * 0.9)) / BS;
        float sc = g_boatS;
        float as = max(abs(sc), 0.06);
        b.x = b.x / as * sign(sc + 1e-4);
        b = rot2(b, 0.012 * sin(g_t * 0.7 + 1.0));
        if (abs(b.x) < 45.0 && p.y < BOATY + 31.0)
        {
            if (p.y < YW)
            {
                // a pale wash at the waterline and the wake behind
                float behind = -b.x - 27.0;
                float wl = (1.0 - smoothstep(0.0, 0.5, abs(b.y + 0.1))) * step(abs(b.x), 26.0) * smoothstep(0.35, 0.65, vnoise(float2(b.x * 0.6, g_t * 2.0)));
                float sp2 = behind * 0.09;
                float wk = (1.0 - smoothstep(0.0, 0.35, abs(abs(b.y + 0.3) - sp2))) * step(0.0, behind) * (1.0 - smoothstep(0.0, 45.0, behind));
                wk *= smoothstep(0.3, 0.7, vnoise(float2(behind * 0.5 - g_t * 3.0, b.y)));
                acc.rgb += (wl * 0.5 + wk * 0.35 * g_rowAmt) * (g_waterSky * 0.6 + 0.08);
            }
            [loop] for (int rp = 0; rp < 2; rp++)
            {
                if (rp == 0 && !(b.y < 0.2 && p.y < YW)) continue;
                float rx = 0.5 * sin(b.y * 2.6 - g_t * 2.2);
                float2 bq = rp == 0 ? float2(b.x + rx, -b.y * 1.05 + 0.2) : b;
                float3 gl = float3(0, 0, 0);
                float4 c = boat(bq, (rp == 0 ? w : w / as) / BS, gl, rp == 0);
                if (rp == 0)
                {
                    // the reflection, broken by the ripples, and the lantern's light trailing under it
                    acc.rgb = lerp(acc.rgb, c.rgb / max(c.a, 1e-3) * 0.55 + g_waterC * 0.25, c.a * 0.75 * (1.0 - smoothstep(0.0, 8.0, -b.y)));
                    float lqx = b.x - 27.0 * 0.55;
                    float str = exp(-abs(lqx + 0.7 * sin(b.y * 2.0 - g_t * 2.0)) / 1.4) * smoothstep(0.3, 0.7, vnoise(float2(p.x * 0.3, b.y * 2.2 - g_t)));
                    acc.rgb += lanOn(777.0) * g_lampK * float3(1.0, 0.7, 0.32) * str * 0.7 * (1.0 - smoothstep(0.0, 6.0, -b.y));
                }
                else
                {
                    glow += gl;
                    acc = over(c * step(-0.05, b.y), acc);
                }
            }
        }
    }
    // ---- the events above it all
    if (g_ev == 2)
    {
        // the cat on the ridge of a house a third of the way along
        float xc = g_vl + 0.27 * (g_vr - g_vl);
        float txc = TX0 + frac((xc - TX0) / TL) * TL;
        int ic = houseAt(txc);
        float4 A = H0[ic];
        float topY = YH + A.z + A.w + H1[ic].x;
        float inset = (H1[ic].y > 0.5 ? H1[ic].x * 0.95 : H1[ic].x * 0.42) + 2.0;
        float x0 = (A.x - txc) + xc + inset, x1 = (A.x - txc) + xc + A.y - inset;
        float tt = g_evT;
        float xm = lerp(x0, x1, 0.45);
        float cxp = tt < 7.0 ? lerp(x0, xm, tt / 7.0) : (tt < 15.0 ? xm : lerp(xm, x1, saturate((tt - 15.0) / 6.0)));
        float walk = (tt < 7.0 || tt > 15.0) ? 1.0 : 0.0;
        float vis2 = smoothstep(0.0, 0.8, tt) * (1.0 - smoothstep(21.0, 22.0, tt));
        float4 ct = cat(float2(p.x - cxp, p.y - topY + 0.3), w, tt, walk);
        acc = over(ct * vis2, acc);
    }
    if (g_ev == 3)
    {
        float ex = g_vl + 0.62 * (g_vr - g_vl);
        if (g_lamp > 0.4)
        {
            // flower lanterns set on the river, drifting off with the current
            [loop] for (int m = 0; m < 5; m++)
            {
                float tl = g_evT - 1.0 - m * 2.6;
                if (tl > 0.0)
                {
                    float fade = smoothstep(0.0, 1.0, tl) * (1.0 - smoothstep(19.0 - m * 2.6, 22.5 - m * 2.6, tl));
                    float2 lc = float2(ex - 30.0 + 22.0 * m + tl * 1.3 + 3.0 * sin(tl * 0.3 + m), YW - 2.0 - 7.0 * (1.0 - exp(-tl * 0.25)) - (m % 2) * 1.2);
                    float4 lo = lotus((p - lc) / 1.7, w / 1.7, g_t, m * 7.0, glow);
                    acc = over(lo * fade, acc);
                    // its light trailing in the water
                    if (p.y < lc.y - 0.5)
                        acc.rgb += float3(1.0, 0.62, 0.3) * fade * 0.7 * exp(-abs(p.x - lc.x + 0.5 * sin(p.y * 2.3 - g_t * 2.0)) / 1.6) * (1.0 - smoothstep(0.0, 6.0, lc.y - p.y)) * smoothstep(0.25, 0.65, vnoise(float2(p.x * 0.4, p.y * 2.0 - g_t)));
                }
            }
        }
        else
        {
            // a kite over the roofs, flown by a kid on the street
            float tt = g_evT;
            float hk = smoothstep(0.0, 7.0, tt) * (1.0 - smoothstep(19.0, 24.0, tt));
            float2 kp = float2(ex + 16.0 * hk + 5.0 * sin(tt * 0.5), YH + 18.0 + 58.0 * hk + 2.5 * sin(tt * 0.9));
            float2 kq = rot2(p - kp, 0.22 * sin(tt * 0.8));
            float dK = abs(kq.x) / 5.2 + abs(kq.y) / (kq.y > 0.0 ? 5.6 : 8.5) - 1.0;
            float quad = step(0.0, kq.x * kq.y);
            float3 kc = litC(lerp(HX(0xE0402E), HX(0xF2B33D), quad), 0.75, 1.0, 0.3);
            kc *= 1.0 - 0.5 * (1.0 - smoothstep(0.25, 0.25 + w, min(abs(kq.x), abs(kq.y))));
            float4 kite = pm(kc, fill(dK * 4.5, w));
            // its tail of bows and its string down to the kid
            float tl2 = (kp.y - 8.5 - p.y);
            float tailX = kp.x + 2.5 * sin(tl2 * 0.3 - tt * 3.0) - tl2 * 0.18;
            float dTl = abs(p.x - tailX) - 0.3;
            float bow = 1.0 - smoothstep(0.0, 0.35, abs(frac(tl2 / 3.2) - 0.5) - 0.25);
            float tk = step(0.0, tl2) * step(tl2, 22.0) * fill(dTl - bow * 0.9, w) * (1.0 - tl2 / 24.0);
            float2 kid = float2(ex - 6.0, YH - 6.0);
            float dStr = sdSeg(p, kid + float2(2.6, 8.5), kp - float2(0.0, 8.5)) - 0.12;
            float4 kk2 = over(kite, pm(litC(lerp(HX(0xE84A6A), HX(0x3A8FD0), step(0.5, frac(tl2 / 6.4))), 0.7, 1.0, 0.3), tk));
            kk2 = over(kk2, pm(float3(0.92, 0.9, 0.85) * (g_amb + g_key), fill(dStr, w) * 0.55 * hk));
            float lk;
            float4 kidC = plainPerson(4, (p - kid), w, 0.0, 0.3, lk);
            acc = over(kk2, over(kidC, acc));
        }
    }

    // ---- post: light added, a gentle grade, the ends calmer
    float a = acc.a;
    float3 col = acc.rgb / max(a, 1e-4);
    // morning mist: low over the water and the street, thinning upward, drifting
    if (g_mist > 0.01)
    {
        float mh = 1.0 - smoothstep(8.0, 52.0, p.y);
        float mn = 0.55 + 0.45 * vnoise(float2(p.x * 0.015 - g_t * 0.05, p.y * 0.08));
        col = lerp(col, lerp(g_fog, float3(0.86, 0.84, 0.9), 0.35), saturate(g_mist * 0.4 * mh * mn));
    }
    bool head = full && Y > B;
    if (!head && a < 0.999)
    {
        // inside the bar there is always something behind: the sky
        float st = saturate((p.y - 40.0) / 70.0);
        float3 sky = lerp(g_skyL, g_skyT, st);
        col = col * a + sky * (1.0 - a);
        a = 1.0;
    }
    // rain streaks over everything
    if (g_rain > 0.0)
    {
        float2 rq = float2(X * 0.16 + Y * 0.05, Y * 0.045 + g_t * 7.0);
        float2 rc = floor(rq);
        float2 rf = frac(rq);
        float rh = hash12(rc);
        float streak = (1.0 - smoothstep(0.0, 0.12, abs(rf.x - rh))) * smoothstep(0.0, 0.3, rf.y) * (1.0 - smoothstep(0.5, 0.9, rf.y)) * step(0.45, hash12(rc + 3.0));
        float3 rcol = lerp(g_skyL, float3(0.85, 0.9, 1.0), 0.5);
        col = lerp(col, rcol, streak * 0.35 * g_rain);
        if (head) a = max(a, streak * 0.3 * g_rain * (1.0 - smoothstep(0.6, 0.95, (Y - B) / max(R, 1.0))));
    }
    col += glow;
    float l0 = lum(col);
    col = lerp(float3(l0, l0, l0), col, 1.13);
    // a soft shoulder above white, hue kept
    float mx = max(col.r, max(col.g, col.b));
    col = col / (1.0 + 0.3 * max(mx - 0.85, 0.0));
    float ends = smoothstep(0.0, 150.0, X) * smoothstep(0.0, 150.0, W - X);
    col *= lerp(0.78, 1.0, ends);
    if (head)
    {
        // above the taskbar: only the town; the far roofs fade out, lights glow onto the desktop
        float yh = p.y;
        float fadeFar = 1.0 - smoothstep(70.0, 118.0, yh);
        a = saturate(a);
        a = max(a, saturate(lum(glow) * 1.3));
        a *= 1.0 - smoothstep(118.0, 127.5, yh);
    }
    col += (hash12(uv * float2(4096.0, 512.0) + frac(g_t * 7.0) * 64.0) - 0.5) * 0.016;
    return paint(max(col, 0.0), saturate(a));
}
