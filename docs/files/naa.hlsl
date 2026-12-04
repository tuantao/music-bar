//! name: Sakura Swing v4 (Xích Đu Anh Đào · Siêu Mượt)
//! author: MusicBar v2 Custom · tối ưu bởi Antigravity
//! kind: progress
//! headroom: 160
//! description: Cây anh đào rủ tán thoáng hàng trăm bông 5 cánh rời, xích đu cô gái đung đưa dịu mắt và cánh hoa 3D bay đầy trời — tối ưu siêu nhẹ 1-pass cho mọi máy

static const float PI  = 3.14159265;
static const float TAU = 6.28318530;

float hash11(float p)
{
    p = frac(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return frac(p);
}

float3 hash32(float2 p)
{
    float3 p3 = frac(float3(p.xyx) * float3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yxz + 33.33);
    return frac((p3.xxy + p3.yzz) * p3.zyx);
}

float smin(float a, float b, float k)
{
    float h = saturate(0.5 + 0.5 * (b - a) / max(k, 1e-4));
    return lerp(b, a, h) - k * h * (1.0 - h);
}

float sdTaperedSeg(float2 p, float2 a, float2 b, float ra, float rb)
{
    float2 pa = p - a;
    float2 ba = b - a;
    float h = saturate(dot(pa, ba) / max(dot(ba, ba), 1e-5));
    return length(pa - ba * h) - lerp(ra, rb, h);
}

float sdSegment(float2 p, float2 a, float2 b)
{
    float2 pa = p - a;
    float2 ba = b - a;
    float h = saturate(dot(pa, ba) / max(dot(ba, ba), 1e-5));
    return length(pa - ba * h);
}

float sdEllipse(float2 p, float2 r)
{
    float k0 = length(p / r);
    float k1 = length(p / (r * r));
    return k0 * (k0 - 1.0) / max(k1, 1e-4);
}

float2 rot2(float2 p, float a)
{
    float c = cos(a);
    float s = sin(a);
    return float2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void overLayer(float3 srcCol, float srcA, inout float3 dstCol, inout float dstA)
{
    srcA = saturate(srcA);
    if (srcA <= 0.001) return;
    float outA = srcA + dstA * (1.0 - srcA);
    dstCol = (srcCol * srcA + dstCol * dstA * (1.0 - srcA)) / max(outA, 1e-4);
    dstA = saturate(outA);
}

// ============================================================================
// TRUE 3D-TUMBLING SAKURA PETAL SDF
// ============================================================================
float3 drawSakuraPetal(float2 p, float scale, float rotAngle, float tumblePhase)
{
    float2 q = rot2(p, -rotAngle) / max(scale, 0.05);

    float tumble = cos(tumblePhase);
    float squash = lerp(0.36, 1.0, abs(tumble));
    q.y /= squash;

    if (dot(q, q) > 52.0) return float3(0.0, 0.0, 0.0);

    float width = lerp(0.55, 2.65, smoothstep(-3.4, 2.2, q.x)) * smoothstep(4.3, 2.2, q.x);
    float body = abs(q.y) - width;
    float ends = max(q.x - 3.7, -3.5 - q.x);
    float d = max(body, ends);
    float oval = length(float2((q.x - 0.1) * 0.84, q.y * 1.44)) - 3.25;
    d = lerp(oval, d, 0.35);

    float notch = length(float2((q.x - 3.45) * 1.1, q.y * 1.35)) - 0.95;
    d = max(d, -notch);

    float aa = 0.65 / max(scale, 0.2);
    float a = smoothstep(aa, -aa * 0.5, d);
    if (a <= 0.001) return float3(0.0, 0.0, 0.0);

    float grad = saturate((q.x + 2.8) / 6.2);
    float sheen = smoothstep(0.55, 0.98, abs(tumble)) * smoothstep(2.0, -1.0, abs(q.y));
    return float3(a, grad, sheen);
}

void blendPetal(float3 pet, float vis, float tintRnd, float aboveBar, inout float3 col, inout float alpha)
{
    if (pet.x <= 0.001 || vis <= 0.001) return;

    float3 deepRose  = float3(0.98, 0.54, 0.74);
    float3 midSakura = float3(1.00, 0.74, 0.86);
    float3 paleCream = float3(1.00, 0.93, 0.97);

    float3 pCol = lerp(deepRose, lerp(midSakura, paleCream, 0.55 - 0.30 * aboveBar), pet.y);
    pCol = lerp(pCol, float3(1.00, 0.82, 0.90), tintRnd * 0.25);
    pCol += float3(0.05, 0.04, 0.05) * pet.z;

    overLayer(pCol, pet.x * vis, col, alpha);
}

// ============================================================================
// SINGLE-CELL O(1) PARALLAX SAKURA PETAL LAYER (1 lookup instead of 2x2 = 4x faster!)
// Margin + wobble keep every petal strictly inside its own cell -> zero clipping.
// ============================================================================
void addFastPetalLayer(
    float2 px,
    float t,
    float cellSize,
    float2 windVel,
    float density,
    float minScale,
    float maxScale,
    float layerOp,
    float2 layerSeed,
    float aboveBar,
    inout float3 col,
    inout float alpha)
{
    float2 worldP = px - windVel * t;
    float2 cell = floor(worldP / cellSize);
    float3 h = hash32(cell + layerSeed);
    if (h.x > density) return;

    float sc = lerp(minScale, maxScale, frac(h.z * 6.17));
    float maxR = 7.2 * sc;
    float2 baseJitter = lerp(float2(0.24, 0.24), float2(0.76, 0.76), h.yz);
    float2 dp0 = worldP - (cell + baseJitter) * cellSize;
    float coarseR = maxR + 0.062 * cellSize;
    if (dot(dp0, dp0) > coarseR * coarseR) return;

    float phase = h.x * 43.0 + h.y * 21.0;
    float2 jitter = baseJitter + float2(sin(t * 0.95 + phase), cos(t * 1.35 + phase * 1.2)) * 0.06;
    float2 dp = worldP - (cell + jitter) * cellSize;
    if (dot(dp, dp) > maxR * maxR) return;

    float rot = -0.35 + h.y * TAU + sin(t * (1.3 + 0.8 * h.z) + phase) * 0.9;
    float spin = t * (2.0 + 1.8 * h.x) + phase;
    float3 pet = drawSakuraPetal(dp, sc, rot, spin);
    blendPetal(pet, layerOp, h.z, aboveBar, col, alpha);
}

// Single-cell wind-blown petals shedding off the tree canopy (O(1), 1 lookup!)
void addTreePetalStream(
    float2 px, float t, float treeX, float scaleH,
    float topFade, float aboveBar, inout float3 col, inout float alpha)
{
    float cellSize = 62.0 * scaleH;
    float2 windVel = float2(56.0, -14.0) * scaleH;
    float2 worldP = px - windVel * t;
    float2 cell = floor(worldP / cellSize);
    float3 h = hash32(cell + float2(301.7, 19.3));

    float sc = lerp(0.88, 1.38, h.z) * scaleH;
    float maxR = 7.2 * sc;
    float2 baseJitter = lerp(float2(0.24, 0.24), float2(0.76, 0.76), h.yz);
    float2 dp0 = worldP - (cell + baseJitter) * cellSize;
    float coarseR = maxR + 0.065 * cellSize;
    if (dot(dp0, dp0) > coarseR * coarseR) return;

    float phase = h.x * 37.0 + h.y * 23.0;
    float2 jitter = baseJitter + float2(sin(t * 1.1 + phase), cos(t * 1.6 + phase * 1.3)) * 0.062;
    float2 pWorld = (cell + jitter) * cellSize;
    float2 dp = worldP - pWorld;
    if (dot(dp, dp) > maxR * maxR) return;

    float2 pScreen = pWorld + windVel * t;
    float downwind = max(pScreen.x - treeX, 0.0);
    float dens = 0.92 * exp(-downwind / (760.0 * scaleH))
               * smoothstep(treeX - 55.0 * scaleH, treeX + 10.0 * scaleH, pScreen.x)
               * smoothstep(236.0 * scaleH, 145.0 * scaleH, pScreen.y);
    float vis = smoothstep(h.x - 0.12, h.x + 0.04, dens);
    if (vis <= 0.001) return;

    float rot = -0.3 + h.y * TAU + sin(t * 1.5 + phase) * 0.9;
    float spin = t * (2.2 + 1.5 * h.z) + phase;
    float3 pet = drawSakuraPetal(dp, sc, rot, spin);
    blendPetal(pet, vis * topFade * lerp(0.86, 0.64, aboveBar), h.z, aboveBar, col, alpha);
}

// ============================================================================
// WEEPING SAKURA (SHIDAREZAKURA) — BOUNDING-BOX CULLED WOOD + CRISP 5-PETAL CANOPY
// ============================================================================
float2 weepingTip(float2 a, float len, float leanX, float t, float phase)
{
    float w = sin(t * 1.35 + phase) * 4.5 + sin(t * 2.1 + phase * 1.7) * 1.4;
    return a + float2(leanX + w, -len);
}

float sdWeepingSprig(float2 p, float2 a, float len, float leanX, float t, float phase)
{
    float2 tip = weepingTip(a, len, leanX, t, phase);
    float2 mid = lerp(a, tip, 0.50) + float2(leanX * 0.22 + sin(t * 1.35 + phase - 0.6) * 1.8, 4.0);
    return min(sdTaperedSeg(p, a, mid, 0.85, 0.58), sdTaperedSeg(p, mid, tip, 0.58, 0.35));
}

float sdWeepingSakuraWood(float2 tp, float t)
{
    float sway = sin(t * 0.90) * 1.2 * saturate(tp.y / 170.0);
    float2 p = tp - float2(sway, 0.0);
    float d = 1e5;

    // 1. Trunk & roots
    if (p.x > -34.0 && p.x < 60.0 && p.y < 176.0)
    {
        float gnarl = sin(p.y * 0.16) * 1.1 + cos(p.y * 0.39) * 0.45;
        float2 pt = p + float2(gnarl * smoothstep(160.0, 15.0, p.y), 0.0);
        d = sdTaperedSeg(pt, float2(-15.0, -2.0), float2(-2.0, 26.0), 11.5, 7.6);
        d = smin(d, sdTaperedSeg(pt, float2(14.0, -2.0), float2(3.0, 22.0), 8.2, 5.2), 5.5);
        d = smin(d, sdTaperedSeg(pt, float2(-2.0, 24.0), float2(-6.0, 74.0), 7.6, 6.2), 4.0);
        d = smin(d, sdTaperedSeg(pt, float2(-6.0, 72.0), float2(12.0, 128.0), 6.2, 4.7), 4.0);
        d = smin(d, sdTaperedSeg(pt, float2(12.0, 126.0), float2(42.0, 162.0), 4.7, 3.5), 3.5);
    }

    // 2. Main overarching bough
    if (p.x > 32.0 && p.x < 334.0 && p.y > 148.0 && p.y < 200.0)
    {
        d = smin(d, sdTaperedSeg(p, float2(40.0, 160.0), float2(96.0, 184.0), 3.5, 2.7), 3.0);
        d = smin(d, sdTaperedSeg(p, float2(94.0, 184.0), float2(158.0, 190.0), 2.7, 2.0), 3.0);
        d = smin(d, sdTaperedSeg(p, float2(156.0, 190.0), float2(224.0, 186.0), 2.0, 1.35), 2.5);
        d = smin(d, sdTaperedSeg(p, float2(222.0, 186.0), float2(284.0, 174.0), 1.35, 0.80), 2.0);
        d = smin(d, sdTaperedSeg(p, float2(282.0, 174.0), float2(326.0, 162.0), 0.80, 0.40), 1.5);
    }

    // 3a. Left crown forks
    if (p.x > -72.0 && p.x < 52.0 && p.y > 104.0 && p.y < 232.0)
    {
        d = smin(d, sdTaperedSeg(p, float2(4.0, 114.0), float2(-28.0, 158.0), 3.8, 2.1), 2.8);
        d = smin(d, sdTaperedSeg(p, float2(-26.0, 156.0), float2(-62.0, 196.0), 2.1, 0.9), 2.0);
        d = smin(d, sdTaperedSeg(p, float2(-14.0, 140.0), float2(-52.0, 146.0), 1.8, 0.7), 1.8);
        d = smin(d, sdTaperedSeg(p, float2(16.0, 134.0), float2(6.0, 188.0), 3.1, 1.4), 2.4);
        d = smin(d, sdTaperedSeg(p, float2(6.0, 186.0), float2(-16.0, 224.0), 1.4, 0.55), 1.5);
        d = smin(d, sdTaperedSeg(p, float2(12.0, 168.0), float2(42.0, 220.0), 1.7, 0.65), 1.8);
    }

    // 3b. Center & right upper twigs
    if (p.x > 46.0 && p.x < 318.0 && p.y > 162.0 && p.y < 238.0)
    {
        d = smin(d, sdTaperedSeg(p, float2(52.0, 168.0), float2(86.0, 214.0), 2.3, 1.0), 2.0);
        d = smin(d, sdTaperedSeg(p, float2(84.0, 212.0), float2(128.0, 232.0), 1.0, 0.45), 1.4);
        d = smin(d, sdTaperedSeg(p, float2(118.0, 186.0), float2(158.0, 222.0), 1.8, 0.75), 1.8);
        d = smin(d, sdTaperedSeg(p, float2(166.0, 190.0), float2(214.0, 224.0), 1.65, 0.70), 1.8);
        d = smin(d, sdTaperedSeg(p, float2(212.0, 222.0), float2(256.0, 230.0), 0.70, 0.35), 1.2);
        d = smin(d, sdTaperedSeg(p, float2(214.0, 186.0), float2(268.0, 208.0), 1.25, 0.50), 1.4);
        d = smin(d, sdTaperedSeg(p, float2(266.0, 207.0), float2(312.0, 214.0), 0.55, 0.30), 1.0);
        d = smin(d, sdTaperedSeg(p, float2(252.0, 180.0), float2(296.0, 194.0), 0.90, 0.38), 1.0);
    }

    // 4a. Left weeping sprigs
    if (p.x > 48.0 && p.x < 102.0 && p.y > 96.0 && p.y < 182.0)
    {
        d = min(d, sdWeepingSprig(p, float2(56.0, 168.0), 68.0, 6.0, t, 0.4));
        d = min(d, sdWeepingSprig(p, float2(78.0, 177.0), 54.0, 8.0, t, 1.7));
    }
    // 4b. Right weeping curtain
    if (p.x > 190.0 && p.x < 312.0 && p.y > 80.0 && p.y < 194.0)
    {
        d = min(d, sdWeepingSprig(p, float2(200.0, 188.0), 88.0, 14.0, t, 2.5));
        d = min(d, sdWeepingSprig(p, float2(226.0, 185.0), 98.0, 18.0, t, 3.6));
        d = min(d, sdWeepingSprig(p, float2(254.0, 180.0), 76.0, 15.0, t, 4.9));
        d = min(d, sdWeepingSprig(p, float2(284.0, 173.0), 58.0, 12.0, t, 6.1));
    }

    return d;
}

// Crisp 5-petal sakura blossom
float3 drawBlossom5(float2 q, float radius, float rotAng)
{
    float r = length(q);
    if (r > radius * 1.18) return float3(0.0, 0.0, 0.0);

    float a = atan2(q.y, q.x) - rotAng;
    float sector = fmod(a + PI * 10.0, TAU / 5.0) - (PI / 5.0);
    float ca = cos(sector * 2.5);
    float petalR = radius * (0.42 + 0.58 * pow(saturate(ca), 0.72));
    float tipNotch = exp(-sector * sector * 48.0) * 0.13 * radius;
    float d = r - (petalR - tipNotch);

    float aa = 0.62;
    float alpha = smoothstep(aa, -aa * 0.4, d);
    if (alpha <= 0.001) return float3(0.0, 0.0, 0.0);

    float radGrad = saturate(r / max(radius, 1.0));
    float stamen  = smoothstep(radius * 0.26, radius * 0.06, r);
    return float3(alpha, radGrad, stamen);
}

// Bounding-box-friendly canopy envelope
float canopyGrowMask(float2 p, float t)
{
    float sway = sin(t * 0.90) * 1.2 * saturate(p.y / 170.0);
    float2 q = p - float2(sway, 0.0);

    float dZone = 1e5;
    if (q.y > 125.0)
    {
        dZone = min(dZone, sdSegment(q, float2(-58.0, 192.0), float2(28.0, 214.0)) - 34.0);
        dZone = min(dZone, sdSegment(q, float2(24.0, 212.0),  float2(142.0, 224.0)) - 32.0);
        dZone = min(dZone, sdSegment(q, float2(142.0, 222.0), float2(252.0, 220.0)) - 26.0);
        dZone = min(dZone, sdSegment(q, float2(226.0, 196.0), float2(318.0, 198.0)) - 22.0);
        dZone = min(dZone, sdSegment(q, float2(42.0, 166.0),  float2(148.0, 194.0)) - 18.0);
        dZone = min(dZone, sdSegment(q, float2(-46.0, 148.0), float2(-12.0, 166.0)) - 19.0);
    }

    float dSprig = 1e5;
    if (q.y < 200.0 && q.x > 40.0 && q.x < 105.0)
    {
        dSprig = min(dSprig, sdSegment(q, float2(56.0, 168.0), weepingTip(float2(56.0, 168.0), 68.0, 6.0, t, 0.4)) - 8.5);
        dSprig = min(dSprig, sdSegment(q, float2(78.0, 177.0), weepingTip(float2(78.0, 177.0), 54.0, 8.0, t, 1.7)) - 7.5);
    }
    if (q.y < 205.0 && q.x > 184.0 && q.x < 318.0)
    {
        dSprig = min(dSprig, sdSegment(q, float2(200.0, 188.0), weepingTip(float2(200.0, 188.0), 88.0, 14.0, t, 2.5)) - 9.5);
        dSprig = min(dSprig, sdSegment(q, float2(226.0, 185.0), weepingTip(float2(226.0, 185.0), 98.0, 18.0, t, 3.6)) - 10.5);
        dSprig = min(dSprig, sdSegment(q, float2(254.0, 180.0), weepingTip(float2(254.0, 180.0), 76.0, 15.0, t, 4.9)) - 9.0);
        dSprig = min(dSprig, sdSegment(q, float2(284.0, 173.0), weepingTip(float2(284.0, 173.0), 58.0, 12.0, t, 6.1)) - 8.0);
    }

    float girlClear = smoothstep(22.0, 44.0, length(q - float2(138.0, 134.0)));
    float crownEnv = smoothstep(8.0, -14.0, dZone) * girlClear;
    float sprigEnv = smoothstep(4.5, -5.0, dSprig);

    float dap1 = 0.5 + 0.5 * sin(q.x * 0.085 + cos(q.y * 0.095) * 1.9);
    float dap2 = 0.5 + 0.5 * cos(q.x * 0.145 - q.y * 0.125 + 1.3);
    float dapple = smoothstep(0.18, 0.72, dap1 * 0.60 + dap2 * 0.40);

    float ceilFade = smoothstep(242.0, 224.0, p.y);
    return saturate(max(crownEnv * (0.35 + 0.65 * dapple), sprigEnv)) * ceilFade;
}

// Rejects far cells by radius BEFORE calling canopyGrowMask -> crisp unclipped v2 flowers at ~6x lower cost!
void addCanopyBlossomLayer(
    float2 tp,
    float t,
    float cellSize,
    float minR,
    float maxR,
    float densityScale,
    float layerAlpha,
    float brightnessBias,
    float2 layerSeed,
    inout float3 col,
    inout float alpha)
{
    if (tp.y < 68.0 || tp.y > 244.0 || tp.x < -86.0 || tp.x > 346.0) return;

    float2 drift = float2(sin(t * 1.05 + layerSeed.x) * 1.6, cos(t * 1.30 + layerSeed.y) * 0.7);
    float2 p = tp - drift;
    float2 baseCell = floor(p / cellSize - 0.5);
    float boundR2 = (maxR * 1.35) * (maxR * 1.35);

    [loop]
    for (int dy = 0; dy <= 1; dy++)
    {
        [loop]
        for (int dx = 0; dx <= 1; dx++)
        {
            float2 cell = baseCell + float2((float)dx, (float)dy);
            float3 h = hash32(cell + layerSeed);
            if (h.x > densityScale) continue;

            float2 bCenter = (cell + lerp(float2(0.22, 0.22), float2(0.78, 0.78), h.yz)) * cellSize;
            float2 q = p - bCenter;
            if (dot(q, q) > boundR2) continue;

            float grow = canopyGrowMask(bCenter + drift, t);
            if (grow <= 0.06 || h.x > grow * densityScale) continue;

            float rad = lerp(minR, maxR, frac(h.z * 7.13)) * lerp(0.76, 1.08, grow);
            if (dot(q, q) > (rad * 1.22) * (rad * 1.22)) continue;

            float rot = h.y * TAU + sin(t * 1.2 + h.x * 18.0) * 0.14;
            float3 fl = drawBlossom5(q, rad, rot);
            if (fl.x <= 0.001) continue;

            float sun = saturate((bCenter.y - 115.0) / 110.0) * 0.5 + brightnessBias;
            float3 coreRose  = lerp(float3(0.94, 0.44, 0.64), float3(0.99, 0.62, 0.78), saturate(sun));
            float3 petalPink = lerp(float3(0.99, 0.70, 0.83), float3(1.00, 0.88, 0.94), frac(h.x * 5.7) * 0.65 + saturate(sun) * 0.35);
            float3 petalTip  = float3(1.00, 0.96, 0.98);
            float3 stamenCol = (h.z > 0.4) ? float3(0.96, 0.40, 0.60) : float3(1.00, 0.82, 0.46);

            float3 bCol = lerp(coreRose, lerp(petalPink, petalTip, smoothstep(0.45, 0.95, fl.y)), smoothstep(0.10, 0.75, fl.y));
            bCol = lerp(bCol, stamenCol, fl.z * 0.82);

            overLayer(bCol, fl.x * layerAlpha, col, alpha);
        }
    }
}

// ============================================================================
// PENDULUM SWING + SLEEK ANIME SILHOUETTE GIRL (single-eval SDF + analytical rim)
// ============================================================================
float sdGirlBody(float2 gp, float t, float legLag, float ropeHalfGap)
{
    float2 headC = float2(-1.8, 42.5);
    float dHead = sdEllipse(rot2(gp - headC, -0.10), float2(6.2, 6.9));
    dHead = smin(dHead, length(gp - float2(3.6, 39.8)) - 1.6, 1.5);

    float dBody = sdTaperedSeg(gp, float2(-2.6, 36.2), float2(-3.2, 30.8), 2.1, 2.7);
    dBody = smin(dBody, sdTaperedSeg(gp, float2(-3.2, 30.8), float2(-4.2, 18.8), 4.3, 3.7), 2.4);
    dBody = smin(dBody, sdTaperedSeg(gp, float2(-4.0, 18.8), float2(-0.5, 10.2), 3.9, 5.4), 2.4);

    float skirtWave = sin(t * 2.5 + gp.x * 0.24) * 1.0;
    float dSkirt = sdTaperedSeg(gp, float2(-0.8, 11.8), float2(8.0, 5.2 + skirtWave * 0.3), 5.2, 7.6);
    dSkirt = smin(dSkirt, sdTaperedSeg(gp, float2(-3.2, 10.8), float2(-10.2, 3.8 + skirtWave * 0.35), 4.0, 4.6), 2.8);
    dBody = smin(dBody, dSkirt, 2.4);

    float dArmB = sdTaperedSeg(gp, float2(-3.8, 30.0), float2(-9.2, 24.2), 1.85, 1.35);
    dArmB = smin(dArmB, sdTaperedSeg(gp, float2(-9.2, 24.2), float2(-ropeHalfGap, 30.5), 1.35, 1.2), 1.4);
    float dArmF = sdTaperedSeg(gp, float2(0.5, 29.0), float2(6.5, 24.2), 1.75, 1.3);
    dArmF = smin(dArmF, sdTaperedSeg(gp, float2(6.5, 24.2), float2(ropeHalfGap, 29.8), 1.3, 1.15), 1.4);

    float2 hipF  = float2(4.2, 6.8);
    float2 kneeF = float2(18.0, 3.2 + legLag * 7.5);
    float2 footF = kneeF + rot2(float2(14.5, -9.8), legLag * 0.62);
    float dLegF = sdTaperedSeg(gp, hipF, kneeF, 2.9, 2.05);
    dLegF = smin(dLegF, sdTaperedSeg(gp, kneeF, footF, 2.05, 1.05), 1.6);
    dLegF = smin(dLegF, sdTaperedSeg(gp, footF, footF + float2(3.8, -0.8), 1.05, 0.55), 0.8);

    float2 hipB  = float2(1.2, 5.2);
    float2 kneeB = float2(12.2, -1.5 + legLag * 5.0);
    float2 footB = kneeB + rot2(float2(7.0, -15.0), legLag * 0.72);
    float dLegB = sdTaperedSeg(gp, hipB, kneeB, 2.8, 1.95);
    dLegB = smin(dLegB, sdTaperedSeg(gp, kneeB, footB, 1.95, 1.0), 1.6);
    dLegB = smin(dLegB, sdTaperedSeg(gp, footB, footB + float2(3.0, -1.2), 1.0, 0.55), 0.8);

    float dHair = length(gp - float2(-4.0, 43.8)) - 6.6;
    float hx = clamp(gp.x + 5.0, 0.0, 34.0);
    float ht = hx / 34.0;
    float hairCenterY = 42.2 - 7.5 * ht + sin(ht * 4.2 - t * 2.9) * (1.5 + 2.2 * ht);
    float hairHalfThick = lerp(5.8, 0.5, pow(ht, 0.85)) * smoothstep(35.5, 28.5, gp.x + 5.0);
    float dCurtain = abs(gp.y - hairCenterY) - hairHalfThick;
    dCurtain = max(dCurtain, max(-gp.x - 6.0, gp.x - 30.0));
    dHair = smin(dHair, dCurtain, 2.2);

    float wBot = sin(t * 2.7 + 0.9) * 2.4;
    dHair = smin(dHair, sdTaperedSeg(gp, float2(8.0, 35.5), float2(27.0, 31.0 + wBot), 1.8, 0.35), 1.6);

    float dGirl = smin(dHead, dBody, 1.6);
    dGirl = smin(dGirl, min(dArmB, dArmF), 1.2);
    dGirl = smin(dGirl, min(dLegF, dLegB), 1.3);
    dGirl = smin(dGirl, dHair, 1.4);
    return dGirl;
}

void drawSwingAndGirl(float2 tp, float t, float bt, out float3 colOut, out float alphaOut)
{
    colOut = float3(0.0, 0.0, 0.0);
    alphaOut = 0.0;

    float branchSway = sin(t * 0.90) * 1.2;
    float2 pivot = float2(138.0 + branchSway, 188.0);
    float ropeLen = 108.0;
    float ropeHalfGap = 11.5;

    float theta = 0.20 * sin(t * 1.05);
    float legLag = 0.28 * sin(t * 1.05 - 0.55);

    float2 downDir = float2(sin(theta), -cos(theta));
    float2 seatCenter = pivot + downDir * ropeLen;
    float2 gp = rot2(tp - seatCenter, -theta);

    if (gp.x < -30.0 || gp.x > 64.0 || gp.y < -34.0 || gp.y > ropeLen + 6.0) return;

    float dRopeL = sdSegment(gp, float2(-ropeHalfGap, 0.0), float2(-ropeHalfGap, ropeLen + 2.0));
    float dRopeR = sdSegment(gp, float2( ropeHalfGap, 0.0), float2( ropeHalfGap, ropeLen + 2.0));
    float aRopes = smoothstep(0.75, -0.35, min(dRopeL, dRopeR) - 0.80);

    // Along upper ropes above the girl, exit immediately
    if (gp.y > 54.0)
    {
        overLayer(float3(0.34, 0.24, 0.28), aRopes * 0.56, colOut, alphaOut);
        return;
    }

    float aSeat = smoothstep(0.75, -0.35, sdTaperedSeg(gp, float2(-15.5, 0.0), float2(15.5, 0.0), 2.1, 2.1));

    float rw1 = sin(t * 3.0 - 0.6) * 2.8;
    float rw2 = sin(t * 3.0 - 2.3) * 4.0;
    float rw3 = sin(t * 2.5 + 1.1) * 2.6;
    float rw4 = sin(t * 2.5 - 0.9) * 3.8;

    float dRib1 = sdTaperedSeg(gp, float2(2.0, 39.5), float2(24.0, 38.0 + rw1), 1.40, 1.05);
    dRib1 = smin(dRib1, sdTaperedSeg(gp, float2(24.0, 38.0 + rw1), float2(48.0, 36.5 + rw2), 1.05, 0.35), 1.4);
    float dRib2 = sdTaperedSeg(gp, float2(0.0, 37.5), float2(22.0, 31.5 + rw3), 1.30, 0.95);
    dRib2 = smin(dRib2, sdTaperedSeg(gp, float2(22.0, 31.5 + rw3), float2(44.0, 29.0 + rw4), 0.95, 0.35), 1.4);
    float aRib = smoothstep(0.80, -0.35, min(dRib1, dRib2));

    float dGirl = sdGirlBody(gp, t, legLag, ropeHalfGap);
    float aGirl = smoothstep(0.80, -0.45, dGirl);

    float3 ropeCol = float3(0.34, 0.24, 0.28);
    float3 seatCol = float3(0.40, 0.26, 0.28);
    float3 ribCol  = lerp(float3(0.98, 0.62, 0.78), float3(1.00, 0.86, 0.92), saturate((gp.x - 2.0) / 46.0));

    float2 fromCore = gp - float2(2.0, 24.0);
    float facing = saturate(dot(fromCore / max(length(fromCore), 1e-3), float2(0.7071, 0.7071)) * 0.8 + 0.35);
    float dirRim = smoothstep(-1.8, -0.15, dGirl) * smoothstep(0.6, -0.1, dGirl) * facing;
    float3 girlBase = float3(0.20, 0.14, 0.20);
    float3 girlRim  = lerp(float3(1.00, 0.74, 0.86), float3(1.00, 0.90, 0.74), 0.35 + 0.15 * bt);
    float3 girlCol  = lerp(girlBase, girlRim, dirRim * 0.78);

    overLayer(ropeCol, aRopes * 0.56, colOut, alphaOut);
    overLayer(ribCol,  aRib   * 0.68, colOut, alphaOut);
    overLayer(seatCol, aSeat  * 0.64, colOut, alphaOut);
    overLayer(girlCol, aGirl  * 0.66, colOut, alphaOut);
}

// ============================================================================
// TASKBAR MOTION LAYERS (STRICTLY INSIDE TASKBAR, 1-2 CELLS MAX)
// ============================================================================
void addTaskbarFireflies(
    float2 px, float t, float barH, float bt, float inBar,
    float cellW, float speedX, float density, float seedOffset,
    inout float3 col, inout float alpha)
{
    float scrollX = px.x - speedX * t;
    float baseC = floor(scrollX / cellW);

    [unroll]
    for (int dx = 0; dx <= 1; dx++)
    {
        float cid = baseC + (float)dx;
        float3 h = hash32(float2(cid, seedOffset));
        if (h.x > density) continue;

        float phase = h.x * 61.0 + h.y * 29.0;
        float cx = (cid + lerp(0.18, 0.82, h.y)) * cellW;
        float dpX = scrollX - cx;
        if (dpX > 6.0 || dpX < -16.0) continue;

        float cy = lerp(barH * 0.18, barH * 0.88, h.z) + sin(t * (1.7 + 1.0 * h.x) + phase) * (barH * 0.14);
        float dpY = px.y - cy;
        if (abs(dpY) > 7.0) continue;

        float twinkle = 0.45 + 0.55 * sin(t * (3.0 + 2.6 * h.z) + phase);
        float pulse = twinkle * (0.78 + 0.28 * bt);

        float dHead = length(float2(dpX, dpY));
        float coreR = 1.15 + 0.80 * h.z;
        float head = exp(-dHead * dHead / (coreR * coreR)) * 0.95 + exp(-dHead / (coreR * 2.2)) * 0.42;

        float tailLen = 8.0 + 6.0 * h.x;
        float inTail = smoothstep(-tailLen, -0.5, dpX) * smoothstep(0.6, -0.4, dpX);
        float tail = exp(-abs(dpY) / 0.85) * inTail * (1.0 - saturate(-dpX / tailLen)) * 0.45;

        float vis = saturate(head + tail) * pulse * inBar;
        if (vis <= 0.002) continue;

        float3 fCol = (h.y < 0.52) ? float3(1.00, 0.84, 0.42) : float3(1.00, 0.72, 0.86);
        overLayer(fCol, vis * 0.78, col, alpha);
    }
}

void addTaskbarPetalBand(
    float2 px, float t, float barH, float inBar,
    float cellW, float speedX, float density, float seedOffset,
    inout float3 col, inout float alpha)
{
    float scrollX = px.x - speedX * t;
    float cid = floor(scrollX / cellW);
    float3 h = hash32(float2(cid, seedOffset));
    if (h.x > density) return;

    float cx = (cid + lerp(0.22, 0.78, h.y)) * cellW;
    float sc = lerp(0.95, 1.48, frac(h.z * 5.3));
    float maxR = 7.2 * sc;
    float dpX = scrollX - cx;
    if (abs(dpX) > maxR) return;

    float phase = h.x * 41.0 + h.y * 19.0;
    float cy = lerp(barH * 0.22, barH * 0.86, h.z) + sin(t * (1.5 + 0.8 * h.x) + phase) * (barH * 0.12);
    float2 dp = float2(dpX, px.y - cy);
    if (dot(dp, dp) > maxR * maxR) return;

    float rot = -0.35 + h.y * TAU + sin(t * 1.4 + phase) * 0.8;
    float spin = t * (2.2 + 1.6 * h.x) + phase;
    float3 pet = drawSakuraPetal(dp, sc, rot, spin);
    blendPetal(pet, 0.88 * inBar, h.z, 0.0, col, alpha);
}

// ============================================================================
// MAIN ENTRY POINT (1-PASS DIRECT D3D11 — ZERO EXTRA BLOOM/STATE PASSES!)
// ============================================================================
float4 main(float2 uv : TEXCOORD) : COLOR
{
    float barW = max(size.x, 1.0);
    float barH = max(size.y, 1.0);

    float r = rise(uv);
    float2 px = float2(uv.x * barW, r * barH);

    float skyPx = max(headroom(), 0.0);
    float hasSky = step(2.0, skyPx);
    float aboveBar = smoothstep(barH - 2.0, barH + 10.0, px.y);
    float petalTopFade = hasSky > 0.5
        ? smoothstep(barH + skyPx, barH + skyPx * 0.78, px.y)
        : 1.0;

    float t = time;
    float lvl = saturate(level);
    float bt = saturate(beat);

    float headX = clamp(progress * barW, 18.0, barW - 18.0);
    float3 sakuraMain = float3(1.00, 0.64, 0.79);
    float3 sakuraSoft = float3(1.00, 0.82, 0.90);

    float3 col = float3(0.0, 0.0, 0.0);
    float alpha = 0.0;

    // -------------------------------------------------------------------------
    // 1. TASKBAR ZONE (px.y <= barH): skipped completely in the sky window!
    // -------------------------------------------------------------------------
    float inBar = smoothstep(barH + 1.0, barH - 5.0, px.y);
    [branch]
    if (inBar > 0.001)
    {
        float playedMask = smoothstep(headX + 10.0, headX - 18.0, px.x);
        float headGlow   = exp(-abs(px.x - headX) / 90.0);

        float vertWash = lerp(0.16, 0.03, saturate(px.y / barH));
        float washA = (playedMask * vertWash + (1.0 - playedMask) * 0.02 * (1.0 - saturate(px.y / barH)));
        overLayer(lerp(float3(0.92, 0.56, 0.72), sakuraSoft, headGlow * 0.4), washA * inBar, col, alpha);

        float wSample = wave(uv.x) * (2.0 + 2.8 * lvl);
        float windY1 = barH * 0.38 + sin(px.x * 0.008 - t * 1.4) * (barH * 0.16) + wSample * 0.40;
        float windY2 = barH * 0.66 + cos(px.x * 0.006 - t * 1.0 + 1.7) * (barH * 0.14) - wSample * 0.30;

        float gust1 = 0.30 + 0.70 * pow(0.5 + 0.5 * sin(px.x * 0.014 - t * 3.2), 3.0);
        float gust2 = 0.26 + 0.74 * pow(0.5 + 0.5 * sin(px.x * 0.011 - t * 2.4 + 2.0), 3.0);

        float r1 = exp(-abs(px.y - windY1) / 1.85) * (0.18 + 0.16 * playedMask) * gust1;
        float r2 = exp(-abs(px.y - windY2) / 2.40) * (0.12 + 0.10 * playedMask) * gust2;

        overLayer(sakuraSoft, r1 * 0.55 * inBar, col, alpha);
        overLayer(float3(1.00, 0.90, 0.96), r2 * 0.42 * inBar, col, alpha);

        float lineY = barH * 0.48;
        float dLine = abs(px.y - lineY);
        float trackLine = exp(-dLine / 1.1) * 0.12;
        float progLine  = smoothstep(2.0, 0.45, dLine) * playedMask * 0.72
                        + exp(-dLine / 4.2) * playedMask * (0.22 + 0.10 * bt);
        float tipDist   = length(px - float2(headX, lineY));
        float tipDot    = exp(-tipDist / (3.0 + 1.1 * bt)) * 0.95 + exp(-tipDist / 9.5) * 0.26;

        overLayer(float3(1.00, 0.88, 0.94), trackLine * 0.5 * inBar, col, alpha);
        overLayer(lerp(sakuraMain, float3(1.00, 0.90, 0.94), 0.45), progLine * 0.70 * inBar, col, alpha);
        overLayer(float3(1.00, 0.96, 0.98), saturate(tipDot) * 0.90 * inBar, col, alpha);

        float spec = spectrum(saturate(uv.x * 0.9 + 0.04));
        float waveH = 2.0 + spec * (6.2 + 2.4 * bt);
        float bottomGlow = smoothstep(waveH + 1.2, 0.0, px.y) * (0.10 + 0.16 * playedMask);
        overLayer(sakuraMain, bottomGlow * 0.50 * inBar, col, alpha);

        addTaskbarFireflies(px, t, barH, bt, inBar, 64.0, 32.0, 0.62, 19.3, col, alpha);
        addTaskbarFireflies(px, t, barH, bt, inBar, 92.0, 50.0, 0.52, 73.1, col, alpha);
        addTaskbarPetalBand(px, t, barH, inBar, 108.0, 44.0, 0.68, 117.7, col, alpha);
    }

    // -------------------------------------------------------------------------
    // 2. WEEPING SAKURA TREE + SWINGING ANIME GIRL (FAR-LEFT CORNER)
    //    Fits cleanly inside 160-DIP headroom with zero clipping!
    // -------------------------------------------------------------------------
    float scaleH = hasSky > 0.5
        ? clamp((barH + skyPx) / 254.0, 0.66, 1.18)
        : clamp(barH / 54.0, 0.55, 1.0);

    float treeX = hasSky > 0.5
        ? (34.0 * scaleH)
        : clamp(barW * 0.14, 32.0, 70.0);

    float2 tp = (px - float2(treeX, 0.0)) / scaleH;

    [branch]
    if (hasSky > 0.5 && tp.x > -86.0 && tp.x < 346.0 && tp.y > -4.0 && tp.y < 246.0)
    {
        // A) Back-depth 5-petal sakura blossoms
        addCanopyBlossomLayer(
            tp, t, 14.5, 4.4, 6.4, 0.92, 0.46, -0.18,
            float2(11.3, 27.9), col, alpha);

        // B) Tree trunk, branches & 6 weeping sprigs
        float dWood = sdWeepingSakuraWood(tp, t);
        float aWood = smoothstep(0.85, -0.45, dWood);
        if (aWood > 0.001)
        {
            float barkGrain = 0.5 + 0.5 * sin(tp.x * 1.15 + sin(tp.y * 0.10) * 2.2);
            float woodRim = smoothstep(-2.2, -0.15, dWood) * smoothstep(-30.0, 90.0, tp.x) * 0.40;
            float3 barkBase = lerp(float3(0.24, 0.16, 0.20), float3(0.32, 0.22, 0.26), barkGrain * 0.35);
            float3 barkCol  = lerp(barkBase, float3(0.66, 0.42, 0.52), woodRim);
            overLayer(barkCol, aWood * 0.62, col, alpha);
        }

        // C) Swing & rim-lit anime girl
        [branch]
        if (tp.x > 64.0 && tp.x < 236.0 && tp.y > 28.0 && tp.y < 196.0)
        {
            float3 sgCol;
            float sgA;
            drawSwingAndGirl(tp, t, bt, sgCol, sgA);
            overLayer(sgCol, sgA, col, alpha);
        }

        // D) Mid & foreground 5-petal sakura blossoms (lush 2-layer weave over wood)
        addCanopyBlossomLayer(
            tp, t, 9.6, 3.0, 4.9, 0.96, 0.66, 0.10,
            float2(59.7, 83.1), col, alpha);

        addCanopyBlossomLayer(
            tp, t, 7.6, 2.2, 3.6, 0.80, 0.68, 0.28,
            float2(137.5, 41.3), col, alpha);
    }

    // -------------------------------------------------------------------------
    // 3. SINGLE-CELL O(1) WIND-BLOWN PETALS & GOLDEN MOTES (4x FASTER!)
    // -------------------------------------------------------------------------
    float heightSoft = (hasSky > 0.5
        ? lerp(0.76, 0.56, saturate((px.y - barH) / max(skyPx, 1.0)))
        : 1.0) * petalTopFade;

    [branch]
    if (hasSky > 0.5 && px.x < treeX + 1050.0 * scaleH && px.y < 245.0 * scaleH)
    {
        addTreePetalStream(px, t, treeX, scaleH, petalTopFade, aboveBar, col, alpha);
    }

    addFastPetalLayer(
        px, t, 68.0, float2(24.0, -7.5), 0.55,
        0.65 * scaleH, 0.94 * scaleH, 0.62 * heightSoft,
        float2(13.7, 51.3), aboveBar, col, alpha);

    addFastPetalLayer(
        px, t, 94.0, float2(42.0, -12.0), 0.58,
        0.92 * scaleH, 1.28 * scaleH, 0.76 * heightSoft,
        float2(83.1, 29.9), aboveBar, col, alpha);

    addFastPetalLayer(
        px, t, 136.0, float2(64.0, -16.5), 0.54,
        1.18 * scaleH, 1.52 * scaleH, 0.84 * heightSoft,
        float2(157.3, 97.1), aboveBar, col, alpha);

    // Single-cell golden/sakura sky motes (1 lookup instead of 4!)
    if (hasSky > 0.5)
    {
        float2 worldF = px - float2(18.0, 5.0) * t;
        float2 cell = floor(worldF / 78.0);
        float3 h = hash32(cell + float2(211.1, 67.3));
        if (h.x <= 0.44)
        {
            float2 baseJ = lerp(float2(0.22, 0.22), float2(0.78, 0.78), h.yz);
            float2 dm0 = worldF - (cell + baseJ) * 78.0;
            if (dot(dm0, dm0) < 80.0)
            {
                float phase = h.x * 47.0 + h.y * 19.0;
                float2 j = baseJ + float2(sin(t * 0.9 + phase), cos(t * 1.3 + phase)) * 0.055;
                float2 dm = worldF - (cell + j) * 78.0;
                if (dot(dm, dm) < 16.0)
                {
                    float tw = 0.50 + 0.50 * sin(t * (2.5 + 2.2 * h.z) + phase);
                    float rDot = 1.15 + 0.65 * h.z;
                    float mote = smoothstep(rDot + 0.45, rDot * 0.20, length(dm)) * tw * 0.76 * petalTopFade;
                    float3 mCol = (h.y > 0.45) ? float3(1.00, 0.78, 0.28) : float3(1.00, 0.60, 0.80);
                    overLayer(mCol, mote, col, alpha);
                }
            }
        }
    }

    return paint(col, alpha);
}
