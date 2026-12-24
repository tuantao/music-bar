//! name: Chữ đựng nước
//! author: MusicBar
//! kind: lyrics
//! description: Mỗi con chữ là một chiếc ly, hát tới đâu rót nước màu ảnh bìa đầy tới đó
//! stage: 1000x104 center
//! bloom: 0.35 0.8

// Ba lớp chữ trùng khít nhau: thân ly sẫm ở sau, khuôn chữ đưa cho shader đổ nước vào, viền ly ở trước.
//! text: line back y=46 size=46 font=Nunito weight=900 color=#0E1330A8 outline=4.5,#0E1330 shadow=0,3,5,#00000080 in=rise,0.35,char
//! text: line shader y=46 size=46 font=Nunito weight=900 color=white shadow=none in=rise,0.35,char
//! text: line front y=46 size=46 font=Nunito weight=900 color=none outline=1.6,#FFFFFFE6 shadow=none in=rise,0.35,char

float hash(float2 p) { p = frac(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return frac(p.x * p.y); }

float4 main(float2 uv : TEXCOORD) : COLOR
{
    float glass = lyrics(uv).a;
    float4 g = glyph(uv);
    if (glass <= 0.004 || g.w < 0.5) return 0;
    float2 at = uv * size;
    // Chỗ này cao bao nhiêu trong chữ: 0 ở đáy, 1 ở đỉnh.
    float4 box = lineBox();
    float up = (box.w - uv.y) / max(box.w - box.y, 0.001);

    // Mặt nước: dâng theo phần đã hát của từng chữ, sóng sánh theo nhạc, chữ vừa rót xong còn chao.
    float swing = 0.012 + 0.05 * level + 0.05 * beat;
    float surface = g.z * 1.16 - 0.06 + (sin(at.x * 0.13 + time * 4.1 + g.y * 6) * 0.6 + sin(at.x * 0.31 - time * 5.7) * 0.4) * swing * saturate(g.z * 4);
    float depth = surface - up;
    float pixel = 1.5 / max((box.w - box.y) * size.y, 1);
    float water = smoothstep(-pixel, pixel, depth);
    if (g.z <= 0.001) water = 0;

    // Màu ảnh bìa chạy dọc câu hát, đáy sẫm, gần mặt nước sáng.
    float3 color = lerp(colorA.rgb, colorC.rgb, g.x);
    color = lerp(color, colorB.rgb, 0.35 * smoothstep(0.2, 0.9, depth));
    color = lerp(color * 1.08 + 0.05, color * 0.72, saturate(depth * 1.1));
    // Vệt nắng chéo trong nước.
    color += 0.10 * smoothstep(0.35, 0.5, sin((at.x + at.y * 0.6) * 0.09 + time * 0.8) * 0.5);
    // Bọt khí nổi lên.
    float bubbles = 0;
    for (int i = 0; i < 2; i++)
    {
        float cell = 9.0 + i * 5;
        float2 p = float2(at.x + i * 3.7, at.y + time * (15 + i * 9));
        float2 id = floor(p / cell);
        float2 c = (id + 0.25 + 0.5 * float2(hash(id + i), hash(id + 9.1 + i))) * cell;
        float r = (0.7 + 1.5 * hash(id + 4.4)) * step(0.45, hash(id + 2.2));
        float d = length(p - c);
        bubbles += smoothstep(r + 0.7, r, d) * smoothstep(r - 1.4, r, d);
    }
    color += bubbles * 0.5;
    // Đường sáng ngay mặt nước.
    color += smoothstep(1.7 * pixel, 0, abs(depth - 1.2 * pixel)) * 0.42 * saturate(g.z * 3);
    return paint(color, water * glass * 0.96);
}
