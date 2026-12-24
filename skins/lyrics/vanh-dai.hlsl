//! name: Vành đai lời ca
//! author: MusicBar
//! kind: lyrics
//! description: Ảnh bìa hóa hành tinh, lời quấn quanh như vành đai sao Thổ, tới lượt thì bay về thành câu
//! stage: 1000x160 center
//! cover

// Chữ "move" ở dòng dưới nghĩa là: chỗ đứng của từng ký tự do hàm letter() trong file này quyết định.
//   hang=1.3: chữ của câu sau có mặt trên vành đai từ 1,3 giây trước
//   stay=0.9: hết câu còn 0,9 giây để letter() tiễn chữ đi
//! text: line move y=27 size=35 font=Lexend weight=700 color=white sung=#FFD98A now=#FFF3CF outline=3,#12132E shadow=0,2.5,4,#00000088 sing=char hang=1.3 stay=0.9 in=none out=none

static const float2 ring = float2(236, 25);
static const float tilt = -0.11;

float2 planet() { return float2(size.x * 0.5, size.y - 102 - 1.5 * sin(time * 0.9)); }
float2 turned(float2 p, float a) { return float2(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a)); }

// Chạy cho từng ký tự, mỗi khung hình một lần. Đọc l.since, l.age, l.home..., rồi ghi l.pos, l.scale, l.angle, l.depth, l.color.
void letter(inout Letter l)
{
    // Chỗ trên vành đai. z là gần hay xa: 1 ở ngay trước mặt, -1 ở khuất sau hành tinh.
    float place = (l.index + l.word) / (l.count + l.words);
    float a = time * 0.55 + l.lineNumber * 2.1 - place * 6.2832;
    float z = sin(a);
    // Câu sau bay ở vòng ngoài, tới câu của nó thì khép vào vòng trong.
    float wide = lerp(1.32, 1, smoothstep(-0.5, 0.4, l.age));
    float2 orbit = planet() + turned(float2(cos(a), z) * ring * wide, tilt);
    float near = 0.6 + 0.16 * z;

    // Bay về chỗ của mình, chạm đúng lúc được hát: lướt ngang trước, hạ xuống sau.
    float k = smoothstep(-0.85, 0, l.since);
    l.pos = lerp(orbit, l.home, float2(1 - (1 - k) * (1 - k), k * k));
    // Chữ nằm trên dải băng nên quay ngang thì mỏng đi, ra sau thì thấy mặt trái.
    l.scale = lerp(float2(near * z, near), 1 + 0.3 * exp(-max(l.since, 0) * 8), k);
    l.angle = lerp(degrees(tilt), 0, k) + 20 * sin(k * 3.1416) * (l.random - 0.5);
    // Số âm là ra sau những gì main() vẽ, tức là khuất sau hành tinh.
    l.depth = lerp(z, 1, k);
    l.color.rgb *= lerp(0.62 + 0.38 * saturate(z + 0.6), 1, k);
    l.color.a = smoothstep(-1.3, -0.7, l.age);

    // Hết câu: từng chữ bị hành tinh hút vào.
    float gone = saturate((-l.left - l.word / l.words * 0.25) / 0.6);
    gone *= gone;
    float2 pull = planet() - l.pos;
    l.pos += pull * gone + float2(-pull.y, pull.x) * 0.35 * sin(gone * 3.1416);
    l.scale *= 1 - 0.85 * gone;
    l.angle += 160 * gone * (l.random - 0.5);
    l.color.a *= 1 - smoothstep(0.75, 1, gone);
}

float4 over(float4 top, float4 under) { return top + under * (1 - top.a); }
float4 ink(float3 color, float alpha) { alpha = saturate(alpha); return float4(color * alpha, alpha); }

float4 main(float2 uv : TEXCOORD) : COLOR
{
    float2 at = uv * size - planet();
    float r = 37 * (1 + 0.045 * beat), d = length(at) / r;

    // Vành đai bụi, có rãnh như đĩa than; nửa trên nằm sau hành tinh.
    float2 q = turned(at, -tilt) / ring;
    float e = length(q);
    float soft = fwidth(e) + 0.002;
    float dust = smoothstep(0.80, 0.80 + soft, e) * (1 - smoothstep(1.17 - soft, 1.17, e));
    dust *= 0.30 + 0.26 * smoothstep(0.35, 0.65, 0.5 + 0.5 * sin(e * 120)) - 0.34 * smoothstep(0.02, 0.0, abs(e - 1.01));
    // Đốm sáng chạy trên vành đai theo nhạc.
    float turn = atan2(q.y, q.x) + time * 0.55;
    float spark = pow(0.5 + 0.5 * cos(turn * 3), 24) * (0.25 + 0.9 * level);
    float3 grit = lerp(colorB.rgb, colorC.rgb, saturate((e - 0.8) / 0.37));
    float4 belt = ink(lerp(grit, float3(1, 0.93, 0.8), 0.35 + 0.65 * spark), dust * (1 + spark));

    // Hành tinh: ảnh bìa bọc quanh một quả cầu đang quay.
    float4 globe = 0;
    if (d < 1.06)
    {
        float2 p = turned(at / r, -tilt * 2);
        float3 n = float3(p, sqrt(saturate(1 - dot(p, p))));
        float2 on = float2(atan2(n.x, n.z) / 3.1416 + time * 0.07, asin(clamp(n.y, -1, 1)) / 3.1416 + 0.5);
        on.x = abs(frac(on.x * 0.5) * 2 - 1);
        float3 skin = hasCover() ? cover(on).rgb : lerp(colorA.rgb, colorB.rgb, 0.5 + 0.5 * sin(on.y * 26 + 3 * sin(on.x * 6.28)));
        float light = saturate(dot(n, normalize(float3(-0.55, -0.62, 0.62))));
        skin *= 0.2 + 1.05 * light;
        // Bóng của vành đai đổ lên mình hành tinh, rìa có lớp khí mỏng.
        skin *= 1 - 0.35 * smoothstep(0.10, 0.02, abs(p.y - 0.30));
        skin += lerp(colorA.rgb, 1, 0.4) * pow(1 - n.z, 3) * (0.25 + 0.75 * light);
        globe = ink(skin, 1 - smoothstep(1 - 1.5 / r, 1, d));
    }
    // Quầng khí quanh hành tinh, thở theo nhạc.
    float air = exp(-max(d - 1, 0) * 7) * (0.35 + 0.45 * level + 0.35 * beat) * step(d, 2.4) * smoothstep(2.4, 1.6, d);
    float4 frame = over(globe, ink(lerp(colorA.rgb, 1, 0.25), air));
    return q.y < 0 ? over(frame, belt) : over(belt, frame);
}
