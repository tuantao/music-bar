//! name: Wild West and Lilies
//! kind: visualizer
//! description: Miền Viễn Tây đổ nát và cánh hoa Lily

// ---------- Hàm phụ ----------

float hash11(float n)
{
    return frac(sin(n * 12.9898 + 4.1414) * 43758.5453);
}

float hash21(float2 p)
{
    return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453);
}

// Độ phủ khử răng cưa 1 px. sd tính theo chiều cao thanh, âm là bên trong hình.
float cover(float sd)
{
    return saturate(0.5 - sd * size.y);
}

// Xếp lớp "over" với alpha thẳng (chưa nhân sẵn).
float4 over(float4 top, float4 bot)
{
    float a = top.a + bot.a * (1.0 - top.a);
    float3 c = (top.rgb * top.a + bot.rgb * bot.a * (1.0 - top.a)) / max(a, 0.0001);
    return float4(c, a);
}

// Hộp bo góc (khoảng cách có dấu).
float rbox(float2 p, float2 c, float2 hs, float r)
{
    float2 q = abs(p - c) - hs + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// Xương rồng saguaro, gốc ở (0,0), cao khoảng 0.4 chiều cao thanh.
float cactus(float2 p)
{
    float d0 = rbox(p, float2(0.0, 0.20), float2(0.05, 0.20), 0.05);
    float d1 = rbox(p, float2(-0.10, 0.16), float2(0.10, 0.035), 0.035);
    float d2 = rbox(p, float2(-0.165, 0.21), float2(0.035, 0.10), 0.035);
    float d3 = rbox(p, float2(0.09, 0.11), float2(0.09, 0.03), 0.03);
    float d4 = rbox(p, float2(0.15, 0.16), float2(0.03, 0.09), 0.03);
    return min(min(d0, d1), min(d2, min(d3, d4)));
}

// Gió: làm cong luồng bay và thêm các đợt gió giật nhẹ (đều là chuyển động có biên độ giới hạn).
float2 windWarp(float2 P, float amp, float k, float spd, float gk)
{
    float g = gk * (sin(time * 0.9) + 0.5 * sin(time * 2.1 + 1.0));
    return float2(P.x - g, P.y + amp * sin(P.x * k - time * spd));
}

// Một lớp cánh hoa Lily: lưới ô trôi theo vận tốc vel (pixel/giây), mỗi ô có tối đa một cánh
// vừa bay chao vừa xoay lật. Trả về (màu, độ phủ).
float4 petalLayer(float2 P, float2 cs, float2 vel, float seed, float sz, float dens, float3 tint)
{
    float2 per = float2(57.0, 5.0);
    float2 span = cs * per;
    float2 sh = vel * time;
    sh = sh - floor(sh / span) * span;
    float2 q = (P - sh) / cs;
    float2 cell = floor(q);
    float2 f = q - cell;
    float2 id = cell - floor(cell / per) * per;

    float h0 = hash21(id + seed);
    float h1 = hash21(id + seed + 11.3);
    float h2 = hash21(id + seed + 23.7);
    float h3 = hash21(id + seed + 37.1);
    float h4 = hash21(id + seed + 51.9);

    float wb = 0.07 + 0.03 * playing + 0.06 * level;
    float t1 = time * (1.1 + 1.3 * h2) + h0 * 6.2831853;
    float t2 = time * (2.2 + 2.0 * h3) + h1 * 6.2831853;
    float2 cp = float2(0.28 + 0.44 * h0, 0.32 + 0.36 * h1);
    cp += float2(0.8 * wb * sin(t1), wb * sin(t2));

    float th = h1 * 6.2831853 + time * (h3 - 0.5) * 6.0;
    float tf = 0.30 + 0.70 * abs(cos(time * (1.3 + 2.0 * h2) + h0 * 6.2831853));
    float2 dp = (f - cp) * cs;
    float cth = cos(th);
    float sth = sin(th);
    float u = dp.x * cth + dp.y * sth;
    float v = dp.y * cth - dp.x * sth;

    float a = sz * size.y * (0.78 + 0.5 * h0) * (1.0 + 0.2 * beat);
    float b = a * 0.46 * tf;
    float prof = b * saturate(1.0 - (u * u) / (a * a));
    float cv = saturate(a - abs(u) + 0.5) * saturate(prof - abs(v) + 0.5) * step(h4, dens);

    float bright = 0.64 + 0.36 * tf;
    float3 col = tint * bright * (0.90 + 0.10 * (u / a));
    col = lerp(col, col * float3(0.95, 1.0, 0.78), saturate(-u / a) * 0.5);
    return float4(col, cv);
}

// Hạt bụi vàng lấp lánh trong ánh hoàng hôn.
float mote(float2 P, float2 cs, float2 vel, float seed)
{
    float2 per = float2(67.0, 3.0);
    float2 span = cs * per;
    float2 sh = vel * time;
    sh = sh - floor(sh / span) * span;
    float2 q = (P - sh) / cs;
    float2 cell = floor(q);
    float2 f = q - cell;
    float2 id = cell - floor(cell / per) * per;
    float h0 = hash21(id + seed);
    float h1 = hash21(id + seed + 7.7);
    float h2 = hash21(id + seed + 19.1);
    float2 cp = float2(0.25 + 0.5 * h0, 0.25 + 0.5 * h1);
    cp += 0.12 * float2(sin(time * 0.9 + h2 * 6.2831853), cos(time * 1.3 + h0 * 6.2831853));
    float2 dd = (f - cp) * cs;
    float tw = 0.35 + 0.65 * (0.5 + 0.5 * sin(time * (2.0 + 3.0 * h2) + h1 * 6.2831853));
    return exp(-dot(dd, dd) * 1.8) * tw * step(0.55, h2);
}

// Một bông Lily trắng; chiều cao nhảy theo phổ âm tại vị trí của nó.
float4 lilyHead(float2 P, float cI, float cw, float baseH, float seed, float lift, float3 lightTint)
{
    float hr = hash11(cI * 1.713 + seed);
    float hs = hash11(cI * 3.917 + seed + 9.0);
    float hv = hash11(cI * 5.231 + seed + 19.0);
    float cx = (cI + 0.25 + 0.5 * hr) * cw;
    float sp = spectrum(saturate(cx / size.x));
    float cy = (baseH + 0.07 * hs + lift * sp * (0.4 + 0.6 * hv)) * size.y;
    float sway = (1.2 + 1.8 * level) * sin(time * 1.7 + cI * 1.9 + seed) * (cy / size.y);
    float rad = size.y * (0.060 + 0.030 * hv) * (1.0 + 0.18 * beat);
    float2 dp = P - float2(cx + sway, cy);
    float dist = length(dp);
    float ang = atan2(dp.y, dp.x + 0.0001);
    float star = 0.74 + 0.26 * cos(ang * 6.0 + hr * 6.2831853);
    float cv = saturate(rad * star - dist + 0.5);
    float core = saturate(1.0 - dist / (rad * 0.45));
    float3 petalC = float3(1.0, 0.97, 0.90) * (0.78 + 0.22 * hv) * lightTint;
    float3 heart = float3(1.0, 0.72, 0.25) * lightTint;
    return float4(lerp(petalC, heart, core * 0.85), cv);
}

// Kích thước 1 "pixel" lớn (px màn hình). Nhỏ để bụi cây mịn, nhiều chi tiết.
float pixSize()
{
    return max(2.0, floor(size.y * 0.032 + 0.5));
}

// Bụi cây pixel-art: ba cụm lá chồng nhau, mỗi ô pixel là một mảng lá nhỏ với 4 mức màu.
// cx, yb: tâm ngang và chân bụi (px); w, h: nửa rộng / cao (đơn vị chiều cao thanh).
float4 bushPix(float2 P, float cx, float yb, float w, float h, float seed,
               float3 c0, float3 c1, float3 c2, float3 c3, float holes)
{
    float cp = pixSize();
    float2 g = floor(P / cp);
    float ry0 = (g.y * cp - yb) / (h * size.y);

    // Gió lay theo từng ô pixel (cao hơn thì lay nhiều hơn)
    float sway = sin(time * 1.6 + g.y * 0.30 + seed) * (0.6 + level) * 2.2 * saturate(ry0);
    float gx = g.x - floor(sway + 0.5);

    float rx = ((gx + 0.5) * cp - cx) / (w * size.y);
    float ry = ((g.y + 0.5) * cp - yb) / (h * size.y);

    float l1 = length(float2((rx + 0.58) / 0.48, ry / 0.72));
    float l2 = length(float2(rx / 0.62, ry / 1.00));
    float l3 = length(float2((rx - 0.60) / 0.46, ry / 0.80));
    float l = min(l1, min(l2, l3));

    float n = hash21(float2(gx, g.y) + seed * 3.7);
    float n2 = hash21(float2(gx, g.y) * 1.93 + seed + 17.0);
    float vis = step(l + (n - 0.5) * 0.62, 1.0) * step(0.0, ry);
    vis *= 1.0 - step(1.0 - holes, n2) * step(l, 0.85);     // khe hở giữa các chùm lá

    // Mảng lá chéo: mỗi cặp ô là một chiếc lá nhỏ sáng / tối xen kẽ
    float leaf = step(0.5, frac((gx + g.y * 1.0) * 0.37 + n * 0.8));
    float shade = 0.18 + 0.50 * saturate(ry * 0.9 + 0.35) + 0.22 * leaf + 0.30 * (n - 0.5);
    shade -= 0.25 * saturate(l - 0.7);                       // rìa ngoài tối hơn
    float lv = floor(saturate(shade) * 3.999);
    float3 col = lv < 1.0 ? c0 : (lv < 2.0 ? c1 : (lv < 3.0 ? c2 : c3));
    return float4(col, vis);
}

// Xương rồng pixel-art, gốc tại (cx, yb) px, scale theo chiều cao thanh.
float4 cactusPix(float2 P, float cx, float yb, float scale)
{
    float cp = pixSize();
    float2 gi = floor(P / cp);
    float2 g = (gi + 0.5) * cp;
    float sc = size.y * scale;
    float sd = cactus(float2(g.x - cx, g.y - yb) / sc) * scale;
    float vis = step(sd, 0.0);
    // Viền sáng chỉ dày đúng 1 ô pixel ở mép trái (ô bên trái nó nằm ngoài thân)
    float sdL = cactus(float2(g.x - cp - cx, g.y - yb) / sc) * scale;
    float rim = vis * step(0.0, sdL);
    // Bóng đen phía sau bụi cây, chỉ có 1 ô viền cam rất mờ ở mép trái
    float3 body = float3(0.020, 0.016, 0.014);
    body = lerp(body, float3(0.30, 0.14, 0.06), rim * 0.45);
    return float4(body, vis * step(yb, g.y));
}

// Bóng đổ của xương rồng lên mặt đất. u: khoảng cách ngang từ gốc theo hướng bóng (đơn vị chiều cao thanh),
// v: 0..1 là độ sâu trên dải đất. Chiều cao thân tương ứng với khoảng cách u / len nên cánh tay xương rồng
// hiện thành nhánh bóng. Trả về độ đậm 0..1.
float cactusShadow(float u, float v, float scale, float len)
{
    float sd = cactus(float2((v - 0.5) * 0.30, u / len) / scale) * scale;
    float m = saturate(0.5 - sd * size.y * 0.5);
    m *= step(0.0, u) * (1.0 - smoothstep(0.55 * len * 0.4, len * 0.42, u));
    return m;
}

// ---------- Skin ----------

float4 main(float2 uv : TEXCOORD) : COLOR
{
    float hh = size.y;
    float y = rise(uv);                                  // 0 = mép màn hình (mặt đất), 1 = phía trên
    float2 P = float2(uv.x * size.x, y * hh);            // toạ độ pixel, y hướng lên
    float ax = (uv.x - 0.5) * size.x / hh;               // toạ độ ngang tính bằng chiều cao thanh, 0 ở giữa
    float rx = ax / 1.5;                                 // toạ độ cụm phế tích (kéo rộng ra cho cân đối)
    float d = abs(uv.x - 0.5);
    float lyr = smoothstep(0.02, 0.34, d);               // 0 ở giữa (chỗ lyrics), 1 ở hai bên
    float calm = lerp(0.40, 1.0, lyr);                   // làm tối phần giữa cho lyrics dễ đọc
    float pulse = 1.0 + 0.10 * level + 0.12 * beat;

    // --- Bầu trời hoàng hôn vàng cam ---
    float gy = (y - 0.42) / 0.45;
    float gl = exp(-gy * gy);
    float glowX = 0.60 + 0.40 * exp(-d * d * 12.0);
    float3 sky = lerp(float3(0.10, 0.055, 0.07), float3(0.60, 0.26, 0.13), 1.0 - smoothstep(0.15, 1.0, y));
    sky = lerp(sky, float3(1.0, 0.68, 0.30), gl * gl * glowX * 0.9);
    sky *= calm * pulse;
    sky = lerp(sky, sky * (0.5 + colorC.rgb), 0.2);
    float4 col = float4(sky, lerp(0.62, 0.92, lyr));

    // --- Cao nguyên mesa xa, phủ sương đỏ ---
    float mH = 0.30 + 0.17 * smoothstep(-0.30, 0.30, sin(ax * 0.52 + 0.7))
             + 0.08 * smoothstep(-0.20, 0.20, sin(ax * 1.27 + 2.3)) + 0.012 * sin(ax * 6.3);
    mH *= lerp(0.62, 1.0, lyr);
    float3 mesaCol = lerp(sky, float3(0.42, 0.17, 0.12) * calm, 0.72);
    mesaCol *= (0.90 + 0.10 * sin(y * 55.0 + ax * 0.3)) * (0.80 + 0.5 * smoothstep(mH - 0.2, mH, y));
    col = over(float4(mesaCol, 0.92 * cover(y - mH)), col);

    // --- Vách đá đỏ hai bên, thấp dần ở giữa ---
    float rug = (0.05 * sin(ax * 1.9 + 0.5) + 0.03 * sin(ax * 4.7 + 1.1) + 0.012 * sin(ax * 13.0)) * smoothstep(0.10, 0.30, d);
    float rkH = 0.12 + 0.98 * smoothstep(0.11, 0.50, d) + rug;
    float rimL = saturate(exp((y - rkH) * 9.0));         // sáng ở sát đỉnh vách, tối dần xuống sâu
    float faceL = (1.0 - smoothstep(0.12, 0.50, d)) * (0.5 + 0.5 * y);   // mặt vách quay về phía mặt trời
    float3 rock = lerp(float3(0.085, 0.040, 0.040), float3(0.70, 0.30, 0.12), saturate(rimL + 0.30 * faceL) * (0.45 + 0.55 * calm));
    rock *= (0.90 + 0.10 * sin(y * 34.0 + sin(ax * 0.8) * 3.0)) * (0.94 + 0.06 * sin(ax * 9.0 + y * 4.0));
    col = over(float4(rock, 0.98 * cover(y - rkH)), col);

    // --- Hai cột đá nhọn ---
    float sxL = (uv.x - 0.235) * size.x / hh;
    float spWL = 0.33 * (1.0 - 0.30 * y);
    float sdSL = max(abs(sxL) - spWL, y - 0.84 - 0.05 * cos(sxL * 9.0));
    float litL = smoothstep(-0.10, spWL, sxL);
    float sxR = (uv.x - 0.795) * size.x / hh;
    float spWR = 0.30 * (1.0 - 0.30 * y);
    float sdSR = max(abs(sxR) - spWR, y - 0.78 - 0.05 * cos(sxR * 7.0));
    float litR = smoothstep(-0.10, spWR, -sxR);
    float3 spBase = float3(0.09, 0.042, 0.04);
    float3 spLit = float3(0.72, 0.31, 0.12);
    col = over(float4(lerp(spBase, spLit, litL * 0.75 * (0.4 + 0.6 * y)), 0.98 * cover(sdSL)), col);
    col = over(float4(lerp(spBase, spLit, litR * 0.75 * (0.4 + 0.6 * y)), 0.98 * cover(sdSR)), col);

    // --- Phế tích: cổng vòm đổ nát, tường vỡ, hai cột (bóng tối, viền sáng cam) ---
    float rag = 0.035 * sin(rx * 17.0) + 0.025 * sin(rx * 29.0 + 2.0);
    float sdOuter = max(abs(rx) - 0.50, y - (0.93 + 0.5 * rag));
    float sdOpen = lerp(length(float2(rx, y - 0.52)) - 0.17, abs(rx) - 0.17, step(y, 0.52));
    float sdRuin = max(sdOuter, -sdOpen);
    float sdWl = max(max(abs(rx + 1.05) - 0.42, y - (0.46 + rag)), -max(abs(rx + 1.12) - 0.09, y - 0.25));
    float sdWr = max(max(abs(rx - 1.02) - 0.40, y - (0.53 + 1.2 * rag)), -max(abs(rx - 1.00) - 0.07, abs(y - 0.30) - 0.10));
    float sdPl = max(abs(rx + 2.35) - 0.10, y - (0.50 + 2.0 * rag));
    float sdPr = max(abs(rx - 2.15) - 0.09, y - (0.64 + 2.0 * rag));
    sdRuin = min(sdRuin, min(sdWl, min(sdWr, min(sdPl, sdPr))));
    float rimR = exp(max(-sdRuin, 0.0) * -32.0);
    float blk = step(0.10, frac(y * 8.0)) * step(0.07, frac(rx * 5.0 + floor(y * 8.0) * 0.5));
    float3 ruinCol = float3(0.060, 0.050, 0.062) * (0.85 + 0.15 * blk);
    ruinCol += float3(1.0, 0.55, 0.22) * rimR * 0.55 * lerp(0.55, 1.0, lyr);
    col = over(float4(ruinCol, 0.98 * cover(sdRuin)), col);

    // --- Hai cây xương rồng ---
    float cxa = (uv.x - 0.355) * size.x / hh;
    float cxb = (0.655 - uv.x) * size.x / hh;
    float sdCac = min(cactus(float2(cxa, y - 0.07) / 0.95) * 0.95, cactus(float2(cxb, y - 0.07) / 1.10) * 1.10);
    float rimC = exp(min(sdCac, 0.0) * 45.0);
    float3 cacCol = float3(0.040, 0.042, 0.030) + float3(0.85, 0.42, 0.14) * rimC * 0.45 * calm;
    col = over(float4(cacCol, 0.98 * cover(sdCac)), col);

    // --- Hạt bụi vàng lấp lánh ---
    float mt = mote(P, float2(hh * 0.9, hh * 1.0), float2(34.0, 5.0), 3.0);
    col = over(float4(float3(1.0, 0.84, 0.52), saturate(mt * 0.85 * (0.4 + 0.6 * gl) * lerp(0.4, 1.0, lyr))), col);

    // --- Cánh hoa ở xa: nhỏ, mờ, trôi chậm từ trái sang phải ---
    float3 pTint = lerp(float3(1.0, 0.975, 0.93), colorA.rgb, 0.08);
    float lyA = lerp(0.35, 1.0, lyr);                    // cánh hoa mờ đi khi bay ngang chỗ lyrics
    float4 pF = petalLayer(windWarp(P, 0.08 * hh, 0.0090, 0.8, 8.0), float2(hh * 1.0, hh * 1.1),
                           float2(68.0, 3.0), 1.0, 0.055, 0.60, pTint * 0.80);
    pF.a *= 0.55 * lyA;
    col = over(pF, col);

    // --- Mặt đất khô ---
    float gH = 0.11 + 0.025 * sin(ax * 1.7 + 0.4) + 0.012 * sin(ax * 6.1);
    float rimG = exp(max(gH - y, 0.0) * -16.0);
    float3 gCol = float3(0.050, 0.044, 0.028) + float3(0.55, 0.26, 0.10) * rimG * 0.45 * calm;
    col = over(float4(gCol, 0.98 * cover(y - gH)), col);

    // --- Bóng xương rồng nền đổ lên mặt đất (ánh sáng ở giữa nên bóng đổ ra phía ngoài) ---
    float gv = saturate((y - 0.020) / max(gH - 0.020, 0.01)) * step(y, gH);
    float shA = cactusShadow(-cxa, gv, 0.95, 1.5);
    float shB = cactusShadow(-cxb, gv, 1.10, 1.5);
    float sh = saturate(shA + shB) * step(0.001, gv);
    col.rgb *= 1.0 - 0.60 * sh * lerp(0.6, 1.0, lyr);


    // --- Hai cây xương rồng pixel ---
    float yb = 0.095 * hh;
    float4 t;

    t = cactusPix(P, 0.845 * size.x, yb, 0.95);
    col = over(float4(t.rgb, t.a * 0.98), col);
    t = cactusPix(P, 0.165 * size.x, yb, 0.80);
    col = over(float4(t.rgb, t.a * 0.98), col);

    // --- Cánh đồng Lily: hai hàng hoa, đầu hoa nhảy theo phổ âm ---
    float3 warm = lerp(float3(1.0, 0.90, 0.80), colorC.rgb, 0.10);
    float3 lightTint = warm * lerp(0.55, 1.0, lyr);
    float cwB = hh * 0.30;
    float iB = floor(P.x / cwB);
    float4 lilyB = lilyHead(P, iB - 1.0, cwB, 0.075, 3.0, 0.20, lightTint * 0.70);
    lilyB = over(lilyHead(P, iB, cwB, 0.075, 3.0, 0.20, lightTint * 0.70), lilyB);
    lilyB = over(lilyHead(P, iB + 1.0, cwB, 0.075, 3.0, 0.20, lightTint * 0.70), lilyB);
    col = over(lilyB, col);
    float cwF = hh * 0.40;
    float iF = floor(P.x / cwF);
    float4 lilyF = lilyHead(P, iF - 1.0, cwF, 0.03, 8.0, 0.30, lightTint);
    lilyF = over(lilyHead(P, iF, cwF, 0.03, 8.0, 0.30, lightTint), lilyF);
    lilyF = over(lilyHead(P, iF + 1.0, cwF, 0.03, 8.0, 0.30, lightTint), lilyF);
    col = over(lilyF, col);

    // --- Hanafubuki: bão cánh hoa Lily bay từ nhiều hướng, đều trôi theo gió từ trái sang phải ---
    // Gió từ mép dưới taskbar thổi cánh hoa bay lên rồi trôi sang phải (hai lớp, nhanh chậm khác nhau)
    float4 pB1 = petalLayer(windWarp(P, 0.12 * hh, 0.0070, 1.1, 14.0), float2(hh * 1.5, hh * 1.15),
                            float2(105.0, 26.0), 7.0, 0.085, 0.55, pTint);
    pB1.a *= (1.0 - smoothstep(0.55, 1.0, y)) * 0.95 * lyA;
    col = over(pB1, col);
    float4 pB2 = petalLayer(windWarp(P, 0.16 * hh, 0.0055, 1.4, 20.0), float2(hh * 2.1, hh * 1.3),
                            float2(150.0, 40.0), 13.0, 0.105, 0.50, pTint);
    pB2.a *= (1.0 - smoothstep(0.65, 1.0, y)) * lyA;
    col = over(pB2, col);

    // Dòng cánh hoa tràn ra từ góc trái trên cùng, chếch xuống bên phải, nhạt dần; bên phải không có nguồn phát
    float4 pD1 = petalLayer(windWarp(P, 0.10 * hh, 0.0060, 1.2, 18.0), float2(hh * 1.8, hh * 1.2),
                            float2(235.0, -20.0), 19.0, 0.10, 0.70, pTint);
    pD1.a *= (1.0 - smoothstep(0.03, 0.58, uv.x)) * (0.55 + 0.45 * y) * lyA;
    col = over(pD1, col);
    float4 pD2 = petalLayer(windWarp(P, 0.10 * hh, 0.0075, 1.0, 12.0), float2(hh * 1.4, hh * 1.15),
                            float2(170.0, -9.0), 29.0, 0.075, 0.65, pTint * 0.92);
    pD2.a *= (1.0 - smoothstep(0.0, 0.36, uv.x)) * lyA;
    col = over(pD2, col);

    return paint(saturate(col.rgb), col.a);
}
