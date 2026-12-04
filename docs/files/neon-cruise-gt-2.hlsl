//! name: Neon Cruise GT 2
//! author: Rinz
//! kind: visualizer
//! headroom: 195
//! bloom: 0.44 0.72
//! cover
//! description: Trải nghiệm khoang lái GT tương lai với vô lăng logo R(inz), HUD kính nổi 3D đồng bộ nhạc và đại lộ hoàng hôn Synthwave. Cần Direct3D 11.

#define TAU 6.283185

float2 wrapCell(float2 b)
{
    return b - 512.0 * floor(b / 512.0);
}

float hash1(float p)
{
    float3 p3 = frac(p * float3(5.3983, 5.4427, 6.9371));
    p3 += dot(p3, p3.yzx + 19.19);
    return frac((p3.x + p3.y) * p3.z);
}

float hash1(float2 p2)
{
    p2 = frac(p2 * float2(5.3983, 5.4427));
    p2 += dot(p2.yx, p2.xy + float2(21.5351, 14.3137));
    return frac(p2.x * p2.y * 95.4337);
}

float hash1(float2 p2, float p)
{
    float3 p3 = frac(float3(5.3983 * p2.x, 5.4427 * p2.y, 6.9371 * p));
    p3 += dot(p3, p3.yzx + 19.19);
    return frac((p3.x + p3.y) * p3.z);
}

float2 hash2(float2 p2, float p)
{
    float3 p3 = frac(float3(5.3983 * p2.x, 5.4427 * p2.y, 6.9371 * p));
    p3 += dot(p3, p3.yzx + 19.19);
    return frac((p3.xx + p3.yz) * p3.zy);
}

float vnoise(float2 p)
{
    float2 i = floor(p);
    float2 f = frac(p);
    float2 u = f * f * (3.0 - 2.0 * f);
    return lerp(lerp(hash1(i + float2(0.0, 0.0)), hash1(i + float2(1.0, 0.0)), u.x),
                lerp(hash1(i + float2(0.0, 1.0)), hash1(i + float2(1.0, 1.0)), u.x), u.y);
}

float3 bordeauxNappa(float2 p, float yNorm)
{
    float yn = saturate(yNorm);
    float pebbles = vnoise(p * 0.55) * 0.6 + vnoise(p * 1.35) * 0.4;
    return lerp(float3(0.23, 0.052, 0.082), float3(0.42, 0.105, 0.150), yn * (0.86 + 0.24 * pebbles))
         + float3(0.09, 0.035, 0.045) * (yn * sqrt(yn));
}

void blendLayer(inout float3 acc, inout float opa, float3 rgb, float a)
{
    a = saturate(a);
    acc = rgb * a + acc * (1.0 - a);
    opa = a + opa * (1.0 - a);
}

