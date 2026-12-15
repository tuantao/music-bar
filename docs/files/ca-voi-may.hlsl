//! name: Cá Voi Mây
//! author: MusicBar
//! kind: skin
//! daytime
//! headroom: 96
//! bloom: 0.42 0.88
//! description: Như cá voi gặp mây: chú cá voi xanh khổng lồ bơi qua biển mây trên taskbar, sáng hồng, trưa xanh, chiều vàng, đêm sao, đúng theo giờ nhà bạn (chỉ chạy Direct3D 11).

// Cá Voi Mây: above the taskbar the sky is an ocean. A colossal blue whale glides through a sea of clouds, from one end
// of the screen to the other and back, diving under the clouds to turn round; seabirds wheel round it and a little
// lighthouse on a rock pokes out of the clouds. It follows the PC's real clock: a pink dawn, a bright noon, the
// mockup's golden sunset, a blue dusk with the lighthouse lit, and a night of stars and moon where the whale's sides
// glow faintly and the lighthouse sweeps its beam.
//
// Layout (bottom taskbar, 96 DIP above it): the bar is the top of the cloud sea (three rows of billowing tops, the far
// ones pale with distance, a thin band of horizon sky along the bar's top edge); above the taskbar only objects are
// painted: the whale, a towering cumulus at the left end and a lower bank at the right, the lighthouse, the birds, the
// sun or moon with their glow, and a haze that rises off the horizon and is gone well before the top edge. With
// nothing shown above the taskbar (a settings tile, the gallery's bar card, a window over it, a top taskbar) the whole
// scene, sky included, is laid out again inside the bar with a smaller whale.
//
// The whale is painted in the shader, no pictures: a tube along a bending spine whose profile was traced off the
// mockup (whale_profile.py), lit as a body of revolution (key light from the sun or moon, sky above, warm bounce from
// the clouds below, a rim, a gloss), with mottled skin, barnacles, the pleated throat, the mouth line and eye, long
// pectoral fins with knobbly leading edges, a small dorsal fin, and flukes that are a real plane seen at a slant, so
// each stroke turns them: flared on the down-stroke, thinned to a blade on the up-stroke. The stroke is a wave running
// down the body to the flukes. Swimming left it is mirrored and lit from its own side (backlit when the sun is behind).
//
// Music (a garnish): a beat sends a soft ring of light along the cloud tops from the whale; the level lifts the glow of
// its spots at night. Rare (every 56 to 96 s, one at a time): a spout, a passer-by (a hot-air balloon or a paper plane
// by day, a shooting star by night), the whale bursting up out of the clouds, a calf swimming alongside.
//
// Art and code: MusicBar, drawn for this skin. Hash without Sine by Dave Hoskins (MIT). Cloud puffs after Girl on Cloud.

// ---------------------------------------------------------------------------------------------- test overrides
#define NOMUSIC 0          // 1: the calm inputs of no music (playing 0, a slow level, no beat)
#define HOUR_TEST -1.0     // an hour 0..24 to look at, or -1 for the real clock
#define TSHIFT 0.0         // seconds added to the clock
#define EVENT -1           // force a rare event: 0 spout, 1 passer-by, 2 breach, 3 calf
#define EVTIME 3.0         // seconds into the forced event
#define WHALE_U -1.0       // force the whale's place on its round trip (0..1), or -1
#define TOPTEST 0          // 1: as on a top taskbar
#define POSE 0             // 1: the mockup's pose (whale facing right at 42% of the width, the mockup's stroke)
#define SILHOUETTE 0       // 1: the whale's coverage alone, white on black (silhouette.py lays it over the mockup)

#define PI 3.14159265
#define SC 0.45            // the whale's centre along its body (0 snout, 1 fluke root)

// Body profile traced off the mockup (whale_profile.py): half-thickness and spine height at s = (i / 24)^2,
// in body lengths (snout to fluke root).
static const float WH[25] = { 0.00000, 0.00425, 0.01082, 0.01808, 0.02646, 0.03521, 0.04318, 0.05221, 0.06222, 0.07318, 0.08374, 0.09286, 0.10068, 0.10703, 0.11177, 0.11472, 0.11439, 0.11026, 0.10341, 0.09642, 0.08598, 0.06835, 0.04792, 0.02567, 0.00591 };
static const float WM[25] = { 0.00000, -0.00110, -0.00344, -0.00730, -0.01179, -0.01523, -0.01698, -0.01798, -0.01905, -0.02043, -0.02236, -0.02490, -0.02796, -0.03090, -0.03280, -0.03308, -0.03148, -0.02875, -0.02633, -0.02593, -0.03016, -0.04005, -0.05520, -0.07623, -0.10136 };

float hourNow()
{
    if (HOUR_TEST >= 0.0) return HOUR_TEST;
#ifdef MUSICBAR_DAYTIME
    return daytime();
#else
    return 16.5;           // older apps and tools: the golden hour of the mockup
#endif
}

