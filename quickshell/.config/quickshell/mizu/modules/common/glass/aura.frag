#version 440

// Gemini Live-style blurred color aura behind the compact media player card.
// Driven by real PipeWire FFT bands (bass / mid / treble) and lifted cover colors.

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

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 p = uv * size - size * 0.5;
    float d = roundedBoxSdf(p, size * 0.5, radius);
    float mask = 1.0 - smoothstep(-1.0, 1.0, d);
    if (mask <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    // Normalized coords: x in [-0.5*aspect, 0.5*aspect], y = 0 at bottom edge, 1 at top edge.
    float aspect = size.x / max(size.y, 1.0);
    float up = 1.0 - uv.y;
    float t = time * (0.95 + mid * 1.15);

    // Tuned from simulator: waveHeight=0.60 opacity=0.67 crest=0.50 blur=0.34
    float waveA = 0.22 + bass * 0.38
                + 0.07 * sin(uv.x * 5.2 + t * 1.35) * (0.4 + bass * 1.1)
                + 0.04 * sin(uv.x * 10.5 - t * 0.90) * (0.3 + mid * 1.0);
    float waveB = 0.18 + mid * 0.34
                + 0.08 * sin(uv.x * 6.8 - t * 1.65 + 1.7) * (0.4 + mid * 1.2)
                + 0.04 * cos(uv.x * 12.0 + t * 1.10) * (0.3 + treble * 0.9);
    float waveC = 0.14 + treble * 0.30
                + 0.06 * sin(uv.x * 9.4 + t * 2.10 + 3.2) * (0.4 + treble * 1.3);

    // Soft Gaussian falloff upward from each crest (blur=0.34 feather).
    float bandA = smoothstep(waveA + 0.34, waveA - 0.16, up);
    float bandB = smoothstep(waveB + 0.34, waveB - 0.16, up);
    float bandC = smoothstep(waveC + 0.32, waveC - 0.14, up);

    // Horizontal color pools drifting along the bottom edge so the spectrum shifts like Gemini Live.
    float shift = sin(t * 0.55) * 0.14;
    vec3 pool0 = mix(color0.rgb, color1.rgb, smoothstep(0.05, 0.55, uv.x + shift));
    vec3 pool1 = mix(color1.rgb, color2.rgb, smoothstep(0.25, 0.80, uv.x - shift * 0.8));
    vec3 pool2 = mix(color2.rgb, color3.rgb, smoothstep(0.45, 0.95, uv.x + shift * 0.6));

    float total = max(bandA + bandB + bandC, 0.001);
    vec3 waveColor = (pool0 * bandA + pool1 * bandB + pool2 * bandC) / total;

    // Luminous pastel crest glow along the upper silhouette so it reads clearly over dark glass.
    float crest = exp(-pow((up - max(waveA, waveB)) * 5.4, 2.0)) * (0.28 + bass * 0.42 + treble * 0.36) * 0.85;
    float baseGlow = exp(-up * 3.2) * (0.38 + bass * 0.45);
    vec3 rimColor = mix(mix(pool1, pool2, 0.5 + 0.5 * sin(uv.x * 4.5 + t * 1.6)), vec3(1.0), 0.32);

    float fill = clamp(max(max(bandA * 0.74, bandB * 0.66), bandC * 0.58) + baseGlow * 0.48, 0.0, 0.88);
    vec3 lit = waveColor * (0.95 + bass * 0.35 + mid * 0.25) + rimColor * crest * 1.15;
    float verticalBoost = mix(1.0, 0.86, smoothstep(0.60, 1.0, up));
    float a = clamp((fill + crest * 0.48) * verticalBoost * 0.90, 0.0, 0.72) * mask * energy * qt_Opacity;
    fragColor = vec4(lit * a, a);
}