float2 rot2(float2 p, float a)
{
    float c = cos(a);
    float s = sin(a);
    return float2(c * p.x - s * p.y, s * p.x + c * p.y);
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

float sdSegment(float2 p, float2 a, float2 b)
{
    float2 pa = p - a;
    float2 ba = b - a;
    float h = saturate(dot(pa, ba) / max(dot(ba, ba), 1e-6));
    return length(pa - ba * h);
}

float3 boxHit(float3 eye, float3 ri, float3 ray, float3 side, float3 lo, float3 hi)
{
    float3 wall = lerp(hi, lo, side);
    float3 t = (wall - eye) * ri;
    float3 dm = step(t.zxy, t) * step(t.yzx, t);
    float maxT = dot(dm, t);
    float maxFace = dm.x - dm.y;
    float3 p = eye + maxT * ray;
    dm += step(lo, p) * step(p, hi);
    float hit = step(0.5, dm.x * dm.y * dm.z) * step(0.001, maxT);
    return float3(maxT, maxFace, hit);
}

float4 castRay(float3 eye, float3 ray, float maxDist, out float edgeOut, out float2 hitBlock)
{
    float2 block = floor(eye.xz);
    float3 safeRay = float3(
        (abs(ray.x) < 1e-5) ? 1e-5 : ray.x,
        (abs(ray.y) < 1e-5) ? 1e-5 : ray.y,
        (abs(ray.z) < 1e-5) ? 1e-5 : ray.z
    );
    float3 ri = 1.0 / safeRay;
    float3 rs = sign(safeRay);
    float3 side = 0.5 + 0.5 * rs;
    float2 ris = ri.xz * rs.xz;
    float2 dis = (block - eye.xz + 0.5 + rs.xz * 0.5) * ri.xz;

    float4 result = float4(100.0, 0.0, 0.0, 0.0);
    edgeOut = 1.0;
    hitBlock = float2(0.0, 0.0);

    [loop]
    for (int i = 0; i < 20; ++i)
    {
        float nextT = min(dis.x, dis.y);
        if (nextT > maxDist)
            break;

        if (block.x < -2.5 || block.x > 1.5)
        {
            float2 hb = wrapCell(block);
            float height = 1.15 + 2.35 * hash1(hb) + 0.30 * sin(hb.x * 0.7 + hb.y * 0.4);
            float dist = 500.0;
            float face = 0.0;
            float3 bestLo = float3(0.0, 0.0, 0.0);
            float3 bestHi = float3(0.0, 0.0, 0.0);

            [unroll]
            for (int j = 0; j < 2; ++j)
            {
                float top = height - 0.45 * float(j);
                float2 loXZ = block + 0.30 * hash2(hb, float(j));
                float2 hiXZ = block + 0.70 + 0.30 * hash2(hb, float(j) + 0.5);
                float3 lo = float3(loXZ.x, -0.5, loXZ.y);
                float3 hi = float3(hiXZ.x, top, hiXZ.y);
                float3 h = boxHit(eye, ri, ray, side, lo, hi);
                if (h.z > 0.5 && h.x < dist)
                {
                    dist = h.x;
                    face = h.y;
                    bestLo = lo;
                    bestHi = hi;
                }
            }

            if (dist < maxDist)
            {
                float3 q = eye + dist * ray;
                float exd = min(q.x - bestLo.x, bestHi.x - q.x);
                float eyd = min(q.y - bestLo.y, bestHi.y - q.y);
                float ezd = min(q.z - bestLo.z, bestHi.z - q.z);
                if (face > 0.5)       edgeOut = min(eyd, ezd);
                else if (face < -0.5) edgeOut = min(exd, ezd);
                else                  edgeOut = min(exd, eyd);

                result = float4(dist, height, face, 1.0);
                hitBlock = hb;
                break;
            }
        }

        float2 stepDim = step(dis.xy, dis.yx);
        dis += stepDim * ris;
        block += stepDim * rs.xz;
    }

    return result;
}

float3 windowGlow(float y, float2 pos, float2 id, float pxDist, float tw, float colFreq)
{
    float windowSize = 0.06 + 0.09 * hash1(id + 0.1);
    float windowProb = 0.36 + 0.55 * hash1(id + 0.2);
    float depth = y / windowSize;
    float lv = floor(depth);

    float3 warmGold = float3(1.00, 0.76, 0.34);
    float3 neonCyan = float3(0.22, 0.88, 1.00);
    float3 neonPink = float3(1.00, 0.24, 0.68);
    float sel = hash1(id, lv + 0.7);
    float3 wCol = (sel < 0.55) ? warmGold : ((sel < 0.82) ? neonCyan : neonPink);

    float noise = vnoise(16.0 * pos + 80.0 * hash1(lv));
    float ne = clamp(8.0 * pxDist, 0.02, 0.10);
    wCol *= 0.20 + 0.90 * smoothstep(0.35 - ne, 0.35 + ne, noise);

    float tt = tw * 0.15;
    float te = floor(tt);
    float onA = step(0.10, hash1(id, lv + 0.3 + te));
    float onB = step(0.10, hash1(id, lv + 0.3 + te + 1.0));
    float onOff = lerp(onA, onB, smoothstep(0.7, 1.0, tt - te));
    float on = step(windowProb, hash1(id, lv + 0.1)) * onOff;

    float f = depth - lv;
    float wa = clamp(0.7 * pxDist / windowSize, 0.03, 0.28);
    float mask = smoothstep(0.12, 0.12 + 2.0 * wa, f) * (1.0 - smoothstep(0.88 - 2.0 * wa, 0.88, f));

    float colCell = pos.x * colFreq;
    float colGrid = frac(colCell);
    float colMask = smoothstep(0.18, 0.28, colGrid) * (1.0 - smoothstep(0.72, 0.82, colGrid));
    float colOn = step(0.24, hash1(id, floor(colCell) + lv * 13.0));

    float bayGrid = frac(colCell * 0.25);
    float bayMask = smoothstep(0.06, 0.12, bayGrid) * (1.0 - smoothstep(0.88, 0.94, bayGrid));

    float hasSign = step(0.84, hash1(id + 4.3));
    float signX = 0.25 + 0.50 * hash1(id + 5.1);
    float signStrip = hasSign * (1.0 - smoothstep(0.02, 0.04, abs(frac(pos.x) - signX))) * step(0.6, y) * step(y, 1.9);
    float3 signCol = lerp(neonCyan, neonPink, step(0.5, hash1(id + 6.7))) * 1.15;

    return wCol * (on * mask * colMask * bayMask * colOn * 0.95) + signCol * signStrip;
}

float3 addPointGlow(float3 eye, float3 ray, float sceneT, float3 lightPos, float3 col, float radius, float intensity)
{
    float s = dot(lightPos - eye, ray);
    if (s <= 0.1 || s > 24.0 || s > sceneT + 0.20)
        return float3(0.0, 0.0, 0.0);
    float3 dVec = (eye + s * ray) - lightPos;
    float d2 = dot(dVec, dVec);
    float r2 = radius * radius;
    float occ = 1.0 - smoothstep(sceneT - 0.15, sceneT + 0.20, s);
    float fog = saturate(1.0 - max(s - 3.5, 0.0) * 0.055);
    float core = r2 / (d2 + r2 * 0.35);
    float halo = 0.32 * r2 / (d2 * 0.20 + r2 * 2.4);
    return col * (core + halo) * intensity * occ * (fog * fog);
}

float4 main(float2 uv : TEXCOORD) : COLOR
{
    float H = max(size.y, 1.0);
    float room = headroom();
    bool up = room > 1.0;
    float2 px = float2(uv.x * size.x, rise(uv) * H);
    float top = H + room;
    float s = H / 48.0;
    float cx = size.x * 0.5;
    float dxAbs = abs(px.x - cx);
    float tw = time - 4096.0 * floor(time / 4096.0);

    float bass = saturate(spectrum(0.03) * 0.75 + level * 0.25);
    float mid = saturate(spectrum(0.28) * 0.80 + level * 0.20);
    float high = saturate(spectrum(0.72) * 0.85 + level * 0.15);
    float pulse = saturate(beat);

    float3 themeA = colorA.rgb;
    float3 themeB = colorB.rgb;
    float3 themeC = colorC.rgb;
    float3 platinumSil = float3(0.72, 0.76, 0.83);

    float cH = up ? H : (H * 0.44);
    float hy = up ? (H * 2.10) : (H * 0.60);
    float ryScale = up ? (0.58 / max(1.0 + 0.46 * (room / H), 1.0)) : 0.74;
    float skyCeil = up ? (H + room * 0.92) : H;

    float lampPeriod = 6.0;
    float3 eye = float3(0.0, up ? 0.40 : 0.42, tw * 3.2);
    float3 sceneCol = float3(0.0, 0.0, 0.0);
    float scenePresence = 0.0;

    float R = up ? H * (1.16 + 0.24 * bass + 0.12 * pulse) : H * (0.35 + 0.14 * bass + 0.06 * pulse);
    float2 sunAt = float2(cx, up ? (hy + R * 0.14) : (hy - R * 0.05));
    float3 sunBot = lerp(float3(1.00, 0.26, 0.18), themeC, 0.35);
    float3 sunTop = lerp(float3(1.00, 0.88, 0.32), lerp(themeC, float3(1.0, 1.0, 0.8), 0.5), 0.30);

    float atmoAlpha = up ? exp(-max(px.y - H * 1.15, 0.0) / max(room * 0.28, 1.0)) : 1.0;
    float wingEarly = up ? (saturate(dxAbs / max(H * 8.5, 1.0)) * 0.14 * room) : 0.0;
    float bldgVertFade = up ? (1.0 - smoothstep(H + room * 0.34 - wingEarly, H + room * 0.82 - wingEarly, px.y)) : 1.0;

    bool need3D = up
        ? (px.y >= H * 0.88 && px.y < top - 0.5)
        : (px.y >= cH * 0.74 && px.y <= H);

    [branch]
    if (need3D)
    {
        float halfW = max(size.x * 0.5, H * 10.0);
        float rx = (px.x - cx) / halfW * 1.25;
        float ry = (px.y - hy) / H * ryScale;
        float3 ray = normalize(float3(rx, ry, 1.0));

        float skyT = saturate((px.y - hy) / max(skyCeil - hy, 1.0));
        float3 skyLow = lerp(float3(0.92, 0.28, 0.50), themeB, 0.35);
        float3 skyMid = lerp(float3(0.48, 0.10, 0.44), themeB * 0.65, 0.35);
        float3 skyTop = float3(0.11, 0.04, 0.24);
        float3 bgCol = lerp(lerp(skyLow, skyMid, smoothstep(0.0, 0.45, skyT)), skyTop, smoothstep(0.38, 1.0, skyT));

        float cxq = (px.x - cx) / H;
        float cloudWave = sin(cxq * 0.85 + tw * 0.08 + sin(skyT * 9.0) * 1.3) * 0.5 + 0.5;
        float cloudDetail = sin(cxq * 1.90 - tw * 0.12 + cos(skyT * 14.0) * 0.9) * 0.5 + 0.5;
        float cloudShape = lerp(cloudWave, cloudDetail, 0.32);
        float cloud = smoothstep(0.35, 0.85, cloudShape) * smoothstep(0.05, 0.35, skyT) * (1.0 - smoothstep(0.55, 0.95, skyT));
        float cloudRim = smoothstep(0.32, 0.52, cloudShape) * (1.0 - smoothstep(0.52, 0.78, cloudShape))
                       * smoothstep(0.04, 0.28, skyT) * (1.0 - smoothstep(0.45, 0.82, skyT));
        float sunProx = exp(-abs(px.x - cx) / max(H * 8.0, 1.0));
        bgCol = lerp(bgCol, lerp(float3(0.96, 0.42, 0.58), themeB, 0.30), cloud * 0.22);
        bgCol += lerp(float3(1.00, 0.62, 0.36), sunBot, 0.35) * cloudRim * (0.14 + 0.22 * sunProx + 0.12 * pulse);

        float2 sc = floor(px / 5.0);
        float2 cellP = frac(px / 5.0) * 5.0 - 2.5;
        float starHash = hash1(sc);
        float twinkle = 0.5 + 0.5 * sin(tw * 2.0 + hash1(sc + 1.3) * 30.0);
        float starCore = step(0.968, starHash) * smoothstep(1.3, 0.3, length(cellP));
        float starCross = step(0.982, starHash) * (exp(-abs(cellP.x) / 0.42) * exp(-abs(cellP.y) / 1.65)
                        + exp(-abs(cellP.y) / 0.42) * exp(-abs(cellP.x) / 1.65)) * 0.55;
        float starMask = (starCore + starCross) * twinkle * smoothstep(0.35, 0.85, skyT) * (0.45 + 0.25 * high);
        bgCol += float3(1.0, 0.96, 1.0) * starMask;

        float sunDist = length(px - sunAt);
        float sunV = saturate((px.y - hy) / max(sunAt.y + R - hy, 1.0));
        float3 sunCol = lerp(sunBot, sunTop, smoothstep(0.0, 0.92, sunV));
        float halo = exp(-max(sunDist - R, 0.0) / max(R * 0.65, 1.0)) * step(hy, px.y);
        float shockR = R * (1.12 + 0.32 * pulse);
        float shockRing = exp(-abs(sunDist - shockR) / max(H * 0.06, 1.0)) * step(hy, px.y) * pulse;
        float disc = smoothstep(R + 0.9, R - 0.9, sunDist) * step(hy, px.y);

        float slitZone = saturate((0.38 - sunV) / 0.38);
        float slitPeriod = max(H * (up ? 0.13 : 0.07), 2.2);
        float slitPhase = frac((px.y + tw * (up ? 3.2 : 1.8)) / slitPeriod);
        float slitCut = smoothstep(0.0, 0.12, slitPhase) * (1.0 - smoothstep(slitZone * 0.46, slitZone * 0.46 + 0.12, slitPhase)) * smoothstep(0.02, 0.12, slitZone);
        float slicedDisc = disc * (1.0 - slitCut * 0.88);

        float3 sunHaloCol = lerp(float3(1.00, 0.36, 0.42), themeA, 0.30);
        float3 shockCol = lerp(float3(1.00, 0.65, 0.40), themeC, 0.35);
        float haloAmt = saturate(halo * (0.38 + 0.36 * bass + 0.18 * pulse));
        bgCol = lerp(bgCol, sunHaloCol, haloAmt);
        bgCol += shockCol * shockRing * 0.48;
        bgCol = lerp(bgCol, sunCol * (1.0 + 0.24 * pulse), slicedDisc * 0.96);

        float sunPresence = max(slicedDisc * 0.96, saturate(haloAmt + shockRing * 0.58 + starMask * 0.55));

        if (up && px.y > hy)
        {
            float shPeriod = 11.0;
            float shEpoch = floor((tw + 2.5) / shPeriod);
            float shT = frac((tw + 2.5) / shPeriod) * shPeriod;
            if (shT < 1.5 && skyT > 0.14)
            {
                float prog = shT / 1.5;
                float dirX = (hash1(shEpoch + 3.1) > 0.5) ? 1.0 : -1.0;
                float2 shStart = float2(cx + dirX * H * (4.0 + 5.5 * hash1(shEpoch + 1.7)), hy + room * 0.34);
                float2 shVel = float2(-dirX * H * 8.0, -room * 0.16);
                float2 headPos = shStart + shVel * prog;
                float2 tailPos = shStart + shVel * max(prog - 0.22, 0.0);
                float dStreak = sdSegment(px, tailPos, headPos);
                float waveSin = sin(prog * 3.14159);
                float streakFade = waveSin * (1.0 - smoothstep(0.0, 2.6, dStreak));
                float cometMask = exp(-dStreak / 1.2) * waveSin;
                float3 cometCol = lerp(float3(0.75, 0.95, 1.00), sunTop, 0.35) * (1.15 + 0.4 * pulse);
                bgCol += cometCol * (cometMask * 0.95 + streakFade * 0.30);
                sunPresence = max(sunPresence, cometMask * 0.90);
            }

            if (dxAbs > H * 3.0 && dxAbs < H * 14.0)
            {
                [unroll]
                for (int e = 0; e < 6; ++e)
                {
                    float fe = float(e);
                    float sideS = (fmod(fe, 2.0) < 0.5) ? -1.0 : 1.0;
                    float ex = cx + sideS * H * (3.8 + 9.2 * hash1(fe + 4.1));
                    float ey = hy + room * frac(0.18 + 0.65 * hash1(fe + 7.3) + tw * (0.04 + 0.02 * hash1(fe + 2.9)));
                    float ed = length(px - float2(ex, ey));
                    float ember = exp(-ed / max(H * 0.07, 1.2)) * (0.45 + 0.45 * high + 0.30 * pulse) * atmoAlpha;
                    bgCol += lerp(themeA, sunTop, hash1(fe + 9.1)) * ember * 0.70;
                    sunPresence = max(sunPresence, ember * 0.55);
                }
            }
        }

        float tRoad = (ray.y < -0.0005) ? (-eye.y / ray.y) : 100.0;
        float maxD = min(tRoad, 24.0);

        float edgeOut = 1.0;
        float2 hitBlock = float2(0.0, 0.0);
        float4 bldg = castRay(eye, ray, maxD, edgeOut, hitBlock);
        float tBldg = (bldg.w > 0.5) ? bldg.x : 100.0;
        float sceneT = min(tBldg, tRoad);

        sceneCol = bgCol;
        scenePresence = sunPresence;
        float3 fogCol = lerp(float3(0.76, 0.22, 0.48), themeB, 0.45);
        float sweepZ = frac(tw * 0.65) * 22.0 + eye.z;

        if (tRoad < tBldg && tRoad < 90.0)
        {
            float3 hitRoad = eye + tRoad * ray;
            float absRX = abs(hitRoad.x);
            float wX = max(0.0022 * tRoad, 0.002);
            float roadNoise = vnoise(float2(hitRoad.x * 14.0, hitRoad.z * 3.0));
            float wetMod = 0.70 + 0.55 * roadNoise;

            float dzLamp = (frac(hitRoad.z / lampPeriod + 0.5) - 0.5) * lampPeriod;
            float lampPool = exp(-abs(dzLamp) * 0.72) * exp(-abs(absRX - 0.86) / 0.46) * exp(-tRoad * 0.060) * wetMod;

            float3 roadCol = float3(0.035, 0.015, 0.072);

            float railLine = (1.0 - smoothstep(0.0, wX * 1.8 + 0.018, abs(absRX - 0.96))) * saturate(1.4 - wX * 2.0);
            float beatWave = exp(-abs(hitRoad.z - sweepZ) * 0.55) * (0.30 + 1.15 * pulse);
            float3 railCol = lerp(themeB, themeA, saturate(beatWave * 0.75)) * (0.85 + 0.50 * pulse + 1.10 * beatWave);
            roadCol = lerp(roadCol, railCol, railLine * 0.95);

            float dash = step(0.45, frac(hitRoad.z * 0.42));
            float centerLine = (1.0 - smoothstep(0.0, wX * 1.5 + 0.012, absRX)) * dash;
            float laneLine = (1.0 - smoothstep(0.0, wX * 1.3 + 0.010, abs(absRX - 0.48))) * dash * 0.65;
            roadCol = lerp(roadCol, float3(0.92, 0.55, 0.85), saturate(centerLine + laneLine) * 0.65);

            float shimmer = (0.45 + 0.55 * step(frac((px.y + tw * 6.0) / 3.0), 0.5))
                          * exp(-absRX / 0.28)
                          * exp(-tRoad * 0.080) * wetMod;
            roadCol += lerp(sunBot, sunTop, 0.55) * shimmer * (0.36 + 0.26 * bass);
            roadCol += float3(1.00, 0.76, 0.38) * lampPool * (0.44 + 0.20 * high + 0.22 * pulse);

            float onDeck = smoothstep(0.98, 1.03, absRX);
            if (onDeck > 0.001)
            {
                float3 deckCol = float3(0.062, 0.034, 0.118) + float3(0.025, 0.012, 0.045) * roadNoise;
                float ribZ = exp(-abs(frac(hitRoad.z * 0.667) - 0.5) / max(wX * 2.5 + 0.022, 0.022)) * (1.0 - smoothstep(1.98, 2.08, absRX));
                deckCol += float3(0.10, 0.07, 0.18) * ribZ * 0.45;
                float walkStrip = exp(-abs(absRX - 1.35) / max(wX * 2.0 + 0.03, 0.03));
                deckCol += float3(1.00, 0.78, 0.44) * lampPool * walkStrip * 0.55;
                float outerParapet = (1.0 - smoothstep(0.0, wX * 2.2 + 0.025, abs(absRX - 2.05))) * saturate(1.3 - wX * 2.0);
                deckCol += lerp(themeA, themeB, 0.55) * (0.65 + 0.35 * mid + 0.40 * pulse) * outerParapet;

                float onBlvd = smoothstep(2.03, 2.08, absRX);
                if (onBlvd > 0.001)
                {
                    float3 blvdCol = float3(0.036, 0.018, 0.078) + float3(0.018, 0.010, 0.036) * roadNoise;
                    float blvdDash = (1.0 - smoothstep(0.0, wX * 1.6 + 0.016, abs(absRX - 2.75))) * dash * 0.70;
                    float curbLine = (1.0 - smoothstep(0.0, wX * 2.0 + 0.022, abs(absRX - 3.45))) * saturate(1.2 - wX * 1.8);
                    float blvdGlow = exp(-abs(dzLamp) * 0.65) * exp(-abs(absRX - 2.75) / 0.85) * exp(-tRoad * 0.055) * wetMod;
                    blvdCol = lerp(blvdCol, float3(0.88, 0.52, 0.84), blvdDash * 0.55);
                    blvdCol = lerp(blvdCol, lerp(themeA, themeB, 0.40) * (0.55 + 0.35 * pulse), curbLine * 0.68);
                    blvdCol += lerp(themeB, float3(1.00, 0.72, 0.40), 0.35) * blvdGlow * (0.28 + 0.20 * mid);
                    deckCol = lerp(deckCol, blvdCol, onBlvd);
                }

                roadCol = lerp(roadCol, deckCol, onDeck);
            }

            float roadFog = (1.0 - exp(-0.038 * max(tRoad - 3.5, 0.0))) * 0.78;
            sceneCol = lerp(roadCol, fogCol, roadFog);
            scenePresence = 1.0;
        }
        else if (bldg.w > 0.5)
        {
            float3 p = eye + tBldg * ray;
            float pxDist = (1.23 * ryScale) * tBldg / H;
            float3 wallCol = (bldg.z > 0.5) ? float3(0.075, 0.028, 0.16) : float3(0.048, 0.018, 0.11);

            if (bldg.z > -0.5)
            {
                float2 winPos = (bldg.z > 0.5) ? p.zy : p.xy;
                float colFreq = (bldg.z > 0.5) ? 13.0 : 7.5;
                float3 win = windowGlow(p.y + 0.5, winPos, hitBlock, pxDist, tw, colFreq);
                float specX = saturate((p.y + 0.2) / 3.2);
                float3 specBoost = spectrum(specX);
                float satBoost = 1.0 + 0.45 * length(specBoost);
                float gray = dot(win, float3(0.33, 0.33, 0.33));
                win = lerp(float3(gray, gray, gray), win, satBoost);
                float nearCalm = smoothstep(2.2, 5.8, tBldg);
                wallCol += win * (0.60 + 2.40 * specBoost) * (0.28 + 0.72 * nearCalm);
            }

            float podiumGlow = exp(-abs(p.y - 0.08) / 0.045) * (0.45 + 0.35 * mid);
            float groundContact = 1.0 - smoothstep(0.0, 0.035, p.y);
            wallCol += lerp(themeA, float3(1.00, 0.68, 0.38), 0.45) * podiumGlow * 0.52;
            wallCol *= 1.0 - 0.35 * groundContact;

            float rim = 1.0 - smoothstep(0.0, max(0.025, pxDist * 1.8), edgeOut);
            float bBeat = exp(-abs(p.z - sweepZ) * 0.50) * pulse * (1.0 - saturate(p.y / 1.8));
            wallCol += lerp(float3(0.96, 0.28, 0.68), themeB, 0.45) * (0.35 + 0.75 * mid + 1.10 * bBeat) * rim;

            float bldgFog = 1.0 - exp(-0.095 * max(tBldg - 3.5, 0.0));
            sceneCol = lerp(wallCol, lerp(fogCol, float3(0.32, 0.08, 0.35), saturate(p.y / 3.0)), bldgFog);
            scenePresence = lerp(0.94, 0.45, bldgFog) * bldgVertFade;
        }
        else if (up && px.y > H && slicedDisc < 0.02)
        {
            float3 warmDissolve = lerp(sunHaloCol, shockCol, saturate(shockRing * 0.6 + 0.25));
            sceneCol = lerp(warmDissolve, sceneCol, saturate(atmoAlpha * 0.85 + 0.15));
        }

        [branch]
        if (abs(rx) < 0.88 && px.y > hy - H * 0.20)
        {
            float baseCell = floor(eye.z / lampPeriod) + 1.0;
            float sideSign = (ray.x < 0.0) ? -1.0 : 1.0;
            float3 lampTint = float3(1.00, 0.82, 0.46);
            float lampBright = 0.65 + 0.18 * high;
            float lampBrightOut = 0.55 + 0.16 * high;

            [unroll]
            for (int k = 0; k < 3; ++k)
            {
                float cellId = baseCell + float(k);
                float lz = cellId * lampPeriod;
                float tP = (lz - eye.z) / max(ray.z, 1e-4);
                if (tP > 0.25 && tP < sceneT)
                {
                    float3 hp = eye + tP * ray;
                    float pxW = (1.08 * ryScale) * tP / H;
                    float3 metalCol = float3(0.035, 0.018, 0.065);
                    float pFog = 1.0 - exp(-0.065 * max(tP - 3.0, 0.0));

                    float absHX = abs(hp.x);
                    float trunk = (1.0 - smoothstep(0.0042, 0.0042 + pxW * 0.75, abs(absHX - 1.35))) * step(0.0, hp.y) * step(hp.y, 0.85);
                    float armT = saturate((hp.y - 0.85) / 0.27);
                    float armIn = 1.0 - smoothstep(0.0038, 0.0038 + pxW * 0.75, abs(absHX - (1.35 - 0.13 * armT)));
                    float armOut = 1.0 - smoothstep(0.0038, 0.0038 + pxW * 0.75, abs(absHX - (1.35 + 0.13 * armT)));
                    float arms = max(armIn, armOut) * step(0.85, hp.y) * step(hp.y, 1.12);
                    float poleMask = max(trunk, arms);

                    float isGantry = step(abs(fmod(cellId, 5.0)), 0.5);
                    if (isGantry > 0.5)
                    {
                        float beam = (1.0 - smoothstep(0.008, 0.008 + pxW, abs(hp.y - 1.18))) * step(absHX, 1.35);
                        float gPost = (1.0 - smoothstep(0.011, 0.011 + pxW, abs(absHX - 1.35))) * step(0.0, hp.y) * step(hp.y, 1.36);
                        float frameMask = max(beam, gPost);
                        if (frameMask > 0.01)
                        {
                            sceneCol = lerp(sceneCol, lerp(metalCol, fogCol, pFog), frameMask);
                            scenePresence = max(scenePresence, frameMask * (1.0 - pFog * 0.45) * bldgVertFade);
                        }

                        float signDist = min(min(sdBox(hp.xy - float2(-0.65, 1.23), float2(0.25, 0.13)),
                                                 sdBox(hp.xy - float2( 0.00, 1.23), float2(0.25, 0.13))),
                                                 sdBox(hp.xy - float2( 0.65, 1.23), float2(0.25, 0.13)));
                        float signs = 1.0 - smoothstep(0.0, max(0.01, pxW), signDist);
                        if (signs > 0.01)
                        {
                            float signRim = (1.0 - smoothstep(0.0, max(0.016, pxW * 1.6), abs(signDist))) * step(signDist, 0.015);
                            float glyphs = step(0.35, frac(hp.x * 14.0)) * exp(-abs(hp.y - 1.23) / 0.03) * signs;
                            float3 holoGlass = lerp(float3(0.10, 0.35, 0.55), themeA, 0.45);
                            float3 rimNeon = lerp(float3(0.95, 0.30, 0.70), themeA, 0.40) * (1.0 + 0.35 * pulse);
                            float holoA = saturate(signs * 0.26 + signRim * 0.65 + glyphs * 0.45) * (1.0 - pFog * 0.55);
                            sceneCol = lerp(sceneCol, lerp(holoGlass, rimNeon, saturate(signRim + glyphs)), holoA);
                            scenePresence = max(scenePresence, holoA * bldgVertFade);
                        }
                    }
                    else if (poleMask > 0.01)
                    {
                        sceneCol = lerp(sceneCol, lerp(metalCol, fogCol, pFog), poleMask);
                        scenePresence = max(scenePresence, poleMask * (1.0 - pFog * 0.45) * bldgVertFade);
                    }
                }

                float3 lampGlow = addPointGlow(eye, ray, sceneT, float3(sideSign * 1.22, 1.12, lz), lampTint, 0.020, lampBright)
                                + addPointGlow(eye, ray, sceneT, float3(sideSign * 1.48, 1.12, lz), lampTint, 0.018, lampBrightOut);
                sceneCol += lampGlow;
                scenePresence = max(scenePresence, saturate(max(lampGlow.r, max(lampGlow.g, lampGlow.b)) * 0.85) * bldgVertFade);
            }
        }
    }

    float3 acc = sceneCol;
    float opa = 1.0;

    float lampPhase = frac(eye.z / lampPeriod);
    float lpDist = min(lampPhase, 1.0 - lampPhase) * 6.5;
    float passProx = exp(-(lpDist * lpDist));
    float sweepX = cx + sin(eye.z * 0.45) * H * 7.5;
    float lampSweep = passProx * (0.45 + 0.55 * exp(-abs(px.x - sweepX) / max(H * 4.5, 1.0)));
    float sunBounce = exp(-dxAbs / max(H * 7.0, 1.0)) * (0.35 + 0.40 * bass + 0.35 * pulse);
    float3 bounceLight = float3(1.00, 0.74, 0.42) * lampSweep * 0.20
                       + lerp(float3(1.00, 0.48, 0.52), themeC, 0.40) * sunBounce * 0.14;

    float botHalfW = H * 7.88;
    float topHalfW = H * 6.50;
    float wingSpread = smoothstep(size.x * 0.5 - H * 6.5, size.x * 0.5, dxAbs);
    float deckXNorm = dxAbs / max(H * (up ? 4.0 : 3.5), 1.0);
    float deckTopY = up
        ? (H * 1.03 - H * 0.03 * exp(-(deckXNorm * deckXNorm)) + H * 0.06 * wingSpread)
        : (cH * 0.82 - cH * 0.02 * exp(-(deckXNorm * deckXNorm)) + cH * 0.13 * wingSpread);
    float deckMask = 1.0 - smoothstep(-0.6, 0.7, px.y - deckTopY);
    float seamY = up
        ? (H * 0.56 + H * 0.08 * wingSpread)
        : (cH * 0.63 + cH * 0.07 * wingSpread);

    float hudD = 100.0;
    float hudBotY = up ? H * 0.91 : H * 0.16;
    float hudTopY = up ? H * 1.70 : H * 0.55;
    float hudMidY = 0.5 * (hudTopY + hudBotY);
    float hudLocalH = max(0.5 * (hudTopY - hudBotY), 2.0);
    float tVert = 0.0;
    bool inHudBox = (dxAbs < botHalfW + 20.0) && (px.y > (up ? H * 0.82 : 0.0)) && (px.y < (up ? H * 1.78 : H * 0.65));
    if (inHudBox)
    {
        float xBot = saturate(dxAbs / botHalfW);
        float xTop = saturate(dxAbs / topHalfW);
        float botRise = pow(xBot, 2.1);
        hudTopY = up ? (H * (1.70 - 0.025 * (xTop * xTop))) : (H * (0.55 - 0.012 * (xTop * xTop)));
        hudBotY = up ? (H * (0.91 + 0.14 * botRise)) : (H * (0.16 + 0.08 * botRise));
        tVert = saturate((px.y - (up ? H * 1.02 : H * 0.21)) / max((up ? H * 0.68 : H * 0.34), 1.0));
        float localHalfW = lerp(botHalfW, topHalfW, tVert);
        hudMidY = 0.5 * (hudTopY + hudBotY);
        hudLocalH = max(0.5 * (hudTopY - hudBotY), 2.0);
        float cornerR = min(hudLocalH * 0.42, H * 0.22);
        float2 qTrap = float2((dxAbs - (localHalfW - cornerR)) * 0.86, abs(px.y - hudMidY) - (hudLocalH - cornerR));
        hudD = length(max(qTrap, 0.0)) + min(max(qTrap.x, qTrap.y), 0.0) - cornerR;
    }

    float hoodMask = 0.0;
    if (dxAbs < H * 9.0 && px.y >= deckTopY - 2.0 && px.y < (up ? H * 1.15 : cH * 1.04))
    {
        float hoodX = (dxAbs - H * 4.4) / max(H * 1.4, 1.0);
        float hoodTopY = (up ? H * 1.06 : cH * 0.89) + (up ? H * 0.06 : cH * 0.07) * exp(-(hoodX * hoodX));
        float hoodEdge = 1.0 - smoothstep(H * 7.6, H * 9.0, dxAbs);
        hoodMask = (1.0 - smoothstep(-0.6, 0.7, px.y - hoodTopY)) * smoothstep(deckTopY - 2.0, deckTopY + 1.0, px.y) * hoodEdge;
        if (hoodMask > 0.001)
        {
            float hoodGrad = saturate((px.y - deckTopY) / max(hoodTopY - deckTopY, 1.0));
            float3 hoodCol = lerp(float3(0.22, 0.10, 0.14), float3(0.42, 0.44, 0.52), hoodGrad);
            float sunRefl = exp(-dxAbs / max(H * 2.5, 1.0)) * (0.42 + 0.32 * bass + 0.20 * pulse);
            hoodCol += lerp(sunBot, sunTop, 0.45) * sunRefl * 0.45 + bounceLight * 1.10;
            float hoodRim = exp(-abs(px.y - hoodTopY) / 0.85);
            hoodCol = lerp(hoodCol, float3(0.10, 0.11, 0.16), hoodRim * 0.65);
            blendLayer(acc, opa, hoodCol, hoodMask);
        }
    }

    [branch]
    if (deckMask > 0.001)
    {
        float3 bodyCol;
        if (px.y >= seamY + 1.2)
        {
            float tUp = saturate((px.y - seamY) / max(deckTopY - seamY, 1.0));
            bodyCol = bordeauxNappa(px, tUp) + bounceLight * 0.42;

            float stitchY = seamY + max(cH * 0.08, 2.0);
            float stitchDash = step(0.40, frac(px.x / max(H * 0.16, 2.5)));
            float stitchMask = exp(-abs(px.y - stitchY) / 0.65) * stitchDash;
            bodyCol = lerp(bodyCol, float3(0.88, 0.86, 0.90), stitchMask * 0.85);

            float topMicroEdge = exp(-abs(px.y - deckTopY) / 0.65);
            bodyCol = lerp(bodyCol, float3(0.12, 0.04, 0.06), topMicroEdge * 0.68);
        }
        else if (px.y >= cH * 0.16)
        {
            float tMid = saturate((px.y - cH * 0.16) / max(seamY - cH * 0.16, 1.0));
            float barrel = 0.68 + 0.32 * exp(-dxAbs / max(H * 11.0, 1.0));
            bodyCol = lerp(float3(0.26, 0.28, 0.35), float3(0.48, 0.51, 0.59), tMid) * barrel * (0.99 + 0.01 * vnoise(px * 0.8)) + bounceLight * 0.55;

            if (abs(px.x - (cx + H * 6.40)) < H * 2.2)
            {
                float3 ambCover = hasCover() ? coverBlur(float2(0.5, 0.5), 3.0).rgb : lerp(themeA, themeC, 0.45);
                float washAmt = exp(-abs(px.x - (cx + H * 6.40)) / max(H * 1.2, 1.0)) * saturate(tMid);
                bodyCol = lerp(bodyCol, ambCover * 0.78 + bodyCol * 0.30, washAmt * (0.30 + 0.22 * bass));
            }

            if (!up && dxAbs < botHalfW * 1.02 && px.y < hudBotY + 2.0)
            {
                float dUnder = max(hudBotY - px.y, 0.0);
                float pedShadow = exp(-dUnder / max(cH * 0.09, 1.0)) * (1.0 - smoothstep(botHalfW * 0.90, botHalfW * 1.02, dxAbs));
                bodyCol *= 1.0 - 0.36 * pedShadow;

                float underGlow = exp(-abs(px.y - (hudBotY - 1.5)) / max(cH * 0.10, 1.0)) * (1.0 - smoothstep(botHalfW * 0.86, botHalfW * 0.98, dxAbs));
                float hudU = saturate(dxAbs / botHalfW);
                float3 ugCol = lerp(themeC, themeB, smoothstep(0.0, 0.5, hudU));
                ugCol = lerp(ugCol, themeA, smoothstep(0.5, 1.0, hudU));
                bodyCol += ugCol * underGlow * (0.48 + 0.42 * pulse);
            }

            float ribDist = abs(dxAbs - (H * 8.20 - (seamY - px.y) * 0.25));
            bodyCol *= 1.0 - 0.20 * exp(-ribDist / 0.80);
            bodyCol += float3(0.08, 0.09, 0.12) * exp(-abs(ribDist - 1.2) / 0.70);
        }
        else
        {
            float tLow = saturate(px.y / max(cH * 0.16, 1.0));
            bodyCol = lerp(float3(0.11, 0.12, 0.16), float3(0.18, 0.20, 0.25), tLow) + bounceLight * 0.20;
            float plinthTrim = exp(-abs(px.y - cH * 0.16) / 0.85);
            bodyCol = lerp(bodyCol, lerp(platinumSil, themeA, 0.28), plinthTrim * 0.85);
        }

        float silverBuffer = exp(-abs(px.y - seamY) / 0.85);
        bodyCol = lerp(bodyCol, platinumSil, silverBuffer * 0.85);

        float seamU = saturate(px.x / max(size.x, 1.0));
        float3 seamLedCol = lerp(themeC, themeB, smoothstep(0.0, 0.5, abs(seamU - 0.5) * 2.0));
        seamLedCol = lerp(seamLedCol, themeA, smoothstep(0.5, 1.0, abs(seamU - 0.5) * 2.0));
        float seamLedGlow = exp(-abs(px.y - (seamY - 1.3)) / 1.0) * (0.85 + 0.50 * pulse);
        float seamWash = exp(-max((seamY - 1.3) - px.y, 0.0) / max(cH * 0.10, 1.0)) * step(px.y, seamY - 1.0) * (0.24 + 0.18 * pulse);
        bodyCol += seamLedCol * (seamLedGlow * 0.92 + seamWash);

        blendLayer(acc, opa, bodyCol, deckMask);
    }

    float chinMask = 0.0;
    if (up && dxAbs > H * 1.45 && dxAbs < botHalfW + H * 0.35 && px.y >= deckTopY - H * 0.08 && px.y <= hudBotY + H * 0.06)
    {
        float bolsterMask = smoothstep(deckTopY - H * 0.05, deckTopY + H * 0.02, px.y)
                          * (1.0 - smoothstep(hudBotY - 1.0, hudBotY + 2.0, px.y))
                          * (1.0 - smoothstep(botHalfW * 0.88, botHalfW + H * 0.25, dxAbs));
        if (bolsterMask > 0.001)
        {
            chinMask = bolsterMask;
            float bolT = saturate((px.y - (deckTopY - H * 0.04)) / max(hudBotY - (deckTopY - H * 0.04), 1.0));
            float3 bolCol = lerp(float3(0.24, 0.26, 0.32), float3(0.62, 0.66, 0.74), bolT) + bounceLight * 0.55;
            float bolU = saturate(dxAbs / botHalfW);
            float3 bolLed = lerp(themeC, themeB, smoothstep(0.0, 0.5, bolU));
            bolLed = lerp(bolLed, themeA, smoothstep(0.5, 1.0, bolU));
            float bolGlow = exp(-abs(px.y - (hudBotY - 1.5)) / 1.4) * (0.45 + 0.35 * pulse);
            blendLayer(acc, opa, bolCol + bolLed * bolGlow, bolsterMask * 0.92);
        }
    }

    float steerAng = 0.055 * sin(tw * 0.55) + 0.020 * sin(tw * 1.35);
    float suspY = cH * 0.018 * pulse;
    float2 wheelPivot = float2(cx, up ? (H * 0.79 + suspY) : (cH * 0.44 + suspY));
    float wS = up ? (H * 1.54) : (cH * 0.92);
    float hudSolidMask = 0.0;

    [branch]
    if (inHudBox && dxAbs < botHalfW + 6.0 && px.y > hudBotY - 6.0 && px.y < hudTopY + 6.0)
    {
        float cradleThick = lerp(up ? 3.2 : 1.8, up ? 1.5 : 1.0, tVert);
        float hudShellMask = 1.0 - smoothstep(-0.5, 0.8, hudD - cradleThick);
        float hudGlassMask = 1.0 - smoothstep(-0.5, 0.8, hudD);
        hudSolidMask = hudShellMask;

        if (hudShellMask > 0.001)
        {
            float shellGrad = saturate((px.y - hudBotY) / max(hudTopY - hudBotY, 1.0));
            float3 shellCol = lerp(float3(0.46, 0.49, 0.57), float3(0.78, 0.81, 0.88), shellGrad) + bounceLight * 0.65;
            float outerMicro = exp(-abs(hudD - cradleThick) / 0.65);
            shellCol = lerp(shellCol, float3(0.10, 0.12, 0.17), outerMicro * 0.88);
            blendLayer(acc, opa, shellCol, hudShellMask);
        }

        if (hudGlassMask > 0.001)
        {
            float glassSheen = exp(-max(hudTopY - px.y, 0.0) / max(hudLocalH * 0.35, 1.0)) * 0.045
                             + lampSweep * 0.07 * smoothstep(-H * 2.0, H * 2.0, (px.x - cx) * 0.2 + (px.y - hudMidY));
            blendLayer(acc, opa, float3(0.016, 0.020, 0.035) + float3(0.68, 0.82, 0.96) * glassSheen, hudGlassMask * 0.94);

            float hudU = saturate(dxAbs / botHalfW);
            float3 hudRimCol = lerp(themeC, themeB, smoothstep(0.0, 0.5, hudU));
            hudRimCol = lerp(hudRimCol, themeA, smoothstep(0.5, 1.0, hudU));
            float innerPerim = exp(-abs(hudD + 0.4) / 0.85) * (0.88 + 0.45 * pulse);
            blendLayer(acc, opa, hudRimCol, innerPerim * hudGlassMask);

            if (dxAbs < wS * 1.15)
            {
                float colNeck = 1.0 - smoothstep(0.0, 0.8, sdRoundBox(px - (wheelPivot + float2(0.0, wS * 0.04)), float2(wS * 0.22, wS * 0.13), wS * 0.045));
                blendLayer(acc, opa, float3(0.055, 0.065, 0.095), colNeck * hudGlassMask * 0.85);
                float wheelAO = exp(-max(sdBox(px - wheelPivot, float2(wS * 0.94, wS * 0.36)), 0.0) / max(H * 0.18, 1.5)) * 0.55;
                blendLayer(acc, opa, float3(0.008, 0.010, 0.018), wheelAO * hudGlassMask);
            }

            if (dxAbs < H * 1.55)
            {
                float2 navC = float2(cx, hudTopY - hudLocalH * (up ? 0.20 : 0.36));
                float navW = H * (up ? 1.38 : 0.98);
                float navH = hudLocalH * (up ? 0.145 : 0.24);
                float2 qN = abs(px - navC);
                float hexNavD = max(qN.y - navH, qN.x * 0.45 + qN.y * 0.88 - navW * 0.48);
                float hexIn = 1.0 - smoothstep(0.0, 0.8, hexNavD);
                float hexRim = exp(-abs(hexNavD) / 0.80);
                float3 navCol = lerp(themeA, float3(0.75, 0.95, 1.00), 0.45);
                blendLayer(acc, opa, navCol * (0.78 + 0.35 * level), hexRim * hudGlassMask * 0.88);

                if (hexIn > 0.05)
                {
                    float ny = saturate((px.y - (navC.y - navH)) / max(navH * 2.0, 1.0));
                    float laneX = (px.x - navC.x) / max(navW * (1.0 - ny * 0.55), 1.0) - steerAng * 1.4 * ny;
                    float laneLines = exp(-abs(abs(laneX) - 0.32) * 16.0) + exp(-abs(laneX) * 20.0) * 0.5;
                    float tickPhase = exp(-abs(frac(ny * 3.0 - tw * 1.2) - 0.5) * 8.0) * step(abs(laneX), 0.32);
                    blendLayer(acc, opa, navCol, saturate(laneLines + tickPhase * 0.5) * hexIn * hudGlassMask * 0.65);
                }
            }

            if (dxAbs > H * (up ? 1.72 : 1.32) && dxAbs < H * (up ? 3.25 : 2.85))
            {
                float dialOff = up ? 2.52 : 2.08;
                float dialRise = pow(saturate(dialOff / 7.88), 2.1);
                float dialTopX = saturate(dialOff / 6.50);
                float dialTopY = up ? (H * (1.70 - 0.025 * (dialTopX * dialTopX))) : (H * (0.55 - 0.012 * (dialTopX * dialTopX)));
                float dialBotY = up ? (H * (0.91 + 0.14 * dialRise)) : (H * (0.16 + 0.08 * dialRise));
                float dialMidY = 0.5 * (dialTopY + dialBotY);
                float dialLocalH = max(0.5 * (dialTopY - dialBotY), 2.0);

                float2 dCenter = float2(cx + sign(px.x - cx) * H * dialOff, dialMidY);
                float dialR = dialLocalH * 0.66;
                float2 dp = px - dCenter;
                float dR = length(dp);
                if (dR < dialR + 3.0)
                {
                    float dialBg = 1.0 - smoothstep(dialR - 0.7, dialR + 0.7, dR);
                    blendLayer(acc, opa, float3(0.025, 0.032, 0.054), dialBg * hudGlassMask * 0.90);

                    float outerRing = exp(-abs(dR - dialR) / 0.85);
                    float innerArc = exp(-abs(dR - dialR * 0.48) / 0.75);
                    float hubRing = exp(-abs(dR - dialR * 0.26) / 0.75);
                    float xSpokeD = min(abs(dp.x - dp.y), abs(dp.x + dp.y)) * 0.7071;
                    float xSpoke = (1.0 - smoothstep(max(dialR * 0.05, 0.6), max(dialR * 0.09, 1.0), xSpokeD)) * step(dialR * 0.26, dR) * step(dR, dialR * 0.94);
                    float scaleTick = exp(-abs(dR - dialR * 0.84) / 0.7) * step(0.45, sin(atan2(dp.y, dp.x) * 16.0));

                    blendLayer(acc, opa, lerp(platinumSil, themeA, 0.32), outerRing * hudGlassMask * 0.90);
                    blendLayer(acc, opa, float3(0.32, 0.38, 0.48), xSpoke * hudGlassMask * 0.72);
                    blendLayer(acc, opa, float3(0.55, 0.62, 0.74), saturate(hubRing + scaleTick * 0.55 + innerArc * 0.38) * hudGlassMask * 0.75);

                    if (px.x < cx)
                    {
                        float2 gRot = rot2(dp, -steerAng * 2.8);
                        float gyroBar = exp(-abs(gRot.y) / 0.85) * step(abs(gRot.x), dialR * 0.72);
                        float2 gDotPos = float2(-steerAng * 3.8, (bass - 0.35) * 0.45) * dialR;
                        float gDot = exp(-length(dp - gDotPos) / max(dialR * 0.16, 0.9));
                        blendLayer(acc, opa, themeA * 0.90, gyroBar * hudGlassMask * 0.85);
                        blendLayer(acc, opa, lerp(themeA, float3(1.0, 0.98, 1.0), 0.45) * (1.0 + 0.4 * pulse), gDot * hudGlassMask);
                    }
                    else
                    {
                        float needleAng = -2.2 + 2.8 * (0.35 + 0.45 * level + 0.20 * pulse);
                        float2 nDir = float2(cos(needleAng), sin(needleAng));
                        float nDist = abs(dp.x * nDir.y - dp.y * nDir.x);
                        float needle = exp(-nDist / 0.80) * step(0.0, dot(dp, nDir)) * step(dR, dialR * 0.82);
                        float boostArc = exp(-abs(dR - dialR * 0.64) / 0.85) * step(0.0, dp.y + dialR * 0.2);
                        blendLayer(acc, opa, themeC * (0.75 + 0.45 * pulse), boostArc * hudGlassMask * 0.78);
                        blendLayer(acc, opa, lerp(themeC, float3(1.0, 0.96, 1.0), 0.5) * (1.0 + 0.4 * pulse), needle * hudGlassMask);
                    }
                }
            }

            if (px.x < cx - H * 3.10)
            {
                float wLeft = cx - H * 6.36;
                float wRight = cx - H * 3.16;
                float wU = (px.x - wLeft) / max(wRight - wLeft, 1.0);
                if (wU > 0.0 && wU < 1.0)
                {
                    float wCenterY = hudMidY + (up ? hudLocalH * 0.08 : 0.0);
                    float wAmp = hudLocalH * (up ? 0.42 : 0.54) * (0.55 + 0.45 * level);
                    float w1Raw = 0.25 * wave(frac(wU - 0.015)) + 0.50 * wave(wU) + 0.25 * wave(frac(wU + 0.015));
                    float w2Raw = 0.25 * wave(frac(wU + 0.235)) + 0.50 * wave(frac(wU + 0.25)) + 0.25 * wave(frac(wU + 0.265));
                    float d1 = (w1Raw - 0.5) * 1.4;
                    float d2 = (w2Raw - 0.5) * 1.4;
                    float wY1 = wCenterY + (d1 / (1.0 + abs(d1))) * wAmp;
                    float wY2 = wCenterY + (d2 / (1.0 + abs(d2))) * (wAmp * 0.68);
                    float trace1 = exp(-abs(px.y - wY1) / 1.05);
                    float trace2 = exp(-abs(px.y - wY2) / 0.95);
                    float baseLine = exp(-abs(px.y - wCenterY) / 0.7) * 0.26;
                    blendLayer(acc, opa, float3(0.22, 0.28, 0.38), baseLine * hudGlassMask);
                    blendLayer(acc, opa, themeB * (0.85 + 0.30 * level), trace2 * hudGlassMask * 0.75);
                    blendLayer(acc, opa, lerp(float3(0.84, 0.97, 1.00), themeA, 0.32) * (0.96 + 0.35 * pulse), trace1 * hudGlassMask * 0.94);

                    if (up)
                    {
                        float wRefBase = hudBotY + hudLocalH * 0.25;
                        float wRefY1 = wRefBase - (wY1 - wRefBase) * 0.38;
                        float refFade = exp(-max(wRefBase - px.y, 0.0) / max(hudLocalH * 0.24, 1.5)) * step(hudBotY + 1.0, px.y) * step(px.y, wRefBase);
                        float refTrace = exp(-abs(px.y - wRefY1) / 1.15) * refFade;
                        float microTick = exp(-abs(px.y - (hudBotY + 2.6)) / 0.7) * step(0.60, frac(wU * 24.0)) * 0.35;
                        blendLayer(acc, opa, lerp(themeA, float3(0.75, 0.92, 1.00), 0.25), refTrace * hudGlassMask * 0.24);
                        blendLayer(acc, opa, float3(0.45, 0.55, 0.68), microTick * hudGlassMask);
                    }
                }
            }

            if (px.x > cx + H * 3.10)
            {
                float sLeft = cx + H * 3.16;
                float sRight = cx + H * 5.60;
                float sU = (px.x - sLeft) / max(sRight - sLeft, 1.0);
                if (sU > 0.0 && sU < 1.0)
                {
                    float barCount = 36.0;
                    float barCell = sU * barCount;
                    float barIdx = floor(barCell);
                    float barF = barCell - barIdx;
                    float barGap = step(0.18, barF) * step(barF, 0.82);
                    float specVal = spectrum(saturate((barIdx + 0.5) / barCount));
                    float barBot = up ? (hudBotY + hudLocalH * 0.24) : max(hudBotY + 2.5, 0.0);
                    float barMaxH = max((hudTopY - 3.5) - barBot, 3.0);
                    float barTop = barBot + barMaxH * (0.08 + 0.90 * specVal);
                    float barMask = barGap * step(barBot, px.y) * step(px.y, barTop) * hudGlassMask;
                    float peakCap = barGap * exp(-abs(px.y - barTop) / 0.85) * hudGlassMask;

                    float3 barCol = lerp(themeC, themeB, smoothstep(0.0, 0.5, sU));
                    barCol = lerp(barCol, themeA, smoothstep(0.5, 1.0, sU));
                    blendLayer(acc, opa, barCol * (0.96 + 0.55 * pulse), barMask * 0.94);
                    blendLayer(acc, opa, float3(0.96, 0.98, 1.00), peakCap * 0.94);

                    if (up)
                    {
                        float barBaseLine = exp(-abs(px.y - (barBot - 0.4)) / 0.65) * 0.32;
                        blendLayer(acc, opa, float3(0.35, 0.42, 0.55), barBaseLine * hudGlassMask);

                        float reflLen = max((barTop - barBot) * 0.40, 1.5);
                        float reflFade = saturate(1.0 - (barBot - px.y) / reflLen);
                        float reflMask = barGap * step(px.y, barBot - 0.8) * step(hudBotY + 1.2, px.y) * (reflFade * reflFade) * hudGlassMask;
                        blendLayer(acc, opa, barCol * (0.58 + 0.30 * pulse), reflMask * 0.52);
                    }
                }

                if (px.x > cx + H * 5.65)
                {
                    float tipRise = pow(saturate(6.40 / 7.88), 2.1);
                    float tipTopX = saturate(6.40 / 6.50);
                    float tipTopY = up ? (H * (1.70 - 0.025 * (tipTopX * tipTopX))) : (H * (0.55 - 0.012 * (tipTopX * tipTopX)));
                    float tipBotY = up ? (H * (0.91 + 0.14 * tipRise)) : (H * (0.16 + 0.08 * tipRise));
                    float tipMidY = 0.5 * (tipTopY + tipBotY);
                    float tipLocalH = max(0.5 * (tipTopY - tipBotY), 2.0);

                    float2 artCenter = float2(cx + H * 6.40, tipMidY);
                    float artHalf = tipLocalH * 0.66;
                    float artBoxD = sdRoundBox(px - artCenter, float2(artHalf, artHalf), max(artHalf * 0.16, 1.0));
                    float artMask = (1.0 - smoothstep(0.0, 0.8, artBoxD)) * hudGlassMask;
                    float artRim = exp(-abs(artBoxD) / 0.85) * hudGlassMask;
                    if (artMask > 0.01)
                    {
                        if (hasCover())
                        {
                            float2 artUV = saturate(float2((px.x - (artCenter.x - artHalf)) / max(artHalf * 2.0, 1.0),
                                                           1.0 - (px.y - (artCenter.y - artHalf)) / max(artHalf * 2.0, 1.0)));
                            float3 artCol = cover(artUV).rgb;
                            float glassHi = smoothstep(0.15, 0.85, artUV.x + artUV.y) * 0.06;
                            blendLayer(acc, opa, artCol + glassHi, artMask);
                        }
                        else
                        {
                            float2 dp = px - artCenter;
                            float dr = length(dp);
                            float2 dSpin = rot2(dp, -tw * 1.6);
                            float angleStreak = 0.5 + 0.5 * sin(atan2(dSpin.y, dSpin.x) * 2.0);
                            float groove = 0.78 + 0.22 * sin(dr * 2.2);
                            float3 discBg = float3(0.030, 0.028, 0.048);
                            float vinylMask = 1.0 - smoothstep(artHalf * 0.86 - 0.7, artHalf * 0.86 + 0.7, dr);
                            float3 vinylCol = lerp(float3(0.12, 0.11, 0.16), float3(0.28, 0.27, 0.34), angleStreak * 0.55) * groove;
                            float vinylRim = exp(-abs(dr - artHalf * 0.85) / 0.75);
                            float labelMask = 1.0 - smoothstep(artHalf * 0.40 - 0.7, artHalf * 0.40 + 0.7, dr);
                            float3 labelCol = lerp(float3(0.36, 0.08, 0.13), themeA, saturate((dp.y + artHalf * 0.40) / max(artHalf * 0.80, 1.0))) * (1.0 + 0.45 * pulse);
                            float spindle = 1.0 - smoothstep(artHalf * 0.11 - 0.5, artHalf * 0.11 + 0.5, dr);

                            float3 discCol = lerp(discBg, vinylCol, vinylMask);
                            discCol = lerp(discCol, platinumSil, vinylRim * 0.75);
                            discCol = lerp(discCol, labelCol, labelMask);
                            discCol = lerp(discCol, float3(0.95, 0.96, 0.98), spindle);
                            blendLayer(acc, opa, discCol, artMask);
                        }
                    }
                    blendLayer(acc, opa, lerp(platinumSil, themeA, 0.35) * (0.90 + 0.30 * pulse), artRim * 0.90);
                }
            }
        }
    }

    float wheelMask = 0.0;
    [branch]
    if (dxAbs < (up ? H * 1.78 : H * 1.45) && px.y < (up ? H * 1.56 : cH * 1.08))
    {
        float2 wRel = rot2(px - wheelPivot, steerAng);
        float absWX = abs(wRel.x);

        float2 padP = float2(absWX - wS * 0.62, wRel.y - wS * 0.025);
        float padD = sdRoundBox(padP, float2(wS * 0.068, wS * 0.115), wS * 0.022);
        float padMask = 1.0 - smoothstep(0.0, 0.9, padD);
        if (padMask > 0.001)
        {
            float3 padCol = lerp(float3(0.11, 0.12, 0.16), float3(0.24, 0.26, 0.33), saturate((padP.y + wS * 0.11) / max(wS * 0.22, 1.0))) + bounceLight * 0.35;
            float padEdge = exp(-abs(padD) / 0.75);
            padCol = lerp(padCol, float3(0.55, 0.60, 0.68), padEdge * 0.65);

            float2 symP = padP - float2(0.0, wS * 0.048);
            float minusMark = 1.0 - smoothstep(0.0, 0.7, sdBox(symP, float2(wS * 0.022, wS * 0.005)));
            float plusVert = 1.0 - smoothstep(0.0, 0.7, sdBox(symP, float2(wS * 0.005, wS * 0.022)));
            float symMask = (wRel.x < 0.0) ? minusMark : max(minusMark, plusVert);
            float3 symCol = (wRel.x < 0.0) ? themeA : themeC;
            padCol = lerp(padCol, symCol * (0.90 + 0.40 * pulse), symMask * 0.90);

            blendLayer(acc, opa, padCol, padMask);
        }

        float sqHalfY = up ? (wS * 0.36) : (wS * 0.33);
        float rRim = wS * 0.064;
        float sqBox = sdRoundBox(wRel, float2(wS * 0.94, sqHalfY), wS * 0.15);
        float ringBase = abs(sqBox) - rRim;
        float inTopGap = (1.0 - step(wRel.y, sqHalfY * 0.50)) * step(absWX, wS * 0.24);
        float endCapD = length(float2(absWX - wS * 0.24, wRel.y - sqHalfY)) - rRim;
        float baseRimD = (inTopGap > 0.5) ? endCapD : min(ringBase, endCapD);

        float thumbD = length(float2(absWX - wS * 0.81, wRel.y - sqHalfY * 0.44)) - wS * 0.062;
        float kThumb = max(wS * 0.035, 0.5);
        float hThumb = saturate(0.5 + 0.5 * (thumbD - baseRimD) / kThumb);
        float rimD = lerp(thumbD, baseRimD, hThumb) - kThumb * hThumb * (1.0 - hThumb);

        float2 hubOff = float2(0.0, wS * 0.015);
        float rectHubD = sdRoundBox(wRel - hubOff, float2(wS * 0.285, wS * 0.155), wS * 0.085);
        float sideSpokeD = sdRoundBox(float2(absWX - wS * 0.56, wRel.y - wS * 0.012), float2(wS * 0.32, wS * 0.072), wS * 0.018);
        float strutX = absWX - (wS * 0.115 + (wRel.y + wS * 0.22) * 0.10);
        float lowerStrutD = sdBox(float2(strutX, wRel.y + wS * 0.22), float2(wS * 0.040, wS * 0.125));
        float frameD = min(min(rectHubD, sideSpokeD), lowerStrutD);

        float fullWheelD = min(rimD, frameD);
        wheelMask = 1.0 - smoothstep(-0.5, 0.8, fullWheelD);
        float rimMask = 1.0 - smoothstep(-0.5, 0.8, rimD);
        float frameMask = 1.0 - smoothstep(-0.5, 0.8, frameD);

        if (wheelMask > 0.001)
        {
            float outerEdge = exp(-abs(fullWheelD) / 0.85);
            float tubeT = saturate(-rimD / max(rRim, 0.8));
            float cylZ = sqrt(saturate(2.0 * tubeT - tubeT * tubeT));

            float sideGripZone = smoothstep(wS * 0.72, wS * 0.86, absWX) * (1.0 - smoothstep(sqHalfY * 0.56, sqHalfY * 0.78, abs(wRel.y)));
            float3 tiRim = lerp(float3(0.42, 0.45, 0.52), float3(0.84, 0.87, 0.92), saturate((wRel.y + sqHalfY) / (sqHalfY * 2.0)))
                         * (0.76 + 0.34 * cylZ) + bounceLight * 0.72;
            float3 bordeauxGrip = bordeauxNappa(px, saturate((wRel.y + sqHalfY * 0.75) / (sqHalfY * 1.5)))
                                * (0.74 + 0.36 * cylZ) + bounceLight * 0.38;
            float3 rimCol = lerp(tiRim, bordeauxGrip, sideGripZone);

            float gripStitch = exp(-abs(absWX - (wS * 0.94 - rRim * 0.52)) / 0.65)
                             * step(0.45, frac(wRel.y / max(wS * 0.045, 2.0))) * sideGripZone;
            rimCol = lerp(rimCol, float3(0.88, 0.84, 0.86), gripStitch * 0.78);
            float collarRing = exp(-abs(absWX - wS * 0.25) / 0.85) * step(sqHalfY * 0.65, wRel.y);
            rimCol = lerp(rimCol, platinumSil * 1.15, collarRing * 0.85);

            blendLayer(acc, opa, rimCol, rimMask);

            float3 spokeCol = lerp(float3(0.28, 0.30, 0.36), float3(0.58, 0.62, 0.69), saturate((wRel.y + wS * 0.16) / (wS * 0.32))) + bounceLight * 0.62;
            blendLayer(acc, opa, spokeCol, frameMask);

            float podD = sdRoundBox(float2(absWX - wS * 0.56, wRel.y - wS * 0.012), float2(wS * 0.145, wS * 0.042), wS * 0.014);
            float podMask = (1.0 - smoothstep(0.0, 0.7, podD)) * frameMask;
            if (podMask > 0.001)
            {
                float3 podCol = float3(0.08, 0.09, 0.13);
                float roller = (1.0 - smoothstep(0.0, 0.6, sdBox(float2(absWX - wS * 0.50, wRel.y - wS * 0.012), float2(wS * 0.032, wS * 0.020))))
                             * (0.65 + 0.35 * sin(wRel.x * 2.5));
                podCol = lerp(podCol, platinumSil * 0.95, roller);

                float turnChev = exp(-abs(abs(wRel.y - wS * 0.012) - max(wS * 0.66 - absWX, 0.0) * 0.9) / 0.65)
                               * step(wS * 0.63, absWX) * step(absWX, wS * 0.67);
                podCol = lerp(podCol, themeA * (0.9 + 0.3 * level), turnChev * 0.90);
                blendLayer(acc, opa, podCol, podMask);
            }

            float yGroove = exp(-abs(abs(wRel.y - wS * 0.012) - max(absWX - wS * 0.70, 0.0) * 0.55) / 0.75) * step(wS * 0.70, absWX) * step(absWX, wS * 0.85);
            blendLayer(acc, opa, themeA * (0.70 + 0.40 * level), yGroove * frameMask * 0.78);

            float strutBevel = exp(-abs(strutX) / 0.75) * step(wRel.y, -wS * 0.12) * step(-wS * 0.33, wRel.y);
            blendLayer(acc, opa, platinumSil * 0.75, strutBevel * frameMask * 0.45);

            float hubMask = 1.0 - smoothstep(-0.5, 0.8, rectHubD);
            if (hubMask > 0.001)
            {
                float rectInnerMask = 1.0 - smoothstep(-0.5, 0.8, rectHubD + wS * 0.028);
                float3 hubFrameCol = lerp(float3(0.34, 0.37, 0.44), float3(0.62, 0.66, 0.74), saturate((wRel.y + wS * 0.15) / (wS * 0.30))) + bounceLight * 0.45;
                float twill = 0.5 + 0.5 * sin((wRel.x + wRel.y) * 2.4) * sin((wRel.x - wRel.y) * 2.4);
                float3 carbonCol = lerp(float3(0.11, 0.12, 0.16), float3(0.21, 0.23, 0.28), twill) + bounceLight * 0.25;
                blendLayer(acc, opa, lerp(hubFrameCol, carbonCol, rectInnerMask), hubMask);

                float hubBevel = exp(-abs(rectHubD) / 0.80);
                blendLayer(acc, opa, platinumSil * 0.88, hubBevel * hubMask * 0.82);

                float2 sp = wRel - float2(0.0, up ? (wS * 0.026) : (wS * 0.004));
                float badgeD = sdRoundBox(sp, float2(wS * 0.068, wS * 0.052), wS * 0.026);
                float badgeMask = (1.0 - smoothstep(0.0, 0.7, badgeD)) * hubMask;
                if (badgeMask > 0.001)
                {
                    float3 badgeBg = lerp(float3(0.06, 0.07, 0.10), float3(0.13, 0.15, 0.20), saturate(sp.y / max(wS * 0.10, 0.5) + 0.5));
                    float badgeRim = exp(-abs(badgeD) / 0.70);
                    badgeBg = lerp(badgeBg, platinumSil * 0.95, badgeRim * 0.78);

                    float rStem = sdSegment(sp, float2(-wS * 0.028, -wS * 0.030), float2(-wS * 0.020,  wS * 0.030));
                    float rTop  = sdSegment(sp, float2(-wS * 0.020,  wS * 0.030), float2( wS * 0.020,  wS * 0.030));
                    float rWing = sdSegment(sp, float2( wS * 0.020,  wS * 0.030), float2( wS * 0.030,  wS * 0.013));
                    float rLoop = sdSegment(sp, float2( wS * 0.030,  wS * 0.013), float2(-wS * 0.022, -wS * 0.002));
                    float rLeg  = sdSegment(sp, float2(-wS * 0.004, -wS * 0.002), float2( wS * 0.032, -wS * 0.030));
                    float rDist = min(min(rStem, rTop), min(min(rWing, rLoop), rLeg)) - wS * 0.0075;
                    float rMask = 1.0 - smoothstep(-0.35, 0.55, rDist);
                    float3 chromeR = lerp(float3(0.74, 0.80, 0.90), float3(1.00, 1.00, 1.00), saturate(sp.y / max(wS * 0.06, 0.5) + 0.5))
                                   + themeA * (0.12 + 0.15 * pulse);
                    blendLayer(acc, opa, lerp(badgeBg, chromeR, rMask), badgeMask);
                }

                float2 btnP = float2(absWX - wS * 0.220, wRel.y + wS * 0.110);
                float btnD = length(btnP);
                float btnR = wS * 0.046;
                if (btnD < btnR + 2.0)
                {
                    float btnRing = 1.0 - smoothstep(btnR - 0.6, btnR + 0.6, btnD);
                    float btnCore = 1.0 - smoothstep(btnR * 0.72 - 0.6, btnR * 0.72 + 0.6, btnD);
                    float startRing = exp(-abs(btnD - btnR * 0.46) / 0.65);
                    float3 startCol = lerp(float3(0.10, 0.12, 0.16), lerp(themeA, float3(0.78, 0.96, 1.00), 0.45) * (0.95 + 0.35 * level), startRing);
                    blendLayer(acc, opa, platinumSil, btnRing);
                    blendLayer(acc, opa, startCol, btnCore);
                }
            }

            blendLayer(acc, opa, float3(0.08, 0.09, 0.13), outerEdge * 0.82);
        }
        wheelMask = max(wheelMask, padMask);
    }

    float mirD = 100.0;
    float mirSolidMask = 0.0;
    [branch]
    if (abs(dxAbs - H * 9.68) < H * 1.40 && px.y < (up ? H * 1.15 : cH * 0.92))
    {
        float2 mirCenter = float2(H * 9.68, up ? (H * 0.82) : (cH * 0.56));
        float2 mirHalf = float2(H * 1.15, cH * 0.24);
        mirD = sdRoundBox(float2(dxAbs, px.y) - mirCenter, mirHalf, cH * 0.06);
        float mirMask = (1.0 - smoothstep(0.0, 0.9, mirD)) * (up ? 1.0 : deckMask);
        float mirRim = exp(-abs(mirD) / 0.9) * (up ? 1.0 : deckMask);
        mirSolidMask = mirMask;

        if (mirMask > 0.01)
        {
            float mirHorizY = mirCenter.y - mirHalf.y * 0.08;
            float mirGrad = saturate((px.y - (mirCenter.y - mirHalf.y)) / max(mirHalf.y * 2.0, 1.0));
            float3 mirFeed = lerp(float3(0.025, 0.022, 0.048), float3(0.065, 0.032, 0.115), 1.0 - abs(mirGrad - 0.45) * 2.0);
            float mirHoriz = exp(-abs(px.y - mirHorizY) / 0.85);

            float passX = (mirCenter.x - mirHalf.x * 0.72) + lampPhase * (mirHalf.x * 1.56);
            float passY = mirCenter.y + mirHalf.y * (0.14 - 0.10 * lampPhase);
            float dLampMir = length(float2((dxAbs - passX) * 0.55, px.y - passY));
            float mirLamp = exp(-dLampMir / max(H * 0.14, 1.4)) * sin(lampPhase * 3.14159);

            blendLayer(acc, opa, mirFeed, mirMask);
            blendLayer(acc, opa, lerp(themeA, float3(0.65, 0.75, 0.90), 0.35) * 0.45, mirHoriz * mirMask * 0.55);
            blendLayer(acc, opa, float3(1.00, 0.80, 0.42) * (0.90 + 0.25 * high), mirLamp * mirMask * 0.90);
        }
        blendLayer(acc, opa, lerp(platinumSil, themeA, 0.35), mirRim * 0.90);
    }

    float spkX = min(H * 13.2, size.x * 0.5 - H * 2.2);
    [branch]
    if (dxAbs > spkX - H * 1.4 && px.y < cH * 1.02)
    {
        float2 spkP = float2(dxAbs - spkX, px.y - cH * 0.44);
        float spkR = cH * 0.27;
        float spkD = length(spkP);
        if (spkD < spkR + 4.0)
        {
            float outerRing = 1.0 - smoothstep(spkR - 0.8, spkR + 0.8, spkD);
            float bordeauxRing = 1.0 - smoothstep(spkR * 0.86 - 0.7, spkR * 0.86 + 0.7, spkD);
            float coneR = spkR * (0.56 + 0.12 * bass + 0.08 * pulse);
            float grilleMask = 1.0 - smoothstep(spkR * 0.72 - 0.7, spkR * 0.72 + 0.7, spkD);
            float perf = 0.88 + 0.12 * sin(px.x * 2.2) * sin(px.y * 2.2);
            float coneDome = 1.0 - smoothstep(coneR * 0.45 - 0.7, coneR * 0.45 + 0.7, spkD);
            float spkHalo = exp(-abs(spkD - spkR * 0.88) / 1.0);

            blendLayer(acc, opa, platinumSil + bounceLight * 0.5, outerRing * deckMask);
            blendLayer(acc, opa, float3(0.55, 0.09, 0.14), bordeauxRing * deckMask);
            blendLayer(acc, opa, float3(0.08, 0.09, 0.13) * perf, grilleMask * deckMask);
            blendLayer(acc, opa, platinumSil * (0.85 + 0.35 * bass), coneDome * deckMask);
            blendLayer(acc, opa, themeA * (0.75 + 0.65 * bass + 0.40 * pulse), spkHalo * deckMask * 0.85);
        }

        float2 twP = float2(dxAbs - (spkX + H * 0.95), px.y - cH * 0.55);
        float twR = cH * 0.12;
        float twD = length(twP);
        if (twD < twR + 3.0)
        {
            float twMask = 1.0 - smoothstep(twR - 0.7, twR + 0.7, twD);
            float twBordeaux = 1.0 - smoothstep(twR * 0.76 - 0.6, twR * 0.76 + 0.6, twD);
            float twCore = 1.0 - smoothstep(twR * 0.52 - 0.6, twR * 0.52 + 0.6, twD);
            float twGlow = exp(-abs(twD - twR * 0.78) / 0.85);
            blendLayer(acc, opa, platinumSil, twMask * deckMask);
            blendLayer(acc, opa, float3(0.55, 0.09, 0.14), twBordeaux * deckMask);
            blendLayer(acc, opa, float3(0.10, 0.12, 0.17), twCore * deckMask);
            blendLayer(acc, opa, themeC * (0.65 + 0.85 * high), twGlow * deckMask * 0.85);
        }

        if (dxAbs > spkX + H * 1.2)
        {
            float doorLed = exp(-abs(px.y - cH * 0.34) / 0.95) * deckMask;
            float doorT = saturate((dxAbs - (spkX + H * 1.2)) / max(size.x * 0.5 - (spkX + H * 1.2), 1.0));
            blendLayer(acc, opa, lerp(themeC, themeA, doorT) * (0.80 + 0.45 * level + 0.45 * pulse), doorLed * 0.88);
        }
    }

    float4 outColor;
    if (up)
    {
        float edgeFade = 1.0 - smoothstep(top - 0.30 * room, top, px.y);
        float scanWave = 0.5 + 0.5 * sin(px.y * 1.55 - tw * 6.0);
        float holoMod = lerp(1.0, 0.86 + 0.14 * scanWave, smoothstep(H + room * 0.14, H + room * 0.66, px.y));

        float inBarMask = smoothstep(H + 0.6, H - 0.6, px.y);
        float cockpitSolidMask = saturate(max(deckMask, max(hoodMask, max(chinMask, max(hudSolidMask, max(wheelMask, mirSolidMask))))));
        float solidBase = saturate(max(inBarMask, cockpitSolidMask));

        float headAlpha = saturate(max(atmoAlpha, scenePresence)) * holoMod * edgeFade;

        float shadowA = 0.0;
        if (px.y > H - 0.5 && solidBase < 0.999)
        {
            float dHudOut = max(hudD - 2.0, 0.0);
            float dMirOut = max(mirD, 0.0);
            float dAbove = max(px.y - deckTopY, 0.0);
            float dProtrude = min(min(dHudOut, dMirOut), dAbove);
            shadowA = exp(-dProtrude / max(3.6 * s, 1.5)) * 0.32 * (1.0 - solidBase) * smoothstep(H - 0.5, H + 3.0 * s, px.y);
            if (shadowA > headAlpha)
            {
                acc = lerp(acc, float3(0.04, 0.05, 0.08), saturate((shadowA - headAlpha) * 2.2));
            }
        }

        float finalAlpha = saturate(max(solidBase, max(shadowA, headAlpha)));
        acc += (hash1(px + frac(tw * 7.13) * 91.7) - 0.5) * 0.008 * saturate(finalAlpha * 4.0);
        outColor = paint(saturate(acc), finalAlpha);
    }
    else
    {
        outColor = paint(saturate(acc) / max(opa, 1e-3), saturate(opa));
    }
    return outColor;
}