// ---------------------------------------------------------------------------------------------- helpers
float hash11(float p) { p = frac(p * 0.1031); p *= p + 33.33; p *= p + p; return frac(p); }
float hash12(float2 p) { float3 q = frac(p.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return frac((q.x + q.y) * q.z); }
float2 hash22(float2 p) { float3 q = frac(p.xyx * float3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return frac((q.xx + q.yz) * q.zy); }
float vnoise(float2 p)
{
    float2 i = floor(p), f = frac(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    return lerp(lerp(hash12(i), hash12(i + float2(1, 0)), u.x), lerp(hash12(i + float2(0, 1)), hash12(i + 1.0), u.x), u.y);
}
float fbm2(float2 p) { return 0.65 * vnoise(p) + 0.35 * vnoise(p * 2.03 + 7.1); }
float3 hexColor(float h) { return float3(floor(h / 65536.0), floor(frac(h / 65536.0) * 256.0), frac(h / 256.0) * 256.0) / 255.0; }
float luma(float3 c) { return dot(c, float3(0.299, 0.587, 0.114)); }
float idiv(float a, float b) { return floor((a + 0.5) / b); }
float imod(float a, float b) { return a - b * idiv(a, b); }
float fadeOut(float a, float b, float x) { return 1.0 - smoothstep(a, b, x); }
float2 rot2(float2 v, float a) { float c = cos(a), s = sin(a); return float2(c * v.x - s * v.y, s * v.x + c * v.y); }

// Lays a colour with its own coverage over what is there (straight alpha).
void over(inout float3 col, inout float alpha, float3 c, float a)
{
    float na = a + alpha * (1.0 - a);
    col = (c * a + col * alpha * (1.0 - a)) / max(na, 0.0001);
    alpha = na;
}

// ---------------------------------------------------------------------------------------------- the clock and light
static float HOUR, NIGHT, DAY, GOLD, DUSKW, DAWNW, SUNEL, MOONV;
static float3 LIT, MID, SHADE, DEEP, AIR, SKY, SUNC, KEYC, SKYF, BOUNCE, HAZEC;
static float KEYI, AMBI, RIMI;
static float SUNX, SUNY, SUNR, SUNV, MOONX, MOONY, LIGHTX, RIMK;
static float3 LKEY;
static float3 LLOC;  // the key light in the whale being painted (mirrored and tilted with it)

float3 hourMix(float dawn, float day, float gold, float dusk, float night)
{
    float h = HOUR;
    float3 c = hexColor(night);
    c = lerp(c, hexColor(dawn), smoothstep(4.7, 5.9, h));
    c = lerp(c, hexColor(day), smoothstep(6.5, 8.2, h));
    c = lerp(c, hexColor(gold), smoothstep(15.2, 16.7, h));
    c = lerp(c, hexColor(dusk), smoothstep(17.7, 18.6, h));
    c = lerp(c, hexColor(night), smoothstep(19.0, 20.1, h));
    return c;
}
float hourMix1(float dawn, float day, float gold, float dusk, float night)
{
    float h = HOUR;
    float c = night;
    c = lerp(c, dawn, smoothstep(4.7, 5.9, h));
    c = lerp(c, day, smoothstep(6.5, 8.2, h));
    c = lerp(c, gold, smoothstep(15.2, 16.7, h));
    c = lerp(c, dusk, smoothstep(17.7, 18.6, h));
    c = lerp(c, night, smoothstep(19.0, 20.1, h));
    return c;
}

// ---------------------------------------------------------------------------------------------- layout
static float K;      // DIP per design px
static float PX;     // design px per screen pixel
static float B;      // the bar's depth below the horizon line Y = 0, design px
static float R;      // sky drawn above Y = 0, design px
static float W;      // design width
static float HZ;     // the horizon, design px (just under the bar's top edge)
static float FULL;   // 1: laid out over the headroom, 0: everything inside the bar
static float T;      // the clock, seconds
static float BUMPK;  // how lumpy the clouds are inside

// ---------------------------------------------------------------------------------------------- clouds
// Puffs as spherical caps melted together (heights blended by a soft maximum), as in Girl on Cloud.
static float PW, PZ, PCOVER;
static float2 PG;
void puffsBegin() { PW = 0.0; PZ = 0.0; PG = float2(0, 0); PCOVER = 0.0; }
void addPuff(float2 P, float2 cen, float rr, float lift, float squash, float lump)
{
    float2 d = P - cen;
    d.y *= squash;
    float rl = lump > 0.0 ? rr * (1.0 + lump * (vnoise(P / (rr * 0.28) + cen * 0.37) - 0.5)) : rr;
    float q = rl * rl - dot(d, d);
    PCOVER = max(PCOVER, saturate((rl - length(d)) / PX + 0.5));
    if (q <= 0.0) return;
    float z = sqrt(q);
    float w = exp(clamp(6.0 * z / rl + lift, -30.0, 30.0));
    PW += w;
    PZ += (z / rl) * w;
    PG += (-d / max(z, rl * 0.08)) * w;
}
float3 puffNormal(out float edge)
{
    if (PW <= 0.0) { edge = 0.0; return float3(0, 0, 1); }
    float2 g = PG / PW;
    edge = 1.0 - saturate(PZ / PW);
    return normalize(float3(-g, 1.0));
}

// One painted cumulus surface: n its normal, edge how near its rim, low 0 at its base to 1 well up.
float3 shadeCloud(float3 n, float edge, float low, float2 P, float fog, float bsz)
{
    // Cauliflower: little lumps inside every puff, as a bent normal (less at the rim, where the outline already shows)
    float2 bq = P / bsz;
    float2 bump = float2(vnoise(bq), vnoise(bq + float2(5.2, 1.3))) - 0.5;
    if (bsz * K > 2.5) bump += 0.55 * (float2(vnoise(bq * 2.3 + 3.0), vnoise(bq * 2.3 + 9.0)) - 0.5);
    n = normalize(float3(n.xy + bump * BUMPK * (1.0 - 0.5 * edge), n.z));
    // Key light: from the sun's side (low and sideways at the ends of the day, from high up at noon), turning towards
    // it for clouds near it.
    float lx = clamp((LIGHTX - P.x) / (0.3 * W), -1.0, 1.0);
    float el = lerp(0.3, 1.0, SUNEL * SUNV);
    // a low sun stands behind the clouds: the faces turned to us fall into shade, tops and edges catch the light
    float zl = lerp(-0.8, 0.35, el);
    zl = lerp(max(zl, -0.15), zl, exp(-abs(P.x - LIGHTX) / (0.22 * W + 60.0)));      // far from the sun: side light
    float3 L = normalize(float3(lx * lerp(1.0, 0.35, el), el, zl));
    float ndl = dot(n, L);
    // Soft painted values: shade, mid at the turn, light; wide edges so it reads as volume, not cel.
    float3 c = lerp(lerp(DEEP, SHADE, 0.55), SHADE, smoothstep(-0.6, -0.1, ndl));
    c = lerp(c, MID, smoothstep(-0.12, 0.3, ndl));
    c = lerp(c, LIT, smoothstep(0.25, 0.7, ndl));
    // lower in the row the puffs above shade it, but softly: valleys, not dark undersides
    c = lerp(lerp(SHADE, DEEP, 0.35), c, 0.55 + 0.45 * low);
    // Near the sun the tops glow and the thin edges light up (silver lining).
    float near = exp(-abs(P.x - LIGHTX) / (0.22 * W + 60.0));
    float2 toSun = normalize(float2(LIGHTX - P.x, 70.0));
    float rim = edge * edge * edge * saturate(dot(normalize(n.xy + 1e-4), toSun)) * near * RIMK;
    c += SUNC * rim * 1.4;
    c = lerp(c, c * (1.0 + 0.35 * near * RIMK) + SUNC * 0.12 * near * RIMK, smoothstep(0.1, 0.6, ndl));
    // A painter's wet texture inside, never noise on the outline.
    c *= 0.95 + 0.1 * vnoise(P * float2(0.07, 0.13));
    return lerp(c, AIR, fog);
}

// A row of cloud tops along a rolling baseline (design px), gathering into banks and thinning out.
float4 cloudRow(float2 P, float base, float r, float drift, float seed, float fog, float squash, float lumpK)
{
    float cw = r * 1.05;
    float x = P.x + drift;
    float ci = floor(x / cw);
    base += r * 0.6 * (vnoise(float2(x / (cw * 6.0), seed)) - 0.5);
    puffsBegin();
    [unroll] for (int k = -2; k <= 2; k++)
    {
        float c = ci + k;
        float h1 = hash11(c * 13.71 + seed), h2 = hash11(c * 7.31 + seed * 3.1), h3 = hash11(c * 3.17 + seed * 5.3);
        float bank = vnoise(float2(c / 6.0, seed * 1.7));
        float rr = r * (0.45 + 0.75 * h1 * h1) * lerp(0.5, 1.3, bank);
        addPuff(P, float2((c + 0.15 + 0.7 * h2) * cw - drift, base + rr * (0.0 + 0.45 * h3) / squash), rr, 0.0, squash, lumpK);
    }
    float cover = PCOVER;
    float edge;
    float3 n = puffNormal(edge);
    float body = saturate((base - P.y) / PX + 0.5);
    if (PW <= 0.0 && body > 0.0)
    {
        float deep = saturate((base - P.y) / (r * 1.4));
        n = normalize(float3(0.0, -0.12 - 0.4 * deep, 0.85));
        edge = 0.0;
    }
    cover = max(cover, body);
    float low = smoothstep(base - r * 0.4, base + r * 0.9, P.y);
    return float4(shadeCloud(n, edge, low, P, fog, r * 0.46), cover);
}

// A cumulus tower: puffs stacked from the sea of clouds up to its top, a lopsided crown, slowly billowing.
float4 tower(float2 P, float cx, float wide, float top, float seed)
{
    float base = HZ - 6.0;
    float height = max(top - base, 1.0);
    if (abs(P.x - cx) > wide * 1.15 || P.y > top + 0.3 * wide) return float4(0, 0, 0, 0);
    puffsBegin();
    [unroll] for (int i = 0; i < 9; i++)
    {
        float t = i / 8.0;
        float hs = hash11(seed * 17.0 + i * 3.7), hv = hash11(seed * 29.0 + i * 1.3);
        float rr = lerp(0.38, 0.16, t) * wide * (0.75 + 0.5 * hs);
        float spread = wide * 0.55 * (1.0 - 0.7 * t);
        float bill = sin(T * 0.05 + i * 1.7 + seed) * 0.03 * wide;
        float2 cen = float2(cx + (hv - 0.5) * 2.0 * spread + (t - 0.5) * wide * 0.2 + bill,
                            base + t * (height - rr) + rr * 0.35 + bill * 0.5);
        addPuff(P, cen, rr, t * 1.5, 1.06, 0.26);
    }
    float cover = PCOVER;
    if (cover <= 0.0) return float4(0, 0, 0, 0);
    float edge;
    float3 n = puffNormal(edge);
    float low = smoothstep(base, base + height * 0.6, P.y);
    return float4(shadeCloud(n, edge, low, P, 0.12, wide * 0.16), cover);
}

// ---------------------------------------------------------------------------------------------- the whale
// The body profile (WH, WM above) read with Catmull-Rom; value and slope.
float2 tabEval(float t, int which)
{
    float x = saturate(t) * 24.0;
    int i = min((int)floor(x), 23);
    float f = x - i;
    int i0 = max(i - 1, 0), i2 = i + 1, i3 = min(i + 2, 24);
    float p0, p1, p2, p3;
    if (which == 0) { p0 = WH[i0]; p1 = WH[i]; p2 = WH[i2]; p3 = WH[i3]; }
    else { p0 = WM[i0]; p1 = WM[i]; p2 = WM[i2]; p3 = WM[i3]; }
    float a = 2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3;
    float b = -p0 + 3.0 * p1 - 3.0 * p2 + p3;
    float v = 0.5 * (2.0 * p1 + (p2 - p0) * f + a * f * f + b * f * f * f);
    float dv = 0.5 * ((p2 - p0) + 2.0 * a * f + 3.0 * b * f * f) * 24.0;   // per unit t
    return float2(v, dv);
}

// The whale's lighting: key (sun or moon), sky above, cloud bounce below, rim, gloss.
float3 shadeSkin(float3 N, float3 alb, float gloss, float occl)
{
    float ndl = dot(N, LLOC);
    float wrap = saturate((ndl + 0.2) / 1.2);
    float3 c = alb * KEYC * (wrap * sqrt(wrap) * KEYI * occl);
    // sky light from above and the side, warm bounce off the cloud sea only on what faces down
    c += alb * lerp(SKYF * 0.75, BOUNCE * 1.15, saturate(-N.y * 1.6 - 0.35)) * AMBI * lerp(0.6, 1.0, occl);
    float facing = saturate(N.z);
    float2 nxy = normalize(N.xy + float2(1e-4, 0));
    float2 lxy = normalize(LLOC.xy + float2(1e-4, 0));
    // rim: the edge turned to the light glows, and the back's top edge catches the bright air above
    float edge3 = pow(1.0 - facing, 3.0);
    float rimv = edge3 * (0.25 + 0.75 * saturate(dot(nxy, lxy)));
    c += KEYC * rimv * RIMI * occl;
    c += lerp(SKYF, KEYC, 0.35) * pow(1.0 - facing, 2.5) * saturate(N.y) * 0.55 * RIMI;
    // the sky's reflection on the upper body (it is glossy wet skin): a cool sheen
    c += SKYF * saturate(N.y * 0.8 + 0.2) * (1.0 - edge3) * 0.07;
    float3 Hh = normalize(LLOC + float3(0, 0, 1));
    c += KEYC * pow(saturate(dot(N, Hh)), 30.0) * gloss * KEYI * occl;
    return c;
}

struct WhaleOut { float4 c; float body; float spine; };

// Paints a whale. c: its centre (the spine at s = SC), design px; L: body length (snout to fluke root); face: +1 swims
// right, -1 left; pitch: nose up (radians); psi: the stroke's phase; amp: the stroke at the fluke root (body lengths);
// glowK: the night glow of its spots; calf: 1 for the calf (rounder, paler, no barnacles).
float4 paintWhale(float2 P, float2 c, float L, float face, float pitch, float psi, float amp, float glowK, float calf)
{
    float2 q = P - c;
    q.x *= face;
    float cp = cos(pitch), sp = sin(pitch);
    float2 l = float2(q.x * cp + q.y * sp, -q.x * sp + q.y * cp) / L;     // body lengths: x forward, y up
    if (l.x < -0.86 || l.x > 0.5 || abs(l.y) > 0.36) return float4(0, 0, 0, 0);
    float pxl = PX / L;                                                    // a screen pixel in body lengths
    float3 col = float3(0, 0, 0);
    float a = 0.0;

    // The light, in this whale's frame (mirrored when it swims left, tilted with it).
    float3 Lw = LKEY;
    // world -> local: mirror x, rotate by -pitch
    float2 lk = float2(Lw.x * face, Lw.y);
    lk = float2(lk.x * cp + lk.y * sp, -lk.x * sp + lk.y * cp);
    float3 Ll = float3(lk, Lw.z);
    LLOC = normalize(Ll);

    float s = SC - l.x;
    float sc0 = clamp(s, 0.0004, 1.0);
    float t = sqrt(sc0);
    float2 hv = tabEval(t, 0);
    float2 mv = tabEval(t, 1);
    float2 mc = tabEval(sqrt(SC), 1);
    float h = max(hv.x, 0.0) * lerp(1.0, 1.12, calf);
    float dh = clamp(hv.y / (2.0 * t), -4.0, 4.0) * lerp(1.0, 1.12, calf);
    // The spine: traced camber, the stroke as a wave running to the flukes, the tail carried a little higher.
    float env = smoothstep(0.28, 1.0, s);
    env *= env;
    float denv = 2.0 * sqrt(env) * (s > 0.28 && s < 1.0 ? 6.0 * ((s - 0.28) / 0.72) * (1.0 - (s - 0.28) / 0.72) / 0.72 : 0.0);
    float KW = 2.4;
    float wave = amp * sin(psi - KW * s) + 0.034;
    float m = mv.x - mc.x + env * wave;
    float dm = mv.y / (2.0 * t) + denv * wave - env * amp * KW * cos(psi - KW * s);
    dm = clamp(dm, -3.0, 3.0);
    float slope = sqrt(1.0 + dm * dm);

    // ---- the far pectoral fin, behind the body (its root hidden by the belly)
    {
        float2 root = float2(SC - 0.336, -0.150 - mc.x + 0.004);
        float ang = 3.59 + 0.07 * sin(psi + 0.9);
        float2 dir = float2(cos(ang), sin(ang));
        float2 pr = float2(-dir.y, dir.x);
        float2 d = l - root;
        float al = dot(d, dir) / 0.135, ac = dot(d, pr);
        float w = 0.024 * sqrt(saturate(1.0 - pow(saturate(al), 3.0))) * (1.0 - 0.25 * saturate(al));
        float dd = max(abs(ac) - w, max(-al * 0.135, (al - 1.0) * 0.135));
        float cv = saturate(0.5 - dd / pxl) * step(-0.3, al);
        if (cv > 0.0)
        {
            float nb = clamp(ac / max(w, 1e-4), -1.0, 1.0);
            float3 N = normalize(float3(pr * nb * 0.6 + float2(0.45, -0.7), 0.35));
            float3 alb = lerp(hexColor(0x3A5878), hexColor(0xA89482), 0.25);
            float3 fc = shadeSkin(N, alb, 0.2, 1.0) * 0.9;
            fc *= 0.92 + 0.12 * vnoise(float2(al * 9.0, ac * 120.0));
            over(col, a, fc, cv);
        }
    }

    // ---- the flukes: a plane seen at a slant, turned by the stroke
    {
        float2 f0 = float2(SC - 1.0, tabEval(1.0, 1).x - mc.x + amp * sin(psi - KW) + 0.034);
        float m1 = tabEval(1.0, 1).y * 0.5 - amp * KW * cos(psi - KW);
        float beta = atan2(m1, -1.0);                                   // the tail's direction, local
        float theta = 0.42 + 0.40 * sin(psi - KW - 1.2);               // pitch of the flukes against the tail (down +)
        float2 D = float2(cos(beta + theta), sin(beta + theta));
        // the span's axis as seen: mostly along the tail, tipped up a little (we look from a little below the flukes)
        float2 Pl = 0.87 * float2(cos(beta - 0.26), sin(beta - 0.26));
        float2 dlt = l - f0;
        float det = D.x * Pl.y - D.y * Pl.x;
        float detc = (det >= 0.0 ? 1.0 : -1.0) * max(abs(det), 0.07);
        float u = (dlt.x * Pl.y - dlt.y * Pl.x) / detc;
        float lat = (D.x * dlt.y - D.y * dlt.x) / detc;
        float LT = 0.118, UT = 0.112, UN = 0.058;
        float qq = abs(lat) / LT;
        float ule = UT * pow(saturate(qq), 2.6);                        // leading edge: out along the span, swept back at the tip
        float ute = UN + (UT - UN) * pow(saturate(qq), 0.32);           // trailing edge: bowed back, to the notch
        float dd = max(max(ule - u, u - ute), (qq - 1.0) * LT * 0.6);
        dd = max(dd, -u - 0.02);
        float sc = abs(detc) / 0.87;
        float cv = saturate(0.5 - dd * max(sc, 0.35) / pxl);
        if (cv > 0.0)
        {
            // the near lobe shows its blue-grey upper side to the sky, the far lobe its paler underside to the low sun
            float nearL = smoothstep(-0.01, 0.01, lat);
            float2 upv = float2(-D.y, D.x);
            if (upv.y < 0.0) upv = -upv;
            float lead = saturate(1.0 - (u - ule) / 0.025);
            float2 nxy = lerp(-upv * 0.7 + float2(0.2, 0.0), upv * 0.6, nearL) - D * lead * 0.45;
            float3 N = normalize(float3(nxy, lerp(0.45, 0.65, nearL)));
            float3 alb = lerp(hexColor(0x5E5650), hexColor(0x34537A), nearL);
            alb *= 0.9 + 0.2 * vnoise(float2(u * 60.0, lat * 60.0));
            float3 fc = shadeSkin(N, alb, 0.35, 1.0);
            fc *= (1.0 - 0.2 * saturate((u - ute + 0.01) / 0.01)) * lerp(0.5 + 0.35 * saturate(qq), 1.0, nearL);   // trailing edge darker; far lobe dim at the root
            over(col, a, fc, cv);
        }
    }

    // ---- the body
    float dy = l.y - m;
    float dB = (abs(dy) - h) / slope;
    dB = max(dB, -s);
    dB = max(dB, s - 1.0);
    // the dorsal fin, a small hooked sail on the back
    float hgt = dy - h;
    float dorsal = 0.0;
    {
        float sl = 0.622, st = 0.712, ht = 0.026;
        float k = saturate(hgt / ht);
        float sle = sl + (st - 0.004 - sl) * pow(k, 0.62);
        float ste = st + 0.002 * k * k;
        float dd = max(max(sle - s, s - ste), hgt - ht);
        dd = max(dd, -hgt - 0.01);
        dorsal = saturate(0.5 - dd / pxl);
    }
    float cb = saturate(0.5 - dB / pxl);
    float cAll = max(cb, dorsal * (1.0 - calf));
    if (cAll > 0.0)
    {
        float v = clamp(dy / max(h, 1e-4), -1.0, 1.0);
        float nz = sqrt(saturate(1.0 - v * v));
        // normal of a body of revolution along a bending spine (local frame), then tilted by nothing more
        float na = -dh;                                    // along the body towards the tail
        float2 Tt = float2(-1.0, dm) / slope;              // towards the tail
        float2 Uu = float2(dm, 1.0) / slope;               // up across the body
        float2 nxy = Tt * na * nz + Uu * v;
        float3 N = normalize(float3(nxy, nz));
        if (dorsal > cb) N = normalize(float3(0.2, 0.5, 0.8));

        // surface coordinates for patterns: along the body, and round it
        float ang = asin(v);
        float2 sp2 = float2(s, ang * h);

        // albedo: dark blue back, mottled lighter grey-blue sides, the pale grooved throat and belly
        float mot = fbm2(sp2 * float2(26.0, 70.0) + 3.0);
        float mot2 = vnoise(sp2 * float2(70.0, 160.0));
        float3 alb = lerp(hexColor(0x1F4672), hexColor(0x3C6494), saturate(0.2 + 0.8 * smoothstep(0.4, 0.75, mot)) * 0.8);
        alb = lerp(alb, alb * 1.12 + float3(0.02, 0.025, 0.03), smoothstep(0.62, 0.8, mot2) * 0.4);
        alb = lerp(alb, hexColor(0x22406A), smoothstep(0.3, 0.95, v) * 0.3);           // a deeper blue along the top
        // the mouth line (traced): straight back from the snout, then curving down just behind and under the eye
        float vm = s < 0.22 ? 0.27 - 0.25 * s : (s < 0.27 ? lerp(0.215, -0.09, smoothstep(0.22, 0.27, s)) : lerp(-0.09, -0.17, smoothstep(0.27, 0.32, s)));
        // the throat: below the mouth line in front, narrowing to a pale belly band towards the tail
        float paleTop = s < 0.30 ? vm : lerp(-0.16, -0.78, smoothstep(0.30, 0.62, s));
        paleTop = s < 0.62 ? paleTop : lerp(-0.78, -0.86, smoothstep(0.62, 1.0, s));
        float pale = 1.0 - smoothstep(paleTop - 0.10, paleTop + 0.06, v);
        // the flank darkest just above the pale belly (the body turning away from the sky), never an olive mix
        float bq = (v - paleTop - 0.2) / 0.14;
        float band = exp(-bq * bq);
        alb *= 1.0 - 0.28 * band * (1.0 - pale);
        float3 throat = hexColor(0xD4B494) * (0.92 + 0.12 * mot);
        alb = lerp(alb, throat, pale * lerp(0.92, 0.75, calf));

        // ventral grooves: lines across the pale throat from the chin, converging towards the navel
        float groove = 0.0, ridge = 0.0;
        if (s > 0.01 && s < 0.6 && v < vm)
        {
            float vt = s < 0.30 ? vm : lerp(vm, -0.98, smoothstep(0.30, 0.6, s));
            float wfield = (v + 1.0) / max(vt + 1.0, 0.02);
            float NG = 13.0;
            float spacePx = (vt + 1.0) * h / NG / pxl * sqrt(saturate(1.0 - v * v) + 0.05);
            float vis = smoothstep(1.6, 3.2, spacePx) * (1.0 - smoothstep(0.45, 0.6, s)) * smoothstep(0.01, 0.05, s);
            float g = frac(wfield * NG + 0.12 * sin(s * 37.0));
            float gd = min(g, 1.0 - g) * spacePx;                         // px to the nearest groove
            float inside = 1.0 - smoothstep(0.92, 1.0, wfield);
            groove = vis * saturate(1.0 - gd / 0.75) * inside;
            ridge = vis * saturate(1.0 - abs(g - 0.3) * spacePx / 0.9) * inside;
        }

        // barnacles and pale scars on the back and head
        float spots = 0.0;
        if (calf < 0.5)
        {
            float2 cell = sp2 * float2(1.0, 1.0) / 0.011;
            float2 ci = floor(cell);
            float2 hp = hash22(ci);
            float dens = smoothstep(0.35, 0.7, vnoise(ci * 0.23 + 5.0));
            float2 off = (hp - 0.5) * 0.7;
            float rr = (0.12 + 0.2 * hash12(ci + 9.0)) * 0.011;
            float dd = length((frac(cell) - 0.5 - off) * 0.011) - max(rr, pxl * 0.55);
            spots = saturate(0.5 - dd / pxl) * step(0.93, hp.x * (0.35 + 0.65 * dens) + 0.15 * hp.y) * smoothstep(-0.6, -0.1, v) * (1.0 - pale);
            spots *= saturate(rr / pxl * 1.4);
        }
        alb = lerp(alb, hexColor(0xB9C2C8), spots * 0.8);

        // the mouth line and the eye
        float mouthD = abs(v - vm) * h;
        float mouth = (1.0 - smoothstep(pxl * 0.5, pxl * 1.4, mouthD)) * step(0.004, s) * (1.0 - smoothstep(0.30, 0.33, s));
        float2 eyeP = float2(0.271, 0.035);
        float2 de = float2(s - eyeP.x, v * h - eyeP.y * h);
        float er = max(0.0058, pxl * 1.05);
        float eye = saturate(0.5 - (length(de) - er) / pxl);
        // the fold round it: a dark crease above and behind, a lit lower lid
        float lidD = length(de * float2(0.8, 1.3)) - er * 2.3;
        float lid = saturate(1.0 - abs(lidD) / max(pxl, er * 0.45)) * (1.0 - eye) * smoothstep(-0.3, 0.6, de.y / er);

        float gloss = lerp(0.55, 0.25, pale);
        float occl = 1.0;
        float3 bc = shadeSkin(N, alb, gloss, occl);
        bc *= 1.0 - groove * 0.45;
        bc += ridge * 0.08 * KEYC * saturate(dot(N, LLOC) + 0.3);
        bc = lerp(bc, bc * 0.35, mouth * 0.85);
        bc = lerp(bc, bc * 0.7, lid * 0.5);
        // the blowholes behind their splash guard: a dark pair of slits on top of the head
        float2 bhq = float2((s - 0.212) / 0.022, (v - 0.94) / 0.07);
        bc *= 1.0 - 0.45 * exp(-dot(bhq, bhq)) * (1.0 - calf);
        float3 eyeC = lerp(hexColor(0x1A120C), hexColor(0x3C2E23), 0.4);
        float spec = saturate(0.5 - (length(de - float2(0.0025, 0.0025)) - er * 0.35) / pxl);
        eyeC += spec * 0.35 * KEYC;
        bc = lerp(bc, eyeC, eye);

        // bioluminescent spots along the sides at night
        if (glowK > 0.001)
        {
            float2 gc = float2(s / 0.026, v * 3.0);
            float2 gi = floor(gc);
            float gh = hash12(gi + 31.0);
            float2 gd = (frac(gc) - 0.5) * float2(0.026, 0.11);
            float gr = length(gd / float2(1.0, 1.4)) / max(0.0035, pxl * 0.9);
            float lane = (abs(gi.y - 0.0) < 0.5 || abs(gi.y + 1.0) < 0.5) ? 1.0 : 0.0;
            float pulse = 0.55 + 0.45 * sin(T * 0.9 - s * 9.0 + gh * 6.0);
            float g = exp(-gr * gr * 1.2) * step(0.35, gh) * lane * pulse * (1.0 - pale * 0.5);
            bc += hexColor(0x7FE6FF) * g * glowK * 2.2;
        }
        over(col, a, bc, cAll);
    }

    // ---- the near pectoral fin, in front of the body
    {
        float2 root = float2(SC - 0.427, -0.086 - mc.x);
        float ang = 3.704 + 0.09 * sin(psi + 0.4) + 0.03 * sin(T * 0.21);
        float lf = 0.29;
        float2 dir = float2(cos(ang), sin(ang));
        float2 pr = float2(-dir.y, dir.x);                 // towards the leading edge (forward and down)
        float2 d = l - root;
        float al = dot(d, dir) / lf, acc = dot(d, pr);
        float aa = saturate(al);
        // half-widths measured off the mockup (finfit.py): a broad shoulder on the leading side near the root,
        // knobbly tubercles along it, the trailing side straighter
        float wt = 0.030 * pow(saturate(1.0 - pow(aa, 2.5)), 0.6);
        float wlead = 0.052 * pow(saturate(1.0 - pow(aa, 2.2)), 0.55) * (0.72 + 0.28 * saturate(al / 0.2)) * (1.0 - 0.15 * aa);
        wlead += 0.0028 * abs(sin(aa * PI * 10.0)) * (1.0 - aa * 0.6);
        float side = acc >= 0.0 ? wlead : wt;
        float dd = max(max(abs(acc) - side, -al * lf - 0.03), (al - 1.0) * lf);
        float cv = saturate(0.5 - dd / pxl) * smoothstep(-0.1, 0.06, al);       // the root melts into the body
        float wl = side;
        if (cv > 0.0)
        {
            float nb = clamp(acc / max(wl, 1e-4), -1.0, 1.0);
            float3 N = normalize(float3(pr * nb * 0.75 + float2(0.0, 0.28), sqrt(saturate(1.0 - nb * nb * 0.56)) + 0.2));
            float3 alb = lerp(hexColor(0x26446A), hexColor(0x47668C), vnoise(float2(aa * 14.0, acc * 160.0)));
            alb = lerp(alb, hexColor(0x9AA6B2), smoothstep(0.55, 1.0, nb) * 0.35);       // paler leading edge
            float3 fc = shadeSkin(N, alb, 0.4, 1.0);
            // root merges into the body: a soft crease
            fc *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.14, al));
            over(col, a, fc, cv);
        }
    }
    float mxc = max(col.r, max(col.g, col.b));
    col /= 1.0 + max(mxc - 0.8, 0.0) * 0.9;                    // highlights compressed, hue kept
    return float4(col, a);
}

// ---------------------------------------------------------------------------------------------- the lighthouse
// On a craggy islet poking out of the clouds (design px; lx its x). Straight colour and cover.
float4 lighthouse(float2 P, float lx, float lamp)
{
    float2 q = P - float2(lx, 7.5);                        // raised so the rock stands clear of the middle row
    if (q.x < -26.0 || q.x > 40.0 || q.y > 24.0 || q.y < -34.0) return float4(0, 0, 0, 0);
    float3 col = float3(0, 0, 0);
    float a = 0.0;
    float sunSide = LIGHTX > lx ? 1.0 : -1.0;
    // the rock: steep to the left, a long ragged slope to the right into the clouds, as in the mockup
    float ax = q.x + 4.0;
    float rn = fbm2(float2(q.x * 0.21, 3.1));
    float rt = -3.5 - (ax < 0.0 ? 11.0 * pow(abs(ax) / 14.0, 1.5) : 14.0 * pow(abs(ax) / 32.0, 1.2)) + 2.6 * (rn - 0.5);
    float rock = saturate((rt - q.y) / PX + 0.5);
    if (rock > 0.0)
    {
        float slope = (fbm2(float2((q.x + 0.6) * 0.21, 3.1)) - rn) * 3.0 / 0.6 - (ax < 0.0 ? -0.9 : 0.42);
        float2 n2 = normalize(float2(-slope, 1.0));
        float crag = fbm2(q * float2(0.45, 0.6) + 7.0);
        float lit = saturate(n2.x * sunSide * 0.8 + n2.y * 0.35 + (crag - 0.5) * 0.9);
        float3 rc = lerp(hexColor(0x2E2822), hexColor(0x5A4C3A), crag);
        rc = lerp(rc, hexColor(0x55562E), smoothstep(0.6, 0.8, fbm2(q * 0.3 + 2.0)) * 0.35);   // tufts of grass
        float topEdge = 1.0 - smoothstep(0.0, 2.2, rt - q.y);
        rc = rc * (0.55 + 0.6 * AMBI) + KEYC * KEYI * 0.32 * lit * (0.5 + 0.5 * topEdge) * rc * 2.0;
        over(col, a, rc, rock);
    }
    // the tower: white, tapering, lit on the sun's side
    float y0 = -5.5, y1 = 14.0;
    float tq = saturate((q.y - y0) / (y1 - y0));
    float hw = lerp(2.7, 1.95, tq);
    float body = saturate((hw - abs(q.x)) / PX + 0.5) * saturate((q.y - y0) / PX + 0.5) * saturate((y1 - q.y) / PX + 0.5);
    float nx = clamp(q.x / hw, -1.0, 1.0);
    float cyl = saturate(0.5 + 0.5 * (nx * sunSide * 0.85 + sqrt(saturate(1.0 - nx * nx)) * 0.3));
    float3 white = hexColor(0xEDE6DA);
    float3 tc = white * (lerp(SKYF * 0.55 + 0.12, KEYC * KEYI * 0.75, cyl) + 0.1);
    float win = (abs(q.x) < 0.45 && abs(q.y - 4.0) < 0.8) ? 1.0 : 0.0;
    tc = lerp(tc, hexColor(0x2A2826), win * smoothstep(1.2, 2.0, 1.0 / PX));
    over(col, a, tc, body);
    // the gallery, the lantern room, the cap
    float gal = saturate((2.9 - abs(q.x)) / PX + 0.5) * saturate((q.y - 14.0) / PX + 0.5) * saturate((15.2 - q.y) / PX + 0.5);
    over(col, a, hexColor(0x2C2A28) + KEYC * 0.12 * saturate(q.y - 14.6), gal);
    float lan = saturate((1.55 - abs(q.x)) / PX + 0.5) * saturate((q.y - 15.2) / PX + 0.5) * saturate((18.6 - q.y) / PX + 0.5);
    float3 glass = lerp(hexColor(0x3A3530) + KEYC * 0.25 * SUNV * (1.0 - SUNEL), hexColor(0xFFE2A0) * 1.1, lamp);
    over(col, a, glass, lan);
    float cy = saturate((q.y - 18.6) / 2.6);
    float cw = 1.9 * sqrt(saturate(1.0 - cy * cy));
    float cap = saturate((cw - abs(q.x)) / PX + 0.5) * saturate((q.y - 18.6) / PX + 0.5) * saturate((21.2 - q.y) / PX + 0.5);
    cap = max(cap, saturate((0.35 - abs(q.x)) / PX + 0.3) * saturate((q.y - 21.0) / PX + 0.5) * saturate((22.6 - q.y) / PX + 0.5));
    over(col, a, hexColor(0x24221F) + KEYC * 0.1 * saturate(nx * sunSide), cap);
    return float4(col, a);
}

// ---------------------------------------------------------------------------------------------- birds
// A loose flock of seabirds wheeling round a point that follows the whale. Birds behind the whale go into back, those
// in front into front (straight colour, cover). span: how far they wheel; n: how many.
void flock(float2 P, float2 ctr, float span, float n, inout float4 back, inout float4 front)
{
    float3 cTop = lerp(float3(0.9, 0.92, 0.95), KEYC, 0.35) * lerp(0.75, 1.05, SUNV);
    float3 cUnder = lerp(SHADE, SKYF, 0.4) * 0.9;
    [loop] for (int i = 0; i < 10; i++)
    {
        if (i >= (int)n) break;
        float hi = hash11(i * 5.31 + 1.7), hj = hash11(i * 2.97 + 4.1);
        float per = 9.0 + 7.0 * hi;
        float th = T * 2.0 * PI / per + hj * 6.283;
        float2 rad = float2(span * (0.35 + 0.65 * hj), span * (0.04 + 0.05 * hi));
        float2 bp = ctr + float2(cos(th) * rad.x, sin(th) * rad.y + (hi - 0.5) * span * 0.1 + 3.0 * sin(T * 0.7 + i));
        float depth = sin(th) + 0.1;                                    // a few more on our side of the whale
        float ws = lerp(3.8, 5.4, hi) * (1.0 + 0.2 * depth);           // half wingspan
        float2 q = P - bp;
        if (abs(q.x) > ws + 2.0 || abs(q.y) > ws + 2.0) continue;
        float glide = smoothstep(0.3, 0.7, sin(T * 0.55 + i * 1.3));
        float fl = lerp(sin(T * (11.0 + 4.0 * hj) + i * 2.1), 0.2, glide);
        float ax = abs(q.x) / ws;
        float A = 0.7 + 0.4 * fl, Bc = 0.85 - 0.15 * fl;
        float wy = ws * (A * ax - Bc * ax * ax);
        float thick = max(0.45 * PX, 0.55) * (1.0 - 0.55 * ax);
        float wing = saturate(1.0 - (abs(q.y - wy) - thick) / PX) * (1.0 - smoothstep(0.92, 1.05, ax));
        float bod = saturate(0.5 - (length(q / float2(1.4, 0.75)) - 1.0) * 0.75 / PX);
        float cv = max(wing, bod) * saturate(0.6 + 0.6 * depth + 0.4);
        float3 bc = lerp(cUnder, cTop, saturate(0.55 + 0.6 * fl * (1.0 - ax) + 0.3 * (q.y - wy)));
        if (depth > 0.0) over(front.rgb, front.a, bc, cv);
        else over(back.rgb, back.a, bc, cv);
    }
}

// ---------------------------------------------------------------------------------------------- passers-by
// A hot-air balloon far away (c its centre, s its radius): striped gores, lit on the sun's side, a basket under it.
float4 balloon(float2 P, float2 c, float s)
{
    float2 q = (P - c) / s;
    if (abs(q.x) > 1.4 || q.y < -2.0 || q.y > 1.4) return float4(0, 0, 0, 0);
    float3 col = float3(0, 0, 0);
    float a = 0.0;
    float wy = q.y < 0.0 ? sqrt(saturate(1.0 - q.y * q.y)) * (1.0 + q.y * 0.42) : sqrt(saturate(1.0 - q.y * q.y));
    float env = saturate((wy - abs(q.x)) * s / PX + 0.5) * step(-1.02, q.y);
    float u = clamp(q.x / max(wy, 0.05), -1.0, 1.0);
    float gore = floor((asin(u) / PI + 0.5) * 6.0);
    float3 gc = imod(gore, 3.0) == 0.0 ? hexColor(0xD8483C) : (imod(gore, 3.0) == 1.0 ? hexColor(0xF2C04A) : hexColor(0xF2EEE6));
    float3 N = normalize(float3(u, q.y * 0.8, sqrt(saturate(1.0 - u * u)) + 0.2));
    float lit = saturate(dot(N, normalize(float3(LKEY.x, LKEY.y, 0.4))) * 0.8 + 0.35);
    over(col, a, gc * (lerp(SKYF * 0.5, KEYC * 1.1, lit) + 0.08), env);
    float bsk = saturate((0.26 - abs(q.x)) * s / PX + 0.5) * saturate((q.y + 1.68) * s / PX + 0.5) * saturate((-1.38 - q.y) * s / PX + 0.5);
    over(col, a, hexColor(0x5A3A22) * (0.6 + 0.5 * lit), bsk);
    float2 r1 = float2(-0.36 + 0.12 * saturate((-1.02 - q.y) / 0.36), 0.0), r2 = float2(-r1.x, 0.0);
    float rope = (q.y < -1.0 && q.y > -1.4) ? saturate(1.0 - (min(abs(q.x - r1.x), abs(q.x - r2.x)) * s - 0.15) / PX) : 0.0;
    over(col, a, hexColor(0x3A2C22), rope * 0.7);
    return float4(col, a);
}

float triEdge(float2 p, float2 a, float2 b) { float2 e = b - a; return (e.x * (p.y - a.y) - e.y * (p.x - a.x)) / length(e); }
float tri(float2 p, float2 a, float2 b, float2 c)
{
    float d = min(min(triEdge(p, a, b), triEdge(p, b, c)), triEdge(p, c, a));
    return saturate(d / PX + 0.5);
}

// A paper plane gliding by (c its centre, dir +1 flying right, s its length).
float4 paperPlane(float2 P, float2 c, float dir, float s, float roll)
{
    float2 q = (P - c) / s;
    q.x *= dir;
    if (abs(q.x) > 0.7 || abs(q.y) > 0.4) return float4(0, 0, 0, 0);
    float3 col = float3(0, 0, 0);
    float a = 0.0;
    float2 nose = float2(0.55, 0.0);
    float lift = 0.2 + 0.06 * roll;
    float w1 = tri(q * s, nose * s, float2(-0.45, lift) * s, float2(-0.4, 0.02) * s);
    float w2 = tri(q * s, nose * s, float2(-0.4, 0.02) * s, float2(-0.48, -0.1 - 0.05 * roll) * s);
    float3 paper = hexColor(0xF4F1EA);
    over(col, a, paper * (SKYF * 0.4 + KEYC * 0.55 + 0.1), w2);
    over(col, a, paper * (SKYF * 0.3 + KEYC * 0.85 + 0.12), w1);
    return float4(col, a);
}

// ---------------------------------------------------------------------------------------------- the spout
// The whale's blow: a bushy column of mist from its blowhole that rises, spreads, sparkles in the light and drifts
// behind as the whale swims on. hole: the blowhole when it blew; age: seconds since.
float4 spout(float2 P, float2 hole, float age, float face, float topY)
{
    float hgt = 27.0 * (1.0 - exp(-age * 3.0));
    float2 q = P - hole;
    q.x += face * (q.y * 0.28 + age * 2.5);                            // leaning back, left behind
    if (q.y < -2.0 || q.y > hgt + 8.0 || abs(q.x) > 26.0) return float4(0, 0, 0, 0);
    float yy = max(q.y, 0.0);
    float w = 1.3 + 0.42 * yy + 2.5 * smoothstep(0.5, 1.0, yy / max(hgt, 1.0)) + age * 1.4;
    float n = fbm2(float2(q.x * 0.35, q.y * 0.3 - T * 2.2) + age);
    float dens = (1.0 - smoothstep(w * 0.5, w * 1.15, abs(q.x) + (n - 0.5) * w * 0.8));
    dens *= smoothstep(-1.5, 1.0, q.y) * (1.0 - smoothstep(hgt * 0.75, hgt + 6.0, q.y + (n - 0.5) * 6.0));
    float life = smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(2.6, 7.5, age));
    dens *= life * (0.55 + 0.45 * n) * fadeOut(topY - 14.0, topY - 2.0, P.y);
    // glints of the low sun in the droplets
    float2 gc = floor(P * K * 0.7 + float2(0.0, -T * 6.0));
    float glint = step(0.93, hash12(gc + floor(T * 4.0))) * dens * 1.4;
    float3 mc = lerp(MID, LIT, 0.7) * 0.85 + KEYC * 0.25 + KEYC * glint;
    return float4(mc, saturate(dens * 1.1 + glint * 0.3));
}

