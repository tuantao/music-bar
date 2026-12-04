//! name: Kiếm Vực
//! author: Rinz
//! kind: visualizer
//! headroom: 160
//! bloom: 0.28 0.80
//! description: Kiếm chủ vươn khỏi thanh taskbar cùng kiếm linh phát sáng, hào quang Thiên Luân tròn và 2 luồng kiếm khí quét qua 32 phi kiếm theo điệu nhạc. Needs Direct3D 11

float2 rot2(float2 p, float a)
{
    float s = sin(a);
    float c = cos(a);
    return float2(c * p.x - s * p.y, s * p.x + c * p.y);
}

float sdSegment(float2 p, float2 a, float2 b)
{
    float2 pa = p - a;
    float2 ba = b - a;
    float h = saturate(dot(pa, ba) / max(dot(ba, ba), 0.00001));
    return length(pa - ba * h);
}

float sdDiamond(float2 p, float2 r)
{
    float2 q = abs(p);
    return (q.x / max(r.x, 0.0001) + q.y / max(r.y, 0.0001) - 1.0) * min(r.x, r.y);
}

float sdStar4(float2 p, float r, float sharpness)
{
    float2 q = abs(p);
    return min(q.x + q.y * sharpness, q.y + q.x * sharpness) - r;
}

float sdXianxiaBlade(float2 p, float bladeLen, float baseW, float tipShoulder)
{
    float yNorm = saturate(p.y / max(bladeLen, 0.0001));
    float bodyW = baseW * (1.0 - 0.15 * sin(yNorm * 4.2) + 0.06 * smoothstep(0.45, 0.72, yNorm));
    float tipT = saturate((yNorm - tipShoulder) / max(1.0 - tipShoulder, 0.0001));
    float halfW = lerp(bodyW, 0.0, pow(max(tipT, 0.0001), 1.30));
    float dx = abs(p.x) - halfW;
    float dy = max(-p.y, p.y - bladeLen);
    return length(max(float2(dx, dy), 0.0)) + min(max(dx, dy), 0.0);
}

float sdXianxiaGuard(float2 p, float span, float thick, float hornLift)
{
    float xRatio = saturate(abs(p.x) / max(span, 0.0001));
    float curveY = hornLift * (xRatio * xRatio * 1.35 - 0.20 * xRatio);
    float localThick = thick * (1.0 - 0.48 * xRatio * xRatio);
    float dx = abs(p.x) - span;
    float dy = abs(p.y - curveY) - localThick;
    return length(max(float2(dx, dy), 0.0)) + min(max(dx, dy), 0.0);
}

float sdBroadGreatswordBlade(float2 p, float bladeLen, float baseW)
{
    float yNorm = saturate(p.y / max(bladeLen, 0.0001));
    float ricassoFlare = 0.26 * exp(-pow(max(yNorm / 0.19, 0.0001), 2.2));
    float dNotch = (yNorm - 0.21) / 0.032;
    float notchIndent = -0.14 * exp(-(dNotch * dNotch));
    float bodyProfile = lerp(0.94, 0.78, pow(max(yNorm, 0.0001), 0.85));
    float tipT = saturate((yNorm - 0.78) / 0.22);
    float halfW = baseW * (bodyProfile + ricassoFlare + notchIndent) * lerp(1.0, 0.0, pow(max(tipT, 0.0001), 1.05));
    float dx = abs(p.x) - halfW;
    float dy = max(-p.y, p.y - bladeLen);
    return length(max(float2(dx, dy), 0.0)) + min(max(dx, dy), 0.0);
}

float sdBroadGreatswordGuard(float2 p, float span)
{
    float ax = abs(p.x);
    float t = saturate(ax / max(span, 0.0001));
    float curveY = -0.034 * pow(max(t, 0.0001), 1.80) + 0.014 * sin(t * 3.14159265);
    float localThick = 0.026 * (1.0 - 0.45 * t * t) + 0.012 * exp(-t * t * 14.0);
    float dx = ax - span;
    float dy = abs(p.y - curveY) - localThick;
    float dWing = length(max(float2(dx, dy), 0.0)) + min(max(dx, dy), 0.0);
    return min(dWing, min(sdDiamond(p - float2(0.0, 0.012), float2(0.068, 0.058)), sdDiamond(p - float2(0.0, -0.024), float2(0.038, 0.024))));
}

float hash11(float n)
{
    n = frac(n * 0.1031);
    n *= n + 33.33;
    n *= n + n;
    return frac(n);
}

float3 harmonizeColor(float3 c, float3 fallback)
{
    float maxC = max(max(c.r, c.g), c.b);
    if (maxC < 0.06) return fallback;
    return lerp(c / max(maxC, 0.001), float3(0.92, 0.96, 1.0), 0.14);
}

void blendLayer(inout float3 acc, inout float cover, float3 col, float alpha)
{
    alpha = saturate(alpha);
    if (alpha <= 0.0001) return;
    acc = col * alpha + acc * (1.0 - alpha);
    cover = alpha + cover * (1.0 - alpha);
}

