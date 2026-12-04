//! name: Hạc Ảnh Cổ Tự
//! author: Rinz
//! kind: progress
//! headroom: 180
//! description: Bức thủy mặc cổ phong nơi đàn hạc lướt qua chùa cổ, cây tùng trên ghềnh đá và những dãy núi xanh lam mờ sương. Needs Direct3D 11.

static const float USE_APP_COLOR = 1.0;

float hash1(float n)
{
    n = frac(n * 0.1031);
    n *= n + 33.33;
    n *= n + n;
    return frac(n);
}

float hash21(float2 p)
{
    p = frac(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return frac(p.x * p.y);
}

float vnoise(float2 p)
{
    float2 i = floor(p);
    float2 f = frac(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + float2(1.0, 0.0));
    float c = hash21(i + float2(0.0, 1.0));
    float d = hash21(i + float2(1.0, 1.0));
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

float2 rot(float2 p, float a)
{
    float s, c;
    sincos(a, s, c);
    return float2(c * p.x + s * p.y, -s * p.x + c * p.y);
}

void layer(inout float3 acc, inout float cover, float3 rgb, float a)
{
    a = saturate(a);
    acc = rgb * a + acc * (1.0 - a);
    cover = a + cover * (1.0 - a);
}

float sdSegment(float2 p, float2 a, float2 b)
{
    float2 pa = p - a;
    float2 ba = b - a;
    float h = saturate(dot(pa, ba) / max(dot(ba, ba), 0.00001));
    return length(pa - ba * h);
}

float sdTaperSeg(float2 p, float2 a, float2 b, float ra, float rb)
{
    float2 pa = p - a;
    float2 ba = b - a;
    float h = saturate(dot(pa, ba) / max(dot(ba, ba), 0.00001));
    return length(pa - ba * h) - lerp(ra, rb, h);
}

float sdBox(float2 p, float2 b)
{
    float2 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float sdRoundBox(float2 p, float2 b, float r)
{
    return sdBox(p, b - r) - r;
}

float sdBambooLeaf(float2 p, float len, float width)
{
    float yNorm = saturate(p.y / max(len, 0.0001));
    float halfW = width * 3.8 * yNorm * (1.0 - yNorm) * (1.22 - 0.52 * yNorm);
    float dx = abs(p.x) - halfW;
    float dy = max(-p.y, p.y - len);
    return length(max(float2(dx, dy), 0.0)) + min(max(dx, dy), 0.0);
}

float4 sdPagodaTall(float2 p, float sc)
{
    float2 q = p / max(sc, 0.001);
    q.x *= 1.28;
    float ax = abs(q.x);

    float dBase = min(
        sdBox(q - float2(0.0, 0.008), float2(0.104, 0.011)),
        sdBox(q - float2(0.0, 0.020), float2(0.088, 0.005))
    );

    float balCell = abs(frac(q.x * 75.0 + 0.5) - 0.5) / 75.0;

    float dWall1 = sdBox(q - float2(0.0, 0.052), float2(0.070, 0.028));
    float dRail1 = min(
        sdBox(q - float2(0.0, 0.038), float2(0.086, 0.0024)),
        max(max(balCell - 0.0018, ax - 0.084), max(q.y - 0.038, 0.026 - q.y))
    );

    float dWall2 = sdBox(q - float2(0.0, 0.122), float2(0.054, 0.032));
    float dRail2 = min(
        sdBox(q - float2(0.0, 0.106), float2(0.070, 0.0022)),
        max(max(balCell - 0.0016, ax - 0.068), max(q.y - 0.106, 0.094 - q.y))
    );

    float dWall3 = sdBox(q - float2(0.0, 0.190), float2(0.040, 0.028));
    float dRail3 = min(
        sdBox(q - float2(0.0, 0.176), float2(0.054, 0.0020)),
        max(max(balCell - 0.0015, ax - 0.052), max(q.y - 0.176, 0.165 - q.y))
    );

    float dWood = min(min(dWall1, dRail1), min(min(dWall2, dRail2), min(dWall3, dRail3)));

    float dRoof1 = sdTaperSeg(float2(ax, q.y - 0.080), float2(0.0, 0.024), float2(0.126, 0.004 + 0.018 * smoothstep(0.05, 0.126, ax)), 0.011, 0.0025);
    float dRoof2 = sdTaperSeg(float2(ax, q.y - 0.154), float2(0.0, 0.022), float2(0.102, 0.004 + 0.015 * smoothstep(0.04, 0.102, ax)), 0.010, 0.0022);
    float dRoof3 = sdTaperSeg(float2(ax, q.y - 0.218), float2(0.0, 0.022), float2(0.078, 0.004 + 0.013 * smoothstep(0.03, 0.078, ax)), 0.009, 0.0020);
    float dSpire = sdTaperSeg(q, float2(0.0, 0.238), float2(0.0, 0.312), 0.0065, 0.0012);
    float dRings = min(
        length(q - float2(0.0, 0.258)) - 0.0075,
        min(length(q - float2(0.0, 0.274)) - 0.0060, length(q - float2(0.0, 0.289)) - 0.0048)
    );
    float dRoofs = min(min(dRoof1, dRoof2), min(dRoof3, min(dSpire, dRings)));

    float dWindows = min(
        sdRoundBox(float2(ax - 0.024, q.y - 0.052), float2(0.010, 0.014), 0.0045),
        min(
            sdRoundBox(float2(ax - 0.018, q.y - 0.124), float2(0.0085, 0.012), 0.0035),
            sdRoundBox(float2(ax - 0.013, q.y - 0.192), float2(0.0070, 0.010), 0.0030)
        )
    );

    float scaleFix = sc * 0.78125;
    return float4(dRoofs, dWood, dWindows, dBase) * scaleFix;
}

float sdPagodaCornerDetail(float2 p, float sc)
{
    float2 q = p / max(sc, 0.001);
    q.x *= 1.28;
    float ax = abs(q.x);

    float dCenterCorner = min(
        sdSegment(q, float2(0.0, 0.025), float2(0.0, 0.080)) - 0.0028,
        min(
            sdSegment(q, float2(0.0, 0.094), float2(0.0, 0.154)) - 0.0025,
            sdSegment(q, float2(0.0, 0.165), float2(0.0, 0.220)) - 0.0022
        )
    );

    float2 aq = float2(ax, q.y);
    float dCols = min(
        sdSegment(aq, float2(0.068, 0.025), float2(0.068, 0.080)) - 0.0022,
        min(
            sdSegment(aq, float2(0.052, 0.094), float2(0.052, 0.154)) - 0.0020,
            sdSegment(aq, float2(0.038, 0.165), float2(0.038, 0.218)) - 0.0018
        )
    );

    float dEaves = min(
        sdBox(float2(ax, q.y - 0.078), float2(0.078, 0.0028)),
        min(
            sdBox(float2(ax, q.y - 0.152), float2(0.062, 0.0026)),
            sdBox(float2(ax, q.y - 0.216), float2(0.046, 0.0024))
        )
    );

    return min(min(dCenterCorner, dCols), dEaves) * (sc * 0.78125);
}

float2 sdGrandBridge(float2 p, float sc)
{
    float2 q = p / max(sc, 0.001);
    float ax = abs(q.x);
    float span = 0.212;
    float archY = 0.044 * cos(clamp(q.x / span, -1.0, 1.0) * 1.5708);
    float inSpan = step(ax, span);
    float invSpanMask = 1.0 - inSpan;
    float ribSpan = step(ax, span * 0.90);

    float dDeck = (abs(q.y - archY) - 0.0065) * inSpan + invSpanMask;
    float dLowerRib = (abs(q.y - (archY - 0.012)) - 0.0028) * ribSpan + (1.0 - ribSpan);
    float dRailTop = (abs(q.y - (archY + 0.024)) - 0.0030) * inSpan + invSpanMask;
    float dRailMid = (abs(q.y - (archY + 0.013)) - 0.0020) * inSpan + invSpanMask;
    float postCell = abs(frac(q.x * 38.0 + 0.5) - 0.5) / 38.0;
    float dPosts = max(max(postCell - 0.0024, max(q.y - (archY + 0.024), (archY - 0.004) - q.y)), ax - span * 0.96);
    float dEndPost = sdBox(float2(ax - span * 0.94, q.y - (archY + 0.015)), float2(0.0055, 0.021));
    float dWood = min(min(min(dDeck, dLowerRib), min(dRailTop, dRailMid)), min(dPosts, dEndPost));

    float2 aq = float2(ax, q.y);
    float dAbutments = min(
        min(
            sdTaperSeg(aq, float2(0.156, 0.004), float2(0.242, -0.024), 0.018, 0.028),
            sdTaperSeg(aq, float2(0.118, 0.016), float2(0.175, -0.018), 0.007, 0.020)
        ),
        min(
            sdTaperSeg(aq, float2(0.195, 0.002), float2(0.264, -0.022), 0.009, 0.014),
            min(
                length((aq - float2(0.248, -0.020)) * float2(0.75, 1.35)) - 0.016,
                length((aq - float2(0.146, -0.018)) * float2(0.85, 1.25)) - 0.013
            )
        )
    );
    return float2(dWood, dAbutments) * sc;
}

float sdSumiPineFan(float2 q, float2 center, float radius, float seed)
{
    float2 dp = (q - center) / max(radius, 0.001);
    float r2 = dot(dp, dp);
    if (r2 > 1.65) return (sqrt(r2) - 1.0) * radius;
    float ang = atan2(dp.y, dp.x);
    float r = sqrt(r2);
    float needleSpikes = 0.20 * max(0.0, cos(ang * 18.0 + seed)) + 0.14 * max(0.0, sin(ang * 29.0 - seed * 1.3));
    float upperMask = smoothstep(-0.25, 0.35, dp.y);
    float dArc = (r - (0.86 + needleSpikes * upperMask)) * radius;
    float dBot = (-dp.y - 0.14 + 0.08 * dp.x * dp.x) * radius;
    return max(dArc, dBot);
}

static const float4 PINE_FANS[11] = {
    float4(-0.048, 0.120, 0.034, 1.1),
    float4(-0.015, 0.126, 0.030, 2.3),
    float4(0.142, 0.110, 0.036, 3.5),
    float4(0.105, 0.114, 0.032, 4.7),
    float4(-0.030, 0.180, 0.036, 5.9),
    float4(0.012, 0.184, 0.034, 7.1),
    float4(0.168, 0.198, 0.034, 8.3),
    float4(0.130, 0.204, 0.032, 9.5),
    float4(0.116, 0.226, 0.040, 10.7),
    float4(0.072, 0.214, 0.036, 11.9),
    float4(0.045, 0.162, 0.030, 13.1)
};

float2 sdSumiPine(float2 p, float sc)
{
    float2 q = p / max(sc, 0.001);

    float dTrunk = min(
        sdTaperSeg(q, float2(-0.016, 0.026), float2(0.026, 0.044), 0.014, 0.011),
        min(
            min(
                sdTaperSeg(q, float2(0.008, 0.032), float2(0.058, 0.082), 0.013, 0.010),
                sdTaperSeg(q, float2(0.058, 0.082), float2(0.030, 0.132), 0.010, 0.0075)
            ),
            min(
                sdTaperSeg(q, float2(0.030, 0.132), float2(0.088, 0.178), 0.0075, 0.0052),
                sdTaperSeg(q, float2(0.088, 0.178), float2(0.118, 0.218), 0.0052, 0.0028)
            )
        )
    );

    float dWood = min(
        dTrunk,
        min(
            min(
                sdTaperSeg(q, float2(0.044, 0.104), float2(-0.045, 0.116), 0.0052, 0.0020),
                sdTaperSeg(q, float2(0.050, 0.095), float2(0.145, 0.106), 0.0054, 0.0020)
            ),
            min(
                sdTaperSeg(q, float2(0.048, 0.150), float2(-0.028, 0.176), 0.0044, 0.0018),
                sdTaperSeg(q, float2(0.096, 0.186), float2(0.168, 0.194), 0.0042, 0.0016)
            )
        )
    );

    float dFans = 1e5;
    if (q.y > 0.065)
    {
        [loop]
        for (int i = 0; i < 11; i++)
        {
            float4 f = PINE_FANS[i];
            dFans = min(dFans, sdSumiPineFan(q, f.xy, f.z, f.w));
        }
    }

    return float2(dWood, dFans) * sc;
}

float sdPineBoulder(float2 p, float sc, float2 worldQ)
{
    float2 q = p / max(sc, 0.001);
    float nEdge = 0.005 * vnoise(worldQ * 18.0);
    float dMainCrag = sdTaperSeg(q, float2(-0.020, -0.042), float2(0.018, 0.030), 0.052, 0.035);
    float dRightSlope = sdTaperSeg(q, float2(0.018, 0.025), float2(0.070, -0.044), 0.028, 0.035);
    float dLeftRock = length((q - float2(-0.074, -0.026)) * float2(0.68, 1.32)) - 0.032;
    float dRightRock = length((q - float2(0.090, -0.032)) * float2(0.75, 1.38)) - 0.026;
    return (min(min(dMainCrag, dRightSlope), min(dLeftRock, dRightRock)) - nEdge) * sc;
}

float sdForestShrubCluster(float2 p, float sc, float2 worldQ)
{
    float2 q = p / max(sc, 0.001);
    float nEdge = 0.008 * vnoise(worldQ * 22.0);
    float d1 = (length((q - float2(0.000, 0.022)) * float2(18.8889, 35.5263)) - 0.65) * 0.038 - nEdge;
    float d2 = (length((q - float2(0.038, 0.014)) * float2(18.7500, 43.7500)) - 0.68) * 0.032 - nEdge;
    float d3 = (length((q - float2(-0.036, 0.015)) * float2(17.8571, 43.7500)) - 0.68) * 0.032 - nEdge;
    return min(d1, min(d2, d3)) * sc;
}

float3 harmonizeColor(float3 c, float3 fallback)
{
    float peak = max(max(c.r, c.g), c.b);
    if (peak < 0.08) return fallback;
    return lerp(c / peak, fallback, 0.25);
}

float mountainHeight(float x, float f1, float f2, float phase, float nVal)
{
    float s1 = 0.5 + 0.5 * sin(x * f1 + phase + 0.45 * sin(x * f1 * 0.48));
    float s2 = 1.0 - abs(sin(x * f2 + phase * 1.35));
    return s1 * s1 * 0.46 + s2 * 0.28 + nVal * 0.26;
}

float evalShoreY(float x)
{
    return 0.29 + 0.016 * sin(x * 0.65) + 0.009 * cos(x * 1.40);
}

float evalMidMountain(float x, float aspect, float pagX, float bridgeX, float nVal)
{
    float ux = x / max(aspect, 1.0);
    float edgeSoft = smoothstep(0.0, 0.05, ux) * smoothstep(1.0, 0.95, ux);
    float shore = evalShoreY(x);
    float mBase = shore + 0.34 * mountainHeight(x + 1.9, 0.72, 1.68, 1.7, nVal) * (0.45 + 0.55 * edgeSoft);
    float dxPag = (x - pagX) * 1.219512;
    float pagMount = 0.25 * exp(-(dxPag * dxPag));
    float mVal = max(mBase, shore + pagMount);
    float dxBr = (x - bridgeX) * 1.923077;
    float gorge = exp(-(dxBr * dxBr));
    return lerp(mVal, shore + 0.02, gorge * 0.92);
}

float4 sdHeroCrane(float2 p, float wingFlap, float scale)
{
    float2 cp = p / max(scale, 0.001);

    float dBody = sdTaperSeg(cp, float2(-0.110, -0.018), float2(0.062, 0.018), 0.022, 0.048);
    float dTailBustle = min(
        sdTaperSeg(cp, float2(-0.095, -0.016), float2(-0.188, -0.012), 0.024, 0.008),
        sdTaperSeg(cp, float2(-0.105, -0.020), float2(-0.182, -0.032), 0.020, 0.006)
    );
    float dNeck1 = sdTaperSeg(cp, float2(0.052, 0.016), float2(0.136, 0.014), 0.019, 0.014);
    float dNeck2 = sdTaperSeg(cp, float2(0.136, 0.014), float2(0.212, 0.068), 0.014, 0.011);
    float dHead = length(cp - float2(0.224, 0.072)) - 0.024;
    float dBeak = sdTaperSeg(cp, float2(0.240, 0.070), float2(0.342, 0.056), 0.0082, 0.0015);
    float dLeg1 = sdTaperSeg(cp, float2(-0.115, -0.022), float2(-0.315, -0.040), 0.0046, 0.0018);
    float dLeg2 = sdTaperSeg(cp, float2(-0.125, -0.026), float2(-0.295, -0.065), 0.0042, 0.0016);

    float wLift = wingFlap * 0.20;
    float2 sh = float2(0.008, 0.020);
    float2 el = float2(-0.068, 0.058 + wLift * 0.65);
    float2 cov = float2(-0.114, -0.016 + wLift * 0.32);

    float dFeathers = min(
        min(
            min(sdTaperSeg(cp, el, float2(-0.236, 0.082 + wLift * 1.24), 0.028, 0.0055), sdTaperSeg(cp, el, float2(-0.240, 0.048 + wLift * 1.02), 0.024, 0.0050)),
            min(sdTaperSeg(cp, el, float2(-0.224, 0.016 + wLift * 0.80), 0.021, 0.0050), sdTaperSeg(cp, el, float2(-0.198, -0.010 + wLift * 0.58), 0.018, 0.0050))
        ),
        sdTaperSeg(cp, el, float2(-0.166, -0.028 + wLift * 0.38), 0.016, 0.0050)
    );
    float dWingNear = min(min(sdTaperSeg(cp, sh, el, 0.046, 0.036), sdTaperSeg(cp, sh, cov, 0.038, 0.022)), dFeathers);

    float wFar = wingFlap * 0.14 + 0.11;
    float2 elF = float2(-0.018, 0.068 + wFar * 0.62);
    float dWingFar = min(
        sdTaperSeg(cp, float2(0.030, 0.030), elF, 0.030, 0.020),
        sdTaperSeg(cp, elF, float2(-0.148, 0.078 + wFar * 1.10), 0.020, 0.0055)
    );

    float dNear = min(
        min(min(dBody, dTailBustle), min(min(dNeck1, dNeck2), min(dHead, dBeak))),
        min(min(dLeg1, dLeg2), dWingNear)
    );
    float dAll = min(dNear, dWingFar);
    float dCrown = length(cp - float2(0.224, 0.089)) - 0.0135;
    float dEye = length(cp - float2(0.233, 0.074)) - 0.0045;
    float farOnly = max(dWingFar, -dNear + 0.004);
    return float4(dAll, dCrown, dEye, farOnly) * scale;
}

float4 sdEscortCrane(float2 p, float wingFlap, float scale)
{
    float2 cp = p / max(scale, 0.001);

    float dBody = sdTaperSeg(cp, float2(-0.100, -0.014), float2(0.065, 0.016), 0.019, 0.040);
    float dNeck = sdTaperSeg(cp, float2(0.058, 0.016), float2(0.205, 0.058), 0.015, 0.010);
    float dBeak = sdTaperSeg(cp, float2(0.205, 0.058), float2(0.308, 0.048), 0.011, 0.002);
    float dLeg  = sdTaperSeg(cp, float2(-0.105, -0.018), float2(-0.268, -0.038), 0.0045, 0.0020);

    float wLift = wingFlap * 0.19;
    float2 el = float2(-0.055, 0.038 + wLift * 0.65);
    float dWingNear = min(
        sdTaperSeg(cp, float2(0.010, 0.018), el, 0.044, 0.032),
        min(
            sdTaperSeg(cp, el, float2(-0.208, 0.038 + wLift * 1.12), 0.030, 0.007),
            sdTaperSeg(cp, el, float2(-0.188, 0.004 + wLift * 0.72), 0.022, 0.006)
        )
    );

    float wFar = wingFlap * 0.13 + 0.095;
    float dWingFar = sdTaperSeg(cp, float2(0.028, 0.024), float2(-0.132, 0.054 + wFar * 1.04), 0.024, 0.006);

    float dNear = min(min(min(dBody, dNeck), min(dBeak, dLeg)), dWingNear);
    float dAll = min(dNear, dWingFar);
    float dCrown = length(cp - float2(0.210, 0.072)) - 0.013;
    float farOnly = max(dWingFar, -dNear + 0.004);
    return float4(dAll * scale, dCrown * scale, 10.0, farOnly * scale);
}

void shadeCrane(
    float2 cp,
    float4 cd,
    float scale,
    float alphaScale,
    float isHero,
    float kick,
    float aa,
    float3 colInkDeep,
    float3 colGold,
    float3 colVermilion,
    inout float3 acc,
    inout float cover)
{
    float haloR = 0.036 + 0.022 * isHero;
    float inkShadow = (1.0 - smoothstep(0.0, haloR, cd.x)) * (0.28 + 0.14 * (1.0 - isHero)) * alphaScale;
    layer(acc, cover, colInkDeep, inkShadow);

    float outlineW = aa * (2.3 + 0.9 * isHero);
    float inkMask = (1.0 - smoothstep(-aa * 0.4, outlineW, cd.x)) * alphaScale;
    layer(acc, cover, colInkDeep, inkMask * 0.97);

    float bodyMask = (1.0 - smoothstep(-aa, aa * 0.9, cd.x)) * alphaScale;
    if (bodyMask > 0.001)
    {
        float2 ucp = cp / max(scale, 0.001);
        float wingBlack = smoothstep(-0.105, -0.185, ucp.x) * smoothstep(-0.022, 0.018, ucp.y);
        float tailBlack = smoothstep(-0.115, -0.170, ucp.x) * smoothstep(0.005, -0.015, ucp.y) * smoothstep(-0.045, -0.015, ucp.y);
        float legBlack  = smoothstep(-0.145, -0.205, ucp.x) * smoothstep(-0.014, -0.036, ucp.y);
        float neckBlack = smoothstep(0.06, 0.12, ucp.x) * smoothstep(0.195, 0.145, ucp.x) * smoothstep(0.048, 0.018, ucp.y);
        float blackMark = saturate(max(max(wingBlack, tailBlack * 0.85), max(legBlack * 0.88, neckBlack * 0.72)));

        float3 ivory = float3(0.97, 0.95, 0.91) * (0.88 + 0.12 * smoothstep(-0.04, 0.08, ucp.y));
        float isFarWing = 1.0 - smoothstep(-aa, aa, cd.w);
        ivory *= lerp(1.0, 0.84, isFarWing);
        float upperRim = (1.0 - smoothstep(0.0, aa * 3.0, abs(cd.x))) * smoothstep(0.02, 0.10, ucp.y) * (1.0 - isFarWing);
        ivory = lerp(ivory, colGold, (0.16 + 0.24 * upperRim) * isHero * kick);

        float3 plumeCol = lerp(ivory, colInkDeep * 1.04, blackMark * 0.93);
        layer(acc, cover, saturate(plumeCol), bodyMask);
    }

    float crownMask = (1.0 - smoothstep(-aa, aa, cd.y)) * alphaScale;
    layer(acc, cover, colVermilion, crownMask);

    if (isHero > 0.5)
    {
        float eyeMask = (1.0 - smoothstep(-aa * 0.5, aa * 0.8, cd.z)) * alphaScale;
        layer(acc, cover, colInkDeep, eyeMask * 0.92);
    }
}

void drawRefBamboo(
    float2 localQ,
    float stalkSeed,
    float rootX,
    float heightY,
    float leanX,
    float baseR,
    float specBand,
    float mid,
    float kick,
    float progMask,
    float isPlay,
    float timeVal,
    float aa,
    float opacity,
    float paperNoise,
    float3 colInkDeep,
    float3 colJade,
    inout float3 acc,
    inout float cover)
{
    float leafScale = clamp(heightY * 0.52, 0.85, 1.38);
    if (localQ.y > heightY + 0.42 * leafScale) return;

    float hA = hash1(stalkSeed * 13.7 + 1.1);
    float hB = hash1(stalkSeed * 27.3 + 4.9);
    float hC = hash1(stalkSeed * 41.9 + 8.3);

    float sway = (0.042 * specBand + 0.032 * mid + 0.024 * kick) * sin(timeVal * 1.9 + stalkSeed * 2.7) * isPlay
               + sin(timeVal * 0.70 + stalkSeed * 1.9) * 0.015;
    float totalLean = leanX + sway;

    float dStalk = 1e5;
    float dNodes = 1e5;
    float2 j2 = float2(rootX, 0.0);
    float2 j3 = float2(rootX, 0.0);
    float2 j4 = float2(rootX, 0.0);
    float2 jTop = float2(rootX, heightY);
    float jointWarp = (hA - 0.5) * 0.025;

    [loop]
    for (int s = 0; s < 6; s++)
    {
        float fs = (float)s;
        float t0 = (s == 0) ? 0.0 : (fs / 6.0 + jointWarp * (1.0 - fs / 6.0));
        float t1 = (s == 5) ? 1.0 : ((fs + 1.0) / 6.0 + jointWarp * (1.0 - (fs + 1.0) / 6.0));
        float segT1 = (s == 5) ? 1.0 : (t1 - 0.005);

        float2 p0 = float2(rootX + totalLean * t0 * (0.35 + 0.65 * t0), t0 * heightY);
        float2 p1 = float2(rootX + totalLean * segT1 * (0.35 + 0.65 * segT1), segT1 * heightY);

        float r0 = baseR * (1.0 - 0.35 * t0);
        float r1 = (s == 5) ? 0.0014 : (baseR * (1.0 - 0.35 * segT1));
        dStalk = min(dStalk, sdTaperSeg(localQ, p0, p1, r0, r1));

        if (s < 5)
        {
            float2 tang = normalize(p1 - p0);
            float2 norm = float2(-tang.y, tang.x);
            float nodeD = min(
                sdSegment(localQ, p1 - norm * (r1 * 1.42), p1 + norm * (r1 * 1.42)) - (r1 * 0.24),
                sdSegment(localQ, p1 + tang * (r1 * 0.42) - norm * (r1 * 1.30), p1 + tang * (r1 * 0.42) + norm * (r1 * 1.30)) - (r1 * 0.16)
            );
            dNodes = min(dNodes, nodeD);
        }
        if (s == 2) j2 = p1;
        if (s == 3) j3 = p1;
        if (s == 4) j4 = p1;
        if (s == 5) jTop = p1;
    }

    float dCulm = min(dStalk, dNodes);
    float culmMask = (1.0 - smoothstep(-aa * 1.1, aa * 1.6, dCulm)) * opacity * (0.90 + 0.10 * paperNoise);
    if (culmMask > 0.001)
    {
        float yFrac = saturate(localQ.y / max(heightY, 0.001));
        float centerX = rootX + totalLean * yFrac * (0.35 + 0.65 * yFrac);
        float rimInner = smoothstep(0.0, baseR * 0.95, localQ.x - centerX);
        float nodeMask = 1.0 - smoothstep(-aa, aa * 1.2, dNodes);

        float3 moonRimCol = lerp(colJade * 1.15, float3(0.86, 0.92, 0.88), 0.52);
        float3 inkCulm = lerp(colInkDeep * 1.15, lerp(colInkDeep * 1.40, colJade * 0.65, 0.50 + 0.25 * progMask), 0.35 + 0.40 * yFrac);
        inkCulm = lerp(inkCulm, moonRimCol, rimInner * (0.34 + 0.22 * yFrac));
        inkCulm = lerp(inkCulm, colInkDeep * 0.72, nodeMask * 0.65);
        layer(acc, cover, inkCulm, culmMask);
    }

    if (localQ.y > j2.y - 0.34 * leafScale)
    {
        float twigDir1 = (hB > 0.40) ? 1.0 : -1.0;
        float twigDir2 = -twigDir1;
        float twigDir3 = (hC > 0.45) ? 1.0 : -1.0;
        float flutter = (0.12 * specBand + 0.09 * mid) * sin(timeVal * 3.0 + stalkSeed * 3.1) * isPlay;

        float2 twigTip1 = j2 + float2(twigDir1 * (0.20 + 0.06 * hA), 0.12 + 0.04 * hB) * leafScale;
        float2 twigTip2 = j3 + float2(twigDir2 * (0.21 + 0.06 * hC), 0.12 + 0.04 * hA) * leafScale;
        float2 twigTip3 = j4 + float2(twigDir3 * (0.18 + 0.05 * hB), 0.10 + 0.04 * hC) * leafScale;
        float2 crownTip = jTop + float2(0.03 * (hB - 0.5), 0.11) * leafScale;

        float dTwigs = min(
            min(sdTaperSeg(localQ, j2, twigTip1, 0.0052, 0.0016), sdTaperSeg(localQ, j3, twigTip2, 0.0048, 0.0015)),
            min(sdTaperSeg(localQ, j4, twigTip3, 0.0044, 0.0014), sdTaperSeg(localQ, jTop, crownTip, 0.0032, 0.0011))
        );

        float dLeaves = 1e5;
        [loop]
        for (int l1 = 0; l1 < 5; l1++)
        {
            float fl = (float)l1;
            float lj = hash1(stalkSeed * 19.1 + fl * 5.7);
            float ang = -twigDir1 * (0.85 + 0.34 * fl + (lj - 0.5) * 0.22) + flutter;
            float2 lBase = lerp(j2, twigTip1, 0.45 + 0.55 * (fl * 0.25));
            dLeaves = min(dLeaves, sdBambooLeaf(rot(localQ - lBase, ang), (0.20 + 0.09 * lj) * leafScale, (0.017 + 0.005 * lj) * leafScale));
        }
        [loop]
        for (int l2 = 0; l2 < 5; l2++)
        {
            float fl = (float)l2;
            float lj = hash1(stalkSeed * 31.3 + fl * 6.9);
            float ang = -twigDir2 * (0.82 + 0.34 * fl + (lj - 0.5) * 0.24) - flutter * 0.75;
            float2 lBase = lerp(j3, twigTip2, 0.45 + 0.55 * (fl * 0.25));
            dLeaves = min(dLeaves, sdBambooLeaf(rot(localQ - lBase, ang), (0.21 + 0.09 * lj) * leafScale, (0.018 + 0.005 * lj) * leafScale));
        }
        [loop]
        for (int l3 = 0; l3 < 4; l3++)
        {
            float fl = (float)l3;
            float lj = hash1(stalkSeed * 43.7 + fl * 7.3);
            float ang = -twigDir3 * (0.90 + 0.36 * fl + (lj - 0.5) * 0.22) + flutter * 0.85;
            float2 lBase = lerp(j4, twigTip3, 0.45 + 0.55 * (fl * 0.333333));
            dLeaves = min(dLeaves, sdBambooLeaf(rot(localQ - lBase, ang), (0.18 + 0.08 * lj) * leafScale, (0.016 + 0.004 * lj) * leafScale));
        }
        [loop]
        for (int lc = 0; lc < 4; lc++)
        {
            float fl = (float)lc;
            float lj = hash1(stalkSeed * 59.3 + fl * 4.1);
            float fanAng = (fl - 1.5) * 0.48 + 0.14 * (hA - 0.5) + flutter * 0.9;
            float2 lBase = lerp(jTop, crownTip, 0.30 + 0.60 * lj);
            dLeaves = min(dLeaves, sdBambooLeaf(rot(localQ - lBase, fanAng), (0.17 + 0.08 * lj) * leafScale, (0.015 + 0.004 * lj) * leafScale));
        }

        float dFoliage = min(dTwigs, dLeaves);
        float folMask = (1.0 - smoothstep(-aa * 1.0, aa * 1.5, dFoliage)) * opacity * (0.88 + 0.12 * paperNoise);
        if (folMask > 0.001)
        {
            float rimLeaf = smoothstep(-aa * 2.0, aa * 2.5, dFoliage + 0.007);
            float3 leafUnplayed = lerp(colInkDeep * 1.20, colJade * 0.82, 0.45 + 0.28 * rimLeaf);
            float3 leafPlayed = lerp(colInkDeep * 1.12, lerp(colJade * 0.95, float3(0.76, 0.90, 0.82), 0.28), 0.60 + 0.22 * specBand);
            layer(acc, cover, lerp(leafUnplayed, leafPlayed, progMask), folMask * 0.95);
        }
    }
}

float4 main(float2 uv : TEXCOORD) : COLOR
{
    float W = max(size.x, 1.0);
    float H = max(size.y, 1.0);
    float room = max(headroom(), 0.0);
    bool up = room > 1.0;

    float2 q = float2(uv.x * W, up ? (rise(uv) * H) : ((1.0 - uv.y) * H)) / H;
    float aspect = W / H;
    float aa = 1.0 / H;

    float topY = up ? (1.0 + room / H) : 1.0;
    float inBar = up ? (1.0 - smoothstep(1.0 - aa * 1.5, 1.0 + aa * 1.5, q.y)) : 1.0;
    float topFade = up ? smoothstep(topY, topY - (room / H) * 0.22, q.y) : 1.0;
    float barEdgeFade = smoothstep(0.0, 0.018, uv.x) * smoothstep(1.0, 0.982, uv.x);

    float isPlay = step(0.5, saturate(playing));
    float4 audio = float4(
        saturate(beat) * isPlay,
        saturate(spectrum(0.04) * 0.55 + spectrum(0.10) * 0.45) * isPlay,
        saturate((spectrum(0.24) + spectrum(0.42) + spectrum(0.58)) * 0.33333) * isPlay,
        saturate(spectrum(0.76) * 0.55 + spectrum(0.90) * 0.45) * isPlay
    );
    audio.y = max(audio.x, audio.y * 0.85);

    float2 sideSpec2 = float2(saturate(spectrum(0.18)), saturate(spectrum(0.68))) * isPlay;

    float startX = min(1.35, aspect * 0.12);
    float endX = max(aspect - 1.35, aspect * 0.88);
    float pX = lerp(startX, endX, saturate(progress));
    float progMask = smoothstep(pX + 0.45, pX - 0.45, q.x);

    float3 appA = harmonizeColor(colorA.rgb, float3(0.16, 0.56, 0.48));
    float3 appB = harmonizeColor(colorB.rgb, float3(0.18, 0.44, 0.62));
    float3 appC = harmonizeColor(colorC.rgb, float3(0.94, 0.72, 0.30));

    float3 colInkDeep   = float3(0.055, 0.068, 0.085);
    float3 colIndigo    = float3(0.115, 0.245, 0.385);
    float3 colJade      = lerp(float3(0.145, 0.555, 0.475), appA, 0.22 * USE_APP_COLOR);
    float3 colTeal      = lerp(float3(0.165, 0.455, 0.625), appB, 0.22 * USE_APP_COLOR);
    float3 colGold      = lerp(float3(0.955, 0.745, 0.295), appC, 0.18 * USE_APP_COLOR);
    float3 colVermilion = float3(0.840, 0.205, 0.165);
    float3 colLacquer   = float3(0.580, 0.155, 0.130);
    float3 colBlossom   = float3(0.965, 0.545, 0.585);

    float3 acc = float3(0.0, 0.0, 0.0);
    float cover = 0.0;

    float2 moonCenter = up ? float2(aspect * 0.77, min(2.65, topY - 0.92)) : float2(aspect * 0.76, 0.72);
    float moonR = up ? 0.35 : 0.165;
    float isLeftSide = step(q.x, aspect * 0.5);
    float edgeDistX = (isLeftSide > 0.5) ? q.x : (aspect - q.x);
    float sceneMaxY = up ? 2.85 : 1.0;
    bool nearMoon = abs(q.x - moonCenter.x) < 1.9 && abs(q.y - moonCenter.y) < 1.9;
    bool nearBamboo = edgeDistX < (up ? 4.2 : 3.2);
    float paperNoise = (q.y < sceneMaxY || nearMoon || nearBamboo) ? (vnoise(q * 2.6) * 0.65 + vnoise(q * 8.0 + 3.1) * 0.35) : 0.5;
    float shoreY = evalShoreY(q.x);

    [branch] if (inBar > 0.001)
    {
        float hGlow = exp(-abs(q.y - 0.56) * 1.8);
        float fiber = (paperNoise - 0.5) * 0.08;

        float3 pPlayed = lerp(float3(0.91, 0.88, 0.78), float3(0.98, 0.96, 0.89), hGlow * 0.82) + fiber;
        pPlayed = lerp(pPlayed, lerp(colGold, float3(0.98, 0.95, 0.88), 0.65), 0.20 * hGlow);

        float3 pUnplayed = lerp(float3(0.75, 0.80, 0.84), float3(0.87, 0.90, 0.92), hGlow * 0.72) + fiber;
        pUnplayed = lerp(pUnplayed, lerp(colTeal, float3(0.88, 0.92, 0.94), 0.82), 0.16);

        float3 paperCol = saturate(lerp(pUnplayed, pPlayed, progMask) * lerp(0.93, 1.00, saturate(q.y * 0.7 + 0.3)));
        layer(acc, cover, paperCol, 0.96 * inBar * barEdgeFade);

        if (up)
        {
            float hem = (1.0 - smoothstep(0.0, aa * 2.2, abs(q.y - (1.0 - aa * 1.2)))) * barEdgeFade;
            layer(acc, cover, lerp(colIndigo, colGold, 0.45 * progMask), hem * 0.42);
        }
    }

    [branch] if (nearMoon)
    {
        float dMoon = length(q - moonCenter) - moonR;
        float moonHalo = exp(-max(dMoon, 0.0) * (up ? 3.8 : 4.8)) * 0.26 * topFade;
        layer(acc, cover, lerp(float3(0.96, 0.90, 0.74), colGold, 0.38), moonHalo);

        float moonRim = (1.0 - smoothstep(0.0, aa * 2.4, abs(dMoon))) * topFade;
        layer(acc, cover, lerp(colGold * 0.82, colIndigo * 0.85, 0.35), moonRim * 0.56);

        float moonDisc = (1.0 - smoothstep(-aa, aa, dMoon)) * topFade;
        if (moonDisc > 0.001)
        {
            float3 moonCol = lerp(float3(0.98, 0.95, 0.86), float3(0.96, 0.93, 0.84), progMask) * (0.93 + 0.07 * paperNoise);
            layer(acc, cover, moonCol, moonDisc * 0.96);
        }
    }

    float pagX = aspect * 0.54;
    float pagSc = up ? 4.85 : 1.65;
    float pineX = pagX + (up ? 0.68 : 0.34);
    float bridgeX = pagX + (up ? 2.25 : 1.10);
    float bridgeSc = up ? 3.85 : 1.75;
    float bridgeY = evalShoreY(bridgeX) + 0.032;

    float pagBaseY = 0.0;
    float pineBaseY = 0.0;
    bool nearPagOrPine = q.y < sceneMaxY && abs(q.x - (pagX + 0.45)) < 1.85;
    [branch] if (nearPagOrPine)
    {
        float pagNoise = vnoise(float2(pagX, 0.5) * 2.6) * 0.65 + vnoise(float2(pagX, 0.5) * 8.0 + 3.1) * 0.35;
        pagBaseY = evalMidMountain(pagX, aspect, pagX, bridgeX, pagNoise) - 0.020;
        float pineNoise = vnoise(float2(pineX, 0.5) * 2.6) * 0.65 + vnoise(float2(pineX, 0.5) * 8.0 + 3.1) * 0.35;
        pineBaseY = evalMidMountain(pineX, aspect, pagX, bridgeX, pineNoise) - 0.055;
    }

    [branch] if (q.y < sceneMaxY && q.y >= shoreY - 0.02)
    {
        float edgeSoft = smoothstep(0.0, 0.05, uv.x) * smoothstep(1.0, 0.95, uv.x);
        float moonDx = (q.x - moonCenter.x) * 0.52;
        float moonDip = exp(-(moonDx * moonDx));
        float aboveFade = up ? smoothstep(1.75, 1.00, q.y) : 1.0;
        float leftBarClamp = up ? smoothstep(0.36, 0.22, uv.x) : 0.0;

        float3 colMtnBlue = float3(0.085, 0.215, 0.425);
        float3 colMtnBlueLight = float3(0.240, 0.380, 0.580);
        float3 colMtnBlack = float3(0.025, 0.032, 0.048);

        float dxRightPeak = (q.x - aspect * 0.735) / (0.048 * aspect);
        float rightPeakBump = (up ? 0.34 : 0.14) * exp(-(dxRightPeak * dxRightPeak)) * (0.85 + 0.15 * paperNoise);

        float mUltraFarH = shoreY + (up ? 1.18 : 0.60) * mountainHeight(q.x + 4.3, 0.31, 0.78, 2.1, paperNoise) * (0.40 + 0.60 * edgeSoft) * (1.0 - 0.22 * moonDip) + rightPeakBump * 0.92;
        mUltraFarH = lerp(mUltraFarH, min(mUltraFarH, 0.94), leftBarClamp);
        float mUltraMask = (1.0 - smoothstep(-aa * 2.0, aa * 2.4, q.y - mUltraFarH)) * aboveFade * barEdgeFade;
        if (mUltraMask > 0.001)
        {
            float washU = smoothstep(0.0, 0.55, mUltraFarH - q.y);
            float3 uBase = lerp(lerp(colMtnBlueLight, colInkDeep, 0.18), float3(0.72, 0.78, 0.87), washU * 0.76);
            float3 uWarm = lerp(colMtnBlueLight * 1.18, float3(0.84, 0.89, 0.95), washU * 0.78);
            layer(acc, cover, lerp(uBase, uWarm, progMask), mUltraMask * lerp(0.54, 0.34, smoothstep(1.00, 1.45, q.y)));
        }

        float mDistH = shoreY + (up ? 1.04 : 0.52) * mountainHeight(q.x - 2.7, 0.39, 0.96, 1.1, paperNoise) * (0.38 + 0.62 * edgeSoft) * (1.0 - 0.25 * moonDip) + rightPeakBump;
        mDistH = lerp(mDistH, min(mDistH, 0.94), leftBarClamp);
        float mDistMask = (1.0 - smoothstep(-aa * 1.8, aa * 2.2, q.y - mDistH)) * aboveFade * barEdgeFade;
        if (mDistMask > 0.001)
        {
            float washD = smoothstep(0.0, 0.50, mDistH - q.y);
            float distBrush = (1.0 - smoothstep(0.0, aa * 2.8, abs(q.y - mDistH))) * (0.12 + 0.14 * paperNoise);
            float3 dUnplayed = lerp(lerp(colMtnBlue * 0.95, colInkDeep, 0.30), float3(0.58, 0.67, 0.79), washD * 0.72);
            float3 dPlayed = lerp(colMtnBlue * 1.25, float3(0.72, 0.81, 0.91), washD * 0.74);
            float3 dCol = lerp(lerp(dUnplayed, dPlayed, progMask * 0.85), colMtnBlack, distBrush);
            layer(acc, cover, dCol, mDistMask * lerp(0.66, 0.42, smoothstep(0.95, 1.40, q.y)));
        }

        if (inBar > 0.001)
        {
            float upperMist = exp(-abs(q.y - (shoreY + 0.34 + 0.05 * cos(q.x * 0.62 + time * 0.18))) * 7.0) * (0.28 + 0.12 * audio.z) * (0.65 + 0.35 * paperNoise);
            layer(acc, cover, lerp(float3(0.86, 0.90, 0.95), float3(0.92, 0.93, 0.94), progMask), upperMist * 0.36 * inBar * barEdgeFade);
        }

        float mFarH = shoreY + (up ? 0.94 : 0.46) * mountainHeight(q.x, 0.45, 1.12, 0.4, paperNoise) * (0.35 + 0.65 * edgeSoft) * (1.0 - 0.28 * moonDip);
        mFarH = lerp(mFarH, min(mFarH, 0.94), leftBarClamp);
        float mFarMask = (1.0 - smoothstep(-aa * 1.8, aa * 2.0, q.y - mFarH)) * aboveFade * barEdgeFade;
        if (mFarMask > 0.001)
        {
            float washFar = smoothstep(0.0, 0.45, mFarH - q.y);
            float farBrush = (1.0 - smoothstep(0.0, aa * 2.6, abs(q.y - mFarH))) * (0.16 + 0.18 * paperNoise);
            float3 farUnplayed = lerp(lerp(colMtnBlue * 0.88, colInkDeep, 0.42), float3(0.46, 0.56, 0.70), washFar * 0.68);
            float3 farPlayed = lerp(colMtnBlue * 1.18, float3(0.60, 0.71, 0.84), washFar * 0.70);
            float3 farCol = lerp(lerp(farUnplayed, farPlayed, progMask * 0.85), colMtnBlack, farBrush);
            layer(acc, cover, farCol, mFarMask * lerp(0.78, 0.50, smoothstep(0.95, 1.35, q.y)));
        }

        if (inBar > 0.001 && abs(q.x - bridgeX) < 1.10)
        {
            float riverW = 0.34 + 0.24 * smoothstep(0.62, shoreY, q.y);
            float riverMask = (1.0 - smoothstep(riverW * 0.4, riverW, abs(q.x - bridgeX))) * smoothstep(0.68, 0.34, q.y) * inBar;
            layer(acc, cover, lerp(float3(0.80, 0.88, 0.90), float3(0.92, 0.91, 0.84), progMask), riverMask * 0.78);
        }

        if (inBar > 0.001)
        {
            float valleyMist = exp(-abs(q.y - (shoreY + 0.14 + 0.04 * sin(q.x * 0.85 - time * 0.25))) * 6.5) * (0.32 + 0.14 * audio.z) * (0.65 + 0.35 * paperNoise);
            layer(acc, cover, lerp(float3(0.91, 0.94, 0.95), float3(0.96, 0.94, 0.88), progMask), valleyMist * 0.46 * inBar * barEdgeFade);
        }

        [branch] if (abs(q.x - pineX) < 1.05 && q.y < pineBaseY + 1.25)
        {
            float pineSc = pagSc * 0.78;
            float2 pineP = q - float2(pineX, pineBaseY);

            float2 dPine = sdSumiPine(pineP, pineSc);
            float trunkMask = (1.0 - smoothstep(-aa * 1.0, aa * 1.6, dPine.x)) * topFade;
            if (trunkMask > 0.001)
            {
                float trunkRim = (1.0 - smoothstep(0.0, aa * 2.5, abs(dPine.x))) * smoothstep(0.05 * pineSc, -0.02 * pineSc, pineP.x);
                float3 trunkCol = lerp(colInkDeep * 1.08, lerp(colIndigo * 0.90, float3(0.72, 0.78, 0.76), 0.35), trunkRim * 0.42);
                layer(acc, cover, trunkCol, trunkMask * 0.96);
            }

            float fanMask = (1.0 - smoothstep(-aa * 1.0, aa * 1.8, dPine.y)) * topFade;
            if (fanMask > 0.001)
            {
                float needleRim = (1.0 - smoothstep(0.0, aa * 2.8, abs(dPine.y))) * smoothstep(0.45, 1.15, q.y);
                float3 fanCol = lerp(colInkDeep * 1.15, lerp(colJade * 0.78, colGold, 0.18), 0.22 * progMask + 0.28 * needleRim);
                layer(acc, cover, fanCol, fanMask * 0.92);
            }

            if (inBar > 0.001)
            {
                float dBoulder = sdPineBoulder(pineP, pineSc, q);
                float boulderOutline = (1.0 - smoothstep(-aa * 0.2, aa * 1.2, dBoulder - aa * 0.22)) * inBar;
                layer(acc, cover, colInkDeep, boulderOutline * 0.58);
                float boulderMask = (1.0 - smoothstep(-aa * 1.1, aa * 1.6, dBoulder)) * inBar;
                if (boulderMask > 0.001)
                {
                    float rockStrata = vnoise(float2(pineP.x * 16.0 + pineP.y * 6.0, pineP.y * 28.0));
                    float rockLit = smoothstep(0.08 * pineSc, -0.06 * pineSc, pineP.x) * smoothstep(-0.02 * pineSc, 0.03 * pineSc, pineP.y);
                    float3 rockShadow = lerp(colIndigo * 0.78, colInkDeep * 1.25, 0.42 + 0.26 * rockStrata);
                    float3 rockHighlight = lerp(colTeal * 0.82, float3(0.76, 0.80, 0.78), 0.42 + 0.22 * rockStrata);
                    layer(acc, cover, lerp(rockShadow, rockHighlight, rockLit), boulderMask * 0.95);
                }
            }
        }

        [branch] if (inBar > 0.001)
        {
            float mMidH = evalMidMountain(q.x, aspect, pagX, bridgeX, paperNoise);
            float mMidMask = (1.0 - smoothstep(-aa * 1.8, aa * 2.2, q.y - mMidH)) * inBar * barEdgeFade;
            if (mMidMask > 0.001)
            {
                float washMid = smoothstep(0.0, 0.26, mMidH - q.y);
                float rockTex = vnoise(float2(q.x * 5.0, q.y * 12.0));
                float inkShade = (1.0 - smoothstep(0.0, aa * 3.5, abs(q.y - mMidH))) * (0.22 + 0.28 * rockTex);
                float3 midBase = lerp(colJade * 0.72, colInkDeep * 1.15, washMid * 0.56 + rockTex * 0.18);
                float3 midPlayed = lerp(colJade * 1.02, colInkDeep * 0.95, washMid * 0.48 + rockTex * 0.15);
                layer(acc, cover, lerp(lerp(midBase, midPlayed, progMask), colInkDeep * 0.80, inkShade), mMidMask * 0.90);
            }

            float leftForestMask = smoothstep(pagX - 0.70, pagX - 1.25, q.x) * smoothstep(aspect * 0.10, aspect * 0.16, q.x);
            float rightForestMask = smoothstep(bridgeX + 0.90, bridgeX + 1.40, q.x) * smoothstep(aspect * 0.91, aspect * 0.85, q.x);
            float forestZone = max(leftForestMask, rightForestMask);
            [branch] if (forestZone > 0.01 && q.y < mMidH + 0.48 && q.y > shoreY)
            {
                float baseCell = floor(q.x * 4.2);
                [unroll]
                for (int fk = 0; fk <= 1; fk++)
                {
                    float cell = baseCell + (float)fk - 0.5;
                    float fHash = hash1(cell * 17.3 + 4.1);
                    float fHash2 = hash1(cell * 31.7 + 9.3);
                    float tCenterX = (cell + 0.25 + 0.50 * fHash) / 4.2;
                    float tBaseY = evalMidMountain(tCenterX, aspect, pagX, bridgeX, paperNoise) - 0.018;
                    float tH = 0.22 + 0.18 * fHash2;
                    float tW = 0.09 + 0.05 * fHash;
                    float2 tp = q - float2(tCenterX, tBaseY);
                    if (abs(tp.x) < tW * 1.45 && tp.y > -0.02 && tp.y < tH * 1.30)
                    {
                        float dTree = min(
                            length((tp - float2(0.0, tH * 0.72)) * float2(0.72 / tW, 1.35 / tH)) - 0.62,
                            length((tp - float2((fHash - 0.5) * 0.05, tH * 0.42)) * float2(0.65 / tW, 1.45 / tH)) - 0.72
                        ) * min(tW, tH) - 0.014 * vnoise(q * 22.0);
                        float dTr = sdSegment(tp, float2(0.0, -0.02), float2(0.0, tH * 0.55)) - 0.007;
                        float tMask = (1.0 - smoothstep(-aa * 1.4, aa * 2.4, min(dTree, dTr))) * forestZone * inBar;
                        if (tMask > 0.001)
                        {
                            float canopyLit = smoothstep(0.0, tH, tp.y);
                            float3 tCol = lerp(colInkDeep * 0.85, colJade * 0.52, 0.45 * progMask + 0.28 * canopyLit);
                            layer(acc, cover, tCol, tMask * (0.76 + 0.16 * fHash2));
                        }
                    }
                }
            }
        }

        [branch] if (inBar > 0.001 && abs(q.x - bridgeX) < 1.15 && q.y < bridgeY + 0.45)
        {
            float2 dBr = sdGrandBridge(q - float2(bridgeX, bridgeY), bridgeSc);

            float abutOutline = (1.0 - smoothstep(-aa * 0.2, aa * 1.0, dBr.y - aa * 0.20)) * inBar;
            layer(acc, cover, colInkDeep, abutOutline * 0.38);

            float abutMask = (1.0 - smoothstep(-aa, aa * 1.5, dBr.y)) * inBar;
            if (abutMask > 0.001)
            {
                float stoneTex = vnoise(float2(q.x * 14.0, q.y * 22.0));
                float courseLine = 0.08 * sin(q.y * 140.0);
                float3 abutCol = lerp(colIndigo * 0.82, colInkDeep * 1.25, 0.40 + 0.25 * stoneTex + courseLine);
                layer(acc, cover, abutCol, abutMask * 0.94);
            }

            float bridgeOutline = (1.0 - smoothstep(-aa * 0.2, aa * 1.1, dBr.x - aa * 0.25)) * inBar;
            layer(acc, cover, colInkDeep, bridgeOutline * 0.58);

            float woodMask = (1.0 - smoothstep(-aa, aa * 1.3, dBr.x)) * inBar;
            layer(acc, cover, lerp(colLacquer, colVermilion, 0.48), woodMask * 0.96);

            float dBrShrub = min(
                sdForestShrubCluster(q - float2(bridgeX - 0.88, shoreY - 0.010), 1.45, q),
                sdForestShrubCluster(q - float2(bridgeX + 0.88, shoreY - 0.010), 1.45, q)
            );
            float brShrubMask = (1.0 - smoothstep(-aa * 1.4, aa * 2.4, dBrShrub)) * inBar;
            if (brShrubMask > 0.001)
            {
                float3 brShCol = lerp(colInkDeep * 0.85, colJade * 0.46, 0.35 * progMask + 0.24 * paperNoise);
                layer(acc, cover, brShCol, brShrubMask * 0.88);
            }

            float dxBrMist = (q.x - bridgeX) * 1.538462;
            float brMist = exp(-(dxBrMist * dxBrMist)) * exp(-abs(q.y - (shoreY + 0.06)) * 18.0) * (0.5 + 0.5 * paperNoise);
            layer(acc, cover, float3(0.92, 0.94, 0.95), brMist * 0.42 * inBar);
        }

        [branch] if (abs(q.x - pagX) < 0.72 && q.y < pagBaseY + 1.65)
        {
            float2 pagP = q - float2(pagX, pagBaseY);
            float4 dPag = sdPagodaTall(pagP, pagSc);
            float dPagDetail = sdPagodaCornerDetail(pagP, pagSc);
            float isRightFace = smoothstep(-0.015, 0.025, pagP.x);

            float3 stoneBaseCol = lerp(colIndigo * 0.85, colInkDeep * 1.3, 0.45);
            layer(acc, cover, stoneBaseCol, (1.0 - smoothstep(-aa, aa * 1.4, dPag.w)) * topFade * 0.92);

            float3 woodCol = lerp(lerp(colLacquer, colVermilion, 0.36), colLacquer * 0.82, isRightFace * 0.48);
            layer(acc, cover, woodCol, (1.0 - smoothstep(-aa, aa * 1.4, dPag.y)) * topFade * 0.96);

            layer(acc, cover, stoneBaseCol, (1.0 - smoothstep(-aa * 0.8, aa * 1.1, dPagDetail)) * topFade * 0.92);

            float roofMask = (1.0 - smoothstep(-aa, aa * 1.4, dPag.x)) * topFade;
            if (roofMask > 0.001)
            {
                float roofRim = (1.0 - smoothstep(0.0, aa * 2.8, abs(dPag.x))) * 0.36;
                layer(acc, cover, lerp(stoneBaseCol, lerp(colJade, colGold, 0.35), roofRim), roofMask * 0.96);
            }

            float winMask = (1.0 - smoothstep(-aa, aa, dPag.z)) * topFade;
            float axPag = abs(pagP.x);
            float glow1 = exp(-length(float2(axPag - 0.01875 * pagSc, pagP.y - 0.052 * pagSc)) * 22.0);
            float glow2 = exp(-length(float2(axPag - 0.0140625 * pagSc, pagP.y - 0.124 * pagSc)) * 26.0);
            float glow3 = exp(-length(float2(axPag - 0.01015625 * pagSc, pagP.y - 0.192 * pagSc)) * 30.0);
            float lanternGlow = (glow1 * 0.48 + glow2 * 0.38 + glow3 * 0.34) * (0.55 + 0.30 * audio.y) * topFade;
            layer(acc, cover, colGold * 0.98, saturate(winMask * 0.94 + lanternGlow * 0.58));

            if (inBar > 0.001)
            {
                float dPagShrub = min(
                    sdForestShrubCluster(q - float2(pagX - 0.08 * pagSc, pagBaseY), pagSc * 0.48, q),
                    sdForestShrubCluster(q - float2(pagX + 0.07 * pagSc, pagBaseY), pagSc * 0.50, q)
                );
                float pagShrubMask = (1.0 - smoothstep(-aa * 1.4, aa * 2.4, dPagShrub)) * inBar;
                if (pagShrubMask > 0.001)
                {
                    float3 shCol = lerp(colInkDeep * 0.85, colJade * 0.46, 0.35 * progMask + 0.24 * paperNoise);
                    layer(acc, cover, shCol, pagShrubMask * 0.90);
                }
            }
        }
    }

    [branch] if (q.y < shoreY + 0.04 && inBar > 0.001)
    {
        float depthT = saturate((shoreY - q.y) / max(shoreY, 0.01));
        float rippleDisp = 0.0042 * sin(q.y * 135.0 - time * 1.8 + q.x * 1.2) * (0.35 + 0.65 * depthT);
        float refY = shoreY + (shoreY - q.y) + rippleDisp;
        float refX = q.x + 0.009 * sin(q.y * 95.0 + time * 1.3 + paperNoise * 2.5) * depthT;

        float3 refCol = lerp(
            lerp(float3(0.76, 0.82, 0.86), float3(0.84, 0.88, 0.90), 0.5),
            lerp(float3(0.89, 0.87, 0.80), float3(0.95, 0.93, 0.87), 0.55),
            progMask
        );

        float rEdge = smoothstep(0.0, 0.05, uv.x) * smoothstep(1.0, 0.95, uv.x);
        float rShore = evalShoreY(refX);
        float rFarH = rShore + (up ? 0.94 : 0.46) * mountainHeight(refX, 0.45, 1.12, 0.4, paperNoise) * (0.35 + 0.65 * rEdge);
        if (refY < rFarH)
        {
            refCol = lerp(refCol, lerp(float3(0.07225, 0.18275, 0.36125), colInkDeep, 0.40), 0.52);
        }
        float rMidH = evalMidMountain(refX, aspect, pagX, bridgeX, paperNoise);
        if (refY < rMidH)
        {
            refCol = lerp(refCol, lerp(colJade * 0.78, colInkDeep, 0.45), 0.70);
        }

        [branch] if (abs(refX - bridgeX) < 1.05)
        {
            float2 bq = (float2(refX, refY) - float2(bridgeX, bridgeY)) / max(bridgeSc, 0.001);
            float archY = 0.044 * cos(clamp(bq.x / 0.212, -1.0, 1.0) * 1.5708);
            float rBrDist = (abs(bq.y - (archY + 0.010)) - 0.018) * step(abs(bq.x), 0.22) + (1.0 - step(abs(bq.x), 0.22));
            refCol = lerp(refCol, colLacquer * 0.88, (1.0 - smoothstep(-aa * 2.0, aa * 2.5, rBrDist * bridgeSc)) * 0.58);
        }

        [branch] if (nearPagOrPine && refY >= pagBaseY - 0.05)
        {
            float2 pq = (float2(refX, refY) - float2(pagX, pagBaseY)) / max(pagSc, 0.001);
            pq.x *= 1.28;
            float rPagApprox = min(
                sdBox(pq - float2(0.0, 0.055), float2(0.082, 0.050)),
                min(
                    sdBox(pq - float2(0.0, 0.130), float2(0.064, 0.040)),
                    sdBox(pq - float2(0.0, 0.215), float2(0.045, 0.050))
                )
            ) * (pagSc * 0.78125);
            float2 pnq = (float2(refX, refY) - float2(pineX, pineBaseY)) / max(pagSc * 0.78, 0.001);
            float rPineApprox = min(
                length((pnq - float2(0.05, 0.14)) * float2(0.75, 1.15)) - 0.095,
                length((pnq - float2(0.00, 0.00)) * float2(0.90, 1.40)) - 0.065
            ) * (pagSc * 0.78);
            refCol = lerp(refCol, colIndigo * 0.82, (1.0 - smoothstep(-aa * 2.0, aa * 2.5, min(rPagApprox, rPineApprox))) * 0.58);
            float axRef = abs(refX - pagX);
            float rWin1 = exp(-length(float2(axRef - 0.01875 * pagSc, refY - (pagBaseY + 0.052 * pagSc))) * 20.0);
            float rWin2 = exp(-length(float2(axRef - 0.0140625 * pagSc, refY - (pagBaseY + 0.124 * pagSc))) * 24.0);
            refCol += colGold * ((rWin1 * 0.45 + rWin2 * 0.30) * (0.45 + 0.30 * audio.y)) * 0.42;
        }

        float moonRefl = exp(-abs(refX - moonCenter.x) * 1.45) * (0.55 + 0.45 * sin(q.y * 120.0 + time * 1.5)) * (1.0 - depthT * 0.55);
        refCol = lerp(refCol, float3(0.96, 0.93, 0.82), moonRefl * 0.42);

        float3 lakeTint = lerp(float3(0.68, 0.77, 0.80), colIndigo * 0.82, depthT * 0.62);
        float3 waterCol = lerp(refCol, lakeTint, 0.30 + 0.26 * depthT);
        float waterMask = (1.0 - smoothstep(-aa * 2.2, aa * 2.2, q.y - shoreY)) * inBar * barEdgeFade;
        layer(acc, cover, saturate(waterCol), waterMask * 0.96);

        float mistNoise = vnoise(float2(q.x * 2.2 - time * 0.16, q.y * 8.0));
        float waterMist = exp(-abs(q.y - (shoreY + 0.015 * (mistNoise - 0.5))) * 11.0) * (0.28 + 0.58 * mistNoise + 0.12 * audio.z);
        layer(acc, cover, lerp(float3(0.89, 0.92, 0.94), float3(0.94, 0.92, 0.87), progMask), waterMist * 0.60 * inBar * barEdgeFade);
    }

    [branch] if (nearBamboo)
    {
        float2 localQ = float2(edgeDistX, q.y);
        float sideSpec = (isLeftSide > 0.5) ? sideSpec2.x : sideSpec2.y;
        float sideSeedBase = (isLeftSide > 0.5) ? 1.0 : 23.0;

        [loop]
        for (int b = 0; b < 6; b++)
        {
            float fb = (float)b;
            float sSeed = sideSeedBase + fb * 4.1;
            float r1 = hash1(sSeed * 11.3 + 2.1);
            float r2 = hash1(sSeed * 23.7 + 5.3);
            float r3 = hash1(sSeed * 37.1 + 9.7);

            float rx = 0.22 + fb * 0.40 + (r1 - 0.5) * 0.24;
            float hY = min(up ? (1.75 + 1.55 * r3) : (0.58 + 0.26 * r3), topY - 0.36);
            float lean = (up ? (0.14 + 0.26 * r2) : (0.08 + 0.14 * r2)) * ((r1 > 0.25) ? 1.0 : -0.65);
            if (abs(localQ.x - (rx + lean * 0.50)) < (up ? 1.35 : 0.80))
            {
                float rad = (up ? 0.022 : 0.014) + 0.012 * r1;
                float op = ((b == 0 || b == 4) ? (0.60 + 0.16 * r2) : (0.86 + 0.12 * r3)) * topFade;
                drawRefBamboo(localQ, sSeed, rx, hY, lean, rad, sideSpec, audio.z, audio.y, progMask, isPlay, time, aa, op, paperNoise, colInkDeep, colJade, acc, cover);
            }
        }
    }

    float craneY = up
        ? (min(2.22, topY - 1.12) + (0.04 + 0.08 * isPlay) * sin(time * 1.55) + 0.08 * audio.y)
        : (0.58 + (0.008 + 0.020 * isPlay) * sin(time * 1.55) + 0.028 * audio.y);
    float heroScale = up ? 2.55 : 1.15;

    [branch] if (abs(q.x - (pX - 1.35)) < (up ? 5.6 : 3.0))
    {
        float heroFlap = (0.22 + 0.72 * isPlay + 0.22 * audio.y) * sin(time * 3.15);

        float2 ensoP = q - float2(pX + 0.04 * heroScale, craneY + 0.02 * heroScale);
        float ensoR2 = dot(ensoP, ensoP);
        if (ensoR2 < (up ? 3.2 : 0.8))
        {
            float ensoR = sqrt(ensoR2);
            float ensoRadius = (up ? 0.74 : 0.33) + (up ? 0.065 : 0.045) * audio.y;
            float auraScale = up ? 0.88 : 0.40;
            float innerAura = exp(-ensoR2 / (auraScale * auraScale)) * (0.20 + 0.16 * audio.y) * topFade;
            layer(acc, cover, lerp(colGold, float3(0.98, 0.90, 0.66), 0.35), innerAura);

            if (audio.x > 0.02)
            {
                float rippleT = 1.0 - audio.x;
                float shockR = ensoRadius + (up ? 0.46 : 0.28) * rippleT;
                float ringFade = (1.0 - rippleT) * (1.0 - rippleT) * smoothstep(0.0, 0.12, rippleT);
                float shockAlpha = audio.x * ringFade * (1.0 - smoothstep(0.0, 0.022 + aa * 1.8, abs(ensoR - shockR))) * topFade;
                layer(acc, cover, lerp(colGold, float3(0.98, 0.92, 0.74), 0.42), shockAlpha * 0.78);
            }

            float ringDist = abs(ensoR - ensoRadius);
            if (ringDist < 0.28)
            {
                float ensoAngle = atan2(ensoP.y, ensoP.x);
                float brushGap = smoothstep(-0.985, -0.78, -cos(ensoAngle + 0.72));
                float dryBristle = 0.64 + 0.36 * vnoise(float2(ensoAngle * 14.0, ensoR * 28.0));
                float brushThick = ((up ? 0.019 : 0.007) + (up ? 0.022 : 0.011) * (0.5 + 0.5 * sin(ensoAngle - 1.2)) + 0.005 * audio.y) * (0.45 + 0.55 * brushGap);
                float ensoMask = (1.0 - smoothstep(0.0, aa * 2.0, ringDist - brushThick)) * dryBristle * brushGap * topFade;
                float ensoTightGlow = exp(-ringDist * (up ? 14.0 : 20.0)) * (0.22 + 0.16 * audio.y) * brushGap * topFade;
                layer(acc, cover, lerp(colIndigo, colGold * 0.72, 0.65), ensoTightGlow);
                layer(acc, cover, lerp(colGold, colVermilion, 0.16 * (0.5 - 0.5 * cos(ensoAngle))), ensoMask * (0.92 + 0.08 * audio.y));
            }
        }

        [loop]
        for (int ec = 0; ec < 2; ec++)
        {
            float fe = (float)ec;
            float escX = pX - (up ? (1.95 + fe * 1.15) : (1.18 + fe * 0.66));
            float escRise = up ? exp(-max(pX - escX, 0.0) * 0.24) : 1.0;
            float rawEscY = lerp(up ? 1.18 : 0.54, craneY - (0.04 + fe * 0.05) * heroScale, escRise)
                          + 0.032 * sin(time * 2.3 + 1.2 + fe * 1.3) * isPlay + 0.022 * audio.y;
            float escY = up ? max(1.36, rawEscY) : rawEscY;
            float escScale = (up ? 1.22 : 0.62) - fe * (up ? 0.24 : 0.13);
            float escAlpha = smoothstep(startX + 0.10, startX + 0.95, escX) * (0.95 - fe * 0.05) * topFade;
            [branch] if (escAlpha > 0.002 && abs(q.x - escX) < 0.65 && abs(q.y - escY) < 0.55)
            {
                float2 ep = q - float2(escX, escY);
                float4 ed = sdEscortCrane(ep, (0.20 + 0.68 * isPlay + 0.16 * audio.y) * sin(time * 3.15 + 1.4 + fe * 1.3), escScale);
                shadeCrane(ep, ed, escScale, escAlpha, 0.0, audio.y, aa, colInkDeep, colGold, colVermilion, acc, cover);
            }
        }

        [branch] if (abs(q.x - pX) < 1.05 && abs(q.y - craneY) < 0.95)
        {
            float2 hp = q - float2(pX, craneY);
            float4 hd = sdHeroCrane(hp, heroFlap, heroScale);
            shadeCrane(hp, hd, heroScale, topFade, 1.0, audio.y, aa, colInkDeep, colGold, colVermilion, acc, cover);
        }

        [loop]
        for (int sp = 0; sp < 18; sp++)
        {
            float fi = (float)sp;
            float sHash = hash1(fi * 17.3 + 5.1);
            float sHash2 = hash1(fi * 29.7 + 11.3);
            float drift = frac(time * (0.28 + 0.24 * sHash) + sHash);
            float spX = pX - 0.32 - drift * (up ? 3.45 : 1.85);
            if (abs(q.x - spX) < 0.24)
            {
                float spY = craneY - 0.06 - drift * drift * (up ? 0.58 : 0.20) + (sHash2 - 0.5) * (up ? 0.62 : 0.22) + 0.055 * sin(time * 3.6 + fi * 1.3);
                if (up) spY = max(1.05, spY);
                if (abs(q.y - spY) < 0.24)
                {
                    float2 dSp = q - float2(spX, spY);
                    float dSp2 = dot(dSp, dSp);
                    float twinkle = 0.55 + 0.45 * sin(time * (4.5 + 3.0 * sHash2) + fi * 2.1);
                    float spFade = (1.0 - drift) * smoothstep(0.0, 0.14, drift) * smoothstep(startX - 0.25, startX + 0.45, spX) * topFade;
                    float halo = exp(-dSp2 * (up ? 420.0 : 950.0)) * (0.40 + 0.55 * audio.w + 0.25 * audio.y) * twinkle * spFade;
                    float core = (1.0 - smoothstep(0.0, aa * 1.8, sqrt(dSp2) - (0.011 + 0.014 * audio.w * sHash2))) * (0.48 + 0.52 * audio.w) * twinkle * spFade;
                    float3 sparkCol = lerp(lerp(colGold, float3(0.99, 0.96, 0.82), 0.35), colJade, 0.25 * step(0.68, sHash2));
                    layer(acc, cover, sparkCol, saturate(halo * 0.72 + core));
                }
            }
        }
    }

    [branch] if (q.y > (up ? 0.72 : 0.08))
    {
        float xSpan = max(aspect - 1.4, 1.0);
        float lyMin = up ? 1.06 : 0.42;
        float lySpan = up ? max(topY - 1.42, 0.5) : 0.38;
        [loop]
        for (int dl = 0; dl < 14; dl++)
        {
            float fl = (float)dl;
            float lh = hash1(fl * 31.7 + 2.9);
            float lh2 = hash1(fl * 47.3 + 8.7);
            float lx = frac(lh + time * (0.013 + 0.009 * lh2)) * xSpan + 0.7;
            if (abs(q.x - lx) < 0.34)
            {
                float ly = lyMin + lySpan * frac(lh2 * 3.7 + 0.08 * sin(time * 1.3 + fl));
                if (abs(q.y - ly) < 0.34)
                {
                    float avoidMoon = smoothstep(moonR + 0.22, moonR + 0.50, length(float2(lx, ly) - moonCenter));
                    float avoidHero = smoothstep(0.75, 1.25, length(float2(lx - pX, ly - craneY)));
                    float petAng = time * (0.55 + 0.28 * lh) + fl * 1.5 + 0.35 * isPlay * sin(time * 2.2 + fl);
                    float2 pp = rot(q - float2(lx, ly), petAng);
                    float dPet = length(pp * float2(1.0, 1.85)) - (up ? 0.088 : 0.048) * (0.82 + 0.36 * lh2);
                    float pMask = (1.0 - smoothstep(-aa, aa * 1.4, dPet)) * avoidMoon * avoidHero * topFade;
                    if (pMask > 0.001)
                    {
                        float3 pCol = lerp(colBlossom, colVermilion, smoothstep(-0.02, 0.03, pp.y));
                        layer(acc, cover, pCol, pMask * (0.72 + 0.26 * audio.w));
                    }
                }
            }
        }
    }

    return paint(acc / max(cover, 0.001), saturate(cover));
}
