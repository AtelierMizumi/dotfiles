#version 440

// Bottom-anchored blurred audio aura (Gemini Live-style):
// - Soft fading top into dark glass, richer/deeper toward bottom edge (no hard crest line).
// - Wide dynamic amplitude driven directly by real PipeWire bass / mid / treble bands.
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
    // Soft feathered falloff so tops melt into glass with zero harsh edge.
    return exp(-r2 * 2.1);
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
    float up = 1.0 - uv.y; // 0 at bottom edge, 1 at top edge
    float t = time * (0.75 + mid * 0.9);

    // Subtle horizontal drift; vertical surge comes strongly from real FFT bands.
    vec2 c0 = vec2(w * (0.16 + 0.06 * sin(t * 0.85)),       h * 1.06);
    vec2 c1 = vec2(w * (0.42 + 0.07 * cos(t * 0.70 + 1.2)), h * 1.06);
    vec2 c2 = vec2(w * (0.68 + 0.07 * sin(t * 0.80 + 2.5)), h * 1.06);
    vec2 c3 = vec2(w * (0.88 + 0.05 * cos(t * 1.05 + 3.4)), h * 1.06);

    // Low calm idle floor, large real-time beat surge.
    vec2 r0 = vec2(w * (0.28 + bass   * 0.14), h * (0.18 + bass   * 0.78));
    vec2 r1 = vec2(w * (0.26 + mid    * 0.14), h * (0.15 + mid    * 0.82));
    vec2 r2 = vec2(w * (0.24 + treble * 0.12), h * (0.13 + treble * 0.78));
    vec2 r3 = vec2(w * (0.22 + bass   * 0.12), h * (0.14 + bass   * 0.70));

    // Intensity also breathes sharply with each band so beats visibly light up.
    float g0 = lobeGlow(px, c0, r0) * (0.28 + bass   * 0.68);
    float g1 = lobeGlow(px, c1, r1) * (0.24 + mid    * 0.68);
    float g2 = lobeGlow(px, c2, r2) * (0.22 + treble * 0.68);
    float g3 = lobeGlow(px, c3, r3) * (0.24 + bass   * 0.62);

    vec3 col = vec3(0.0);
    col = screenBlend(col, color0.rgb, g0);
    col = screenBlend(col, color1.rgb, g1);
    col = screenBlend(col, color2.rgb, g2);
    col = screenBlend(col, color3.rgb, g3);

    // Very soft bottom-anchored feather: deep/rich at the bottom, fades smoothly to 0 upward (NO harsh crest line).
    float verticalDepth = pow(clamp(1.0 - up * 0.92, 0.0, 1.0), 1.35);
    float floorBoost = exp(-up * 4.5) * (0.16 + bass * 0.36);

    vec3 floorCol = mix(color0.rgb, color2.rgb, uv.x);
    col = screenBlend(col, floorCol, floorBoost * 0.55);
    col *= verticalDepth;

    float alpha = clamp((1.0 - (1.0 - g0) * (1.0 - g1) * (1.0 - g2) * (1.0 - g3)) * verticalDepth + floorBoost * 0.35, 0.0, 0.80);

    float gate = mask * energy * qt_Opacity;
    fragColor = vec4(col * gate, alpha * gate);
}
