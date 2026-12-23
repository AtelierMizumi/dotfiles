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

    // Normalized aspect-corrected space for smooth circular blobs.
    float aspect = size.x / max(size.y, 1.0);
    vec2 q = vec2((uv.x - 0.5) * aspect, uv.y - 0.5);

    float t = time * (0.75 + mid * 0.85);
    float swell = 1.0 + bass * 0.52;
    float drift = 0.24 + mid * 0.16;

    // 4 drifting Gaussian aura lobes.
    vec2 c0 = vec2(-0.55 * aspect * 0.52 + sin(t * 0.90) * drift, 0.18 + cos(t * 0.72) * 0.16);
    vec2 c1 = vec2( 0.10 + cos(t * 0.63 + 1.4) * drift, -0.14 + sin(t * 0.85 + 0.7) * 0.18);
    vec2 c2 = vec2( 0.55 * aspect * 0.52 + sin(t * 0.77 + 2.6) * drift, 0.12 + cos(t * 0.68 + 1.9) * 0.18);
    vec2 c3 = vec2( sin(t * 0.51 + 4.1) * drift * 1.4, 0.28 + cos(t * 0.95 + 2.2) * 0.10);

    float r0 = (0.72 + bass * 0.28) * swell;
    float r1 = (0.64 + mid * 0.24);
    float r2 = (0.68 + treble * 0.24);
    float r3 = (0.58 + bass * 0.30);

    float w0 = exp(-dot(q - c0, q - c0) / (r0 * r0 * 0.55));
    float w1 = exp(-dot(q - c1, q - c1) / (r1 * r1 * 0.55));
    float w2 = exp(-dot(q - c2, q - c2) / (r2 * r2 * 0.55));
    float w3 = exp(-dot(q - c3, q - c3) / (r3 * r3 * 0.55));

    float sumW = max(w0 + w1 + w2 + w3, 0.001);
    vec3 aura = (color0.rgb * w0 + color1.rgb * w1 + color2.rgb * w2 + color3.rgb * w3) / sumW;

    // Gentle luminous rim bloom reacting to treble.
    float rim = exp(-abs(d) * 0.16) * (0.20 + treble * 0.55);
    vec3 rimColor = mix(color1.rgb, color2.rgb, 0.5 + 0.5 * sin(uv.x * 4.2 + t * 1.4));

    float bodyAlpha = (0.26 + bass * 0.22 + mid * 0.14) * clamp(sumW * 0.52, 0.0, 1.0);
    // Slight dark floor mix keeps white player text legible over bright covers.
    vec3 lit = aura * (0.72 + bass * 0.28 + treble * 0.18) + rimColor * rim * 0.65;
    float a = clamp(bodyAlpha + rim * 0.32, 0.0, 0.78) * mask * energy * qt_Opacity;
    fragColor = vec4(lit * a, a);
}
