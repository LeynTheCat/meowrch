
#define CONTOUR_COUNT 15.0
#define LINE_WIDTH 0.035

vec3 hash33(vec3 p)
{
    p = vec3(
        dot(p, vec3(127.1, 311.7, 74.7)),
        dot(p, vec3(269.5, 183.3, 246.1)),
        dot(p, vec3(113.5, 271.9, 124.6))
    );

    return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}

float tetraNoise(vec2 o)
{
    vec3 p = vec3(
        o.x + 0.012 * iTime,
        o.y + 0.007 * iTime,
        0.004 * iTime
    );

    vec3 i = floor(p + dot(p, vec3(0.333333)));
    p -= i - dot(i, vec3(0.166667));

    vec3 i1 = step(p.yzx, p);
    vec3 i2 = max(i1, 1.0 - i1.zxy);

    i1 = min(i1, 1.0 - i1.zxy);

    vec3 p1 = p - i1 + 0.166667;
    vec3 p2 = p - i2 + 0.333333;
    vec3 p3 = p - 0.5;

    vec4 v = max(
        0.5 - vec4(
            dot(p, p),
            dot(p1, p1),
            dot(p2, p2),
            dot(p3, p3)
        ),
        0.0
    );

    vec4 d = vec4(
        dot(p, hash33(i)),
        dot(p1, hash33(i + i1)),
        dot(p2, hash33(i + i2)),
        dot(p3, hash33(i + 1.0))
    );

    return clamp(dot(d, v * v * v * 8.0) * 1.732 + 0.5, 0.0, 1.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    vec2 p = (fragCoord - 0.5 * iResolution.xy)
           / (0.5 * (iResolution.x + iResolution.y));

    p *= 2.5;

    float h = tetraNoise(p);

    float levels = h * CONTOUR_COUNT;

    float phase = fract(levels);
    float dist = min(phase, 1.0 - phase);

    float aa = max(fwidth(levels), 0.0005);

    float line = 1.0 - smoothstep(
        LINE_WIDTH,
        LINE_WIDTH + aa,
        dist
    );

    vec3 color = vec3(line);

    fragColor = vec4(color, 1.0);
}
