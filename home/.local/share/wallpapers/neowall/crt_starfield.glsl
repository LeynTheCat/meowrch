const float STEPS = 200.0;

const vec3 stars[10] = vec3[10](
    vec3(0.1, 0.4, 0.01),
    vec3(0.2, 0.1, 0.005),
    vec3(0.6, 0.335, 0.007),
    vec3(0.7, 0.05, 0.013),
    vec3(0.9, 0.5, 0.012),
    vec3(0.333, 0.01, 0.004),
    vec3(0.94, 0.1, 0.007),
    vec3(0.15, 0.23, 0.013),
    vec3(0.01, 0.02, 0.008),
    vec3(0.1, 0.4, 0.01)
);

float getNoise(vec2 uv, float t)
{
    float noise = nwGradNoise(uv * 2.0 + vec2(t));
    noise += 0.2 * nwGradNoise(vec2(uv.x * 6.0 + t, uv.y * 6.0));

    return noise * 0.5 + 0.5;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    vec2 center = 0.5 * iResolution.xy;
    vec2 dir = center - fragCoord.xy;

    float curveFactor = pow(5.0 * length(dir) / iResolution.x, 4.0);
    vec2 curvedUV = (fragCoord.xy - curveFactor * dir / max(length(dir), 1e-4))
                    / iResolution.x;

    float t = iTime * 0.01;
    float noise = getNoise(curvedUV, t);

    float v = 0.0;
    if (mod(noise * STEPS, 20.0) <= 1.0) v = 1.0;

    vec3 col = nwHsv2rgb(vec3(
        mix(0.7, 0.89, fragCoord.y / iResolution.y),
        0.5,
        v
    ));

    for (int i = 0; i < stars.length(); i++) {
        vec2 star = vec2(
            mod(t + stars[i].x, 1.1),
            mod(t + stars[i].y, 1.1 * iResolution.y / iResolution.x)
        );

        if (distance(curvedUV.xy, star) < stars[i].z) col = vec3(1.0);
    }

    if (mod(curvedUV.x, 0.1) < 0.001) col += vec3(0.3);
    if (mod(curvedUV.y + iResolution.y / iResolution.x * 0.035, 0.1) < 0.001)
        col += vec3(0.3);

    col *= 0.7 + fragCoord.y / iResolution.y * 0.3;
    col += nwHash21(fragCoord.xy) * 0.1;

    fragColor = vec4(col, 1.0);
}
