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

    // Three layered soft color wave crests rising from the bottom edge (organic waveform horizon, no hard bars).
    float waveA = 0.24 + bass * 0.44
                + 0.08 * sin(uv.x * 5.2 + t * 1.35) * (0.4 + bass * 1.2)
                + 0.05 * sin(uv.x * 10.5 - t * 0.90) * (0.3 + mid * 1.1);
    float waveB = 0.18 + mid * 0.40
                + 0.09 * sin(uv.x * 6.8 - t * 1.65 + 1.7) * (0.4 + mid * 1.3)
                + 0.04 * cos(uv.x * 12.0 + t * 1.10) * (0.3 + treble * 1.0);
    float waveC = 0.14 + treble * 0.36
                + 0.07 * sin(uv.x * 9.4 + t * 2.10 + 3.2) * (0.4 + treble * 1.4);

    // Soft Gaussian falloff upward from each crest so waves blend like blurred aurora.
    float bandA = smoothstep(waveA + 0.34, waveA - 0.16, up);
    float bandB = smoothstep(waveB + 0.28, waveB - 0.14, up);
    float bandC = smoothstep(waveC + 0.24, waveC - 0.12, up);

    // Horizontal color pools drifting along the bottom edge so the spectrum shifts like Gemini Live.
    float shift = sin(t * 0.55) * 0.14;
    vec3 pool0 = mix(color0.rgb, color1.rgb, smoothstep(0.05, 0.55, uv.x + shift));
    vec3 pool1 = mix(color1.rgb, color2.rgb, smoothstep(0.25, 0.80, uv.x - shift * 0.8));
    vec3 pool2 = mix(color2.rgb, color3.rgb, smoothstep(0.45, 0.95, uv.x + shift * 0.6));

    float total = max(bandA + bandB + bandC, 0.001);
    vec3 waveColor = (pool0 * bandA + pool1 * bandB + pool2 * bandC) / total;

    // Bright luminous crest glow along the upper silhouette of the waves + bottom floor glow.
    float crest = exp(-pow((up - max(waveA, waveB)) * 6.2, 2.0)) * (0.28 + bass * 0.42 + treble * 0.35);
    float baseGlow = exp(-up * 3.8) * (0.36 + bass * 0.45);
    vec3 rimColor = mix(pool1, pool2, 0.5 + 0.5 * sin(uv.x * 4.5 + t * 1.6));

    float fill = clamp(max(max(bandA * 0.72, bandB * 0.64), bandC * 0.58) + baseGlow * 0.45, 0.0, 0.92);
    vec3 lit = waveColor * (0.85 + bass * 0.35 + mid * 0.22) + rimColor * crest * 0.78;
    // Slight feather so the bottom edge melts brightly and top stays readable for white text.
    float verticalBoost = mix(1.0, 0.82, smoothstep(0.55, 1.0, up));
    float a = clamp((fill + crest * 0.38) * verticalBoost, 0.0, 0.88) * mask * energy * qt_Opacity;
    fragColor = vec4(lit * a, a);
}
