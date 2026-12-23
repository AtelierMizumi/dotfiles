#version 440

// 1:1 GLSL port of media-aura-simulator.html with the user's chosen parameters:
// preset=#2 waveHeight=0.60 opacity=0.67 crest=0.50 blur=0.34
// Outputs premultiplied RGBA without double-multiplying alpha.
// Bake with: bash scripts/dev/build-shaders.sh

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float bass;
    float mid;
    float treble;
    float energy;
    float radius;
    vec2 size;
    vec4 color0;
    vec4 color1;
    vec4 color2;
    vec4 color3;
};

float roundedBoxSdf(vec2 p, vec2 halfSize, float r) {
    vec2 q = abs(p) - (halfSize - vec2(r));
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec3 screenBlend(vec3 dst, vec3 src, float alpha) {
    vec3 s = clamp(src * alpha, 0.0, 1.0);
    return 1.0 - (1.0 - dst) * (1.0 - s);
}

float lobeGlow(vec2 px, vec2 center, vec2 radii) {
    vec2 d = (px - center) / max(radii, vec2(1.0));
    float r2 = dot(d, d);
    return exp(-r2 * 1.95);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = (uv - 0.5) * size;
    float sd = roundedBoxSdf(p, size * 0.5, radius);
    float mask = 1.0 - smoothstep(-1.0, 1.0, sd);
    if (mask <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 px = uv * size;
    float w = size.x;
    float h = size.y;
    float t = time * 1.15;

    const float WAVE_H = 0.60;
    const float BASE_OPACITY = 0.67;
    const float CREST_STRENGTH = 0.50;

    // 4 bottom-anchored elliptical lobes from media-aura-simulator.html.
    vec2 c0 = vec2(w * (0.18 + 0.08 * sin(t * 0.90)),       h * 1.04);
    vec2 c1 = vec2(w * (0.44 + 0.10 * cos(t * 0.75 + 1.2)), h * 1.04);
    vec2 c2 = vec2(w * (0.70 + 0.09 * sin(t * 0.85 + 2.5)), h * 1.04);
    vec2 c3 = vec2(w * (0.86 + 0.07 * cos(t * 1.10 + 3.4)), h * 1.04);

    vec2 r0 = vec2(w * 0.34, h * (WAVE_H * (0.55 + bass   * 0.58) + 0.20));
    vec2 r1 = vec2(w * 0.32, h * (WAVE_H * (0.48 + mid    * 0.62) + 0.18));
    vec2 r2 = vec2(w * 0.30, h * (WAVE_H * (0.45 + treble * 0.62) + 0.16));
    vec2 r3 = vec2(w * 0.26, h * (WAVE_H * (0.40 + bass   * 0.50) + 0.15));

    float g0 = lobeGlow(px, c0, r0) * BASE_OPACITY * 0.95;
    float g1 = lobeGlow(px, c1, r1) * BASE_OPACITY * 0.90;
    float g2 = lobeGlow(px, c2, r2) * BASE_OPACITY * 0.85;
    float g3 = lobeGlow(px, c3, r3) * BASE_OPACITY * 0.78;

    // Screen blend keeps each color pool distinct (no double alpha multiply).
    vec3 col = vec3(0.0);
    col = screenBlend(col, color0.rgb, g0);
    col = screenBlend(col, color1.rgb, g1);
    col = screenBlend(col, color2.rgb, g2);
    col = screenBlend(col, color3.rgb, g3);
    float alpha = clamp(1.0 - (1.0 - g0) * (1.0 - g1) * (1.0 - g2) * (1.0 - g3), 0.0, 0.78);

    // Undulating crest glow matching simulator stroke.
    float crestH = h * (WAVE_H * (0.50 + bass * 0.42));
    float crestY = h - crestH * (0.72 + 0.22 * sin(uv.x * 5.6 + t * 2.1) + 0.14 * cos(uv.x * 9.8 - t * 1.6));
    float distToCrest = abs(px.y - crestY);
    float crestGlow = exp(-distToCrest * distToCrest / (2.0 * 9.0 * 9.0)) * CREST_STRENGTH * 0.65;

    vec3 crestCol = mix(color0.rgb, color1.rgb, smoothstep(0.0, 0.35, uv.x));
    crestCol = mix(crestCol, color2.rgb, smoothstep(0.35, 0.70, uv.x));
    crestCol = mix(crestCol, color3.rgb, smoothstep(0.70, 1.00, uv.x));

    col = screenBlend(col, crestCol, crestGlow);
    alpha = clamp(alpha + crestGlow * 0.45, 0.0, 0.84);

    float gate = mask * energy * qt_Opacity;
    fragColor = vec4(col * gate, alpha * gate);
}
