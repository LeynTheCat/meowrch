#define COLS 12.0
#define ROWS 6.0
#define CONNECT 1.35

vec2 particlePos(vec2 cell, float t)
{
    vec2 seed = cell + vec2(17.0, 31.0);

    vec2 a = nwHash22(seed) * 2.0 - 1.0;
    vec2 b = nwHash22(seed + vec2(13.7)) * 2.0 - 1.0;
    float speed = 0.12 + nwHash22(seed + vec2(5.1)).x * 0.10;

    float ft = t * speed;

    return cell + 0.5 + 0.32 * sin(ft + b * 5.0)
           + 0.16 * cos(ft * 0.7 + a.yx * 7.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    vec2 uv = fragCoord / iResolution.xy;
    vec2 grid = vec2(COLS, ROWS);
    vec2 gv = uv * grid;
    vec2 id = floor(gv);

    vec2 pts[9];

    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            int i = (y + 1) * 3 + (x + 1);
            pts[i] = particlePos(id + vec2(float(x), float(y)), iTime);
        }
    }

    vec3 col = vec3(0.0);

    for (int i = 0; i < 9; i++) {
        vec2 d = gv - pts[i];

        if (dot(d, d) < 0.0004) col += vec3(1.0);
    }

    for (int i = 0; i < 9; i++) {
        for (int j = i + 1; j < 9; j++) {
            vec2 ab = pts[j] - pts[i];
            float len2 = dot(ab, ab);

            if (len2 > CONNECT * CONNECT) continue;

            vec2 pa = gv - pts[i];

            if (dot(pa, pa) > 4.0 && dot(gv - pts[j], gv - pts[j]) > 4.0)
                continue;

            float h = clamp(dot(pa, ab) / len2, 0.0, 1.0);
            vec2 d = pa - ab * h;

            float line = 1.0 - smoothstep(0.006, 0.014, length(d));
            float fade = 1.0 - sqrt(len2) / CONNECT;

            col += vec3(line * fade * 0.65);
        }
    }

    if (iMouse.x > 1.0) {
        vec2 mouse = vec2(iMouse.x, iResolution.y - iMouse.y)
                     / iResolution.xy * grid;

        for (int i = 0; i < 9; i++) {
            vec2 ab = mouse - pts[i];
            float len2 = dot(ab, ab);

            if (len2 > CONNECT * CONNECT) continue;

            vec2 pa = gv - pts[i];

            if (dot(pa, pa) > 4.0 && dot(gv - mouse, gv - mouse) > 4.0)
                continue;

            float h = clamp(dot(pa, ab) / len2, 0.0, 1.0);
            vec2 d = pa - ab * h;

            float line = 1.0 - smoothstep(0.006, 0.014, length(d));
            float fade = 1.0 - sqrt(len2) / CONNECT;

            col += vec3(line * fade * 0.65);
        }
    }

    fragColor = vec4(min(col, 1.0), 1.0);
}
