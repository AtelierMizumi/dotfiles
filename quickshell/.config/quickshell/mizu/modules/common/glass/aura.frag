#version 440

// Continuous bottom-rising blurred audio wave ribbons (Gemini Live-style).
// Ported 1:1 from pixel-verified contact sheet (NO circles/bubbles, NO inverted smoothstep).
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

const float PI = 3.14159265;

float roundedBoxSdf(vec2 p, vec2 halfSize, float r) {
    vec2 q = abs(p) - (halfSize - vec2(r));
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

vec3 screenAdd(vec3 dst, vec3 src, float a) {
    vec3 s = clamp(src * a, 0.0, 1.0);
    return 1.0 - (1.0 - dst) * (1.0 - s);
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

    // Bottom-up coordinate: up = 0 at bottom edge, 1 at top edge.
    float up = 1.0 - uv.y;
    float t = time * 1.4;

    // Gentle horizontal envelope so waves crest naturally across the card width.
    float env = 0.55 + 0.45 * sin(uv.x * PI);
    float envMid = exp(-pow((uv.x - 0.5) / 0.42, 2.0));

    // 3 continuous traveling sine wave crests pushing upward from the bottom edge.
    float w1 = (0.10 + bass * 0.44 * env)
             + (0.04 + bass * 0.11) * sin(uv.x * 7.5 - t * 2.2)
             + (0.02 + mid  * 0.06) * sin(uv.x * 13.0 + t * 1.5);
    float w2 = (0.08 + mid * 0.38 * (0.45 + 0.55 * envMid))
             + (0.03 + mid * 0.09) * sin(uv.x * 10.5 + t * 2.8 + 1.4)
             + (0.015 + treble * 0.05) * cos(uv.x * 19.0 - t * 2.1);
    float w3 = (0.06 + treble * 0.32 * (0.5 + 0.5 * env))
             + (0.025 + treble * 0.08) * sin(uv.x * 15.0 - t * 3.4 + 2.6);

    // Valid lo < hi smoothstep: crisp-soft ribbon fill strictly below each crest (0 above).
    float fill1 = 1.0 - smoothstep(w1 - 0.08, w1 + 0.14, up);
    float fill2 = 1.0 - smoothstep(w2 - 0.07, w2 + 0.12, up);
    float fill3 = 1.0 - smoothstep(w3 - 0.06, w3 + 0.10, up);

    // Luminous blurred crest line hugging each wave horizon.
    float crest1 = exp(-pow((up - w1) / 0.065, 2.0)) * (0.35 + bass   * 0.55);
    float crest2 = exp(-pow((up - w2) / 0.055, 2.0)) * (0.30 + mid    * 0.55);
    float crest3 = exp(-pow((up - w3) / 0.045, 2.0)) * (0.25 + treble * 0.55);

    // Horizontal color sweep along each ribbon.
    float shift = 0.12 * sin(t * 0.7);
    vec3 g1 = mix(color0.rgb, color1.rgb, smoothstep(0.00, 0.85, uv.x + shift));
    vec3 g2 = mix(color1.rgb, color2.rgb, smoothstep(0.05, 0.90, uv.x - shift));
    vec3 g3 = mix(color2.rgb, color3.rgb, smoothstep(0.10, 0.95, uv.x + shift * 0.6));

    // Accumulate premultiplied luminous glow directly (do NOT double-multiply by alpha).
    float a1 = clamp(fill1 * 0.44 + crest1 * 0.66, 0.0, 1.0);
    float a2 = clamp(fill2 * 0.40 + crest2 * 0.62, 0.0, 1.0);
    float a3 = clamp(fill3 * 0.34 + crest3 * 0.56, 0.0, 1.0);
    float rimBot = exp(-up / 0.05) * (0.20 + bass * 0.45) * 0.45;

    vec3 col = vec3(0.0);
    col = screenAdd(col, g1, a1);
    col = screenAdd(col, g2, a2);
    col = screenAdd(col, g3, a3);
    col = screenAdd(col, mix(g1, g2, 0.4), rimBot);

    float alpha = 1.0 - (1.0 - a1 * 0.65) * (1.0 - a2 * 0.60) * (1.0 - a3 * 0.55) * (1.0 - rimBot * 0.50);
    alpha = clamp(alpha, 0.0, 0.86);

    float gate = mask * energy * qt_Opacity;
    fragColor = vec4(col * gate, alpha * gate);
}