void addGlow(inout float3 acc, inout float cover, float3 lightCol, float strength, float shadowMix)
{
    float3 c = max(lightCol * strength, 0.0);
    float peak = max(max(c.r, c.g), c.b);
    if (peak <= 0.0001) return;

    float shadowA = saturate(peak * shadowMix);
    if (shadowA > 0.001)
    {
        acc = float3(0.014, 0.028, 0.068) * shadowA + acc * (1.0 - shadowA);
        cover = shadowA + cover * (1.0 - shadowA);
    }

    float a = saturate(peak);
    acc = saturate(acc + c * (1.0 - cover * 0.22));
    cover = max(cover, a + cover * (1.0 - a));
}

void evalSolarHalo(
    float2 q,
    float2 sunCenter,
    float haloScale,
    float bass,
    float treble,
    float kick,
    float3 colGold,
    float3 colGoldHot,
    float3 colHeroPrimary,
    inout float3 acc,
    inout float cover)
{
    float2 slp = (q - sunCenter) / max(haloScale, 0.01);
    float sDist = length(slp);
    if (sDist < 0.72)
    {
        float sAngle = atan2(slp.y, slp.x + 0.00001);
        float bottomFade = smoothstep(0.10, 0.28, q.y);
        float outerFade = 1.0 - smoothstep(0.42, 0.68, sDist);

        float sunDiscGlow = exp(-sDist * 5.2) * (0.24 + 0.18 * bass + 0.18 * kick) * outerFade;
        float sunRays = pow(max(cos(sAngle * 12.0 - time * 0.22), 0.0001), 4.0) * exp(-sDist * 4.5) * smoothstep(0.08, 0.24, sDist) * outerFade;

        float dSunIn = abs(sDist - (0.36 + 0.010 * bass + 0.014 * kick));
        float sunRingIn = exp(-dSunIn * 120.0) * 0.56 + exp(-dSunIn * 26.0) * 0.16;

        float dSunOut = abs(sDist - (0.50 + 0.016 * kick));
        float sunTicks = 0.36 + 0.64 * pow(max(cos(sAngle * 18.0 + time * 0.28), 0.0001), 6.0);
        float sunRingOut = (exp(-dSunOut * 125.0) * 0.58 + exp(-dSunOut * 28.0) * 0.16) * sunTicks;

        float sunPulse = 0.56 + 0.34 * bass + 0.38 * kick;
        addGlow(acc, cover, colGold, (sunDiscGlow * 0.52 + sunRays * (0.18 + 0.16 * treble)) * bottomFade, 0.06);
        addGlow(acc, cover, lerp(colGoldHot, colHeroPrimary, 0.30), (sunRingIn + sunRingOut) * bottomFade * outerFade * sunPulse, 0.12);
    }
}

