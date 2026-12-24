//! name: Chữ cháy
//! author: MusicBar
//! kind: lyrics
//! description: Hát tới đâu chữ bén lửa tới đó, trống dồn thì lửa bốc cao
//! stage: 1000x140 center
//! feedback: state
//! bloom: 0.5 0.75

// Hai dòng chữ nằm chồng khít lên nhau: dòng "shader" đưa cho đoạn code dưới làm củi (không hiện ra),
// dòng còn lại là chữ mà người ta đọc, nằm trước ngọn lửa.
//! text: line shader y=34 size=40 font=Montserrat weight=900 color=white shadow=none
//! text: line y=34 size=40 font=Montserrat weight=900 color=white sung=#FFF3B0>#FF8A1E>#E23B12 outline=3,#1C0905 shadow=0,2,4,#00000099 sing=fill in=fade,0.3,all

float hash(float2 p) { p = frac(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return frac(p.x * p.y); }

float noise(float2 p)
{
    float2 i = floor(p), f = frac(p);
    f = f * f * (3 - 2 * f);
    return lerp(lerp(hash(i), hash(i + float2(1, 0)), f.x), lerp(hash(i + float2(0, 1)), hash(i + 1), f.x), f.y);
}

float4 main(float2 uv : TEXCOORD) : COLOR
{
    float2 at = uv * size, px = 1 / size;
    if (statePass())
    {
        // Hơi nóng của khung hình trước bay lên, bị gió đẩy qua lại.
        float dt = clamp(frameDelta(), 0.004, 0.05);
        float wind = noise(float2(at.x * 0.035, at.y * 0.03 + time * 1.5)) + 0.5 * noise(float2(at.x * 0.09, at.y * 0.07 + time * 2.6)) - 0.75;
        float lift = (96 + 80 * beat) * dt;
        float2 from = at + float2(wind * 110 * dt, lift);
        float mid = (previous((from + float2(0, lift * 0.4)) * px).r + previous((from - float2(0, lift * 0.4)) * px).r) * 0.5;
        float left = previous((from - float2(1.2, 0)) * px).r, right = previous((from + float2(1.2, 0)) * px).r;
        // Hai bên mép nguội trước, nên lưỡi lửa càng lên cao càng nhọn.
        float heat = lerp(mid, (left + right) * 0.5, 0.12);
        heat = lerp(heat, min(mid, min(left, right)), saturate(dt * 26));
        // Chỗ nguội nhanh chỗ nguội chậm: đó là các lưỡi lửa cao thấp.
        float tongue = noise(float2(at.x * 0.075 + 31, at.y * 0.012 + time * 0.9)) * 0.65 + noise(float2(at.x * 0.17 + 5, at.y * 0.03 + time * 1.8)) * 0.35;
        heat = max(0, heat - dt * lerp(0.55, 5.2, smoothstep(0.28, 0.72, tongue)));
        // Củi: phần chữ đã hát, lập lòe từng chỗ.
        float wood = lyrics(uv).a * saturate(glyph(uv).z * 2.5);
        heat = max(heat, wood * (0.78 + 0.35 * noise(float2(at.x * 0.11, at.y * 0.09 + time * 3.1)) + 0.2 * beat));
        return float4(heat, 0, 0, 1);
    }
    float h = previous(uv).r;
    // Nguội là đỏ sẫm trong suốt, nóng dần qua cam tới vàng.
    float3 fire = lerp(float3(0.62, 0.05, 0.02), float3(1, 0.36, 0.04), smoothstep(0.08, 0.42, h));
    fire = lerp(fire, float3(1, 0.80, 0.30), smoothstep(0.42, 0.95, h));
    float solid = smoothstep(0.05, 0.36, h) * smoothstep(0, 0.08, uv.y);
    // Tàn lửa bay lên từ chữ đang hát.
    float sparks = 0;
    for (int i = 0; i < 9; i++)
    {
        float life = frac(time * 0.55 + i * 0.111), seed = floor(time * 0.55 + i * 0.111) * 7.0 + i;
        float x = lerp(wordBox().x, wordBox().z, hash(float2(seed, 1.3))) * size.x + sin(life * 9 + seed) * 5;
        float y = wordBox().y * size.y + 6 - life * (56 + 26 * hash(float2(seed, 5.1)));
        sparks += (1 - life) * smoothstep(2.1, 0.4, length(at - float2(x, y))) * singing();
    }
    float4 o = paint(fire, solid);
    return o + paint(float3(1, 0.72, 0.28), sparks) * (1 - o.a * 0.4);
}
