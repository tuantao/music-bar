//! name: Blue Comet City 2.0
//! kind: progress
//! description: Sao chổi xanh dương đuôi rộng bay qua bầu trời đêm thành phố cao tầng, trăng ẩn hiện, đèn cửa sổ bật tắt theo giây, nền trong suốt

// Độ đậm của từng lớp: 0 là trong suốt, 1 là đặc. Skin không đổi được thứ tự lớp vẽ,
// nên để icon taskbar không bị mờ, nền trời gần như trong suốt và nhà cũng mờ bớt.
// Nếu icon vẫn còn bị mờ chỗ có nhà, hãy hạ hai số kFarAlpha và kNearAlpha.
static const float kSkyAlpha = 0.08;
static const float kFarAlpha = 0.45;
static const float kNearAlpha = 0.65;

// Ghi chú: đã kiểm tra cú pháp bằng trình biên dịch DXC (shader model 6, đầu vào giả lập), chưa thử trong MusicBar thật.
// Nếu MusicBar báo lỗi, hãy dán nguyên dòng lỗi lại để sửa.

// Hàm băm không dùng sin, nên cho kết quả giống nhau trên mọi bộ vẽ
float hash12(float2 p)
{
    float3 p3 = frac(float3(p.x, p.y, p.x) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return frac((p3.x + p3.y) * p3.z);
}

// Đường bay của sao chổi: x từ 0 đến 1, trả về uv.y (nằm trên đỉnh các tòa nhà, võng rất nhẹ)
float cometPath(float x)
{
    return 0.27 + 0.04 * sin(x * 7.0 + 0.8);
}

// Cộng một lớp ánh sáng vào độ đậm: ánh sáng càng mạnh thì càng đậm
float overAlpha(float a, float3 l)
{
    return a + (1.0 - a) * saturate(max(l.r, max(l.g, l.b)));
}

// Sáng rồi tắt theo chu kỳ: sáng dần, giữ sáng, tắt dần, rồi nghỉ tới hết chu kỳ
// period: độ dài chu kỳ (giây), duty: phần chu kỳ đang sáng, fade: phần chu kỳ dành cho mờ vào và mờ ra
float slowOnOff(float tm, float period, float phase, float duty, float fade)
{
    float u = frac(tm / period + phase);
    return smoothstep(0.0, fade, u) * (1.0 - smoothstep(duty, duty + fade, u));
}

// Một lớp sao theo lưới ô vuông. Mỗi ô có thể chứa một ngôi sao lấp lánh (nhẹ và chậm)
float starField(float2 p, float cell, float density, float radius, float spike, float seed, float tm)
{
    float2 q = p / cell;
    float2 id = floor(q);
    float2 f = frac(q);
    float h = hash12(id + seed);
    float2 pos = float2(hash12(id + seed + 11.7), hash12(id + seed + 23.1)) * 0.7 + 0.15;
    float2 dv = (f - pos) * cell;
    float core = exp(-dot(dv, dv) / (radius * radius));
    float spikes = spike * (exp(-abs(dv.y) * 2.2 - abs(dv.x) * 0.4) + exp(-abs(dv.x) * 2.2 - abs(dv.y) * 0.4));
    float on = step(1.0 - density, h);
    float tw = 0.82 + 0.18 * sin(tm * (0.5 + 1.0 * h) + h * 61.0);
    float amp = 0.45 + 0.55 * hash12(id + seed + 5.3);
    return on * (core + spikes) * tw * amp;
}

// Chiều cao đường chân trời (pixel): ghép hai lưới tòa nhà rộng hẹp khác nhau, thêm ăng-ten
float skylineHeight(float x, float wA, float wB, float maxH, float seed, float u)
{
    float ia = floor(x / wA);
    float ib = floor(x / wB);
    float ha = floor(hash12(float2(ia, seed)) * 6.0) / 6.0;
    float hb = floor(hash12(float2(ib, seed + 7.0)) * 6.0) / 6.0;
    float roof = max(ha * 0.55, hb) * maxH;
    float xl = x - (ib + 0.5) * wB;
    float ant = step(0.8, hash12(float2(ib, seed + 3.0))) * step(0.5, hb);
    float spire = ant * step(abs(xl), 0.8) * (hb * maxH + 5.0 * u);
    return max(roof, spire);
}

// Một ngọn đèn cửa sổ (chấm 2x2 điểm ảnh, có vầng sáng nhỏ).
// Mỗi đèn có thời gian sáng và thời gian tắt riêng, tính theo giây nguyên trong khoảng tLo đến tHi,
// ví dụ sáng 3 giây rồi tắt 5 giây. Pha riêng nên các đèn không bật tắt cùng lúc.
float3 lampAt(float2 p, float ib, float wB, float roofH, float seed, float key, float s, float tm, float tLo, float tHi, float fadeSec)
{
    float ik = ib + key * 37.0;
    float h1 = hash12(float2(ik, seed + 61.0));
    float h2 = hash12(float2(ik, seed + 67.0));
    float h3 = hash12(float2(ik, seed + 71.0));
    float h4 = hash12(float2(ik, seed + 73.0));
    float h5 = hash12(float2(ik, seed + 79.0));
    float h6 = hash12(float2(ik, seed + 83.0));
    // chấm nằm trọn trong thân tòa nhà, canh theo lưới điểm ảnh để không bị nhòe
    float x0 = floor((ib + lerp(0.15, 0.85, h1)) * wB) + 1.0;
    float y0 = floor(lerp(2.5 * s, max(roofH - 2.5 * s, 2.5 * s), h2)) + 1.0;
    float2 dv = p - float2(x0, y0);
    float box = saturate(1.5 - abs(dv.x)) * saturate(1.5 - abs(dv.y));
    float soft = exp(-dot(dv, dv) / (4.8 * s * s)) * 0.22;
    float tOn = floor(lerp(tLo, tHi, h3));
    float tOff = floor(lerp(tLo, tHi, h4));
    float period = tOn + tOff;
    float on = slowOnOff(tm, period, h5, tOn / period, fadeSec / period);
    float3 tint = float3(0.35, 0.62, 1.00);                           // xanh lam
    tint = lerp(tint, float3(0.55, 0.88, 1.00), step(0.35, h6));      // xanh lơ nhạt
    tint = lerp(tint, float3(0.85, 0.93, 1.00), step(0.65, h6));      // trắng xanh
    tint = lerp(tint, float3(1.00, 0.82, 0.55), step(0.90, h6));      // vài ngọn vàng ấm
    float amp = lerp(0.6, 1.0, frac(h6 * 7.31));
    return tint * ((box + soft) * on * amp);
}

// Ba ngọn đèn cho mỗi tòa nhà (chỉ các tòa đủ cao), mỗi ngọn một lịch bật tắt riêng
float3 buildingLamps(float2 p, float wB, float maxH, float seed, float s, float tm, float tLo, float tHi, float fadeSec)
{
    float ib = floor(p.x / wB);
    float hb = floor(hash12(float2(ib, seed + 7.0)) * 6.0) / 6.0;
    float roofH = hb * maxH;
    float tall = step(6.0 * s, roofH);
    float3 sum = lampAt(p, ib, wB, roofH, seed, 0.0, s, tm, tLo, tHi, fadeSec);
    sum += lampAt(p, ib, wB, roofH, seed, 1.0, s, tm, tLo, tHi, fadeSec);
    sum += lampAt(p, ib, wB, roofH, seed, 2.0, s, tm, tLo, tHi, fadeSec);
    return sum * tall;
}

// Bảng hiệu neon trên các tòa cao, bật tắt rất chậm, không nhấp nháy
float3 neonSign(float2 p, float wB, float maxH, float seed, float s, float tm)
{
    float ib = floor(p.x / wB);
    float hb = floor(hash12(float2(ib, seed + 7.0)) * 6.0) / 6.0;
    float has = step(0.78, hash12(float2(ib, seed + 31.0))) * step(0.5, hb);
    float xl = p.x - (ib + 0.5) * wB;
    float y0 = hb * maxH * 0.6;
    float halfW = wB * (0.18 + 0.14 * hash12(float2(ib, seed + 37.0)));
    float inX = 1.0 - smoothstep(halfW - 1.0, halfW, abs(xl));
    float dy = abs(p.y - y0);
    float strip = (1.0 - smoothstep(0.35 * s, 0.9 * s, dy)) * inX;
    float soft = exp(-dy / (2.6 * s)) * inX * 0.28;
    float period = lerp(70.0, 150.0, hash12(float2(ib, seed + 41.0)));
    float on = slowOnOff(tm, period, hash12(float2(ib, seed + 43.0)), 0.6, 0.06);
    float kind = hash12(float2(ib, seed + 47.0));
    float3 tint = lerp(float3(0.15, 0.85, 1.00), float3(0.25, 0.45, 1.00), step(0.4, kind));
    tint = lerp(tint, float3(0.85, 0.95, 1.00), step(0.8, kind));
    return tint * ((strip + soft) * on * has);
}

// Đèn báo trên đỉnh ăng-ten: sáng đều, không nhấp nháy
float beacon(float2 p, float wB, float maxH, float seed, float u)
{
    float ib = floor(p.x / wB);
    float hb = floor(hash12(float2(ib, seed + 7.0)) * 6.0) / 6.0;
    float ant = step(0.8, hash12(float2(ib, seed + 3.0))) * step(0.5, hb);
    float2 dv = p - float2((ib + 0.5) * wB, hb * maxH + 5.0 * u);
    float r = 1.3 * u;
    return ant * (exp(-dot(dv, dv) / (r * r)) + 0.3 * exp(-length(dv) / (3.5 * u)));
}

float4 main(float2 uv : TEXCOORD) : COLOR
{
    float s = size.y / 40.0;                       // hệ số theo độ cao thanh
    float2 px = uv * size;                         // tọa độ pixel (gốc ở góc trên trái)
    float gy = size.y - px.y;                      // độ cao tính từ đáy thanh
    float2 sp = float2(px.x, gy);                  // tọa độ pixel (gốc ở đáy thanh)

    // ---------- Đầu sao chổi chạy theo progress ----------
    float headU = lerp(0.015, 0.985, saturate(progress));
    float2 head = float2(headU * size.x, cometPath(headU) * size.y);
    float dxs = px.x - head.x;                     // âm: phía sau đầu (đuôi)
    float behind = max(-dxs, 0.0);
    float played = smoothstep(-36.0 * s, 36.0 * s, -dxs);
    float2 hv = float2(dxs, px.y - head.y);
    float dh = length(hv);
    float gain = lerp(0.6, 1.0, playing);          // tạm dừng thì mờ bớt
    float pulse = 1.0 + 0.4 * beat;                // nhịp trống làm đầu sao bừng lên

    // ---------- Trăng: lâu lâu mới hiện, mờ vào và mờ ra rất chậm ----------
    // Mỗi lượt hiện ở một chỗ khác nhau, với một pha trăng khác nhau (khuyết đến tròn)
    float moonCycle = time / 150.0 + 0.25;         // một vòng 150 giây
    float moonId = floor(moonCycle);
    float moonF = frac(moonCycle);
    float moonVis = smoothstep(0.0, 0.2, moonF) * (1.0 - smoothstep(0.58, 0.82, moonF));
    moonVis *= 0.88 + 0.12 * sin(time * 0.37 + 1.0);   // mây mỏng thoảng qua
    float moonX = (lerp(0.10, 0.90, hash12(float2(moonId, 17.0))) + (moonF - 0.5) * 0.04) * size.x;
    float moonR = 4.2 * s;
    float moonPhase = hash12(float2(moonId, 29.0));
    float moonSide = step(0.5, hash12(float2(moonId, 31.0))) * 2.0 - 1.0;
    float2 mv = px - float2(moonX, size.y * 0.19);
    float md = length(mv);
    float moonDisc = 1.0 - smoothstep(moonR - 0.7, moonR + 0.7, md);
    float2 cv = mv - float2(moonSide * moonR * lerp(0.5, 2.3, moonPhase), -moonR * 0.15);
    float moonCut = 1.0 - smoothstep(moonR - 0.7, moonR + 0.7, length(cv));
    float moonShape = moonDisc * (1.0 - moonCut);
    float moonLit = exp(-abs(px.x - moonX) / (100.0 * s)) * moonVis;

    // ---------- Lớp bầu trời: gần như trong suốt, chỉ ánh sáng là rõ ----------
    float tv = saturate(gy / size.y);
    float3 skyTop = float3(0.000, 0.006, 0.030);
    float3 skyLow = float3(0.016, 0.058, 0.170);
    float3 sky = lerp(skyLow, skyTop, smoothstep(0.0, 1.0, tv));
    sky *= 0.75 + 0.25 * sin(px.x * 0.004 + 1.3);  // ánh đèn thành phố không đều
    float3 pm = sky * kSkyAlpha;                   // màu đã nhân độ đậm
    float al = kSkyAlpha;                          // độ đậm tích lũy

    // vầng sáng quanh đầu sao chổi và quanh trăng, thêm chút ánh sáng phần đã phát
    float3 glow = float3(0.04, 0.13, 0.38) * (exp(-dh / (55.0 * s)) * 0.6 * pulse * gain)
                + float3(0.30, 0.50, 1.00) * ((exp(-md / (moonR * 4.0)) * 0.20 + exp(-md / (moonR * 14.0)) * 0.07) * moonVis)
                + float3(0.015, 0.05, 0.14) * (played * (1.0 - tv));
    pm += glow;
    al = overAlpha(al, glow);

    // ---------- Các ngôi sao (chút trắng), ánh trăng làm mờ sao ở gần ----------
    float horizonFade = smoothstep(0.35, 0.70, tv);
    float starGain = lerp(0.45, 1.0, played) * horizonFade * (1.0 - 0.85 * moonVis * exp(-md / (moonR * 9.0)));
    float st = starField(sp, 9.0, 0.11, 0.75, 0.0, 1.0, time)
             + starField(sp, 31.0, 0.40, 1.0, 0.5, 5.0, time);
    float3 starLight = float3(0.80, 0.90, 1.00) * (st * starGain);
    pm += starLight;
    al = overAlpha(al, starLight);

    // ---------- Mặt trăng ----------
    float coverMoon = moonShape * moonVis * 0.95;
    pm = lerp(pm, float3(0.82, 0.92, 1.00), coverMoon);
    al = lerp(al, 1.0, coverMoon);
    float3 earth = float3(0.05, 0.09, 0.20) * ((moonDisc - moonShape) * moonVis);   // phần tối mờ của trăng khuyết
    pm += earth;
    al = overAlpha(al, earth);

    // ---------- Đuôi sao chổi (tỏa rộng) ----------
    float cy = cometPath(uv.x) * size.y;
    float oy = px.y - cy;
    float tailLen = clamp(size.x * 0.22, 240.0, 460.0) * (0.9 + 0.25 * level);
    float t = behind / tailLen;
    float ramp = smoothstep(-1.0 * s, 3.0 * s, -dxs);

    // đuôi ion: mảnh, thẳng, sáng
    float w1 = s * (1.0 + 3.0 * t);
    float ion = exp(-(oy * oy) / (w1 * w1)) * exp(-t * 3.2);

    // đuôi bụi: rất rộng, loe dần ra sau, có vệt chảy
    float oyd = oy + s * 3.0 * t * t;
    float w2 = s * (3.0 + 16.0 * t);
    float streak = 0.72 + 0.28 * sin(oyd * 1.1 / s + behind * 0.04 - time * 3.0);
    float dust = exp(-(oyd * oyd) / (w2 * w2)) * exp(-t * 2.0) * streak;

    // hai tia phụ tỏa ra như quạt
    float w3 = s * (0.7 + 1.6 * t);
    float o3a = oy - s * (2.0 + 12.0 * t);
    float o3b = oy + s * (2.0 + 12.0 * t);
    float fan = (exp(-(o3a * o3a) / (w3 * w3)) + exp(-(o3b * o3b) / (w3 * w3))) * exp(-t * 3.6);

    float3 ionCol = lerp(float3(0.20, 0.55, 1.00), float3(0.80, 0.93, 1.00), exp(-t * 6.0));
    float3 dustCol = lerp(float3(0.03, 0.22, 0.95), float3(0.15, 0.50, 1.00), exp(-t * 2.0));
    float3 tailLight = ionCol * ion + dustCol * (dust * 0.95) + float3(0.12, 0.40, 1.00) * (fan * 0.55);
    tailLight *= ramp * gain * (0.9 + 0.3 * level);

    // hạt bụi lấp lánh nằm trong đuôi (chậm, nhẹ)
    float2 pc = px / 6.0;
    float2 pid = floor(pc);
    float2 pfr = frac(pc);
    float ph = hash12(pid + 71.0);
    float2 ppos = float2(hash12(pid + 13.0), hash12(pid + 29.0)) * 0.6 + 0.2;
    float pd = length((pfr - ppos) * 6.0);
    float spark = exp(-pd * pd / 0.5) * step(0.7, ph) * (0.6 + 0.4 * sin(time * 2.5 + ph * 90.0));
    float density = (dust + ion * 0.7) * ramp;
    tailLight += float3(0.65, 0.85, 1.00) * (spark * density * 1.2 * gain);

    // ---------- Đầu sao chổi: nhân, tóc sao, quầng ----------
    float r0 = 2.4 * s;
    float nucleus = 1.0 - smoothstep(r0 * 0.3, r0 * 0.95, dh);
    float coma = exp(-dh / (r0 * 1.7));
    float halo = exp(-dh / (r0 * 6.0));
    float3 headLight = float3(0.30, 0.65, 1.00) * (coma * 0.85) + float3(0.05, 0.25, 0.95) * (halo * 0.35);
    headLight *= pulse * gain;

    float3 cometLight = tailLight + headLight;
    pm += cometLight;
    al = overAlpha(al, cometLight);
    // quầng cộng quanh nhân, nhân thì thay màu (không cộng đè) để không bị cháy trắng
    float coverNucleus = nucleus * gain;
    pm = lerp(pm, float3(0.88, 0.95, 1.00), coverNucleus);
    al = lerp(al, 1.0, coverNucleus);

    // ---------- Ánh sáng viền mái nhà: từ sao chổi và từ trăng (mượt, không theo nhịp) ----------
    float comet2 = exp(-abs(dxs) / (80.0 * s)) * 0.8 * gain;
    float3 rimLight = float3(0.10, 0.34, 0.95) * comet2 + float3(0.30, 0.45, 0.75) * (moonLit * 0.5);

    // ---------- Thành phố: lớp xa (cao hơn, nhà che hẳn những gì phía sau) ----------
    float farMax = 0.64 * size.y;
    float farH = max(skylineHeight(px.x, 17.0, 41.0, farMax, 40.0, s), 2.5 * s);
    float farMask = saturate(farH - gy + 0.5);
    float farRim = 1.0 - smoothstep(0.2, 1.8 * s, farH - gy);
    float3 farCol = float3(0.030, 0.085, 0.230) + float3(0.02, 0.06, 0.16) * exp(-gy / (6.0 * s));
    pm = lerp(pm, farCol * kFarAlpha, farMask);
    al = lerp(al, kFarAlpha, farMask);

    float3 farLamps = buildingLamps(sp, 41.0, farMax, 40.0, s, time, 12.0, 36.0, 1.5);
    float3 farLight = (rimLight * (farRim * 0.6)
                     + farLamps * (0.35 * (0.6 + 0.4 * played))
                     + neonSign(sp, 41.0, farMax, 40.0, s, time) * 0.55) * farMask
                     + float3(0.55, 0.78, 1.00) * (beacon(sp, 41.0, farMax, 40.0, s) * 0.5);
    pm += farLight;
    al = overAlpha(al, farLight);

    // ---------- Thành phố: lớp gần (cao hơn, gần như đen, đèn cửa sổ bật tắt theo giây) ----------
    float nearMax = 0.46 * size.y;
    float nearH = max(skylineHeight(px.x, 13.0, 31.0, nearMax, 0.0, s), 1.5 * s);
    float nearMask = saturate(nearH - gy + 0.5);
    float nearRim = 1.0 - smoothstep(0.2, 1.6 * s, nearH - gy);
    float3 nearCol = float3(0.008, 0.020, 0.060);
    pm = lerp(pm, nearCol * kNearAlpha, nearMask);
    al = lerp(al, kNearAlpha, nearMask);

    float3 nearLamps = buildingLamps(sp, 31.0, nearMax, 0.0, s, time, 3.0, 9.0, 0.7);
    float3 nearLight = (rimLight * (nearRim * 0.9)
                      + nearLamps * (0.85 * (0.6 + 0.4 * played))
                      + neonSign(sp, 31.0, nearMax, 0.0, s, time) * 0.8) * nearMask
                      + float3(0.70, 0.88, 1.00) * (beacon(sp, 31.0, nearMax, 0.0, s) * 0.7);
    pm += nearLight;
    al = overAlpha(al, nearLight);

    // ---------- Kết quả ----------
    al = saturate(al);
    float3 col = saturate(pm / max(al, 0.001));
    return paint(col, al);
}