// Cloud spray where the whale breaks the cloud tops: wisps thrown up and falling back.
float splashMist(float2 P, float xc, float yc, float w, float amt)
{
    if (amt <= 0.001) return 0.0;
    float2 q = (P - float2(xc, yc)) / float2(w, w * 0.2);
    if (dot(q, q) > 9.0) return 0.0;
    float n = fbm2(P * float2(0.11, 0.16) + float2(T * 0.3, -T * 1.1));
    return amt * exp(-dot(q, q) * 1.1) * smoothstep(0.15, 0.85, n + 0.3 - 0.25 * max(q.y, 0.0)) * exp(-max(q.y, 0.0) * 0.8);
}

// ---------------------------------------------------------------------------------------------- main
float4 main(float2 uv : TEXCOORD) : COLOR
{
    float BAR = size.y;
    bool bottom = TOPTEST ? false : bottomEdge > 0.5;
    float room = TOPTEST ? 0.0 : headroom();
    float yb = (1.0 - uv.y) * BAR;                     // DIP up from the bar's lower edge, up on the screen
    if (yb < -0.5) return paint(float3(0, 0, 0), 0.0); // a top taskbar's room below it: left empty
    FULL = (bottom && room > 20.0) ? 1.0 : 0.0;
    float BIN = 24.0, RIN = 32.0;
    if (FULL > 0.5) { K = room / 96.0; B = BAR / K; R = 96.0; }
    else { K = BAR / (BIN + RIN); B = BIN; R = RIN; }
    PX = 1.0 / K;
    W = size.x / K;
    HZ = -4.0;
    if (FULL < 0.5 && yb > BAR + 0.5) return paint(float3(0, 0, 0), 0.0);   // laid out in the bar: nothing outside it
    float2 P = float2(uv.x * size.x / K, (FULL > 0.5) ? (yb - BAR) / K : yb / K - BIN);
    T = time + TSHIFT;
    BUMPK = 1.0;

    // ---- music (a garnish), or the calm inputs of no music
    float lvl = saturate(level), bt = saturate(beat), pl = playing;
    if (NOMUSIC) { lvl = 0.16 + 0.03 * sin(T * 0.8); bt = 0.0; pl = 0.0; }

    // ---- the hour and its light
    HOUR = frac(hourNow() / 24.0) * 24.0;
    if (POSE && HOUR_TEST < 0.0) HOUR = 17.0;
    NIGHT = saturate(1.0 - smoothstep(4.7, 5.9, HOUR) + smoothstep(19.0, 20.1, HOUR));
    float tS = (HOUR - 5.9) / 12.3;
    SUNEL = max(sin(PI * saturate(tS)), 0.0);
    SUNV = smoothstep(-0.02, 0.03, tS) * (1.0 - smoothstep(0.97, 1.02, tS));
    SUNX = W * lerp(0.03, 0.97, saturate(tS));
    SUNY = HZ - 3.0 + 150.0 * pow(SUNEL, 1.6);
    SUNR = 5.5;
    float tM = frac((HOUR - 18.6) / 24.0) * 24.0 / 11.6;
    MOONV = smoothstep(0.0, 0.05, tM) * (1.0 - smoothstep(0.95, 1.0, tM)) * NIGHT;
    MOONX = W * lerp(0.08, 0.92, saturate(tM));
    MOONY = HZ + 26.0 + 40.0 * sin(PI * saturate(tM));

    //                   dawn      day       golden    dusk      night
    LIT    = hourMix(0xFFE0D6, 0xFCFCFA, 0xFFD67A, 0xF6B08C, 0xB4C2E6);
    MID    = hourMix(0xE2B8C8, 0xDCE5F0, 0xD99A5E, 0xB4849E, 0x6E7CAC);
    SHADE  = hourMix(0x948AB6, 0xA6B9D2, 0x8C6C5A, 0x645E90, 0x3C4878);
    DEEP   = hourMix(0x54547E, 0x6A7C9E, 0x4A4650, 0x363460, 0x1A2246);
    AIR    = hourMix(0xFFC9B8, 0xD2E8F6, 0xF8D484, 0xF59A70, 0x2C3864);
    SKY    = hourMix(0x8E9CD2, 0x6FA9DE, 0x6F8C9C, 0x34427E, 0x0E1634);
    SUNC   = hourMix(0xFFD0B4, 0xFFF6E2, 0xFFDC8C, 0xFF9A5C, 0xC8D6FF);
    SKYF   = hourMix(0xA6A2D6, 0xA8CCF0, 0x6E94C4, 0x5A6AA8, 0x3A4C80);
    BOUNCE = hourMix(0xE0B0A8, 0xE0E4EA, 0xEC9246, 0xA87078, 0x2E3A68);
    KEYI   = hourMix1(1.05, 1.15, 1.55, 0.85, 0.85);
    AMBI   = hourMix1(0.62, 0.7, 0.62, 0.55, 0.62);
    RIMI   = hourMix1(0.6, 0.45, 1.0, 0.8, 0.95);
    // the key light: the sun; just after sunset and before sunrise the afterglow where it went down (or comes up);
    // the moon at night
    float twi = (1.0 - SUNV) * saturate(smoothstep(17.6, 18.2, HOUR) * (1.0 - smoothstep(19.2, 20.1, HOUR))
                                      + smoothstep(4.6, 5.3, HOUR) * (1.0 - smoothstep(5.9, 6.3, HOUR)));
    float sunUp = saturate(SUNV + twi);
    LIGHTX = lerp(MOONX, SUNX, sunUp);
    float lightY = lerp(MOONY, lerp(SUNY, HZ - 10.0, twi), sunUp);
    KEYC = lerp(hexColor(0xBCD0FF), hourMix(0xFFC0A4, 0xFFF4E4, 0xFFAA58, 0xFF9468, 0xBCD0FF), sunUp);
    RIMK = lerp(0.4, 1.0, 1.0 - SUNEL) * lerp(0.5, 1.0, sunUp);

    // ---- the whale's journey: across, dive under the clouds to turn, back
    float Ls = FULL > 0.5 ? min(280.0, W * 0.58) : min(132.0, W * 0.32);
    float ys = FULL > 0.5 ? 1.0 : Ls / 280.0;           // vertical moves scale with the whale
    float baseY = FULL > 0.5 ? 37.0 : 9.0;
    float xL = Ls * (0.45 + 0.06), xR = W - Ls * (0.55 + 0.22 + 0.06);
    float range = max(xR - xL, 1.0);
    float Tc = clamp(range / (0.021 * Ls), 60.0, 300.0);
    float Tdv = 11.0, Tun = 4.0;
    float Tpass = Tc + 2.0 * Tdv;
    float Tround = 2.0 * (Tpass + Tun);
    float ph = frac((T + 0.3 * Tpass) / Tround);
    if (WHALE_U >= 0.0) ph = WHALE_U;
    if (POSE) ph = (0.5 * Tpass) / Tround;
    float tt = ph * Tround;
    float face = 1.0;
    float tp = tt;                                       // seconds into this pass
    if (tt >= Tpass + Tun) { face = -1.0; tp = tt - Tpass - Tun; }
    float under = (tp >= Tpass) ? 1.0 : 0.0;
    float u01 = saturate(tp / Tpass);
    float wx = face > 0.0 ? lerp(xL, xR, u01) : lerp(xR, xL, u01);
    if (POSE) wx = 0.42 * W;

    // ---- rare events, one at a time, 56 to 96 s apart: 0 spout, 1 passer-by, 2 breach, 3 calf
    float EVP = 76.0;
    float slot = floor((T + 31.0) / EVP);
    float evStart = 8.0 + 20.0 * hash11(slot * 1.37 + 0.2);
    float evt = T + 31.0 - slot * EVP - evStart;
    float evKind = imod(slot, 4.0);
    float evPick = hash11(slot * 7.77 + 1.9);
    float evLen = evKind == 0.0 ? 8.0 : (evKind == 1.0 ? (NIGHT > 0.5 ? 2.6 : (evPick < 0.5 ? 34.0 : 17.0)) : (evKind == 2.0 ? 12.0 : 36.0));
    // the whale's own events only while it cruises the whole time (not rising, diving or turning under the clouds)
    float tpS = tp - evt;
    if (evKind != 1.0 && (under > 0.5 || tpS < Tdv + 1.0 || tpS + evLen > Tpass - Tdv - 1.0)) evKind = 1.0;
    if (evKind == 1.0) evLen = NIGHT > 0.5 ? 2.6 : (evPick < 0.5 ? 34.0 : 17.0);
    if (EVENT >= 0) { evKind = EVENT; evt = EVTIME; evLen = EVENT == 0 ? 8.0 : (EVENT == 1 ? (NIGHT > 0.5 ? 2.6 : (evPick < 0.5 ? 34.0 : 17.0)) : (EVENT == 2 ? 12.0 : 36.0)); }
    float evOn = (evt >= 0.0 && evt < evLen) ? 1.0 : 0.0;
    float evU = saturate(evt / evLen);

    // rising out of the clouds at the start of a pass, diving at its end (head first, the flukes last)
    float rise = saturate(tp / Tdv), dive = saturate((tp - (Tpass - Tdv)) / Tdv);
    float yOff = 0.0, pitch = 0.0;
    {
        float r1 = 1.0 - rise;
        yOff -= 150.0 * r1 * r1 * (3.0 - 2.0 * r1) * r1;
        pitch += 0.30 * smoothstep(0.0, 0.25, rise) * (1.0 - smoothstep(0.65, 1.0, rise));
        float d1 = smoothstep(0.0, 0.3, dive);
        pitch -= 0.36 * d1;
        yOff -= 8.0 * d1 + 150.0 * pow(saturate((dive - 0.25) / 0.75), 2.0);
    }
    // the breach: down into the clouds, then bursting up out of them nose first, settling back
    float breach = (evOn > 0.5 && evKind == 2.0) ? 1.0 : 0.0;
    if (breach > 0.5)
    {
        float b1 = smoothstep(0.0, 0.32, evU) * (1.0 - smoothstep(0.32, 0.56, evU));      // down
        float b2 = smoothstep(0.36, 0.6, evU) * (1.0 - smoothstep(0.62, 1.0, evU));       // up and out
        yOff += -58.0 * b1 + 10.0 * b2;
        pitch += -0.16 * b1 + 0.34 * smoothstep(0.3, 0.5, evU) * (1.0 - smoothstep(0.62, 0.95, evU));
    }
    if (under > 0.5) yOff = -400.0;
    // gentle rise and sink while crossing; the nose follows
    float bobY = 4.0 * sin(T * 2.0 * PI / 41.0) + 2.0 * sin(T * 2.0 * PI / 23.0 + 1.3);
    pitch += 0.035 * cos(T * 2.0 * PI / 41.0) + 0.015 * cos(T * 2.0 * PI / 23.0 + 1.3);
    float psi = 2.0 * PI * T / 5.2;
    if (POSE) { psi = 6.617; bobY = 0.0; pitch = 0.0; }
    // a stronger stroke when it powers down or up through the clouds
    float amp = 0.034 + 0.016 * saturate(max(1.0 - rise, dive) * 1.5 + breach);
    float heave = -0.006 * Ls * sin(psi + 0.6);
    float2 wc = float2(wx, baseY + (yOff + bobY) * ys + heave);

    // the calf: rises out of the clouds beside its mother's belly, swims along a while, sinks back
    float calfOn = (evOn > 0.5 && evKind == 3.0) ? 1.0 : 0.0;
    float Lc = Ls * 0.36;
    float2 cc = wc + float2(face * 0.1 * Ls, -0.15 * Ls);
    float cIn = smoothstep(0.0, 0.16, evU), cOut = smoothstep(0.84, 1.0, evU);
    cc.y += (-70.0 * (1.0 - cIn) - 70.0 * cOut) * ys + 2.5 * sin(T * 0.9) * ys;
    cc.x += face * (8.0 * sin(T * 0.37) + 18.0 * (cOut - (1.0 - cIn))) * ys;
    float cPitch = 0.25 * (1.0 - cIn) - 0.3 * cOut + 0.05 * cos(T * 0.9);
    float cPsi = 2.0 * PI * T / 3.3 + 1.0;

    // the key light on the whale: towards the sun (or moon), a little from behind
    // (as if it were near: the side towards it; a low sun lights the belly and throat from below, as in the mockup)
    {
        float2 dl = float2(LIGHTX - wc.x, lightY - wc.y);
        dl.x = clamp(dl.x, -160.0, 160.0);
        dl.y = clamp(dl.y, -200.0, 260.0) - 70.0 * (1.0 - SUNEL) * SUNV;
        LKEY = normalize(float3(dl, -0.16 * length(dl) - 12.0));
    }

    // the lighthouse: past the left tower, a fifth of the way along; its lamp lit from dusk to dawn
    float LHX = max(0.19 * W, min(110.0, W * 0.12) + 0.85 * min(120.0, W * 0.13) + 26.0);
    float lampOn = saturate(smoothstep(17.6, 18.3, HOUR) + 1.0 - smoothstep(6.0, 6.7, HOUR));

    // ---- the sky
    float3 col;
    float alpha;
    float up = P.y;
    float topFade = fadeOut(R * 0.6, R - 3.0, up);
    float3 skyAt = lerp(AIR, SKY, saturate((up - HZ) / 34.0));
    float2 ds = P - float2(SUNX, SUNY);
    float sd = length(ds);
    float sunHigh = 1.0 - smoothstep(R * 0.5, R * 0.78, SUNY);          // the sun's own light dims as it nears the top
    float sunGlow = exp(-length(float2(ds.x, ds.y * 1.35)) / 58.0) * SUNV;
    float sunCore = exp(-max(sd - SUNR, 0.0) / 8.0) * SUNV * sunHigh;
    float sunWide = exp(-abs(ds.x) / (0.3 * W + 80.0)) * exp(-max(up - HZ, 0.0) / 24.0) * SUNV;
    // god rays: light fanning out from the sun through the gaps, broken by angle, slowly shimmering
    float rays = 0.0;
    if (SUNV > 0.01 && up > HZ - 3.0 && sd < 520.0)
    {
        float ang = atan2(ds.y, ds.x);
        float rn = vnoise(float2(ang * 7.0 + 11.0, T * 0.045)) * vnoise(float2(ang * 19.0 + 4.0, T * 0.07 + 2.0));
        rays = smoothstep(0.1, 0.5, rn) * exp(-sd / 150.0) * saturate(sd / 10.0 - 0.6) * (1.0 - 0.75 * SUNEL);
        rays *= smoothstep(HZ - 3.0, HZ + 6.0, up);
    }
    float3 light = SUNC * (0.6 * sunGlow + 0.85 * sunCore + 0.38 * sunWide + 0.42 * rays) * sunHigh;
    // thin high wisps catching the light, brighter towards the sun, drifting slowly (gone before the top edge)
    if (up > 14.0 && up < R - 4.0)
    {
        float wm = vnoise(float2(P.x * 0.0035 - T * 0.002, up * 0.035) + 9.0);
        if (wm > 0.45)
        {
            float wn = fbm2(float2(P.x * 0.011 + T * 0.006, up * 0.11));
            float wisp = smoothstep(0.52, 0.8, wn) * smoothstep(0.45, 0.75, wm);
            wisp *= smoothstep(14.0, 30.0, up) * fadeOut(R * 0.6, R - 5.0, up);
            float3 wc3 = lerp(lerp(SKYF, LIT, 0.5), SUNC, 0.55 * SUNV);
            light += wc3 * wisp * (0.05 + 0.3 * exp(-abs(P.x - SUNX) / (0.35 * W)) * SUNV * (1.0 - 0.7 * SUNEL)) * lerp(1.0, 0.4, NIGHT);
        }
    }
    // the lighthouse's lamp: lit from dusk to dawn; at night its beam sweeps round (we see it swing left and right,
    // longest side-on, and the lamp swells softly each time it turns towards us)
    {
        float2 lp = P - float2(LHX, 24.5);
        float phiB = 2.0 * PI * T / 9.0;
        float bx = cos(phiB), toward = sin(phiB);
        float flare = pow(saturate(toward), 6.0);
        float glowL = lampOn * exp(-length(lp) / 4.0) * (0.7 + 0.5 * flare);
        float along = lp.x * (bx >= 0.0 ? 1.0 : -1.0);
        float spread = 1.0 + max(along, 0.0) * 0.07;
        float beam = (along > 0.0 ? exp(-along / (20.0 + 240.0 * abs(bx))) : 0.0) * exp(-lp.y * lp.y / (spread * spread));
        beam *= lampOn * smoothstep(0.35, 0.9, NIGHT) * (0.55 + 0.45 * (1.0 - abs(toward)));
        light += hexColor(0xFFE2A0) * (0.9 * glowL + 0.32 * beam);
    }
    // the sun's disc
    float disc = saturate((SUNR - sd) / PX + 0.5) * SUNV * sunHigh;
    float3 discC = lerp(SUNC, float3(1.0, 1.0, 0.97), 0.6);
    // the moon
    float2 dm2 = P - float2(MOONX, MOONY);
    float moonR = 5.0;
    float moonD = saturate((moonR - length(dm2)) / PX + 0.5) * MOONV;
    float2 mq = dm2 / moonR;
    float seas = 0.6 * (1.0 - smoothstep(0.18, 0.42, length(mq - float2(-0.25, 0.2))))
               + 0.45 * (1.0 - smoothstep(0.1, 0.3, length(mq - float2(0.28, -0.15))))
               + 0.3 * (1.0 - smoothstep(0.05, 0.2, length(mq - float2(-0.1, -0.45))));
    float3 moonC = lerp(float3(1.0, 0.97, 0.88), float3(0.78, 0.82, 0.92), saturate(seas));
    moonC *= lerp(0.85, 1.0, smoothstep(-1.0, 0.6, mq.x + mq.y * 0.4));
    float moonHalo = exp(-max(length(dm2) - moonR, 0.0) / 10.0) * 0.45 * MOONV;
    light += float3(0.75, 0.82, 1.0) * moonHalo;
    // stars by night
    float2 scell = floor(P * K * 0.5);
    float star = step(0.991, hash12(scell)) * (0.55 + 0.45 * sin(T * (1.1 + 2.0 * hash12(scell + 3.0)) + hash12(scell) * 40.0));
    star *= NIGHT * smoothstep(HZ + 6.0, HZ + 22.0, up) * topFade;

    // the air round the whale holds the light: a soft patch of the sky behind it, so it never floats on bare desktop
    float halo = 0.0;
    {
        float2 hq = P - wc;
        hq.x *= face;
        hq = float2(hq.x * cos(pitch) + hq.y * sin(pitch), -hq.x * sin(pitch) + hq.y * cos(pitch));
        float he = length(hq / float2(0.66 * Ls, 0.2 * Ls));
        halo = exp(-max(he - 0.75, 0.0) * 3.2) * (1.0 - under) * fadeOut(R * 0.72, R - 2.0, up);
    }
    if (FULL > 0.5 && up >= 0.0)
    {
        // haze off the horizon, thinning out well before the headroom's top; light added as light (alpha from its
        // brightness), never as a grey veil over the desktop
        float hz = 0.96 * pow(saturate(1.0 - up / 40.0), 1.7);
        hz = max(hz, 0.42 * halo);
        float3 pm = skyAt * hz + light * topFade;
        alpha = saturate(max(hz, max(pm.r, max(pm.g, pm.b))));
        col = pm / max(alpha, 1e-4);
    }
    else
    {
        col = skyAt + light;
        alpha = 1.0;
    }
    over(col, alpha, float3(0.92, 0.94, 1.0), saturate(star) * 0.85);
    over(col, alpha, moonC, moonD);
    over(col, alpha, discC, disc);

    // ---- a shooting star by night (the passer-by after dark)
    float passer = (evOn > 0.5 && evKind == 1.0) ? 1.0 : 0.0;
    if (passer > 0.5 && NIGHT > 0.5 && up > 30.0)
    {
        float sdir = evPick > 0.5 ? 1.0 : -1.0;
        float2 v = float2(sdir * 170.0, -20.0);
        float2 head = float2(W * (0.25 + 0.5 * evPick), R * 0.8) + v * evt;
        float2 dv = normalize(v);
        float2 qd = P - head;
        float along = -dot(qd, dv);
        float across = abs(qd.x * dv.y - qd.y * dv.x);
        float streak = (along > -1.0 && along < 34.0) ? (1.0 - along / 34.0) * saturate(1.0 - (across - 0.35) / PX) : 0.0;
        streak *= sin(PI * evU) * fadeOut(R - 14.0, R - 4.0, up);
        over(col, alpha, float3(0.95, 0.96, 1.0), saturate(streak));
    }

    // ---- towers at the ends (behind the cloud sea's rows and the whale)
    float towerTop = FULL > 0.5 ? 70.0 : RIN - 6.0;
    BUMPK = 0.7;
    float4 tw = tower(P, min(110.0, W * 0.12), min(120.0, W * 0.13), towerTop, 3.0);
    float4 tw2 = tower(P, W - min(120.0, W * 0.13), min(110.0, W * 0.12), FULL > 0.5 ? 34.0 : RIN * 0.55, 8.0);
    float4 towers = tw.a >= tw2.a ? tw : tw2;
    BUMPK = 1.0;
    over(col, alpha, towers.rgb, towers.a);

    // ---- a hot-air balloon far away (a passer-by by day)
    if (passer > 0.5 && NIGHT <= 0.5 && evPick < 0.5)
    {
        float bdir = evPick < 0.25 ? 1.0 : -1.0;
        float2 bc = float2(lerp(bdir > 0.0 ? 0.12 : 0.88, bdir > 0.0 ? 0.34 : 0.66, evU) * W, 46.0 + 6.0 * sin(evU * PI) + 1.5 * sin(T * 0.8));
        if (FULL < 0.5) bc.y = RIN * 0.7;
        float4 bl = balloon(P, bc, FULL > 0.5 ? 4.4 : 3.6);
        over(col, alpha, bl.rgb, bl.a * smoothstep(0.0, 0.1, evU) * (1.0 - smoothstep(0.9, 1.0, evU)) * topFade);
    }

    // ---- the cloud sea: far row, the lighthouse, the middle row
    float bs = B / 32.0;
    // the whale's shadow on the cloud tops (by day, when the sun is high enough to throw it down)
    float shadow = 0.0;
    {
        float shK = smoothstep(0.05, 0.45, LKEY.y) * (1.0 - under) * lerp(0.45, 0.2, NIGHT);
        float offX = clamp(-LKEY.x / max(LKEY.y, 0.2), -2.0, 2.0) * (wc.y + 12.0) * 0.35;
        float2 sq = (P - float2(wc.x + offX, HZ - 13.0 * bs)) / float2(0.5 * Ls, 7.0 * bs);
        shadow = shK * exp(-dot(sq, sq) * 1.6);
    }
    // a beat sends a soft ring of light along the cloud tops from the whale
    // shadows of unseen high clouds drifting slowly over the cloud sea by day
    float cshade = smoothstep(0.55, 0.85, vnoise(float2(P.x * 0.0045 - T * 0.012, 3.7))) * 0.2 * SUNV * saturate(SUNEL * 2.0);
    float ripple = 0.0;
    if (bt > 0.02 && pl > 0.5)
    {
        float age = -0.12 * log(bt);
        float rq = (abs(P.x - wc.x) - age * 300.0) / (16.0 + age * 40.0);
        ripple = exp(-rq * rq) * saturate(1.0 - age / 0.55) * 0.5;
    }
    if (up < 1.5)
    {
        float4 far = cloudRow(P, HZ - 1.5, 5.0, T * 1.2, 1.0, 0.5, 2.2, 0.0);
        over(col, alpha, far.rgb, far.a);
    }
    float4 lh = lighthouse(P, LHX, lampOn);
    over(col, alpha, lh.rgb, lh.a);
    if (up < 3.0)
    {
        float4 mid = cloudRow(P, HZ - 8.0 * bs, 9.0 * bs, T * 2.6, 7.0, 0.22, 1.6, 0.14);
        mid.rgb *= (1.0 - 0.4 * shadow) * (1.0 - cshade);
        mid.rgb += LIT * 0.25 * ripple;
        over(col, alpha, mid.rgb, mid.a);
    }

    // ---- birds and the whale (and the calf beside it)
    float4 bBack = float4(0, 0, 0, 0), bFront = float4(0, 0, 0, 0);
    float nBirds = round(9.0 * (1.0 - smoothstep(0.3, 0.8, NIGHT)));
    float2 fc = float2(wc.x + face * 0.42 * Ls, max(wc.y, baseY * ys - 8.0) + 0.115 * Ls);  // ahead of and above the head; they stay up when it dives
    if (nBirds > 0.5 && up > -10.0 && abs(P.x - fc.x) < 0.75 * Ls + 8.0 && abs(P.y - fc.y) < 0.2 * Ls + 10.0)
    {
        flock(P, fc, 0.55 * Ls, nBirds, bBack, bFront);
        float bf = fadeOut(R - 11.0, R - 3.0, up);
        bBack.a *= bf;
        bFront.a *= bf;
    }
    over(col, alpha, bBack.rgb, bBack.a);
    float glowK = NIGHT * (0.55 + 0.45 * lvl);
    float4 wh = float4(0, 0, 0, 0);
    if (under < 0.5)
        wh = paintWhale(P, wc, Ls, face, pitch, psi, amp, glowK, 0.0);
    over(col, alpha, wh.rgb, wh.a);
    if (SILHOUETTE) return paint(float3(wh.a, wh.a, wh.a), 1.0);
    if (calfOn > 0.5)
    {
        float4 cw = paintWhale(P, cc, Lc, face, cPitch, cPsi, 0.045, glowK, 1.0);
        over(col, alpha, cw.rgb, cw.a);
    }

    // ---- going under: while it dives, rises or breaches, the middle row closes over the part of it that is below the
    // cloud tops (otherwise it would seem to lie on the clouds instead of sinking into them)
    float sink = max(max(smoothstep(0.08, 0.3, dive), 1.0 - smoothstep(0.45, 0.8, rise)),
                     breach * smoothstep(0.08, 0.28, evU) * (1.0 - smoothstep(0.5, 0.7, evU)));
    if (sink > 0.001 && wh.a > 0.0 && up < 3.0)
    {
        float4 mid2 = cloudRow(P, HZ - 8.0 * bs, 9.0 * bs, T * 2.6, 7.0, 0.22, 1.6, 0.14);
        mid2.rgb *= (1.0 - 0.4 * shadow) * (1.0 - cshade);
        over(col, alpha, mid2.rgb, mid2.a * sink * wh.a);
    }

    // ---- the near row, in front of the whale's lowest parts
    if (up < 0.0)
    {
        float4 nr = cloudRow(P, HZ - 26.0 * bs, 13.0 * bs, T * 4.8, 13.0, 0.0, 1.3, 0.24);
        nr.rgb *= (1.0 - 0.3 * shadow) * (1.0 - 0.8 * cshade);
        nr.rgb += LIT * 0.2 * ripple;
        over(col, alpha, nr.rgb, nr.a);
    }

    // ---- cloud spray where the whale breaks the cloud tops: diving, rising, breaching
    {
        float am = 0.0, xs = wc.x;
        float dvA = smoothstep(0.22, 0.38, dive) * (1.0 - smoothstep(0.75, 1.0, dive));
        float rsA = smoothstep(0.0, 0.12, rise) * (1.0 - smoothstep(0.45, 0.8, rise)) * (1.0 - under);
        float brA = breach * smoothstep(0.22, 0.36, evU) * (1.0 - smoothstep(0.62, 0.88, evU));
        am = max(max(dvA, rsA), brA);
        xs = wc.x + face * Ls * (dvA >= rsA ? lerp(0.3, -0.55, saturate((dive - 0.22) / 0.7)) : lerp(0.35, -0.45, rise));
        if (brA > dvA && brA > rsA) xs = wc.x + face * Ls * lerp(0.2, -0.3, saturate((evU - 0.22) / 0.6));
        float sm = splashMist(P, xs, HZ - 7.0 * bs, 0.26 * Ls, am);
        float3 sc = lerp(MID, LIT, 0.7) + KEYC * 0.08;
        over(col, alpha, sc, saturate(sm * 0.55) * (up > 0.0 ? topFade : 1.0));
    }

    // ---- the spout
    if (evOn > 0.5 && evKind == 0.0 && under < 0.5)
    {
        float2 hl = float2(0.25 * Ls, 0.104 * Ls);
        hl = float2(hl.x * cos(pitch) - hl.y * sin(pitch), hl.x * sin(pitch) + hl.y * cos(pitch));
        hl.x *= face;
        float4 sp = spout(P, wc + hl, evt, face, R);
        over(col, alpha, sp.rgb, sp.a * (up > 0.0 ? topFade : 1.0));
    }

    over(col, alpha, bFront.rgb, bFront.a);

    // ---- a paper plane gliding by (a passer-by by day)
    if (passer > 0.5 && NIGHT <= 0.5 && evPick >= 0.5)
    {
        float pdir = evPick > 0.75 ? 1.0 : -1.0;
        float x0 = pdir > 0.0 ? 0.12 : 0.88;
        float2 pc = float2((x0 + pdir * 0.5 * evU) * W, (FULL > 0.5 ? 66.0 - 26.0 * evU : RIN * 0.8 - 16.0 * evU) + 3.0 * sin(evU * 9.0));
        float4 pp = paperPlane(P, pc, pdir, FULL > 0.5 ? 13.0 : 9.0, sin(evU * 9.0 + 1.0));
        over(col, alpha, pp.rgb, pp.a * smoothstep(0.0, 0.06, evU) * (1.0 - smoothstep(0.92, 1.0, evU)) * fadeOut(R - 12.0, R - 3.0, up));
    }

    // ---- finish: gentle ends, grain against banding (and dithering the haze over the desktop)
    col *= 1.0 - 0.07 * pow(abs(uv.x * 2.0 - 1.0), 6.0);
    float gn = hash12(P * K * 1.7 + frac(T * 7.13) * 91.7) - 0.5;
    col += gn * 0.018;
    alpha += gn * 0.012 * alpha * (1.0 - alpha) * 4.0;
    col = saturate(col);
    return paint(col, saturate(alpha));
}