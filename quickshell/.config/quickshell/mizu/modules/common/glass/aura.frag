#version 440

// Bottom-rising Gemini Live-style audio aura behind DayPanel's compact player card.
// Faithful GLSL port of the simulator's 4 screen-blended elliptical bottom lobes + luminous crest curve.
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
    // Smooth Gaussian falloff matching canvas radial gradient + blur=0.34.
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

    // Pixel coordinates with origin at top-left (same as HTML canvas: y = 0 top, y = size.y bottom).
    vec2 px = uv * size;
    float w = size.x;
    float h = size.y;
    float t = time * 1.15;

    // Simulator parameters: waveHeight=0.60, opacity=0.67, crest=0.50, blur=0.34.
    const float WAVE_H = 0.60;
    const float BASE_OPACITY = 0.67;
    const float CREST_STRENGTH = 0.50;

    // 4 distinct bottom-anchored elliptical lobes (NOT averaged together — screen-blended!).
    vec2 c0 = vec2(w * (0.16 + 0.08 * sin(t * 0.90)),       h * 1.04);
    vec2 c1 = vec2(w * (0.42 + 0.10 * cos(t * 0.75 + 1.2)), h * 1.04);
    vec2 c2 = vec2(w * (0.68 + 0.09 * sin(t * 0.85 + 2.5)), h * 1.04);
    vec2 c3 = vec2(w * (0.86 + 0.07 * cos(t * 1.10 + 3.4)), h * 1.04);

    vec2 r0 = vec2(w * 0.34, h * (WAVE_H * (0.68 + bass   * 0.85) + 0.24));
    vec2 r1 = vec2(w * 0.32, h * (WAVE_H * (0.62 + mid    * 0.85) + 0.22));
    vec2 r2 = vec2(w * 0.30, h * (WAVE_H * (0.58 + treble * 0.85) + 0.20));
    vec2 r3 = vec2(w * 0.26, h * (WAVE_H * (0.54 + bass   * 0.75) + 0.18));

    float g0 = lobeGlow(px, c0, r0) * BASE_OPACITY * 0.98;
    float g1 = lobeGlow(px, c1, r1) * BASE_OPACITY * 0.94;
    float g2 = lobeGlow(px, c2, r2) * BASE_OPACITY * 0.90;
    float g3 = lobeGlow(px, c3, r3) * BASE_OPACITY * 0.84;

    // Accumulate distinct vibrant color pools via screen blend (preserves separate hues!).
    vec3 col = vec3(0.0);
    col = screenBlend(col, color0.rgb, g0);
    col = screenBlend(col, color1.rgb, g1);
    col = screenBlend(col, color2.rgb, g2);
    col = screenBlend(col, color3.rgb, g3);
    float alpha = clamp(1.0 - (1.0 - g0) * (1.0 - g1) * (1.0 - g2) * (1.0 - g3), 0.0, 0.82);

    // Undulating luminous crest wave line rising from the bottom (matching simulator stroke).
    float crestH = h * (WAVE_H * (0.48 + bass * 0.48 + mid * 0.18));
    float crestY = h - crestH * (0.72 + 0.22 * sin(uv.x * 5.6 + t * 2.1) + 0.14 * cos(uv.x * 9.8 - t * 1.6));
    float distToCrest = abs(px.y - crestY);
    float crestGlow = exp(-distToCrest * distToCrest / (2.0 * 9.0 * 9.0)) * CREST_STRENGTH * 0.95;

    vec3 crestCol = mix(color0.rgb, color1.rgb, smoothstep(0.0, 0.35, uv.x));
    crestCol = mix(crestCol, color2.rgb, smoothstep(0.35, 0.70, uv.x));
    crestCol = mix(crestCol, color3.rgb, smoothstep(0.70, 1.00, uv.x));
    crestCol = mix(crestCol, vec3(1.0), 0.28);

    col = screenBlend(col, crestCol, crestGlow);
    alpha = clamp(alpha + crestGlow * 0.55, 0.0, 0.88);

    // Keep the top edge clean so the cover art / title / buttons sit sharply over the glass.
    float finalA = alpha * mask * energy * qt_Opacity;
    fragColor = vec4(col * finalA, finalA);
}