void evalWingSword(
    float swordIdx,
    float numSwordsSide,
    float wingStart,
    float pitch,
    float absX,
    float qy,
    float sideSign,
    float act,
    float treble,
    float highMid,
    float kick,
    float waveFront,
    float waveActive,
    float swordUniformScale,
    float aa,
    float3 colInk,
    float3 colDormant,
    float3 colWingCore,
    float3 colWingPrimary,
    float3 colWingDeep,
    float3 colHeroPrimary,
    float3 colHeroCore,
    float3 colHeroDeep,
    inout float3 acc,
    inout float cover)
{
    float swordCenterX = wingStart + swordIdx * pitch;
    float localX = absX - swordCenterX;
    if (abs(localX) <= 1.15)
    {
        float normIdx = max(swordIdx / max(numSwordsSide - 1.0, 1.0), 0.0001);
        float organicSeed = frac(swordIdx * 0.61803398875);
        float isCommander = step(0.66, organicSeed);
        float isMidRank   = step(0.32, organicSeed) * (1.0 - isCommander);

        float awaken = smoothstep(0.10, 0.66, saturate(spectrum(lerp(0.09, 0.80, pow(normIdx, 0.85)))) * act);
        float phoenixArch = sin(normIdx * 3.14159265);
        float shockHit = waveActive * exp(-abs(swordCenterX - waveFront) * 1.30);
        float tilt = (lerp(0.24, 0.62, pow(normIdx, 0.88)) - 0.05 * phoenixArch + (organicSeed - 0.5) * 0.07 - 0.08 * awaken + 0.12 * shockHit) * sideSign;

        float lift = 0.085 * phoenixArch - 0.035 * pow(normIdx, 1.6) + isCommander * 0.068 + isMidRank * 0.022 + awaken * (0.145 + 0.25 * (swordUniformScale - 1.0)) + sin(time * 2.05 - swordIdx * 0.62) * 0.018;
        float depthScale = (lerp(0.76, 1.04, isCommander) + isMidRank * 0.08) * lerp(1.02, 0.78, pow(normIdx, 1.25)) * swordUniformScale;
        float gScale = min(depthScale, 1.25);

        float2 sp = rot2(float2(localX * sideSign, qy - ((0.21 + lift) * gScale + (1.0 - gScale) * 0.11)), -tilt) / depthScale;

        float bladeLen = 0.47 + 0.05 * isCommander + 0.035 * awaken;
        float baseW = 0.035 + 0.005 * isCommander;
        float dBlade = sdXianxiaBlade(sp - float2(0.0, 0.015), bladeLen, baseW, 0.73);
        float dGuard = sdXianxiaGuard(sp, 0.092 + 0.014 * isCommander, 0.019, 0.036);
        float dHilt = sdSegment(sp, float2(0.0, -0.015), float2(0.0, -0.142)) - 0.013;
        float dPommel = sdDiamond(sp - float2(0.0, -0.164), float2(0.023, 0.029));
        float aaScaled = aa / depthScale;

        float wakeY = -0.18 - sp.y;
        float wakeStrength = step(0.0, wakeY) * exp(-wakeY / max(0.10 + 0.28 * awaken + 0.16 * shockHit, 0.01)) * exp(-(sp.x * sp.x) / 0.0011) * (0.14 + 0.52 * awaken);
        addGlow(acc, cover, lerp(colWingPrimary, colHeroPrimary, 0.30 * isCommander), wakeStrength, 0.28);

        float bladeAura = exp(-max(dBlade, 0.0) * 14.5) * (0.14 + 0.54 * awaken + 0.44 * shockHit) * (0.85 + 0.25 * isCommander);
        addGlow(acc, cover, colWingPrimary, bladeAura, 0.32);

        float metalD = min(min(dGuard, dHilt), dPommel);
        blendLayer(acc, cover, colInk, (1.0 - smoothstep(0.0, aaScaled * 2.1, min(dBlade, metalD))) * 0.90);

        float bladeMask = 1.0 - smoothstep(-aaScaled, aaScaled, dBlade);
        if (bladeMask > 0.001)
        {
            float bevelSide = smoothstep(-0.003, 0.003, sp.x);
            float ridgeLine = 1.0 - smoothstep(0.0, 0.010 + aaScaled, abs(sp.x));
            float edgeShade = smoothstep(0.005, baseW * 0.88, abs(sp.x));
            float glintFlash = exp(-abs(sp.y - frac(time * 1.85 - swordIdx * 0.23) * bladeLen) * 18.0) * (0.15 + 0.95 * treble) * (0.35 + 0.65 * awaken);

            float3 dormantBlade = lerp(colDormant * 1.42, colWingDeep * 1.50, edgeShade * 0.62 + bevelSide * 0.24) + colHeroPrimary * ridgeLine * 0.38;
            float3 awakenedBlade = lerp(colWingCore, colWingPrimary, edgeShade * 0.52 + bevelSide * 0.18) + colHeroCore * ridgeLine * (0.54 + 0.34 * awaken) + float3(1.0, 1.0, 1.0) * glintFlash * (0.35 + 0.65 * highMid);
            blendLayer(acc, cover, saturate(lerp(dormantBlade, awakenedBlade, awaken)), bladeMask);
        }

        float metalMask = 1.0 - smoothstep(-aaScaled, aaScaled, metalD);
        if (metalMask > 0.001)
        {
            float3 metalCol = lerp(colHeroDeep * (1.05 + 0.35 * awaken), colHeroCore, (1.0 - smoothstep(0.0, 0.016, abs(sp.x))) * (0.50 + 0.45 * awaken));
            blendLayer(acc, cover, saturate(metalCol), metalMask);
        }
    }
}

