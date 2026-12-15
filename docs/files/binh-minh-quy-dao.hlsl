//! name: Bình Minh Từ Quỹ Đạo
//! author: MusicBar
//! kind: skin
//! daytime
//! headroom: 72
//! bloom: 0.45 0.85
//! description: Ngẩng đầu thấy cực quang, cúi đầu thấy cố hương: Trái Đất quay ngay dưới taskbar, đêm phố lên đèn vàng, sáng ra mặt trời mọc đúng giờ nhà mình. Cần Direct3D 11.

// Bình Minh Từ Quỹ Đạo: the curve of the Earth seen from the space station, along the taskbar. The bar is the planet
// below, seen at a slant and curving away at both ends; its top is the limb, the thin bright line of the atmosphere;
// above it (72 DIP over the desktop) is space: the aurora, a few stars near the limb, the sun or the moon.
//
// It is rendered, not drawn: every pixel is a ray from a camera just above a sphere. Rays that hit it give the
// ground (procedural continents, deserts, mountains, rivers, clouds with shadows, city lights in clusters along coasts,
// rivers and roads), rays that miss it give the sky; both pass through an exponential atmosphere whose scattering is
// computed from the column of air along the ray (a Chapman function), so the limb is white where the path is longest,
// the band above it blue, and red and gold near the terminator where the sunlight itself has crossed a lot of air.
// The ground slides sideways (the orbit) and repeats only once round the planet, 40 000 km, about 7 hours.
//
// It follows the PC's clock (//! daytime): dawn with an orbital sunrise at the left end (the terminator sweeping the
// ground, the lights going out), blue day, golden hour, a sunset at the right end with the lights coming on, and the
// night: city lights, moonlit clouds, the aurora, the moon, lightning in the storms.
//
// Music (a garnish, it is a decoration): the aurora brightens and ripples with the level, a beat sends a soft pulse
// through the city lights. Rare events, one at a time every 75 s: the station's solar panel drifting into the corner,
// a meteor burning up below, a storm waking up with lightning, a satellite crossing above the limb, the aurora surging.
//
// Art and code: MusicBar, written for this skin. Hash without Sine by Dave Hoskins (MIT). The Chapman approximation
// follows Christian Schueler's published formula (GPU Pro 3).

#define NOMUSIC 0          // 1: the calm inputs of a PC playing nothing (the normal case for a decoration)
#define HOUR_TEST -1.0     // test override: an hour 0..24, or -1 for the real clock
#define TSHIFT 0.0         // seconds added to the clock (to look at another moment)
#define EVENT -1           // force a rare event: 0 panel, 1 meteor, 2 storm, 3 satellite, 4 aurora surge
#define EVT 4.0            // ... at this many seconds into it
#define TOPTEST 0          // 1: draw as on a top taskbar
#define DBG 0              // debug views: 1 land, 2 city density, 3 dots, 4 clouds
#define LON0 2500.0           // where on the planet the orbit starts, km (only moves the start; everything passes in 7 h)

float hourNow()
{
    if (HOUR_TEST >= 0.0) return HOUR_TEST;
#ifdef MUSICBAR_DAYTIME
    return daytime();
#else
    return 18.62;          // older apps and tools: the sunset, the most beautiful hour of this scene
#endif
}

