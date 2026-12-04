//! name: Christmas Snow Village
//! kind: visualizer
//! description: Làng tuyết có cây thông giáng sinh. Nặng đồ họa.
//K-Kein

static const float kSkyAlpha = 0.08;
static const float kObjAlpha = 0.85;

float hash12(float2 p)
{
    float3 p3 = frac(float3(p.x, p.y, p.x) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return frac((p3.x + p3.y) * p3.z);
}


float cov(float d, float s)
{
    return saturate(0.5 - d * s);
}


float covSoft(float d, float s)
{
    return saturate(0.5 - d * s * 0.6);
}

float band(float d, float w, float s)
{
    return saturate((w - abs(d)) * s + 0.5);
}

float sdBox(float2 p, float2 hb)
{
    float2 d = abs(p) - hb;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float sdSeg(float2 p, float2 a, float2 b)
{
    float2 pa = p - a;
    float2 ba = b - a;
    float h = saturate(dot(pa, ba) / dot(ba, ba));
    return length(pa - ba * h);
}

float overAlpha(float a, float3 l)
{
    return a + (1.0 - a) * saturate(max(l.r, max(l.g, l.b)));
}


float blink(float ph, float bandX)
{
    float spec = smoothstep(0.03, 0.5, spectrum(saturate(bandX)));
    float chase = 0.5 + 0.5 * sin(time * (3.0 + 3.0 * frac(ph * 7.0)) + ph * 6.2832);
    float hit = beat * step(0.5, frac(ph * 3.0));
    float idle = (1.0 - playing) * 0.35 * chase;
    return saturate(0.12 + spec * (0.35 + 0.65 * chase) * 0.95 + hit * 0.9 + idle);
}

float3 lampColor(float k)
{
    float m = fmod(k, 5.0);
    float3 c = float3(1.00, 0.18, 0.12);
    c = lerp(c, float3(1.00, 0.78, 0.30), step(0.5, m));
    c = lerp(c, float3(0.20, 0.90, 0.40), step(1.5, m));
    c = lerp(c, float3(0.35, 0.60, 1.00), step(2.5, m));
    c = lerp(c, float3(1.00, 0.95, 0.85), step(3.5, m));
    return c;
}


float4 comp(float4 acc, float4 o)
{
    return float4(acc.rgb * (1.0 - o.a) + o.rgb, acc.a * (1.0 - o.a) + o.a);
}

void layerOver(inout float3 pm, inout float al, float4 o, float ka)
{
    pm = pm * (1.0 - o.a) + o.rgb * ka;
    al = al * (1.0 - o.a) + o.a * ka;
}


float4 over4(float4 base, float3 c, float k)
{
    return float4(base.rgb * (1.0 - k) + c * k, base.a * (1.0 - k) + k);
}

float3 snowBall(float2 v)
{
    float t = saturate(0.62 + 0.38 * dot(v, float2(-0.5, 0.7)) - 0.15 * saturate(-v.y));
    return lerp(float3(0.40, 0.52, 0.80), float3(0.93, 0.97, 1.00), t);
}

float starField(float2 p, float cell, float density, float radius, float seed)
{
    float2 q = p / cell;
    float2 id = floor(q);
    float2 f = frac(q);
    float h = hash12(id + seed);
    float2 pos = float2(hash12(id + seed + 11.7), hash12(id + seed + 23.1)) * 0.7 + 0.15;
    float2 dv = (f - pos) * cell;
    float core = exp(-dot(dv, dv) / (radius * radius));
    float on = step(1.0 - density, h);
    float tw = 0.82 + 0.18 * sin(time * (0.5 + 1.0 * h) + h * 61.0);
    return on * core * tw * (0.45 + 0.55 * hash12(id + seed + 5.3));
}


float3 aurora(float2 q)
{
    float v = q.y / 40.0;
    float c1 = 0.62 + 0.09 * sin(q.x * 0.012 + time * 0.12) + 0.05 * sin(q.x * 0.031 - time * 0.19);
    float d1 = (v - c1) / 0.14;
    float r1 = 0.62 + 0.38 * sin(q.x * 0.45 + 2.5 * sin(q.x * 0.043 + time * 0.3));
    float c2 = 0.42 + 0.06 * sin(q.x * 0.017 - time * 0.10 + 2.0);
    float d2 = (v - c2) / 0.12;
    float r2 = 0.62 + 0.38 * sin(q.x * 0.37 - 2.0 * sin(q.x * 0.051 - time * 0.25));
    float3 g = lerp(float3(0.10, 0.95, 0.55), float3(0.15, 0.55, 1.00), smoothstep(0.50, 0.85, v));
    g += float3(0.55, 0.25, 0.95) * (smoothstep(0.78, 1.0, v) * 0.5);
    return g * (exp(-d1 * d1) * r1 * 0.19) + float3(0.15, 0.50, 1.00) * (exp(-d2 * d2) * r2 * 0.10);
}


float forestCover(float2 q, float s)
{
    float id = floor(q.x / 13.0);
    float h = hash12(float2(id, 77.0));
    float xl = q.x - (id + 0.5) * 13.0 - (hash12(float2(id, 79.0)) - 0.5) * 3.0;
    float ht = lerp(8.0, 14.0, h);
    float t = (q.y - 3.0) / ht;
    float hw = (1.0 - t) * lerp(3.0, 4.6, h) * (1.0 - 0.2 * frac(t * 2.5));
    return saturate((hw - abs(xl)) * s + 0.5) * saturate((q.y - 3.0) * s + 0.5) * saturate((ht + 3.0 - q.y) * s + 0.5);
}


float4 drawTree(float2 p, float seed, float s, out float3 em)
{
    float sc = lerp(0.82, 1.18, hash12(float2(seed, 3.0)));
    float ht = 19.0 * sc;
    float t = saturate(p.y / ht);
    float hw = lerp(7.5, 0.6, t) * sc * (1.0 - 0.28 * frac(p.y / ht * 3.0));
    float inside = saturate((hw - abs(p.x)) * s + 0.5) * saturate(p.y * s + 0.5) * saturate((ht - p.y) * s + 0.5);
    float edge = 1.0 - saturate((hw - abs(p.x)) * 0.8);
    float3 leaf = lerp(float3(0.025, 0.21, 0.11), float3(0.72, 0.86, 0.96), edge * 0.5);
    leaf *= 0.85 + 0.25 * saturate(0.5 - p.x / (hw + 0.5) * 0.5);

    float4 o = float4(0.0, 0.0, 0.0, 0.0);
    o = over4(o, float3(0.28, 0.16, 0.08), cov(sdBox(p - float2(0.0, 1.2 * sc), float2(1.3, 1.4 * sc)), s));
    o = over4(o, leaf, inside);

   
    float sp = frac((p.y - p.x * 0.55) / 5.5);
    float tin = saturate((0.55 - abs(sp - 0.5) * 5.5) * s + 0.5) * inside * step(2.2, p.y) * step(p.y, ht - 1.6);
    o = over4(o, float3(0.95, 0.78, 0.30) * (0.65 + 0.45 * level), tin * 0.85);

  
    float2 sp2 = p - float2(0.0, ht + 1.4);
    o = over4(o, float3(1.0, 0.86, 0.45), cov(length(sp2) - 1.3, s));
    float pulse = 0.5 + 0.9 * beat;
    float spikes = exp(-abs(sp2.x) * 1.6 - abs(sp2.y) * 0.5) + exp(-abs(sp2.y) * 1.6 - abs(sp2.x) * 0.5);
    em = float3(1.0, 0.85, 0.45) * ((exp(-dot(sp2, sp2) / 4.0) * 0.6 + spikes * 0.35) * pulse);

    float cell = 2.8;
    float2 gid = floor(p / cell);
    float2 gc = (gid + 0.5) * cell;
    float hb = hash12(gid + seed * 7.0);
    float tc = saturate(gc.y / ht);
    float hwc = lerp(7.5, 0.6, tc) * sc * (1.0 - 0.28 * frac(gc.y / ht * 3.0));
    float ok = step(0.36, hb) * step(abs(gc.x), hwc - 1.2) * step(2.6, gc.y) * step(gc.y, ht - 2.0);
    float2 jit = float2(hash12(gid + 11.0), hash12(gid + 23.0)) - 0.5;
    float2 dv = p - (gc + jit * 1.0);
    float bandX = lerp(0.04, 0.62, tc) + 0.08 * hash12(gid + 31.0);
    float ph = hash12(gid + seed * 3.0 + 71.0);
    float lamp = blink(ph, bandX);
    float3 bc = lampColor(floor(hash12(gid + 41.0) * 5.0));
    float dd = length(dv);
    em += bc * ((covSoft(dd - 0.9, s) + exp(-dd * dd / 1.8) * 0.55) * lamp * ok);
    return o;
}


float4 drawSnowman(float2 p, float seed, float s, out float3 em)
{
    p = p / 0.9;
    s = s * 0.9;
    float h1 = hash12(float2(seed, 5.0));
    float ph = h1 * 6.2832;
    float b = beat;
    float hop = 4.0 * b * (1.0 - b);
    float yoff = hop * 2.6 * lerp(0.75, 1.0, h1);
    float sy = 1.0 - 0.12 * b + 0.12 * hop;
    float lean = sin(time * 5.0 + ph) * 0.05 * level;
    float2 q = float2(p.x - lean * p.y, (p.y - yoff) / sy);
    float4 o = float4(0.0, 0.0, 0.0, 0.0);

    float armUp = 2.2 * b;
    float swL = sin(time * 6.0 + ph) * 1.6 * level + armUp;
    float swR = sin(time * 6.0 + ph + 3.1416) * 1.6 * level + armUp;
    float3 wood = float3(0.30, 0.18, 0.10);
    o = over4(o, wood, covSoft(sdSeg(q, float2(-3.2, 12.6), float2(-7.6, 14.6 + swL)) - 0.7, s));
    o = over4(o, wood, covSoft(sdSeg(q, float2(3.2, 12.6), float2(7.6, 14.6 + swR)) - 0.7, s));

    float2 v1 = (q - float2(0.0, 4.8)) / 4.8;
    float2 v2 = (q - float2(0.0, 12.2)) / 3.6;
    float2 v3 = (q - float2(0.0, 17.6)) / 2.7;
    o = over4(o, snowBall(v1), cov((length(v1) - 1.0) * 4.8, s));
    o = over4(o, snowBall(v2), cov((length(v2) - 1.0) * 3.6, s));
    o = over4(o, snowBall(v3), cov((length(v3) - 1.0) * 2.7, s));

    float3 red = float3(0.86, 0.12, 0.14);
    o = over4(o, red, cov(sdBox(q - float2(0.0, 15.4), float2(2.9, 0.75)), s));
    o = over4(o, red * 0.8, cov(sdBox(q - float2(2.3, 13.6), float2(0.7, 1.6)), s));

    float lift = 0.7 * hop;
    float3 black = float3(0.07, 0.06, 0.09);
    o = over4(o, black, cov(sdBox(q - float2(0.0, 20.2 + lift), float2(3.1, 0.45)), s));
    o = over4(o, black, cov(sdBox(q - float2(0.0, 21.9 + lift), float2(1.9, 1.3)), s));
    o = over4(o, black, covSoft(length(q - float2(-0.95, 18.2)) - 0.7, s));
    o = over4(o, black, covSoft(length(q - float2(0.95, 18.2)) - 0.7, s));
    o = over4(o, float3(1.0, 0.5, 0.1), covSoft(sdSeg(q, float2(1.5, 17.3), float2(3.8, 17.0)) - 0.55, s));
    o = over4(o, black, covSoft(length(q - float2(0.2, 13.4)) - 0.55, s));
    o = over4(o, black, covSoft(length(q - float2(0.2, 11.6)) - 0.55, s));
    em = float3(0.0, 0.0, 0.0);
    return o;
}


float puff(float2 q, float k, float seed)
{
    float a = frac(time * 0.28 + k * 0.25 + seed * 0.37);
    float2 c = float2(7.0 + a * 6.0 + sin(time * 0.9 + k * 2.0 + seed) * 1.2 * a, 18.6 + a * 13.0);
    float r = (1.1 + 2.6 * a) * (0.85 + 0.35 * level + 0.35 * beat);
    float2 d = q - c;
    return exp(-dot(d, d) / (r * r)) * (1.0 - a) * smoothstep(0.0, 0.15, a);
}


float4 drawHouse(float2 p, float seed, float s, out float3 em)
{
    float hh = hash12(float2(seed, 13.0));
    float sc = lerp(0.88, 1.08, hash12(float2(seed, 9.0)));
    float2 q = p / sc;
    float ss = s * sc;
    float4 o = float4(0.0, 0.0, 0.0, 0.0);

    float sm = puff(q, 0.0, seed) + puff(q, 1.0, seed) + puff(q, 2.0, seed) + puff(q, 3.0, seed);
    o = over4(o, float3(0.62, 0.68, 0.82), saturate(sm * (0.5 + 0.5 * level)) * 0.65);

    float3 wall = float3(0.24, 0.10, 0.10);
    wall = lerp(wall, float3(0.12, 0.17, 0.34), step(0.25, hh));
    wall = lerp(wall, float3(0.10, 0.26, 0.19), step(0.50, hh));
    wall = lerp(wall, float3(0.40, 0.28, 0.10), step(0.75, hh));
    o = over4(o, wall, cov(sdBox(q - float2(0.0, 5.0), float2(11.5, 5.0)), ss));

    float hwR = 14.0 * (1.0 - (q.y - 9.5) / 6.5);
    float roof = saturate((hwR - abs(q.x)) * ss + 0.5) * saturate((q.y - 9.5) * ss + 0.5) * saturate((16.0 - q.y) * ss + 0.5);
    float3 roofCol = lerp(float3(0.30, 0.38, 0.62), float3(0.90, 0.95, 1.00), saturate((q.y - 9.5) / 1.8));
    o = over4(o, roofCol, roof);
    float3 brick = lerp(float3(0.36, 0.14, 0.10), float3(0.88, 0.93, 1.00), smoothstep(16.6, 17.4, q.y));
    o = over4(o, brick, cov(sdBox(q - float2(7.0, 14.0), float2(1.7, 4.0)), ss));
    o = over4(o, float3(0.14, 0.05, 0.04), cov(sdBox(q - float2(0.0, 3.0), float2(1.8, 3.0)), ss));
 
    float2 wr = q - float2(0.0, 4.4);
    o = over4(o, float3(0.05, 0.35, 0.14), covSoft(abs(length(wr) - 0.85) - 0.35, ss));

    float lampA = 0.30 + 0.80 * smoothstep(0.02, 0.50, spectrum(0.20 + 0.20 * hh)) + 0.25 * beat;
    float lampB = 0.30 + 0.80 * smoothstep(0.02, 0.50, spectrum(0.40 + 0.20 * hh)) + 0.25 * beat;
    float2 wa = q - float2(-7.0, 6.2);
    float2 wb = q - float2(7.0, 6.2);
    float winA = cov(sdBox(wa, float2(2.2, 1.9)), ss) * (1.0 - 0.6 * saturate(band(wa.x, 0.28, ss) + band(wa.y, 0.28, ss)));
    float winB = cov(sdBox(wb, float2(2.2, 1.9)), ss) * (1.0 - 0.6 * saturate(band(wb.x, 0.28, ss) + band(wb.y, 0.28, ss)));
    float attic = cov(length(q - float2(0.0, 12.6)) - 1.3, ss);
    float3 warm = float3(1.0, 0.78, 0.36);
    em = warm * (winA * lampA + winB * lampB + attic * lampB * 0.9);
    em += warm * ((exp(-dot(wa, wa) / 9.0) * lampA + exp(-dot(wb, wb) / 9.0) * lampB) * 0.14);
    em += float3(1.0, 0.90, 0.60) * (exp(-dot(wr, wr) / 1.0) * 0.35 * (0.6 + 0.4 * level));

    float ax = abs(q.x);
    float side = step(0.0, q.x);
    float ic = min(floor(ax / 3.2), 3.0);
    float xc = (ic + 0.5) * 3.2;
    float2 dr = float2(ax - xc, q.y - (9.5 + 6.5 * (1.0 - xc / 14.0) + 0.6));
    float ddr = length(dr);
    float phr = hash12(float2(ic + side * 4.0, seed + 3.0));
    em += lampColor(ic + side * 2.0 + hh * 5.0) * ((covSoft(ddr - 0.7, ss) + exp(-ddr * ddr / 1.5) * 0.55) * blink(phr, 0.15 + 0.5 * phr));

    float ec = min(max(floor((q.x + 10.5) / 3.0), 0.0), 6.0);
    float2 de = float2(q.x - ((ec + 0.5) * 3.0 - 10.5), q.y - 9.0);
    float dde = length(de);
    float phe = hash12(float2(ec + 11.0, seed + 5.0));
    em += lampColor(ec + 2.0 + hh * 3.0) * ((covSoft(dde - 0.7, ss) + exp(-dde * dde / 1.5) * 0.5) * blink(phe, 0.1 + 0.55 * phe));
    return o;
}

float candyCover(float2 p, float cx, float h, float s)
{
    float dShaft = sdBox(p - float2(cx, h * 0.5), float2(0.8, h * 0.5));
    float dHook = max(abs(length(p - float2(cx + 2.0, h)) - 2.0) - 0.8, h - p.y);
    return cov(min(dShaft, dHook), s);
}

float3 candyColor(float2 p)
{
    float st = step(0.5, frac((p.y + p.x * 0.8) / 2.6));
    return lerp(float3(0.95, 0.95, 0.98), float3(0.86, 0.08, 0.12), st);
}

float4 drawGifts(float2 p, float seed, float s, out float3 em)
{
    float b = beat;
    float hop = 4.0 * b * (1.0 - b);
    float yA = 1.6 * hop * lerp(0.6, 1.0, hash12(float2(seed, 21.0)));
    float yB = 2.2 * hop * lerp(0.6, 1.0, hash12(float2(seed, 23.0)));
    float yC = yA + 1.4 * hop * lerp(0.6, 1.0, hash12(float2(seed, 25.0)));
    float4 o = float4(0.0, 0.0, 0.0, 0.0);

    o = over4(o, candyColor(p), candyCover(p, 12.0, 10.5, s));
    o = over4(o, candyColor(p), candyCover(p, 17.5, 7.5, s));

    float2 pb = p - float2(-1.8, 2.6 + yB);
    float3 colB = lerp(float3(0.05, 0.38, 0.16), float3(0.85, 0.10, 0.12), saturate(band(pb.x, 0.6, s) + band(pb.y, 0.6, s)));
    o = over4(o, colB, cov(sdBox(pb, float2(3.2, 2.6)), s));

    float2 pa = p - float2(-10.0, 3.4 + yA);
    float3 colA = lerp(float3(0.80, 0.07, 0.10), float3(1.00, 0.80, 0.30), saturate(band(pa.x, 0.6, s) + band(pa.y, 0.6, s)));
    o = over4(o, colA, cov(sdBox(pa, float2(4.4, 3.4)), s));

    float2 pc = p - float2(-10.3, 8.8 + yC);
    float3 colC = lerp(float3(0.12, 0.30, 0.80), float3(0.95, 0.95, 1.00), saturate(band(pc.x, 0.6, s) + band(pc.y, 0.6, s)));
    o = over4(o, colC, cov(sdBox(pc, float2(2.9, 2.0)), s));
    o = over4(o, float3(0.95, 0.95, 1.00), cov(length(pc - float2(0.0, 2.4)) - 1.0, s));
    em = float3(0.0, 0.0, 0.0);
    return o;
}

float4 reindeer(float2 r, float s)
{
    float4 o = float4(0.0, 0.0, 0.0, 0.0);
    float3 fur = float3(0.45, 0.26, 0.13);
    float3 horn = float3(0.65, 0.50, 0.32);
    o = over4(o, fur, cov(sdBox(r, float2(1.5, 0.7)) - 0.7, s));
    o = over4(o, fur, covSoft(sdSeg(r, float2(1.8, 0.6), float2(2.8, 1.6)) - 0.6, s));
    o = over4(o, fur, cov(length(r - float2(3.3, 1.9)) - 0.9, s));
    o = over4(o, horn, covSoft(sdSeg(r, float2(3.0, 2.6), float2(2.6, 4.0)) - 0.45, s));
    o = over4(o, horn, covSoft(sdSeg(r, float2(3.2, 2.6), float2(4.0, 3.9)) - 0.45, s));
    return o;
}

float4 drawSanta(float2 q, float wide, float s, out float3 em)
{
    float period = 50.0;
    float f = frac(time / period + 0.12);
    float pf = f / (16.0 / period);
    float act = step(pf, 1.0);
    float xs = lerp(-45.0, wide + 20.0, saturate(pf));
    float ys = 30.0 + 1.3 * sin(time * 1.1);
    float2 rp = q - float2(xs, ys);
    float4 o = float4(0.0, 0.0, 0.0, 0.0);

    float4 r0 = reindeer(rp - float2(12.0, 0.4 + 0.8 * sin(time * 5.0)), s);
    float4 r1 = reindeer(rp - float2(21.0, 0.4 + 0.8 * sin(time * 5.0 + 1.7)), s);
    float4 r2 = reindeer(rp - float2(30.0, 0.4 + 0.8 * sin(time * 5.0 + 3.4)), s);
    o = over4(o, r0.rgb / max(r0.a, 0.001), r0.a);
    o = over4(o, r1.rgb / max(r1.a, 0.001), r1.a);
    o = over4(o, r2.rgb / max(r2.a, 0.001), r2.a);

    float3 gold = float3(1.0, 0.80, 0.30);
    float3 redc = float3(0.88, 0.08, 0.10);
    o = over4(o, gold, covSoft(sdSeg(rp, float2(-4.2, -2.1), float2(5.0, -2.1)) - 0.5, s));
    o = over4(o, redc * (0.8 + 0.2 * saturate(rp.y + 0.5)), cov(sdBox(rp, float2(3.6, 1.0)) - 0.7, s));
    o = over4(o, redc, cov(length(rp - float2(4.6, 1.2)) - 1.1, s));
    o = over4(o, float3(0.45, 0.28, 0.12), cov(length(rp - float2(-3.2, 2.0)) - 1.6, s));
    o = over4(o, redc, cov(length(rp - float2(-0.8, 2.3)) - 1.7, s));
    o = over4(o, float3(0.95, 0.75, 0.65), cov(length(rp - float2(0.7, 2.8)) - 0.8, s));
    o = over4(o, float3(0.97, 0.97, 1.00), cov(length(rp - float2(0.5, 1.9)) - 1.0, s));
    o = over4(o, redc, cov(length(rp - float2(-0.5, 4.2)) - 1.1, s));
    o = over4(o, float3(0.97, 0.97, 1.00), cov(length(rp - float2(-0.5, 5.3)) - 0.6, s));
    o *= act;

    float2 nose = rp - float2(34.5, 2.3 + 0.8 * sin(time * 5.0 + 3.4));
    em = float3(1.0, 0.15, 0.10) * ((cov(length(nose) - 0.8, s) + exp(-dot(nose, nose) / 4.0) * 0.5) * (0.5 + 1.0 * beat) * act);

    float behindD = -(rp.x + 5.0);
    float trail = step(0.0, behindD) * exp(-max(behindD, 0.0) / 24.0);
    float lane = exp(-(rp.y - 0.6) * (rp.y - 0.6) / (3.0 + 0.05 * max(behindD, 0.0)));
    float2 tc = q / 3.2;
    float2 tid = floor(tc);
    float th = hash12(tid + 55.0);
    float2 tpos = float2(hash12(tid + 57.0), hash12(tid + 59.0)) * 0.6 + 0.2;
    float td = length((frac(tc) - tpos) * 3.2);
    float sparkle = covSoft(td - 0.7, s) * step(0.5, th) * (0.65 + 0.35 * sin(time * 3.0 + th * 40.0));
    float3 sparkCol = lerp(float3(1.0, 0.82, 0.40), float3(0.80, 0.92, 1.00), step(0.7, frac(th * 9.7)));
    em += sparkCol * (sparkle * trail * lane * act * 0.9);
    return o;
}

float3 garland(float2 q, float wide, float s, out float wire)
{
    float arcW = 96.0;
    float up = frac(q.x / arcW);
    float yw = 39.4 - 3.8 * 4.0 * up * (1.0 - up);
    wire = cov(abs(q.y - yw) - 0.35, s);

    float ci = floor(q.x / 6.0);
    float xb = (ci + 0.5) * 6.0;
    float ub = frac(xb / arcW);
    float yb = 39.4 - 3.8 * 4.0 * ub * (1.0 - ub) - 1.2;
    float2 dv = float2(q.x - xb, q.y - yb);
    float dd = length(dv);
    float lamp = blink(hash12(float2(ci, 301.0)), abs(xb / wide - 0.5) * 2.0);
    float k = fmod(ci, 5.0);
    float3 bc = float3(1.00, 0.18, 0.12);
    bc = lerp(bc, float3(1.00, 0.78, 0.30), step(0.5, k));
    bc = lerp(bc, float3(0.20, 0.90, 0.40), step(1.5, k));
    bc = lerp(bc, float3(0.35, 0.60, 1.00), step(2.5, k));
    bc = lerp(bc, float3(1.00, 0.95, 0.85), step(3.5, k));
    return bc * ((covSoft(dd - 1.0, s) + exp(-dd * dd / 3.0) * 0.45) * lamp);
}

float4 icicles(float2 q, float s, out float3 em)
{
    float id = floor(q.x / 7.0);
    float h1 = hash12(float2(id, 91.0));
    float cx = (id + 0.5) * 7.0 + (hash12(float2(id, 93.0)) - 0.5) * 2.0;
    float len = lerp(2.2, 4.8, h1);
    float yd = 40.0 - q.y;
    float hw = 0.95 * (1.0 - yd / len);
    float on = step(0.45, hash12(float2(id, 95.0)));
    float k = saturate((hw - abs(q.x - cx)) * s + 0.5) * saturate(yd * s + 0.5) * saturate((len - yd) * s + 0.5) * on * 0.75;
    float dx = q.x - cx;
    em = float3(0.80, 0.92, 1.00) * (exp(-(dx * dx + (yd - len) * (yd - len)) / 1.6) * on * (0.10 + 0.8 * beat * h1));
    return float4(float3(0.72, 0.88, 1.00) * k, k);
}

float flakeLayer(float2 q, float cs, float speed, float wind, float rad, float seed, float s)
{
    float2 p = float2(q.x - time * wind, q.y + time * speed);
    float2 id = floor(p / cs);
    float h1 = hash12(id + seed);
    float h2 = hash12(id + seed + 7.0);
    float h3 = hash12(id + seed + 13.0);
    float2 c = (id + float2(0.25 + 0.5 * h1, 0.25 + 0.5 * h2)) * cs;
    c.x += sin(time * 0.9 + h3 * 6.2832) * 0.9;
    return covSoft(length(p - c) - rad, s) * step(0.55, h3);
}

float pickKind(float c, float rw)
{
    float v = floor(c / 6.0);
    float l = c - v * 6.0;
    float hv = hash12(float2(v, 37.0 + rw * 19.0));
    float hc = hash12(float2(c, 53.0 + rw * 19.0));
    float k = 4.0;
    if (rw < 0.5)
    {
        if (l > 0.5 && l < 1.5) k = 1.0;
        else if (l > 2.5 && l < 3.5) k = 1.0;
        else if (l > 1.5 && l < 2.5) k = (hc < 0.45) ? 0.0 : ((hc < 0.75) ? 2.0 : 3.0);
        else if (l > 3.5 && l < 4.5) k = (hc < 0.5) ? 1.0 : ((hc < 0.75) ? 3.0 : 2.0);
        if (hv < 0.15) k = 4.0;
    }
    else
    {
        if (l > 0.5 && l < 1.5) k = 1.0;
        else if (l > 2.5 && l < 3.5) k = 1.0;
        else if (l > 3.5 && l < 4.5) k = (hc < 0.5) ? 1.0 : 4.0;
        if (hv < 0.25) k = 4.0;
    }
    return k;
}

float4 drawCell(float2 p, float kd, float seed, float s, out float3 em)
{
    float4 o = float4(0.0, 0.0, 0.0, 0.0);
    em = float3(0.0, 0.0, 0.0);
    if (kd < 0.5)
    {
        o = drawTree(p, seed, s, em);
    }
    else if (kd < 1.5)
    {
        o = drawHouse(p, seed, s, em);
    }
    else if (kd < 2.5)
    {
        o = drawSnowman(p, seed, s, em);
    }
    else if (kd < 3.5)
    {
        o = drawGifts(p, seed, s, em);
    }
    else
    {
        float3 e1;
        float3 e2;
        float4 o1 = drawTree(p - float2(-7.0, 0.0), seed, s, e1);
        float4 o2 = drawTree(p - float2(7.5, 0.0), seed + 5.0, s, e2);
        o = comp(o1, o2);
        em = e1 * (1.0 - o2.a) + e2;
    }
    return o;
}

float4 main(float2 uv : TEXCOORD) : COLOR
{
    float s = size.y / 40.0;
    float wide = size.x / s;
    float2 q = float2(uv.x * wide, (1.0 - uv.y) * 40.0);

    float3 sky = lerp(float3(0.020, 0.060, 0.160), float3(0.000, 0.008, 0.040), smoothstep(0.0, 1.0, q.y / 40.0));
    float3 pm = sky * kSkyAlpha;
    float al = kSkyAlpha;

    float3 sk = aurora(q) + float3(0.80, 0.90, 1.00) * (starField(q, 8.0, 0.12, 0.7, 1.0) * smoothstep(14.0, 24.0, q.y));
    pm += sk;
    al = overAlpha(al, sk);

    float fr = forestCover(q, s);
    pm = lerp(pm, float3(0.03, 0.10, 0.13) * 0.5, fr);
    al = lerp(al, 0.5, fr);

    float cwB = 26.0;
    float ciB = floor(q.x / cwB);
    float4 accB = float4(0.0, 0.0, 0.0, 0.0);
    float3 emB = float3(0.0, 0.0, 0.0);
    [unroll]
    for (int kb = -1; kb <= 1; kb++)
    {
        float c = ciB + (float)kb;
        float cxb = (c + 0.5) * cwB + (hash12(float2(c, 61.0)) - 0.5) * 6.0;
        float presB = lerp(0.35, 1.0, smoothstep(0.06, 0.14, abs(cxb / wide - 0.5)));
        float3 eb;
        float4 ob = drawCell((q - float2(cxb, 6.2)) / 0.7, pickKind(c, 1.0), c + 57.0, s * 0.7, eb);
        accB = comp(accB, ob * presB);
        emB += eb * presB;
    }
    accB.rgb *= float3(0.62, 0.74, 1.0);
    layerOver(pm, al, accB, 0.7);

    float ghB = 7.7 + 0.9 * sin(q.x * 0.021 + 2.0) + 0.5 * sin(q.x * 0.083 + 1.0);
    float hcv = saturate((ghB - q.y) * s + 0.5);
    float3 hillCol = lerp(float3(0.40, 0.50, 0.78), float3(0.16, 0.22, 0.45), saturate((ghB - q.y) / 4.0));
    pm = pm * (1.0 - hcv) + hillCol * (hcv * 0.6);
    al = al * (1.0 - hcv) + hcv * 0.6;

    float cwF = 30.0;
    float ciF = floor(q.x / cwF);
    float4 accM = float4(0.0, 0.0, 0.0, 0.0);
    float3 emM = float3(0.0, 0.0, 0.0);
    [unroll]
    for (int km = 0; km <= 1; km++)
    {
        float bd = ciF + (float)km;
        float treesBoth = step(pickKind(bd - 1.0, 0.0), 0.5) * step(pickKind(bd, 0.0), 0.5);
        float hm = hash12(float2(bd, 71.0));
        float cxm = bd * cwF + (hm - 0.5) * 3.0;
        float onM = step(0.25, hm) * (1.0 - treesBoth) * step(0.11, abs(cxm / wide - 0.5));
        float3 em2;
        float4 om = drawTree((q - float2(cxm, 3.6)) / 0.62, bd + 131.0, s * 0.62, em2);
        accM = comp(accM, om * onM);
        emM += em2 * onM;
    }
    accM.rgb *= float3(0.86, 0.92, 1.0);
    layerOver(pm, al, accM, 0.8);

    float4 accF = float4(0.0, 0.0, 0.0, 0.0);
    float3 emF = float3(0.0, 0.0, 0.0);
    [unroll]
    for (int kf = -1; kf <= 1; kf++)
    {
        float c = ciF + (float)kf;
        float cxf = (c + 0.5) * cwF + (hash12(float2(c, 17.0)) - 0.5) * 6.0;
        float presF = step(0.11, abs(cxf / wide - 0.5));
        float3 ef;
        float4 of = drawCell(q - float2(cxf, 3.6), pickKind(c, 0.0), c, s, ef);
        accF = comp(accF, of * presF);
        emF += ef * presF;
    }
    layerOver(pm, al, accF, kObjAlpha);

    emM *= (1.0 - accF.a);
    emB *= (1.0 - hcv) * (1.0 - accM.a) * (1.0 - accF.a) * 0.75;
    float3 emObj = emF + emM + emB;

    float3 emSan;
    float4 san = drawSanta(q, wide, s, emSan);
    pm = pm * (1.0 - san.a) + san.rgb * 0.92;
    al = al * (1.0 - san.a) + san.a * 0.92;

    float gh = 4.6 + 0.7 * sin(q.x * 0.047 + 1.0) + 0.4 * sin(q.x * 0.13);
    float gcv = saturate((gh - q.y) * s + 0.5);
    float3 snowCol = lerp(float3(0.88, 0.94, 1.00), float3(0.34, 0.46, 0.78), saturate((gh - q.y) / 3.0));
    pm = pm * (1.0 - gcv) + snowCol * (gcv * 0.88);
    al = al * (1.0 - gcv) + gcv * 0.88;

    float3 emAll = emObj + emSan;
    pm += emAll;
    al = overAlpha(al, emAll);

    float wire;
    float3 gl = garland(q, wide, s, wire);
    float wk = wire * 0.6;
    pm = pm * (1.0 - wk) + float3(0.04, 0.12, 0.08) * wk;
    al = al * (1.0 - wk) + wk;
    pm += gl;
    al = overAlpha(al, gl);

    float3 emI;
    float4 ic = icicles(q, s, emI);
    pm = pm * (1.0 - ic.a) + ic.rgb;
    al = al * (1.0 - ic.a) + ic.a;
    pm += emI;
    al = overAlpha(al, emI);

    float f1 = flakeLayer(q, 18.0, 3.5, 1.2, 0.8, 127.0, s) * 0.4;
    float f2 = flakeLayer(q, 13.0, 6.5, 2.0, 0.85, 113.0, s) * 0.6;
    float f3 = flakeLayer(q, 10.0, 10.0, 3.0, 1.0, 101.0, s) * 0.85;
    float fa = 1.0 - (1.0 - f1) * (1.0 - f2) * (1.0 - f3);
    pm = pm * (1.0 - fa) + float3(0.93, 0.97, 1.00) * fa;
    al = al * (1.0 - fa) + fa;

    al = saturate(al);
    float3 col = saturate(pm / max(al, 0.001));
    return paint(col, al);
}