void evalWideHelicalSwordQi(
    float2 gp,
    float bladeLen,
    float vortexRadiusBase,
    float ribbonBaseW,
    float spiralTurns,
    float passSign,
    float bass,
    float lowMid,
    float treble,
    float kick,
    float3 colQiSilk,
    float3 colQiCore,
    float3 colGoldFilament,
    float3 colGoldHot,
    inout float3 acc,
    inout float cover)
{
    if (gp.y >= -0.24 && gp.y <= bladeLen + 0.28 && abs(gp.x) <= vortexRadiusBase * 2.4)
    {
        float yNorm = saturate((gp.y + 0.20) / (bladeLen + 0.30));
        float taperEnv = sin(yNorm * 3.14159265);
        float fadeX = 1.0 - smoothstep(vortexRadiusBase * 1.35, vortexRadiusBase * 2.30, abs(gp.x));
        float radius = (vortexRadiusBase * (1.0 - 0.42 * yNorm) + 0.045 * sin(yNorm * 6.28318)) * (0.86 + 0.24 * bass + 0.28 * kick);

        float phaseSilk = yNorm * spiralTurns - time * 3.2;
        float silkZ = cos(phaseSilk);
        float sideWeight1 = smoothstep(-0.22, 0.30, silkZ * passSign);
        if (sideWeight1 > 0.001)
        {
            float dSilk = abs(gp.x - sin(phaseSilk) * radius);
            float ribbonHalfW = (ribbonBaseW + 0.018 * taperEnv + 0.012 * kick) * (0.65 + 0.35 * abs(silkZ));
            float silkBody = smoothstep(ribbonHalfW, 0.0, dSilk);
            float silkEdge = exp(-abs(dSilk - ribbonHalfW * 0.72) * 95.0) * step(dSilk, ribbonHalfW * 1.40);
            float silkIntensity = sideWeight1 * taperEnv * fadeX * (0.60 + 0.45 * lowMid + 0.45 * kick);
            addGlow(acc, cover, colQiSilk, (silkBody * 0.44 + exp(-dSilk * 16.0) * 0.34) * silkIntensity, 0.28);
            addGlow(acc, cover, colQiCore, (silkEdge * 0.90 + exp(-dSilk * 58.0) * 0.56) * silkIntensity, 0.22);
        }

        float phaseGold = phaseSilk + 2.15;
        float sideWeight2 = smoothstep(-0.22, 0.30, cos(phaseGold) * passSign);
        if (sideWeight2 > 0.001)
        {
            float dGold = abs(gp.x - sin(phaseGold) * radius * 1.18);
            float beadPulse = pow(max(saturate(cos(yNorm * 26.0 - time * 5.2)), 0.0001), 10.0);
            float goldIntensity = sideWeight2 * taperEnv * fadeX * (0.58 + 0.48 * bass + 0.45 * kick);
            addGlow(acc, cover, colGoldFilament, exp(-dGold * 20.0) * 0.38 * goldIntensity, 0.16);
            addGlow(acc, cover, colGoldHot, (exp(-dGold * 72.0) * 0.92 + exp(-dGold * 54.0) * beadPulse * (0.55 + 0.80 * treble) * 1.15) * goldIntensity, 0.14);
        }

        if (passSign > 0.0)
        {
            float moteSum = 0.0;
            for (int m = 0; m < 6; m++)
            {
                float fm = (float)m;
                float mYNorm = frac(time * (0.18 + 0.02 * fm) + fm * 0.1667);
                float mAng = mYNorm * spiralTurns * 0.85 + fm * 2.094 + time * 1.6;
                float mRad = (vortexRadiusBase * (1.05 - 0.38 * mYNorm)) * (0.90 + 0.22 * bass);
                float dMote = length(gp - float2(sin(mAng) * mRad, lerp(-0.08, bladeLen + 0.04, mYNorm)));
                moteSum += exp(-dMote * 55.0) * sin(mYNorm * 3.14159265) * (0.55 + 0.65 * treble + 0.35 * kick);
            }
            addGlow(acc, cover, lerp(colQiCore, colGoldHot, 0.55), moteSum * 0.72, 0.10);
        }
    }
}

