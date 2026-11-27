#define PI 3.14159265359

float stars(vec2 uv)
{
    vec2 gv = fract(uv * 180.0) - 0.5;
    vec2 id = floor(uv * 180.0);

    float rnd = nwHash21(id);
    float d = length(gv);

    float star = smoothstep(0.045, 0.0, d);
    star *= step(0.992, rnd);

    float twinkle = 0.6 + 0.4 * sin(iTime * (1.0 + rnd * 3.0) + rnd * 100.0);

    return star * twinkle;
}

vec3 palette(float t)
{
    vec3 a = vec3(0.035, 0.025, 0.10);
    vec3 b = vec3(0.12, 0.30, 0.38);
    vec3 c = vec3(1.00, 0.65, 0.85);
    vec3 d = vec3(0.15, 0.25, 0.45);

    return a + b * cos(2.0 * PI * (c * t + d));
}

void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    vec2 uv = fragCoord / iResolution.xy;
    vec2 p = (fragCoord - 0.5 * iResolution.xy) / iResolution.y;
    float t = iTime * 0.055;

    vec2 q = vec2(
        nwFbm(p * 1.8 + vec2(t, 0.0), 4),
        nwFbm(p * 1.8 + vec2(5.2, -t * 0.8), 4)
    );

    vec2 r = vec2(
        nwFbm(p * 2.4 + 4.0 * q + vec2(1.7, 9.2) + t, 3),
        nwFbm(p * 2.4 + 4.0 * q + vec2(8.3, 2.8) - t, 3)
    );

    vec2 warped = p + (r - 0.5) * 0.9;

    float cloud = nwFbm(warped * 2.4 + t * 0.3, 4);
    float cloud2 = nwFbm(warped * 4.0 - t * 0.2, 3);

    float density = smoothstep(0.30, 0.72, cloud * 0.72 + cloud2 * 0.28);

    float veins = 1.0 - abs(nwFbm(warped * 4.0 + q * 2.0, 3) * 2.0 - 1.0);
    veins = pow(veins, 4.0);

    float colorShift = cloud * 0.65 + cloud2 * 0.25 + q.x * 0.15;

    vec3 col = palette(colorShift * 0.85 + 0.15);

    vec3 deep = vec3(0.008, 0.009, 0.025);
    vec3 nebula = col * density;

    col = deep + nebula * 1.5;
    col += vec3(0.05, 0.65, 0.85) * veins * density * 0.16;
    col += vec3(0.55, 0.12, 0.85) * pow(density, 2.0) * 0.3;

    float glow = exp(-length(p + vec2(0.18, 0.08)) * 2.5);
    col += vec3(0.12, 0.22, 0.45) * glow * 0.12;
    col += vec3(0.65, 0.78, 1.0) * stars(uv) * 0.8;

    float vignette = 1.0 - smoothstep(0.35, 1.05, length(p));
    col *= vignette;

    col = col / (1.0 + col);

    fragColor = vec4(col, 1.0);
}