// ------------------------------------------------------------------ small tools
float hash11(float p) { p = frac(p * 0.1031); p *= p + 33.33; p *= p + p; return frac(p); }
float hash12(float2 p) { float3 q = frac(p.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return frac((q.x + q.y) * q.z); }
float2 hash22(float2 p) { float3 q = frac(p.xyx * float3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return frac((q.xx + q.yz) * q.zy); }
float3 HX(float h) { float3 c = float3(floor(h / 65536.0), floor(frac(h / 65536.0) * 256.0), frac(h / 256.0) * 256.0) / 255.0; return c * c; }   // hex to linear (gamma 2)
float sq(float x) { return x * x; }
float lum(float3 c) { return dot(c, float3(0.2126, 0.7152, 0.0722)); }
float fadeOut(float a, float b, float x) { return 1.0 - smoothstep(a, b, x); }
float vnoise1(float x) { float i = floor(x), f = frac(x); return lerp(hash11(i), hash11(i + 1.0), f * f * (3.0 - 2.0 * f)); }

// Value noise that repeats every `per` cells along x (per is a whole number): the ground goes round the planet.
// The ground only ever slides along x, so a row of pixels always samples the same depth z: detail finer than a pixel
// across the bar stays still (a streak, as foreshortening gives); only detail finer than a pixel along it would crawl.
float vnP(float2 p, float per)
{
    float2 i = floor(p);
    float2 f = p - i;
    float2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    float x0 = i.x - per * floor((i.x + 0.5) / per);
    float x1 = x0 + 1.0;
    x1 -= per * step(per - 0.5, x1);
    float a = hash12(float2(x0, i.y)), b = hash12(float2(x1, i.y));
    float c = hash12(float2(x0, i.y + 1.0)), d = hash12(float2(x1, i.y + 1.0));
    return lerp(lerp(a, b, u.x), lerp(c, d, u.x), u.y);
}
// Layered, repeating, filtered by the pixel's footprint. fx, fz: the pixel's size along and across the bar, in the
// noise's own cells. An octave finer than the pixel either way fades to its mean: along the bar it would crawl as the
// ground slides, across it every row would get its own value and a threshold would turn those into stair-steps. What
// the faded octaves would have added is kept as a spread (g_sig, in noise units), so a threshold drawn on the result
// can widen its edge by it: far clouds and coasts turn into a soft average, as a real pixel would see them.
static float g_sig;
float fbmP(float2 p, float per, int oct, float fx, float fz)
{
    float s = 0.0, a = 0.5, n = 0.0, v = 0.0, sk = 0.55;
    [loop] for (int k = 0; k < oct; k++)
    {
        float w = fadeOut(0.25, 0.7, fx) * fadeOut(0.45, 1.3, fz);
        // each octave's lattice skewed its own way (a shear along x keeps it repeating round the planet): no octave
        // lines up with the bar, so small shapes come out round instead of boxy
        if (w > 0.002) s += a * lerp(0.5, vnP(float2(p.x + sk * p.y, p.y), per), w);
        else s += a * 0.5;
        sk = -sk * 0.85 + 0.12;
        v += a * a * (1.0 - w) * (1.0 - w);
        n += a;
        p = p * 2.0 + float2(17.0, 31.7);
        per *= 2.0;
        fx *= 2.0;
        fz *= 2.0;
        a *= 0.55;
    }
    g_sig = 0.2 * sqrt(v) / n;
    return s / n;
}
float zAmp(float fz) { return fadeOut(0.45, 1.3, fz); }

// Air column (ground density x scale height) from altitude z (scale heights) towards zenith cosine mu, on a planet of
// radius X scale heights (Schueler's approximation; below the horizon through the tangent point, into the shadow).
float chapman(float X, float z, float mu)
{
    float x = X + z;
    float c = sqrt(1.5707963 * x);
    float up = exp(-z) * c / ((c - 1.0) * abs(mu) + 1.0);
    if (mu >= 0.0) return up;
    float zt = z - x * mu * mu / (1.0 + sqrt(max(1.0 - mu * mu, 0.0)));     // the tangent point's altitude
    float ct = sqrt(1.5707963 * max(X + zt, 1.0));
    return max(2.0 * ct * exp(min(-zt, 60.0)) - up, 0.0);
}

// ------------------------------------------------------------------ palette (linear)
#define C_LIMB    HX(0xBFE3FF)
#define C_SUNRISE HX(0xFF8A3D)
#define C_GOLD    HX(0xFFD27A)
#define C_SUN     HX(0xFFF8E0)
#define C_AUR     HX(0x5CFF9A)
#define C_AURTOP  HX(0xB07AFF)
#define C_CITY    HX(0xFFB347)
#define C_CITYHI  HX(0xFFE0A0)
#define C_OCEAN   HX(0x1E4D8C)
#define C_OCEANDK HX(0x0E2E5C)
#define C_SHELF   HX(0x2C7A9C)
#define C_LAND    HX(0x5C7A4A)
#define C_LANDDK  HX(0x3E5634)
#define C_DESERT  HX(0xB59A6A)
#define C_ROCK    HX(0x6E6252)
#define C_SNOW    HX(0xE6EEF4)
#define C_CLOUD   HX(0xEEF2F6)

#define LKM 40000.0        // the way round the planet, km: the ground repeats after it
#define KN 4.0             // the light sees the planet KN times more curved than the eye (a longer terminator sweep)
#define XL 800.0           // the planet's radius in scale heights for the sunlight's path (Earth's: ~35 air masses grazing)

// ------------------------------------------------------------------ state
static float g_T, g_W, g_H, g_room, g_su;
static bool g_full;
static float g_limbC, g_f, g_dip, g_h, g_cp, g_sp, g_Hs, g_K, g_kn;
static float g_aS, g_day, g_night, g_twi;
static float3 g_L, g_Lv, g_Lmv;
static float2 g_sunPix, g_moonPix;
static float g_sunUp, g_moonAmt, g_sunR;
static float g_lvl, g_beat, g_play;
static float g_spec[6];
static float g_scroll;

float3 rayDir(float sx, float sy)
{
    return normalize(float3(sx, sy * g_cp - g_f * g_sp, sy * g_sp + g_f * g_cp));
}
// The limb's height (px over the screen edge) at screen offset sx from the middle: where a ray grazes the sphere.
float limbY(float sx)
{
    float s2 = sin(2.0 * g_dip), c2 = cos(2.0 * g_dip), s1 = sin(g_dip);
    return g_limbC + (g_f * s2 - sqrt(sq(g_f * s2) + 4.0 * c2 * s1 * s1 * sx * sx)) / (2.0 * c2);
}

// ------------------------------------------------------------------ the clock
// The sun's height in limb units: 0 on the limb, 1 when all the ground in view is lit (about 64 px over it).
// Piecewise linear through these (hour, height): steady near the limb, as the real sun is.
static const float2 SUNK[18] = {
    float2(0.0, -4.0), float2(5.0, -2.2), float2(5.5, -1.1), float2(5.85, -0.3), float2(6.0, 0.04), float2(6.5, 0.6),
    float2(7.0, 1.3), float2(9.0, 3.2), float2(12.0, 4.0), float2(15.0, 2.6), float2(16.0, 1.8), float2(17.0, 0.9),
    float2(18.0, 0.3), float2(18.7, -0.02), float2(19.3, -0.7), float2(20.0, -1.6), float2(21.0, -2.6), float2(24.0, -4.0) };
float sunAlt(float hr)
{
    float a = SUNK[0].y;
    [loop] for (int k = 0; k < 17; k++)
    {
        float2 p = SUNK[k], q = SUNK[k + 1];
        if (hr >= p.x) a = lerp(p.y, q.y, saturate((hr - p.x) / (q.x - p.x)));
    }
    return a;
}

void setClock(float hr)
{
    g_aS = sunAlt(hr);
    // the sun's place along the bar: rising at the left end, setting at the right end
    float sx = g_W * lerp(0.27, 0.73, smoothstep(5.0, 19.0, hr)) - 0.5 * g_W;
    float psi = atan(sx / g_f);
    // the light, seen on the planet KN times more curved: on the limb its elevation is minus the (exaggerated) dip
    float de = KN * 0.0447;                           // the same whatever the dip of this layout
    float e = clamp(de * (2.0 * g_aS - 1.0), -1.3, 1.1);
    g_L = float3(cos(e) * sin(psi), sin(e), cos(e) * cos(psi));
    // where the eye sees it: g_aS limb units over the limb
    float unit = g_full ? 1.4 * g_dip * g_f : max(g_H - g_limbC, 4.0) * 1.6;
    g_sunPix = float2(sx + 0.5 * g_W, limbY(sx) + (g_aS + 5.0 * max(g_aS - 1.2, 0.0)) * unit);
    g_Lv = rayDir(sx, g_sunPix.y - g_limbC);
    g_sunUp = smoothstep(-0.25, 0.05, g_aS);
    g_sunR = 3.3 * g_su;
    g_day = smoothstep(0.1, 0.9, g_aS);
    g_night = 1.0 - smoothstep(-0.9, 0.05, g_aS);
    g_twi = exp(-sq(g_aS / 0.45));
    // the moon by night: up from the limb at the right after dusk, down again before dawn
    float hn = hr < 12.0 ? hr + 24.0 : hr;
    float mt = saturate((hn - 19.5) / 10.0);
    float ma = sin(3.14159 * mt);
    g_moonAmt = smoothstep(0.05, 0.25, ma) * g_night;
    float mx = g_W * lerp(0.58, 0.9, mt) - 0.5 * g_W;
    float mUnit = g_full ? 0.55 * g_room : max(g_H - g_limbC, 4.0) * 0.8;
    g_moonPix = float2(mx + 0.5 * g_W, limbY(mx) + 6.0 * g_su + ma * mUnit);
    g_Lmv = rayDir(mx, g_moonPix.y - g_limbC);
}

// ------------------------------------------------------------------ the ground
struct Ground { float3 alb; float water; float land; float coast; float urb; float river; };

// Ground texture at (Xs, Z) km; fx, fz the pixel's size there in km (along and across the bar).
// detail (the same for every pixel): relief, deserts and snow only when the sun lights the ground.
Ground terrain(float2 g, float fx, float fz, bool detail)
{
    Ground o;
    // the land's shapes are drawn twice as long along the line of sight: seen this obliquely they then read as
    // coastlines and peninsulas instead of slivers laid across the bar
    fz *= 0.5;
    g.y *= 0.5;
    float fp = fx;
    // continents: warped layered noise, repeating once round the planet
    float2 q = g / 625.0;
    float2 w = float2(fbmP(q * 0.5 + float2(3.0, 7.0), LKM / 1250.0, 2, fx / 1250.0, fz / 1250.0), fbmP(q * 0.5 + float2(11.0, 1.0), LKM / 1250.0, 2, fx / 1250.0, fz / 1250.0));
    float2 qw = q + (w - 0.5) * 1.4;
    float c = fbmP(qw, LKM / 625.0, 5, fx / 625.0, fz / 625.0);
    float sc1 = g_sig;
    c += (fbmP(g / 25.0 + 33.0, LKM / 25.0, 3, fx / 25.0, fz / 25.0) - 0.5) * 0.05 + 0.025;     // ragged coasts, islands
    float sc2 = g_sig * 0.05;
    // the coast is as sharp as the pixel allows: where the pixel spans detail it cannot show, it softens instead
    float e = max(0.004, fx / 625.0 * 0.25 + 1.6 * sqrt(sc1 * sc1 + sc2 * sc2));
    float land = smoothstep(0.5 - e, 0.5 + e, c);
    o.land = land;
    o.water = 1.0 - land;
    o.coast = exp(-sq((c - 0.5) / 0.035));
    // relief, deserts, snow
    float3 l = lerp(C_LAND, C_LANDDK, 0.5);
    if (detail)
    {
        float m = fbmP(g / 250.0 + 5.0, LKM / 250.0, 3, fx / 250.0, fz / 250.0);
        float ridge = 1.0 - abs(2.0 * m - 1.0);
        ridge = ridge * ridge * smoothstep(0.52, 0.66, c);
        float dry = fbmP(g / 800.0 + 21.0, LKM / 800.0, 3, fx / 800.0, fz / 800.0);
        dry = smoothstep(0.5, 0.62, dry) * smoothstep(0.53, 0.6, c);
        l = lerp(C_LAND, C_LANDDK, fbmP(g / 125.0, LKM / 125.0, 2, fx / 125.0, fz / 125.0));
        l = lerp(l, C_DESERT, dry);
        l = lerp(l, C_ROCK, saturate(ridge * 1.4));
        l = lerp(l, C_SNOW, smoothstep(0.55, 0.8, ridge) * 0.8);
    }
    float deep = smoothstep(0.32, 0.47, c);
    float3 sea = lerp(C_OCEANDK, C_OCEAN, deep);
    sea = lerp(sea, C_SHELF, smoothstep(0.45, 0.495, c) * 0.6);
    // rivers on land: thin lines along a noise's middle value
    float rv = fbmP(g / 400.0 + 40.0, LKM / 400.0, 3, fx / 400.0, fz / 400.0);
    float rw = 0.008 + fp / 400.0 * 0.6 + 1.5 * g_sig;
    o.river = exp(-sq((rv - 0.5) / rw)) * (0.008 / rw) * smoothstep(0.51, 0.56, c);
    l = lerp(l, C_OCEANDK, saturate(o.river * 0.8));
    o.alb = lerp(sea, l, land);
    // where people live: a slow field, denser near the coasts
    o.urb = smoothstep(0.38, 0.64, fbmP(g / 500.0 + 60.0, LKM / 500.0, 2, fx / 500.0, fz / 500.0)) * land;
    return o;
}

// Cloud cover and thickness at (Xs, Z) km. lite: the same clouds with fewer octaves, for the looks towards the sun
// (shadows, the shaded side), where the finest detail would not show.
float2 clouds(float2 g, float fx, float fz, bool lite)
{
    // cloud fields drawn 2.5 times longer along the line of sight, so this oblique view shows them as masses with
    // rounded edges rather than bars laid across the bar
    fz *= 0.4;
    g.y *= 0.4;
    float wx = fbmP(g / 2000.0 + 3.0, LKM / 2000.0, 2, fx / 2000.0, fz / 2000.0);           // weather: cloud bands and clear zones
    // the wind drags the fields along the bar a little unevenly: their edges tear into wisps
    float drag = (fbmP(g / 500.0 + float2(11.0, 4.0), LKM / 500.0, 2, fx / 500.0, fz / 500.0) - 0.5) * 70.0;
    float2 gw = g + float2(drag, 0.0);
    float n = fbmP(gw / 250.0 + float2(7.0, 3.0), LKM / 250.0, lite ? 3 : 5, fx / 250.0, fz / 250.0);
    float s1 = g_sig;
    float dt = fbmP(gw / 40.0 + float2(1.0, 9.0), LKM / 40.0, lite ? 2 : 3, fx / 40.0, fz / 40.0);      // billows, ragged edges
    float s2 = g_sig * 0.28;
    n += (dt - 0.5) * 0.28;
    float th = lerp(0.665, 0.5, smoothstep(0.38, 0.74, wx));
    // a soft edge, wider where the pixel spans more cloud detail than it can show (far away it becomes a haze)
    float sp = 1.6 * sqrt(s1 * s1 + s2 * s2);
    float cov = smoothstep(th - 0.006 - sp, th + 0.022 + sp, n);
    float thick = saturate((n - th) * 2.4 / (1.0 + 12.0 * sp));       // thicker inside: brighter tops, a texture
    if (lite) return float2(cov, thick);
    // cirrus: thin high wisps, long along the wind and bent by it
    float ci = fbmP(float2(gw.x / 200.0, gw.y / 32.0 + drag * 0.015) + 70.0, LKM / 200.0, 3, fx / 200.0, fz / 32.0);
    float cis = 1.6 * g_sig;
    float cir = smoothstep(0.56 - cis, 0.8 + cis, ci) * smoothstep(0.3, 0.6, wx) * 0.28;
    return float2(max(cov, cir * (1.0 - cov)), thick + cir * 0.1);
}

// City light density: cities in clusters on the land, brighter along the coasts and rivers, roads between them.
// A Gaussian blob of radius r seen through a pixel of fx by fz km: blurred across the bar, sharp along it, same light.
float blob(float2 v, float r, float fx, float fz)
{
    float ax = r * r + fx * fx, az = r * r + fz * fz;
    return exp(-v.x * v.x / ax - v.y * v.y / az) * r * r / sqrt(ax * az);
}
float cityField(float2 g, Ground o, float fx, float fz)
{
    float lights = 0.0, fleet = 0.0;
    if (o.land > 0.005)
    {
    float cell = 80.0;
    float2 ci = floor(g / cell);
    float d = 0.0;
    [unroll] for (int j = -1; j <= 1; j++)
    [unroll] for (int i = -1; i <= 1; i++)
    {
        float2 c = ci + float2(i, j);
        float cx = c.x - 500.0 * floor((c.x + 0.5) / 500.0);
        float2 h = hash22(float2(cx, c.y) + 13.7);
        float h3 = hash12(float2(cx, c.y) + 71.3);
        float2 at = (c + 0.15 + 0.7 * h) * cell;
        float r = 4.0 + 20.0 * h3 * h3;
        float2 v = g - at;
        // a bright core and the sprawl round it
        d += (0.3 + 0.7 * h.x) * (blob(v, r * 0.3, fx, fz) * 2.0 + blob(v, r, fx, fz) * 0.45) * step(h3, 0.6);
    }
    // roads: two networks of noise middle lines, only where people live
    float fp = fx + 0.12 * fz;
    float n1 = fbmP(g / 160.0 + 90.0, LKM / 160.0, 2, fx / 160.0, fz / 160.0);
    float n2 = fbmP(g / 100.0 + 120.0, LKM / 100.0, 2, fx / 100.0, fz / 100.0);
    float w1 = 0.007 + fp / 160.0 * 0.5, w2 = 0.007 + fp / 100.0 * 0.5;
    float road = exp(-sq((n1 - 0.5) / w1)) * (0.007 / w1) + exp(-sq((n2 - 0.5) / w2)) * (0.007 / w2);
    float u = o.urb;
    lights = d * (0.2 + 0.8 * u) * (1.0 + 1.5 * o.coast + 2.0 * o.river) + road * u * 0.5 + 0.02 * u;
    }
    // out at sea: fishing fleets, loose swarms of bright boats
    if (o.water > 0.005)
    {
        fleet = smoothstep(0.66, 0.8, fbmP(g / 625.0 + 200.0, LKM / 625.0, 2, fx / 625.0, fz / 625.0));
        fleet *= fbmP(g / 50.0 + 300.0, LKM / 50.0, 1, fx / 50.0, fz / 50.0);
    }
    return lights * o.land + fleet * o.water * 0.22;
}

// Point lights on a jittered grid, each one pixel-sharp whatever its distance (J: km per pixel; mean ~1).
float cityDots(float2 g, float2x2 Jinv, float detJ, float cx, float cz, float density)
{
    float2 cell = float2(cx, cz);
    float2 ci = floor(g / cell);
    float per = floor(LKM / cx + 0.5);
    float s = 0.0;
    [unroll] for (int j = -1; j <= 1; j++)
    [unroll] for (int i = -1; i <= 1; i++)
    {
        float2 c = ci + float2(i, j);
        float cxw = c.x - per * floor((c.x + 0.5) / per);
        float2 h = hash22(float2(cxw, c.y) * float2(1.0, 1.37) + cz);
        float hb = hash12(float2(cxw, c.y) + cz * 0.31);
        float2 v = (c + 0.1 + 0.8 * h) * cell - g;
        float2 off = mul(Jinv, v);
        float b = 0.3 + 2.4 * hb * hb * hb;
        // each light shimmers a little through the air, and listens to one band of the music
        int band = (int)(frac(hb * 7.31) * 5.99);
        b *= 0.86 + 0.28 * sin(g_T * (1.1 + 2.3 * frac(hb * 3.7)) + hb * 91.0) + 0.9 * g_play * g_spec[band];
        float present = smoothstep(hb - 0.15, hb + 0.15, density);
        s += b * present * exp(-dot(off, off) * 2.2);
    }
    float area = cx * cz / max(detJ, 1e-6);            // px per cell
    return s * area / (3.14159 / 2.2 * 0.9);
}

// ------------------------------------------------------------------ the sky
// One auroral curtain: a ribbon hanging over the far side of the limb. Its path wanders in depth, so along the bar it
// runs forwards with a wobble: s is the distance along the ribbon, x = s + A sin(p1) + B sin(p2) on the screen. Where
// that wobble almost turns back, the ribbon turns towards us: it is squeezed into a bright S-fold (we look along it)
// and its hem climbs or drops quickly there; where it bulges away, its hem sits lower (farther beyond the limb). Rays
// are drawn along s, so they crowd in the folds. Waves run along the ribbon (the phases move with time).
float3 ribbon(float x, float hL, float k, float sc, float seed, float hemBase, float depthAmp, float tallK, float surge)
{
    float t = g_T;
    float L1 = 95.0 * sc, L2 = 37.0 * sc;
    float A = 0.5 * L1 * (1.0 + 0.12 * (g_lvl - 0.16)), B = 0.28 * L2;          // A/L1 + B/L2 < 1: it never quite turns back
    float p1 = t * 0.05 + seed + 1.3 * surge, p2 = -t * 0.11 + seed * 2.3;
    // the ribbon coordinate of this pixel: x(s) = x. x(s) only ever grows and stays within A + B of s, so the root is
    // bracketed: Newton steps, falling back to halving the bracket whenever a step would leave it (always converges)
    float lo = x - (A + B), hi = x + (A + B), s = x;
    [unroll] for (int i = 0; i < 7; i++)
    {
        float a1 = s / L1 + p1, a2 = s / L2 + p2;
        float fs = s + A * sin(a1) + B * sin(a2) - x;
        float d1 = 1.0 + A / L1 * cos(a1) + B / L2 * cos(a2);
        if (fs > 0.0) hi = s; else lo = s;
        float sn = s - fs / max(d1, 0.05);
        s = (sn > lo && sn < hi) ? sn : 0.5 * (lo + hi);
    }
    float f1 = s / L1 + p1, f2 = s / L2 + p2;
    float ds = 1.0 + A / L1 * cos(f1) + B / L2 * cos(f2);
    float fold = 0.55 / (ds + 0.22) + 0.25;                         // brighter where squeezed, without a hard line at the turn
    // the hem: sharp and bright, its height rising and falling smoothly along the ribbon
    // (the depth wave runs a quarter turn ahead of the folds: at a fold the hem sweeps steeply from low to high, an S)
    float hemY = (hemBase + depthAmp * cos(f1 + 1.1) + 2.4 * sin(f2 + 0.7) + 2.5 * vnoise1(s / (260.0 * sc) + t * 0.01 + seed)) * k;
    float z = hL - hemY;
    float ew = max(1.0 * k, 0.7);
    float edge = smoothstep(-ew, 0.25 * ew, z);
    // fine rays inside the ribbon, drifting slowly along it
    float rays = 0.45 * vnoise1(s / (1.8 * sc) + t * 0.3 + seed * 7.0) + 0.35 * vnoise1(s / (4.6 * sc) - t * 0.17 + 40.0 + seed)
               + 0.2 * vnoise1(s / (12.0 * sc) + t * 0.07 + 70.0);
    float rm = 0.5 + 1.0 * rays * rays;
    // its height changes only slowly along it (a curtain, not columns); the light fades softly upwards into violet
    float H = (13.0 + 9.0 * vnoise1(s / (150.0 * sc) - t * 0.013 + seed)) * tallK * k * (1.0 + 0.5 * surge);
    float Hr = H * (0.85 + 0.35 * rays);
    float body = edge * exp(-max(z, 0.0) / max(Hr, 0.5));
    float hem = edge * exp(-max(z, 0.0) / max(1.4 * k, 0.6));
    float green = body * (1.0 - 0.85 * smoothstep(0.7 * Hr, 2.2 * Hr, z));
    float violet = edge * smoothstep(0.4 * H, 1.4 * H, z) * exp(-max(z - 1.4 * H, 0.0) / max(1.6 * H, 0.5));
    // brighter knots travel along it
    float br = 0.22 + 0.78 * smoothstep(0.25, 0.75, vnoise1(s / (110.0 * sc) - t * 0.02 + seed * 3.0));
    float3 col = C_AUR * (green * rm * 0.75 + hem * (0.55 + 0.5 * rays)) * fold
               + HX(0xB8FFD8) * hem * 0.12 * fold
               + C_AURTOP * violet * (0.06 + 0.14 * rays) * sqrt(fold);
    return col * br;
}

// The aurora over the limb (x px along the bar, hL px over the limb, avail px of space for it): a long curtain over
// the left of the bar and a dimmer one farther away (lower, smaller) right of the middle; both drift over minutes.
float3 aurora(float x, float hL, float avail, float surge)
{
    float sc = g_su;
    if (hL < -3.0 * sc) return float3(0, 0, 0);
    float t = g_T;
    float W = g_W;
    float k = min(sc, avail / 46.0);
    float c1 = W * (0.27 + 0.04 * sin(t * 0.0031)), c2 = W * (0.64 + 0.04 * sin(t * 0.0023 + 2.0));
    float e1 = exp(-sq((x - c1) / (0.2 * W))), e2 = 0.55 * exp(-sq((x - c2) / (0.09 * W)));
    float3 col = float3(0, 0, 0);
    if (e1 > 0.004) col += ribbon(x, hL, k, sc, 0.0, 12.0, 6.0, 1.0, surge) * e1 * smoothstep(0.004, 0.05, e1);
    if (e2 > 0.004) col += ribbon(x, hL, k, sc, 5.7, 8.0, 3.0, 0.75, surge) * e2 * smoothstep(0.004, 0.05, e2);
    col *= smoothstep(0.5, 0.6 + 4.4 * k, hL);                    // it floats clear of the limb
    return col * (1.0 + 0.7 * (g_lvl - 0.16) + 0.9 * surge) * 0.9;
}

// ------------------------------------------------------------------ rare events
// One every 75 s at a random moment of its slot, the five kinds in turn: 0 the station's solar panel drifting into the
// corner, 1 a meteor burning up below, 2 a storm waking up with lightning, 3 a satellite crossing over the limb,
// 4 the aurora surging (by day a storm instead).
static const int EV_ORDER[5] = { 2, 0, 3, 1, 4 };
static const float EV_LEN[5] = { 18.0, 3.6, 24.0, 16.0, 16.0 };
static int g_evK;
static float g_evT, g_evSeed;

void schedule()
{
    float slot = floor(g_T / 75.0);
    g_evSeed = slot;
    int k = (int)(slot - 5.0 * floor((slot + 0.5) / 5.0) + 0.5);
    g_evK = EV_ORDER[clamp(k, 0, 4)];
    g_evT = g_T - slot * 75.0 - (6.0 + 39.0 * hash11(slot * 1.37 + 0.5));
    if (EVENT >= 0) { g_evK = EVENT; g_evT = EVT; g_evSeed = 3.0; }
    if (g_evK == 4 && g_night < 0.5) g_evK = 2;
    if (g_evT < 0.0 || g_evT > EV_LEN[g_evK]) g_evK = -1;
}
float evOn(int k) { return g_evK == k ? 1.0 : 0.0; }
float easeIO(float x) { x = saturate(x); return x * x * (3.0 - 2.0 * x); }
float sdSeg(float2 p, float2 a, float2 b) { float2 pa = p - a, ba = b - a; float h = saturate(dot(pa, ba) / max(dot(ba, ba), 1e-6)); return length(pa - ba * h); }

// The station's solar array wing, drifting in from a corner: gold cells on a dark frame, a glint sliding along it.
// Returns a straight colour and its coverage. p: px along the bar and over the screen edge; S: its scale.
float4 solarPanel(float2 p, float t, float side, float S, float3 rimC)
{
    float inA = easeIO(t / 5.5) * (1.0 - easeIO((t - 12.5) / 5.5));
    float2 base = float2(side > 0.0 ? g_W + 24.0 * S : -24.0 * S, g_limbC + 34.0 * S);
    float ang = -0.36 + 0.025 * sin(t * 0.45);
    float2 dir = float2(-side * cos(ang), sin(ang));
    float reach = lerp(-30.0, 250.0, inA) * S;
    float2 q = p - base;
    float u = dot(q, dir);
    float v = dot(q, float2(-dir.y, dir.x)) * side;
    float L = 40.0 * S + reach;
    float hw = lerp(17.0, 11.0, saturate(u / (300.0 * S))) * S;             // nearer is wider
    float cover = saturate(hw - abs(v) + 0.5) * saturate(L - u + 0.5) * step(-60.0 * S, u);
    // the mast along its far edge, a little longer than the blanket
    float mast = saturate(1.6 * S - abs(v + hw + 1.8 * S) + 0.5) * saturate(L + 14.0 * S - u + 0.5) * step(-60.0 * S, u);
    if (cover + mast <= 0.0) return float4(0, 0, 0, 0);
    // cells: across in two rows each side of a spine, along every 8.5 px
    float cu = frac(u / (8.5 * S)), cv = frac((v + hw) / (hw * 0.5));
    float gu0 = min(cu, 1.0 - cu) * 8.5 * S, gv0 = min(cv, 1.0 - cv) * hw * 0.5;     // px to the nearest seam
    float gap = max(saturate(1.0 - gu0 / 0.8), saturate(1.0 - gv0 / 0.7));
    float spine = saturate(1.2 - abs(v) / S);
    // light: a sheen that changes along it (the sky and the Earth reflected), the glint sliding from tip to base
    float sheen = 0.5 + 0.5 * sin(u / (60.0 * S) + t * 0.3 + v / (9.0 * S));
    float gu = lerp(L, -20.0 * S, easeIO((t - 4.0) / 9.0));
    float glint = exp(-sq((u - gu) / (14.0 * S))) * exp(-sq(v / (hw * 1.3)));
    float3 cell = lerp(HX(0x2A1C0A), HX(0x7A5A26), sheen * 0.6) * (1.0 - 0.7 * gap);
    cell += HX(0xFFE6A8) * glint * 1.6 * (1.0 - 0.6 * gap);
    cell = lerp(cell, HX(0x8C8478), spine * 0.6);
    float edge = saturate(1.6 - (hw - abs(v)) / S) + saturate(1.6 - (L - u) / S);
    cell = lerp(cell, HX(0x9A8A6A) * 0.7, saturate(edge) * 0.7);
    cell += rimC * saturate(1.0 - (hw + v) / (2.5 * S)) * 0.8;                 // lit from the planet below
    float3 col = lerp(HX(0x6A6660) * (0.5 + glint), cell, saturate(cover));
    return float4(col, saturate(max(cover, mast)));
}

// A meteor burning up between us and the ground: a short bright streak, green-white head, orange trail, a flare
// near its end and a faint green train that lingers.
float3 meteor(float2 p, float t, float seed, float S)
{
    float dur = 1.7;
    float side = hash11(seed * 7.1) < 0.5 ? 0.16 : 0.66;
    float x0 = g_W * (side + 0.12 * hash11(seed * 3.3));
    float dx = hash11(seed * 5.9) < 0.5 ? 1.0 : -1.0;
    float2 a = float2(x0, limbY(x0 - 0.5 * g_W) - 3.0 * S);
    float2 b = a + float2(dx * 170.0, -15.0) * S;
    float s = saturate(t / dur);
    float2 head = lerp(a, b, s);
    float br = smoothstep(0.0, 0.12, s) * (0.7 + 1.6 * exp(-sq((s - 0.8) / 0.07))) * (1.0 - smoothstep(0.88, 1.0, s));
    float2 tail = lerp(a, b, max(s - 0.3, 0.0));
    float ds = sdSeg(p, tail, head);
    float along = saturate(dot(p - tail, head - tail) / max(dot(head - tail, head - tail), 1e-4));
    float3 col = lerp(C_SUNRISE * 0.6, HX(0xFFF2C8), along) * exp(-ds * ds / (0.45 * S * S)) * along * along * br * 1.5;
    float2 hv = p - head;
    col += HX(0xD8FFE4) * (exp(-dot(hv, hv) / (0.9 * S * S)) * 2.5 + exp(-length(hv) / (3.0 * S)) * 0.3) * br;
    float tr = exp(-sq(sdSeg(p, a, head) / (1.1 * S)));
    col += HX(0x7CFFB0) * tr * 0.18 * smoothstep(0.3, 1.0, s) * exp(-max(t - dur, 0.0) * 1.2) * step(0.0, t);
    return col;
}

// A satellite: a point of light gliding over the limb, flaring softly once as its panels catch the sun.
float3 satellite(float2 p, float t, float seed, float S, float above)
{
    float dur = 16.0;
    float s = t / dur;
    float dir = hash11(seed * 2.7) < 0.5 ? 1.0 : -1.0;
    float x = g_W * (dir > 0.0 ? lerp(-0.03, 1.03, s) : lerp(1.03, -0.03, s));
    float2 at = float2(x, limbY(x - 0.5 * g_W) + above * (0.55 + 0.25 * s));
    float br = 1.0 + 3.0 * exp(-sq((s - 0.57) / 0.03));
    br *= smoothstep(0.0, 0.06, s) * (1.0 - smoothstep(0.94, 1.0, s));
    float2 v = p - at;
    float d2 = dot(v, v) / (S * S);
    return HX(0xEEF4FF) * (exp(-d2 * 1.3) * 1.6 + exp(-sqrt(d2) / 2.5) * 0.15 * br) * br;
}

// Thunderstorms: big cells on a lattice round the planet (one or two always in view), part of the cloud field. Now and
// then lightning flickers inside one; while the storm event is on, they come alive. Returns the cell's cover; flash
// gets the light of the lightning (ground km space: soft, local).
float stormCell(float2 g, float fx, float fz, float active, out float flash)
{
    float sp = 1250.0;
    float k0 = floor(g.x / sp - 0.5);
    float cov = 0.0;
    flash = 0.0;
    [unroll] for (int i = 0; i <= 1; i++)
    {
        float k = k0 + i;
        float kw = k - 32.0 * floor((k + 0.5) / 32.0);
        float h1 = hash11(kw * 3.7 + 1.0), h2 = hash11(kw * 5.3 + 2.0), h3 = hash11(kw * 1.9 + 3.0);
        float2 c = float2((k + 0.5 + 0.3 * (h1 - 0.5)) * sp, 470.0 + 260.0 * h2);    // in the nearer half of the bar
        float2 v = g - c;
        float r = 95.0 + 70.0 * h3;
        float d = length(v / float2(1.0, 0.75)) / r;
        float lumpy = (vnP(g / 40.0 + kw * 7.0, LKM / 40.0) - 0.5) * zAmp(fz / 40.0);
        cov = max(cov, 1.0 - smoothstep(0.55, 1.0, d + 0.3 * lumpy));
        // lightning: 0.37 s slots; in some, a flash (a double pulse) somewhere in the cell
        float rate = lerp(0.035, 0.7, active);
        float slotT = g_T / 0.37 + kw * 3.1;
        float sl = floor(slotT), ph = frac(slotT);
        float hh = hash12(float2(sl, kw));
        float2 fp = c + (hash22(float2(sl, kw) + 5.0) - 0.5) * r * float2(1.3, 1.0);
        float env = exp(-ph * 14.0) + 0.7 * exp(-max(ph - 0.22, 0.0) * 18.0) * step(0.22, ph);
        float big = 1.0 + active * hash11(sl * 1.3 + kw);
        flash += step(hh, rate) * env * (blob(g - fp, 9.0 * big, fx, fz) * 2.2 + blob(g - fp, 26.0 * big, fx, fz) * 0.45);
    }
    return cov;
}

// ------------------------------------------------------------------ main
float4 main(float2 uv : TEXCOORD) : COLOR
{
    g_T = time + TSHIFT;
    float lvl = level, bt = beat, play = playing;
    g_spec[0] = spectrum(0.05); g_spec[1] = spectrum(0.18); g_spec[2] = spectrum(0.32);
    g_spec[3] = spectrum(0.48); g_spec[4] = spectrum(0.64); g_spec[5] = spectrum(0.8);
    if (NOMUSIC) { lvl = 0.16 + 0.03 * sin(g_T * 0.8); bt = 0.0; play = 0.0; for (int q = 0; q < 6; q++) g_spec[q] = 0.15; }
    g_lvl = saturate(lvl);
    g_beat = saturate(bt);
    g_play = play;

    // -- layout: pixels over the screen edge (yb), the limb's place and the camera that puts it there
    g_W = size.x;
    g_H = size.y;
    // uv.y runs from the bar's top to its bottom for both taskbars; a top taskbar keeps the planet the right way up
    // inside the bar (the space it may get below the bar stays clear)
    float uvy = uv.y;
    bool bottom = TOPTEST ? false : bottomEdge > 0.5;
    g_room = headroom();
    g_full = bottom && g_room > 30.0;
    float yb = (1.0 - uvy) * g_H;
    float xpx = uv.x * g_W;
    float drop;
    if (g_full)
    {
        g_su = g_H / 32.0;
        g_limbC = g_H + 6.0 * sqrt(g_su);
        drop = clamp(max(0.0105 * g_W, 0.18 * g_H), 5.0, 22.0);      // a short card curves a little more
    }
    else
    {
        g_su = min(g_H / 32.0, 1.6);
        g_limbC = 0.7 * g_H;
        drop = min(max(0.0105 * g_W, 0.18 * g_H), 0.28 * g_H);
    }
    g_f = g_W * 0.41955;                              // a 100 degree wide view
    g_dip = drop / (g_f * 0.5557);
    g_kn = KN * 0.0447 / g_dip;                      // a flatter layout keeps the same light and air
    float dScale = g_dip / 0.0447;
    g_h = 2.0 * sq(sin(0.5 * g_dip)) / cos(g_dip);   // the camera's height over the ground (planet radius 1)
    g_cp = cos(g_dip);
    g_sp = sin(g_dip);
    // the air's scale height in px; the camera stays ~7.5 of them up, so looking over the horizon sees black space
    float hsPx = clamp(drop / 8.3, 1.0, 2.2 * sqrt(max(g_su, 0.6)));
    g_Hs = hsPx * g_dip / g_f;
    g_K = 1800.0 / g_dip;                             // km per planet radius: the horizon is 1800 km away
    float Xv = 1.0 / g_Hs;

    setClock(hourNow());
    schedule();
    float S = g_full ? g_su : max(g_H / 40.0, 0.55);   // the events' scale
    float surge = evOn(4) * easeIO(g_evT / 4.0) * (1.0 - easeIO((g_evT - 10.0) / 6.0));
    float stormOn = evOn(2) * easeIO(g_evT / 3.0) * (1.0 - easeIO((g_evT - 19.0) / 5.0));

    float sx = xpx - 0.5 * g_W, sy = yb - g_limbC;
    float3 d = rayDir(sx, sy);
    float H1 = 1.0 + g_h;
    float b = H1 * d.y;
    float disc = b * b - g_h * (2.0 + g_h);
    float s = d.y * d.y;
    float z0 = d.y < 0.0 ? g_h - H1 * (s * 0.5 + s * s * 0.125 + s * s * s * 0.0625) : g_h;
    float t = -b - sqrt(max(disc, 0.0));
    float3 P = float3(0.0, H1, 0.0) + t * d;
    float X = P.x * g_K, Z = P.z * g_K;
    float2x2 J = float2x2(ddx(X), ddy(X), ddx(Z), ddy(Z));
    float detJ = abs(J[0][0] * J[1][1] - J[0][1] * J[1][0]);
    float2x2 Jinv = float2x2(J[1][1], -J[0][1], -J[1][0], J[0][0]) / max(detJ, 1e-6);
    // what crawls as the ground slides is detail finer than the step to the next pixel of the same row (ddx of X); the
    // shear between rows (ddy of X) and the depth across the bar only ever give still patterns
    float fx = abs(J[0][0]);
    float fz = abs(J[1][0]) + abs(J[1][1]);
    float limbW = max(abs(ddx(z0)) + abs(ddy(z0)), 1e-9);
    float groundCov = saturate(0.5 - z0 / limbW);
    float hL = yb - limbY(sx);

    // the orbit: the ground slides to the left, round the planet in ~7 hours
    float speed = 1.6;                                // km per second
    g_scroll = frac((g_T * speed + LON0) / LKM) * LKM;

    // sunlight: white by day, golden while it is low
    float warm = 1.0 - smoothstep(0.9, 2.4, g_aS);
    float3 sunE = lerp(HX(0xFFF6E8), HX(0xFFD49A), warm) * 9.0;
    float3 BR = float3(0.0021, 0.0049, 0.012) * dScale;
    float BM = 0.004 * dScale;
    float insK = 0.15;                                // how much the air scatters towards the eye
    float3 BS = float3(0.023, 0.054, 0.13);           // extinction along the sunlight's path (golden hour, red twilight)
    float Xg = 3.0 * Xv;                              // the haze over the ground sits lower than the limb's band
    float cosT = dot(d, g_Lv);
    float PR = 0.75 * (1.0 + cosT * cosT);
    float gg = 0.76;
    float PM = (1.0 - gg * gg) / pow(max(1.0 + gg * gg - 2.0 * gg * cosT, 1e-4), 1.5) * 0.035;
    float PMg = 0.2 * (1.0 - 0.7744) / pow(max(1.0 + 0.7744 - 1.76 * cosT, 1e-4), 1.5) * 0.035;   // the haze over the ground: a tighter lobe (g 0.88)

    // ---------------------------------------------------------------- sky
    float3 sky = float3(0, 0, 0);
    {
        float tc = max(-b, 0.0);
        float3 Pt = float3(0.0, H1, 0.0) + tc * d;
        float3 Nt = Pt / max(length(Pt), 1e-6);
        // the tangent point's tilt (seen KN times bigger, as the light sees it); its bearing counts for less, so the band
        // stays lit far along the limb on either side of the sun
        float tilt = g_kn * length(Nt.xz);
        float dpsi = atan2(Nt.x, Nt.z) - atan2(g_L.x, g_L.z);
        float el = asin(clamp(g_L.y, -1.0, 1.0));
        float mu = sin(el) * cos(tilt) + cos(el) * sin(tilt) * cos(dpsi * 0.6) + 0.006;
        float zv = max(z0, 0.0) / g_Hs;
        float colV = exp(-zv) * sqrt(6.2831853 * Xv);
        float colM = exp(-zv * 2.5) * sqrt(6.2831853 * Xv / 2.5);
        float colS = chapman(XL, zv, mu);
        float3 Ts = exp(-min(BS * colS, 60.0));
        float boost = 1.0 + 1.0 * g_twi * exp(-abs(xpx - g_sunPix.x) / (0.3 * g_W));
        sky = sunE * Ts * (PR * (1.0 - exp(-BR * colV)) * 0.24 * boost * (1.0 - 0.45 * g_twi) + PM * (1.0 - exp(-BM * colM)));
        // the dust layer over the limb, taller than the air's blue: lit by sunlight that crossed the whole atmosphere,
        // it is the broad orange-tan band of twilight (strongest round the sun, faint by day)
        float colA = exp(-zv / 1.7) * sqrt(6.2831853 * Xv * 1.7) * dScale * fadeOut(4.0, 6.5, zv);     // it tops out low
        sky += sunE * Ts * float3(1.0, 0.72, 0.45) * (0.0018 * colA) * (0.16 + 0.45 * PM) * (0.12 + 0.88 * g_twi) * (0.25 + 0.75 * exp(-abs(xpx - g_sunPix.x) / (0.4 * g_W)));
        // the night side: airglow and moonlight keep a faint line along the limb
        float ag = exp(-sq((zv - 1.2) / 0.6)) * 0.8 + 0.35 * exp(-zv * 1.6);
        sky += HX(0x86B6F2) * ag * (0.06 + 0.1 * g_moonAmt) * (1.0 - g_day);
    }
    // stars near the limb glow, fading out upwards: pinpoints (one pixel, placed anywhere in their cell); only those
    // seen through the air shimmer a little
    float starV = 0.0;
    {
        float2 q = float2(xpx, yb) / 3.0;
        float2 sc = floor(q);
        float hs = hash12(sc + 3.1);
        float2 at = sc + 0.2 + 0.6 * hash22(sc + 5.3);
        float2 dv = (q - at) * 3.0;
        float st = step(0.965, hs) * (0.25 + 0.75 * sq(hash12(sc + 9.7)));
        st *= exp(-dot(dv, dv) * 2.2);
        st *= fadeOut(14.0 * g_su, 50.0 * g_su, hL) * smoothstep(1.5, 5.0, hL);
        st *= 1.0 + 0.45 * sin(g_T * (2.0 + 3.0 * hs) + hs * 50.0) * fadeOut(3.0, 12.0, hL);
        starV = st * (1.0 - 0.85 * g_day);
        sky += HX(0xDCE6FF) * starV * 0.9;
    }
    // aurora: on the night side of the limb
    float avail = g_full ? g_room - 8.0 : g_H - g_limbC;
    float aurAmt = g_night * (1.0 - g_day);
    sky += aurora(xpx, hL, avail, surge) * aurAmt;
    // a satellite crossing over the limb
    if (g_evK == 3)
        sky += satellite(float2(xpx, yb), g_evT, g_evSeed, S, g_full ? 26.0 * S : 0.55 * (g_H - g_limbC + 6.0)) * (1.0 - 0.6 * g_day);

    // the sun's disc and the moon's, behind the planet
    float2 sv = float2(xpx, yb) - g_sunPix;
    float sd = length(sv);
    float disc_s = saturate(g_sunR - sd + 0.5);
    float3 sunCol = lerp(C_SUNRISE, C_SUN, smoothstep(0.0, 0.8, g_aS));
    sky += sunCol * disc_s * 4.0 * g_sunUp;
    float2 mv = float2(xpx, yb) - g_moonPix;
    float md = length(mv);
    float mr = 3.0 * g_su;
    float disc_m = saturate(mr - md + 0.5);
    float lit = smoothstep(-0.3, 0.4, (mv.x * 0.8 - mv.y * 0.3) / mr);
    sky += HX(0xE8ECF4) * disc_m * lerp(0.08, 1.2, lit) * g_moonAmt;
    sky += HX(0x9FB4D8) * exp(-max(md - mr, 0.0) / (2.5 * g_su)) * 0.1 * g_moonAmt;

    // ---------------------------------------------------------------- ground
    float3 grd = float3(0, 0, 0);
    if (groundCov > 0.0)
    {
        float3 N = P / max(length(P), 1e-6);
        float3 Ne = normalize(float3(N.x * g_kn, N.y, N.z * g_kn));
        float mu = dot(Ne, g_L);
        float muv = max(dot(N, -d), 0.0);
        float2 g = float2(X + g_scroll, Z);
        g.x -= LKM * floor(g.x / LKM);
        // what is worth computing at this hour (the same for every pixel, so the branches cost nothing)
        bool lit = g_aS > -0.6;                       // the sun reaches some of the ground or the haze
        bool dim = g_aS < 0.75;                       // some of the ground is dark: city lights
        Ground o = terrain(g, fx, fz, lit);
        float2 cl = clouds(g + float2(g_T * 0.25, 0.0), fx, fz, false);
        float flash, flash2;
        float storm = stormCell(g, fx, fz, stormOn, flash);
        cl = max(cl, float2(storm, storm * 0.9));
        // cloud shadows, cast away from the sun
        float2 sdir = normalize(g_L.xz + 1e-5);
        float slen = clamp(14.0 / max(g_L.y, 0.05), 0.0, 160.0);       // the clouds float high enough for their shadows to step aside
        float2 cls = float2(0.0, 0.0);
        if (g_day > 0.01)
        {
            cls = clouds(g + float2(g_T * 0.25, 0.0) + sdir * slen, fx, fz, true);
            cls.x = max(cls.x, stormCell(g + sdir * slen * 2.0, fx, fz, 0.0, flash2));
        }
        float shadow = 1.0 - 0.55 * cls.x * g_day;
        // clouds lit on the side facing the sun, shaded on the other (by day: one more look towards the sun)
        float selfSh = 0.0;
        if (g_day > 0.01 && cl.x > 0.01)
            selfSh = saturate((cls.y - clouds(g + float2(g_T * 0.25, 0.0), fx, fz, true).y) * 3.0) * saturate(40.0 / slen);   // thicker towards the sun: the shaded side

        float3 Tg = exp(-min(BS * chapman(XL, 0.0, mu), 60.0));
        float3 Ta = exp(-min(BS * chapman(XL, 0.7, mu), 60.0));
        float direct = saturate(mu * 4.0 + 0.02);
        float3 amb = HX(0x6F8FC0) * 0.22 * smoothstep(0.08, 0.6, mu);
        float3 moon = HX(0x8CA2C8) * (0.003 + 0.009 * g_moonAmt);
        float3 alb = o.alb;
        // a little less white across the middle of the bar's height, where the taskbar's own white icons sit
        float3 cloudC = C_CLOUD * lerp(0.68, 0.95, cl.y) * (1.0 - 0.38 * selfSh) * (1.0 - 0.22 * exp(-sq((uvy - 0.5) / 0.3)));
        alb = lerp(alb, cloudC, cl.x);
        float3 col = alb * (sunE * 0.12 * Tg * direct * shadow + amb + moon);
        // night: the city lights, under thin cloud they turn into a soft glow
        float dens = 0.0, dots = 1.0;
        if (dim)
        {
            dens = cityField(g, o, fx, fz);
            float czL = max(2.5, fz * 1.1);
            float cxL = LKM / floor(LKM / (2.5 * max(1.0, 1920.0 / g_W)) + 0.5);      // a whole number of cells round the planet
            if (dens > 0.0005) dots = cityDots(g, Jinv, detJ, cxL, czL, dens * 3.0);
            dots = lerp(1.0, dots, smoothstep(1.5, 4.0, limbY(sx) - yb));      // the first rows under the limb: no grain
            float dark = 1.0 - smoothstep(-0.03, 0.05, mu);
            // a beat rolls a soft ring of light out through the cities from a spot of its own
            float age = -0.12 * log(max(g_beat, 1e-4));
            float x0 = g_W * (0.12 + 0.76 * hash11(floor((g_T - age) * 3.0) * 1.7 + 0.3));
            float ring = exp(-sq((abs(xpx - x0) - age * 1400.0 * S) / (70.0 * S))) * exp(-age * 3.0) * step(age, 1.0);
            float pulse = 1.0 + g_play * (0.12 * sqrt(g_beat) + 0.9 * ring);
            float3 cityC = lerp(C_CITY, C_CITYHI, saturate(dots * dens * 0.3));
            float3 lights = cityC * dens * lerp(1.0, dots, 0.9) * 8.5 * dark * pulse;
            lights *= lerp(0.3, 1.0, smoothstep(1.0, 7.0, limbY(sx) - yb));          // the farthest merge into the haze
            lights *= lerp(1.0, 0.25, cl.x);
            lights += C_CITY * dens * cl.x * 0.15 * dark;
            col += lights;
        }
        // lightning lights its cloud from inside: soft, local, mostly seen on the night side
        col += HX(0xCFE0FF) * flash * (0.2 + 0.8 * cl.x) * (0.5 + cl.y) * lerp(1.0, 0.25, g_day) * 1.8;   // the cloud tops round it take the light
        // the sun's glint on the water
        float3 Rf = reflect(d, N);
        float gl = pow(saturate(dot(Rf, g_Lv)), 1400.0) * (0.08 + 0.92 * o.water) * (1.0 - cl.x);
        col += lerp(C_GOLD, C_SUN, saturate(g_aS - 0.5)) * gl * 1.4 * g_sunUp * Tg;
        // by day the high sun leaves a broad silver sheen on the rough sea, drifting with it along the bar
        float3 Lh = normalize(float3(g_Lv.x, 0.33, g_Lv.z));
        float sheen = pow(saturate(dot(Rf, Lh)), 28.0) * o.water * (1.0 - cl.x) * g_day;
        col += HX(0xE8F0FF) * sheen * 0.32 * Tg;
        // and the moon's: a silver path on the sea below it
        float glm = pow(saturate(dot(Rf, g_Lmv)), 4000.0) * o.water * (1.0 - 0.8 * cl.x);
        float waves = lerp(0.5, vnP(float2(g.x / 3.2, g.y / 9.0), LKM / 3.2), zAmp(fz / 9.0));   // broken up by the swell
        col += HX(0xC8D4EC) * glm * (0.3 + 1.2 * waves * waves) * 0.25 * g_moonAmt;
        // the air between: haze that thickens towards the limb, coloured by the light it gets
        float colR = chapman(Xg, 0.0, muv);
        float colM = chapman(Xg * 2.5, 0.0, muv);
        // looking steeply down the air is clear; it only closes in towards the limb (tau^2 / (tau + 0.4))
        float3 tR = BR * colR;
        tR = tR * tR / (tR + 0.4);
        float tM = BM * colM;
        tM = tM * tM / (tM + 0.4);
        float3 Tv = exp(-min(tR + tM, 60.0));
        // the haze's blue is lit by sky light as much as by the sun, so it stays blue at twilight (as in the mockup);
        // only round the sun does the forward scattering go gold
        float3 Tsoft = exp(-min(BS * 0.3 * chapman(XL, 0.7, mu), 60.0));
        float3 hazeTint = lerp(float3(1.0, 1.0, 1.0), float3(0.7, 0.92, 1.3), g_twi);
        float3 ins = sunE * (Tsoft * hazeTint * PR * (1.0 - exp(-tR)) * insK + Ta * PMg * (1.0 - exp(-tM)));
        ins += HX(0x6F8AB8) * (1.0 - exp(-tR)) * (0.012 + 0.03 * g_moonAmt) * (1.0 - g_day);
        grd = col * Tv + ins;
        if (DBG == 1) grd = float3(o.land, o.coast, o.river);
        if (DBG == 2) grd = float3(dens, dens * 0.5, 0.0);
        if (DBG == 3) grd = float3(dots, dots, dots) * 0.2;
        if (DBG == 4) grd = float3(cl.x, cl.y, cls.x);
    }

    float3 colr = lerp(sky, grd, groundCov);

    // the limb line: the thin bright edge of the air, there by day and night (fainter), white-hot near a low sun
    {
        float zl = abs(z0) / g_Hs;
        float edgeL = exp(-zl / 0.38) * lerp(0.35, 1.0, groundCov < 0.5 ? 1.0 : 0.6);
        float nearSun = exp(-abs(xpx - g_sunPix.x) / (220.0 * g_su)) * g_twi * g_sunUp;
        float3 lc = C_LIMB * (0.3 + 0.12 * g_moonAmt + 0.4 * g_day) + lerp(C_GOLD, C_SUN, 0.5) * nearSun * 1.6;
        colr += lc * edgeL;
    }

    // sun flare: rays and a streak along the limb, over everything
    {
        float vis = g_sunUp * smoothstep(-2.0 * g_sunR, 0.5 * g_sunR, g_sunPix.y - limbY(g_sunPix.x - 0.5 * g_W));
        float an = atan2(sv.y, sv.x);
        // a starburst of fine rays of uneven length (whole multiples of the angle: no seam at -pi)
        float ray = pow(abs(cos(an * 6.0 + 0.3)), 50.0) * (0.6 + 0.4 * cos(an * 5.0 + 1.0))
                  + 0.7 * pow(abs(cos(an * 11.0 + 1.1)), 80.0) * (0.5 + 0.5 * cos(an * 3.0 + 2.0))
                  + 0.5 * pow(abs(cos(an * 17.0 + 2.3)), 110.0);
        float r = sd / g_su;
        float len = 13.0 + 7.0 * cos(an * 4.0 + 0.7);
        float glow = exp(-r / 3.0) * 1.4 + exp(-r / 11.0) * 0.45 + exp(-r / 40.0) * 0.12;
        float streak = exp(-abs(sv.y) / (0.9 * g_su)) * exp(-abs(sv.x) / (45.0 * g_su)) * 0.45;
        float3 fc = lerp(C_SUNRISE, C_GOLD, saturate(g_aS * 2.0 + 0.6));
        float strength = lerp(1.0, 0.3, smoothstep(1.0, 2.2, g_aS));
        colr += (lerp(fc, C_SUN, exp(-r / 4.0)) * glow + fc * (ray * exp(-r / len) * 0.9 + streak)) * vis * strength;
    }

    // a meteor burning up below us
    if (g_evK == 1) colr += meteor(float2(xpx, yb), g_evT, g_evSeed, S);

    // ---------------------------------------------------------------- post
    float3 c = 1.0 - exp(-colr * 1.15);
    c = sqrt(max(c, 0.0));
    // the station's solar panel drifting into a corner, in front of everything
    float panelA = 0.0;
    if (g_evK == 0)
    {
        float side = hash11(g_evSeed * 4.3) < 0.5 ? 1.0 : -1.0;
        float3 rimC = lerp(HX(0x6F8FC0) * 0.5, HX(0x5A6A8A) * 0.25, g_night) + C_CITY * 0.06 * g_night;
        float4 pn = solarPanel(float2(xpx, yb), g_evT, side, S, rimC);
        float3 pc = sqrt(1.0 - exp(-pn.rgb * lerp(1.6, 0.9, g_night)));
        c = lerp(c, pc, pn.a);
        panelA = pn.a;
    }
    float a = 1.0;
    bool inBar = uvy >= 0.0 && uvy <= 1.0;
    // the bar's two ends a little softer than its middle, so it sits into the screen
    if (inBar) c *= lerp(0.8, 1.0, smoothstep(0.0, 110.0 * g_su, min(xpx, g_W - xpx)));
    if (!inBar)
    {
        if (g_full)
        {
            // over the desktop: a veil of black space close over the limb, thinning upwards, and light on it (the
            // light's own coverage, so a dim glow never greys a light desktop); nothing reaches the top edge
            float up = yb - g_H;
            float lm = max(c.r, max(c.g, c.b));
            float veil = 0.9 * sq(fadeOut(0.0, 0.7 * g_room, hL));
            float cov = max(max(max(veil, lm), groundCov), panelA);
            a = cov * fadeOut(g_room - 14.0, g_room - 3.0, up);
            c = c / max(cov, 1e-4);
        }
        else
        {
            a = 0.0;
        }
    }
    c += (hash12(uv * float2(1913.0, 257.0) + frac(g_T * 7.13) * 91.7) - 0.5) / 255.0;
    return paint(max(c, 0.0), a);
}