float4 main(float2 uv : TEXCOORD) : COLOR
{
    float H = max(size.y, 1.0);
    float room = headroom();
    bool up = room > 1.0;
    float top = H + room;

    float2 pixel = float2(uv.x * size.x, rise(uv) * H);
    float2 q = pixel / H;
    float aspect = size.x / H;
    float aa = 1.0 / H;

    float cx = aspect * 0.5;
    float dx = q.x - cx;
    float absX = abs(dx);
    float sideSign = (dx >= 0.0) ? 1.0 : -1.0;
    float edgeFade = up ? (1.0 - smoothstep(top - 0.18 * room, top, pixel.y)) : 1.0;

    float act = lerp(0.22, 1.0, saturate(playing));
    float bass = saturate(spectrum(0.055)) * act;
    float lowMid = saturate(spectrum(0.24)) * act;
    float highMid = saturate(spectrum(0.56)) * act;
    float treble = saturate(spectrum(0.85)) * act;
    float kick = saturate(beat) * act;
    float energyAll = saturate(level) * act;
    float audioWave = clamp(wave(uv.x), -1.0, 1.0) * act;

    float3 pickA = harmonizeColor(colorA.rgb, float3(0.75, 0.18, 0.30));
    float3 pickB = harmonizeColor(colorB.rgb, float3(0.22, 0.82, 1.00));
    float3 pickC = harmonizeColor(colorC.rgb, float3(0.95, 0.68, 0.32));

    float3 heroBase = lerp(saturate(pickB * float3(0.85, 1.04, 1.15) + float3(0.04, 0.14, 0.22)), pickB, smoothstep(0.05, 0.35, length(pickA - pickB)));
    float3 colInk = float3(0.014, 0.022, 0.048);

    float3 colWingPrimary = pickA;
    float3 colWingCore    = lerp(pickA, float3(1.0, 1.0, 1.0), 0.80);
    float3 colWingDeep    = pickA * 0.45 + float3(0.03, 0.05, 0.14);
    float3 colDormant     = pickA * 0.62 + float3(0.07, 0.10, 0.18);

    float3 colHeroPrimary = heroBase;
    float3 colHeroCore    = lerp(heroBase, float3(1.0, 0.99, 0.96), 0.82);
    float3 colHeroDeep    = heroBase * 0.38 + float3(0.04, 0.08, 0.18);

    float3 colGoldFilament = lerp(float3(1.00, 0.80, 0.36), heroBase, 0.18);
    float3 colGoldHot      = lerp(colGoldFilament, float3(1.0, 0.98, 0.90), 0.72);
    float3 colGoldDeep     = colGoldFilament * 0.42 + float3(0.14, 0.08, 0.03);

    float3 colWave2       = pickC;
    float3 colWave2Core   = lerp(pickC, float3(1.0, 1.0, 1.0), 0.80);

    float3 acc = float3(0.0, 0.0, 0.0);
    float cover = 0.0;

    if (q.y < 0.18)
    {
        float dLey = abs(q.y - 0.075);
        float leyReach = exp(-absX * 0.22);
        float leyCore = exp(-dLey * 62.0) * (0.38 + 0.35 * bass + 0.38 * kick) * leyReach;
        float nodeWave = pow(max(saturate(cos(absX * 4.5 - time * 2.2)), 0.0001), 8.0);
        float leyNode = exp(-dLey * 28.0) * nodeWave * (0.32 + 0.52 * lowMid) * leyReach;
        addGlow(acc, cover, lerp(colWingPrimary, colHeroCore, exp(-absX * 0.55)), leyCore + leyNode, 0.36);
    }

    float S = up ? min((room / H) * 0.78, 2.75) : 0.72;
    float heroRecoil = (up ? 0.012 : 0.006) * bass + sin(time * 1.4) * 0.004;
    float heroGuardY = (up ? 0.92 : 0.30) + heroRecoil;

    float haloScale = up ? 1.48 : 0.92;
    evalSolarHalo(q, float2(cx, heroGuardY + 0.42 * S), haloScale, bass, treble, kick, colGoldFilament, colGoldHot, colHeroPrimary, acc, cover);

    float centerDuck = lerp(0.10, 1.0, smoothstep(0.55, 1.55, absX));
    float ribbonFade = smoothstep(0.36, 0.72, absX) * centerDuck * (1.0 - smoothstep(aspect * 0.46, aspect * 0.50, absX));
    if (ribbonFade > 0.001 && q.y < 1.15)
    {
        float ribbonAmp = 0.095 + 0.070 * lowMid + 0.045 * kick;
        float liveRipple = audioWave * (0.055 + 0.045 * highMid);

        float dRib1 = abs(q.y - (0.44 + sin(absX * 1.65 - time * 2.4) * ribbonAmp + cos(absX * 0.75 + time * 1.1) * 0.032 + liveRipple));
        addGlow(acc, cover, colHeroPrimary, exp(-dRib1 * 12.0) * (0.22 + 0.24 * bass) * ribbonFade, 0.36);
        addGlow(acc, cover, colHeroCore, exp(-dRib1 * 48.0) * (0.58 + 0.45 * lowMid + 0.28 * kick) * ribbonFade, 0.26);

        float dRib2 = abs(q.y - (0.37 + sin(absX * 1.65 - time * 2.4 + 2.3) * (ribbonAmp * 0.88) - liveRipple * 0.75));
        addGlow(acc, cover, colWave2, exp(-dRib2 * 11.0) * (0.20 + 0.22 * energyAll) * ribbonFade, 0.36);
        addGlow(acc, cover, colWave2Core, exp(-dRib2 * 44.0) * (0.52 + 0.45 * highMid) * ribbonFade, 0.26);

        float dRib3 = abs(q.y - (0.39 + cos(absX * 2.15 - time * 2.8) * (0.065 + 0.045 * treble) + liveRipple * 0.45));
        float rib3Beads = exp(-dRib3 * 45.0) * pow(max(saturate(cos(absX * 9.0 - time * 4.5)), 0.0001), 12.0) * (0.40 + 0.65 * treble);
        addGlow(acc, cover, colGoldFilament, exp(-dRib3 * 18.0) * 0.18 * ribbonFade, 0.30);
        addGlow(acc, cover, colGoldHot, (exp(-dRib3 * 75.0) * (0.46 + 0.54 * treble) + rib3Beads) * ribbonFade, 0.24);
    }

    float wingStart = up ? 1.42 : 1.32;
    float wingEnd = max(aspect * 0.5 - 0.32, 3.4);
    float wingSpan = max(wingEnd - wingStart, 2.2);
    float numSwordsSide = 16.0;
    float pitch = wingSpan / numSwordsSide;

    float waveFront = wingStart * 0.65 + (1.0 - kick) * (wingEnd * 1.08);
    float waveActive = smoothstep(0.03, 0.18, kick) * (1.0 - smoothstep(wingEnd * 0.88, wingEnd * 1.08, waveFront));
    if (waveActive > 0.001)
    {
        float yRel = (q.y - 0.55) / (up ? 1.45 : 0.50);
        float dShock = absX - (waveFront - (yRel * yRel) * 0.36);
        float shockTrail = exp(-max(-dShock, 0.0) * 2.2) * step(dShock, 0.03) * (0.74 + 0.26 * sin(q.y * 28.0 - time * 12.0));
        float shockMask = waveActive * smoothstep(0.02, 0.14, q.y) * (up ? 1.0 : smoothstep(1.0, 0.85, q.y));

        addGlow(acc, cover, colWave2, shockTrail * shockMask * 0.36, 0.24);
        addGlow(acc, cover, colWave2Core, exp(-abs(dShock) * 24.0) * shockMask * 0.62, 0.20);
        addGlow(acc, cover, colGoldHot, exp(-abs(dShock - 0.018) * 58.0) * shockMask * 0.48, 0.18);
    }

    float launchProgress = 1.0 - kick;
    float launchActive = smoothstep(0.02, 0.15, kick) * (1.0 - smoothstep(0.75, 1.0, launchProgress));
    if (launchActive > 0.001)
    {
        float lanePitch = wingSpan / 3.0;
        float laneIdx = clamp(floor((absX - (wingStart + lanePitch * 0.45)) / lanePitch + 0.5), 0.0, 2.0);
        float lanePhase = saturate(launchProgress * 1.25 - laneIdx * 0.12);
        float2 lp = rot2(float2((absX - (wingStart + (laneIdx + 0.45) * lanePitch)) * sideSign, q.y - (0.25 + lanePhase * (up ? 3.25 : 1.35))), -(lerp(0.26, 0.52, laneIdx * 0.5) * sideSign));

        float streakY = -lp.y;
        float streakMask = step(-0.15, streakY) * exp(-max(streakY, 0.0) / ((up ? 1.15 : 0.65) + 0.35 * kick)) * sin(lanePhase * 3.14159265) * launchActive;
        addGlow(acc, cover, colWingPrimary, exp(-(lp.x * lp.x) / 0.0035) * 0.62 * streakMask, 0.32);
        addGlow(acc, cover, colHeroCore, exp(-(lp.x * lp.x) / 0.00045) * 1.05 * streakMask, 0.24);
    }

    if (absX >= wingStart + pitch * 0.1 && absX <= wingEnd + pitch * 0.3 && q.y < 1.35)
    {
        float bgIdx = clamp(floor((absX - (wingStart + pitch * 0.5)) / pitch + 0.5), 0.0, numSwordsSide - 2.0);
        float bgNorm = max(bgIdx / max(numSwordsSide - 1.0, 1.0), 0.0001);
        float bgScale = lerp(0.68, 0.52, bgNorm) * (up ? 1.15 : 1.0);
        float2 bp = rot2(float2((absX - (wingStart + (bgIdx + 0.5) * pitch)) * sideSign, q.y - (0.28 + 0.08 * sin(bgNorm * 3.14159265) + sin(time * 1.6 + bgIdx) * 0.02)), -(lerp(0.24, 0.62, pow(bgNorm, 0.88)) * sideSign)) / bgScale;
        float dBgBlade = sdXianxiaBlade(bp - float2(0.0, 0.01), 0.45, 0.028, 0.74);
        float bgAlpha = (0.24 + 0.18 * lowMid) * (1.0 - 0.3 * bgNorm);
        addGlow(acc, cover, colWingPrimary, exp(-max(dBgBlade, 0.0) * 14.0) * bgAlpha * 0.42, 0.35);
        blendLayer(acc, cover, lerp(colInk, colWingPrimary, 0.52), (1.0 - smoothstep(-aa / bgScale, aa / bgScale, dBgBlade)) * bgAlpha);
    }

    if (absX >= wingStart - pitch * 1.1 && absX <= wingEnd + pitch * 1.1)
    {
        float swordUniformScale = up ? 1.18 : 1.0;
        float baseIdx = floor((absX - wingStart) / pitch + 0.5);
        float leftIdx = baseIdx - 1.0;
        float rightIdx = baseIdx + 1.0;

        if (leftIdx >= 0.0 && leftIdx <= numSwordsSide - 1.0)
            evalWingSword(leftIdx, numSwordsSide, wingStart, pitch, absX, q.y, sideSign, act, treble, highMid, kick, waveFront, waveActive, swordUniformScale, aa, colInk, colDormant, colWingCore, colWingPrimary, colWingDeep, colHeroPrimary, colHeroCore, colHeroDeep, acc, cover);
        if (rightIdx >= 0.0 && rightIdx <= numSwordsSide - 1.0)
            evalWingSword(rightIdx, numSwordsSide, wingStart, pitch, absX, q.y, sideSign, act, treble, highMid, kick, waveFront, waveActive, swordUniformScale, aa, colInk, colDormant, colWingCore, colWingPrimary, colWingDeep, colHeroPrimary, colHeroCore, colHeroDeep, acc, cover);
        if (baseIdx >= 0.0 && baseIdx <= numSwordsSide - 1.0)
            evalWingSword(baseIdx, numSwordsSide, wingStart, pitch, absX, q.y, sideSign, act, treble, highMid, kick, waveFront, waveActive, swordUniformScale, aa, colInk, colDormant, colWingCore, colWingPrimary, colWingDeep, colHeroPrimary, colHeroCore, colHeroDeep, acc, cover);
    }

    float sparkPitch = 1.28;
    float seed = hash11(floor(q.x / sparkPitch) + 31.7);
    float sparkY = frac(seed * 4.3 + time * (0.15 + 0.22 * seed)) * (up ? 3.4 : 1.0);
    float2 sp = rot2(float2((frac(q.x / sparkPitch) - 0.5) * sparkPitch - sin(time * 1.35 + seed * 11.0) * 0.26, q.y - sparkY), time * 0.75 + seed * 6.28);
    float sparkTwinkle = 0.40 + 0.60 * sin(time * 5.2 + seed * 17.0);
    float dSpark = sdStar4(sp, (0.017 + 0.018 * treble) * sparkTwinkle, 3.0);
    addGlow(acc, cover, lerp(colWave2, colGoldFilament, 0.45), exp(-max(dSpark, 0.0) * 20.0) * (0.20 + 0.52 * treble) * sparkTwinkle, 0.30);
    blendLayer(acc, cover, lerp(colWave2Core, colGoldHot, step(0.5, frac(seed * 7.3))), (1.0 - smoothstep(-aa, aa * 1.5, dSpark)) * (0.45 + 0.55 * treble));

    float2 gp = float2(dx, q.y - heroGuardY) / S;
    float aaHero = aa / S;
    float bladeLen = 0.88;
    float baseW = 0.095;
    float vortexRadius = up ? 0.22 : 0.24;
    float ribbonW = up ? 0.022 : 0.028;
    float spiralTurns = 16.5;

    if (abs(gp.x) <= vortexRadius * 2.4)
    {
        evalWideHelicalSwordQi(gp, bladeLen, vortexRadius, ribbonW, spiralTurns, -1.0, bass, lowMid, treble, kick, colHeroPrimary, colHeroCore, colGoldFilament, colGoldHot, acc, cover);
    }

    if (abs(gp.x) < 0.55 && gp.y > -0.45 && gp.y < bladeLen + 0.35)
    {
        float dBladeSolid = sdBroadGreatswordBlade(gp - float2(0.0, 0.016), bladeLen, baseW);
        float2 eyeCenter = float2(0.0, 0.31);
        float eyeDist = length(gp - eyeCenter);
        float eyeRadius = 0.046;
        float dEyeHole = eyeDist - eyeRadius;
        float dHeroBlade = max(dBladeSolid, -dEyeHole);

        float dHeroGuard = sdBroadGreatswordGuard(gp, 0.175);
        float dHeroHilt = sdSegment(gp, float2(0.0, -0.020), float2(0.0, -0.250)) - 0.021;
        float dHiltBands = min(sdSegment(gp, float2(-0.024, -0.032), float2(0.024, -0.032)) - 0.006, sdSegment(gp, float2(-0.024, -0.235), float2(0.024, -0.235)) - 0.006);
        float dPommel = sdDiamond(gp - float2(0.0, -0.282), float2(0.050, 0.044));

        float dBladePos = max(dBladeSolid, 0.0);
        addGlow(acc, cover, colHeroPrimary, exp(-dBladePos * 16.0) * (1.0 - smoothstep(0.10, 0.26, dBladePos)) * (0.34 + 0.32 * bass + 0.38 * kick), 0.22);

        if (eyeDist < eyeRadius * 1.45)
        {
            float sigilMask = (1.0 - smoothstep(-aaHero, aaHero * 1.4, sdStar4(rot2(gp - eyeCenter, time * 0.85), 0.024 + 0.008 * kick, 3.2))) * step(dEyeHole, 0.002);
            addGlow(acc, cover, colHeroCore, exp(-eyeDist * 34.0) * (0.65 + 0.50 * bass + 0.55 * kick) * step(dEyeHole, 0.004), 0.12);
            blendLayer(acc, cover, float3(1.0, 1.0, 1.0), sigilMask * 0.88);
        }

        if (kick > 0.05)
        {
            float pulseR = eyeRadius + (1.0 - kick) * 0.16;
            addGlow(acc, cover, colHeroCore, exp(-abs(eyeDist - pulseR) * 55.0) * smoothstep(0.05, 0.35, kick) * kick * 0.65, 0.10);
        }

        float dHeroMetal = min(min(dHeroGuard, dPommel), dHiltBands);
        blendLayer(acc, cover, colInk, (1.0 - smoothstep(0.0, aaHero * 2.2, min(min(dHeroBlade, dHeroHilt), dHeroMetal))) * 0.94);

        float heroBladeMask = 1.0 - smoothstep(-aaHero, aaHero, dHeroBlade);
        if (heroBladeMask > 0.001)
        {
            float yNorm = saturate((gp.y - 0.016) / bladeLen);
            float localHalfW = baseW * lerp(0.94, 0.78, pow(max(yNorm, 0.0001), 0.85));
            float edgeBevel = smoothstep(localHalfW * 0.48, localHalfW * 0.86, abs(gp.x));
            float fuller = 1.0 - smoothstep(0.003, 0.014, abs(abs(gp.x) - 0.020));

            float diagA = abs(frac(abs(gp.x) * 14.0 + gp.y * 14.0) - 0.5);
            float diagB = abs(frac(abs(gp.x) * 14.0 - gp.y * 14.0) - 0.5);
            float ricassoVeins = (1.0 - smoothstep(0.18, 0.28, yNorm)) * (1.0 - smoothstep(0.04, 0.11, min(diagA, diagB))) * (1.0 - edgeBevel);

            float conduit = (1.0 - smoothstep(0.004, 0.011, abs(gp.x))) * (1.0 - smoothstep(0.28, 0.34, yNorm));
            float upperSpine = (1.0 - smoothstep(0.003, 0.010, abs(gp.x))) * smoothstep(0.38, 0.43, yNorm) * (1.0 - smoothstep(0.84, 0.94, yNorm));
            float runeTick = (1.0 - smoothstep(0.005, 0.012, abs(abs(gp.x) - 0.022))) * smoothstep(0.35, 0.75, sin(gp.y * 52.0)) * smoothstep(0.42, 0.46, yNorm) * (1.0 - smoothstep(0.74, 0.78, yNorm));

            float3 steelCol = lerp(float3(0.58, 0.66, 0.78), float3(0.96, 0.98, 1.0), smoothstep(-0.006, 0.006, gp.x) * 0.65 + 0.25);
            float3 bladeCol = lerp(lerp(colWingDeep * 1.15, colHeroDeep * 1.35, 0.45), steelCol, edgeBevel);
            bladeCol = lerp(bladeCol, colHeroDeep * 0.68, fuller * 0.48 * step(0.40, yNorm) * step(yNorm, 0.80));
            bladeCol = lerp(bladeCol, colGoldHot, ricassoVeins * 0.78);
            bladeCol = lerp(bladeCol, colGoldHot, exp(-abs(dEyeHole) * 135.0) * 0.82);
            bladeCol += colHeroCore * (conduit + upperSpine) * (0.55 + 0.40 * kick);
            bladeCol += lerp(colHeroCore, colGoldHot, 0.45) * runeTick * (0.35 + 0.60 * bass + 0.50 * kick);
            bladeCol += colHeroCore * exp(-abs(gp.y - (1.0 - kick) * bladeLen) * 7.0) * (0.35 + 0.70 * kick) * 0.42;

            blendLayer(acc, cover, saturate(bladeCol), heroBladeMask);
        }

        float hiltMask = 1.0 - smoothstep(-aaHero, aaHero, dHeroHilt);
        if (hiltMask > 0.001)
        {
            float3 gripCol = lerp(colHeroDeep * 0.55, lerp(colWingDeep, colHeroPrimary, 0.35), 1.0 - smoothstep(0.0, 0.021, abs(gp.x)));
            float goldWrap = 1.0 - smoothstep(0.08, 0.24, min(abs(sin((gp.y + gp.x * 0.9) * 68.0)), abs(sin((gp.y - gp.x * 0.9) * 68.0))));
            blendLayer(acc, cover, saturate(lerp(gripCol, colGoldFilament, goldWrap * 0.32)), hiltMask);
        }

        float goldMask = 1.0 - smoothstep(-aaHero, aaHero, dHeroMetal);
        if (goldMask > 0.001)
        {
            blendLayer(acc, cover, saturate(lerp(colGoldDeep, colGoldHot, (1.0 - smoothstep(-0.014, 0.001, dHeroMetal)) * 0.84 + 0.16 * bass)), goldMask);
        }

        float dAllGems = min(sdDiamond(gp - float2(0.0, 0.010), float2(0.024, 0.034)), sdDiamond(gp - float2(0.0, -0.282), float2(0.018, 0.016)));
        float gemMask = 1.0 - smoothstep(-aaHero, aaHero, dAllGems);
        if (gemMask > 0.001)
        {
            blendLayer(acc, cover, saturate(lerp(colHeroPrimary, float3(1.0, 1.0, 1.0), 0.55 + 0.25 * step(0.0, gp.x * gp.y))), gemMask);
        }

        float tipStarMask = 1.0 - smoothstep(-aaHero, aaHero * 1.5, sdStar4(gp - float2(0.0, bladeLen + 0.015), 0.038 + 0.022 * kick, 3.5));
        blendLayer(acc, cover, float3(1.0, 1.0, 1.0), tipStarMask * (0.82 + 0.18 * kick));
        addGlow(acc, cover, lerp(colHeroCore, colGoldHot, 0.40), exp(-abs(gp.y - 0.010) * 38.0) * exp(-abs(gp.x) * 2.8) * (0.24 + 0.56 * kick + 0.26 * bass) * 0.72, 0.24);
    }

    if (abs(gp.x) <= vortexRadius * 2.4)
    {
        evalWideHelicalSwordQi(gp, bladeLen, vortexRadius, ribbonW, spiralTurns, 1.0, bass, lowMid, treble, kick, colHeroPrimary, colHeroCore, colGoldFilament, colGoldHot, acc, cover);
    }

    float rawCover = saturate(cover);
    return paint(saturate(acc / max(rawCover, 0.0001)), rawCover * edgeFade);
}
