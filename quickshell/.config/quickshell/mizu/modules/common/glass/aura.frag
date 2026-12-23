#version 440

// True Gemini Live-style bottom light curtain (ported from AGSL RuntimeShader pattern).
// - One continuous vertical curtain anchored at the bottom edge (no bubbles, no harsh crest line).
// - White-pastel hot core at bottom -> rich cover color in mid -> exponential fade into dark glass.
// - Very low-frequency horizon tilt; real PipeWire FFT bands push height and core glow upward.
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
    float cornerPower;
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
    vec2 p = (uv - 0.5) * size;
    // Exact same superellipse SDF as glass.frag so corners hug GlassPane's rim with zero gap.
    float px = max(length(vec2(dFdx(p.x), dFdy(p.x))), 1e-4);
    vec2 halfSize = size * 0.5;
    float r = clamp(radius, 0.001, max(0.001, min(halfSize.x, halfSize.y)));
    vec2 q = abs(p) - halfSize + r;
    float d;
    if (min(q.x, q.y) <= 0.0) {
        d = max(q.x, q.y) - r;
    } else {
        float cp = max(cornerPower, 2.0);
        float k = pow(pow(q.x, cp) + pow(q.y, cp), 1.0 / cp);
        vec2 g = pow(q / k, vec2(cp - 1.0));
        d = (k - r) / max(length(g), 1e-4);
    }
    // Inset 1 device pixel inside GlassPane's lit border.
    float mask = clamp(0.5 - d / px - 1.0, 0.0, 1.0);
    if (mask <= 0.001) {
        fragColor = vec4(0.0);
        return;
    }

    // Bottom-up coordinate: up = 0 at bottom edge, 1 at top edge.
    float up = 1.0 - uv.y;
    float t = time * 0.85;

    // Gentle low-frequency horizon tilt drifting slowly left <-> right (like Gemini Live on iOS/Android).
    float tilt = (0.07 + mid * 0.12) * sin(uv.x * 2.8 + t)
               + (0.03 + treble * 0.08) * cos(uv.x * 4.4 - t * 1.25);

    // Real audio energy pushes the entire luminous curtain upward from the bottom edge.
    float level = clamp(bass * 0.62 + mid * 0.30 + treble * 0.18, 0.0, 1.2);
    float reach = 0.42 + level * 0.58; // calm bottom glow when quiet, surges cleanly toward top on beats.
    float raw = clamp((reach + tilt - up) / max(reach, 0.01), 0.0, 1.0);

    // Smooth exponential falloff: bright/dense at bottom, silky fade to zero at top (NO hard line).
    float curtain = pow(raw, 2.05);

    // Subtle horizontal color sweep across the cover's lifted hues (analogous, never muddy).
    float drift = 0.14 * sin(t * 0.65);
    vec3 baseCol = mix(color0.rgb, color1.rgb, smoothstep(0.05, 0.72, uv.x + drift));
    baseCol = mix(baseCol, color2.rgb, smoothstep(0.45, 1.00, uv.x - drift * 0.5) * 0.65);

    // Signature Gemini Live vertical ramp: deep cover color -> vivid mid -> white-pastel bottom core.
    float coreMask = pow(clamp(1.0 - up / max(0.28 + bass * 0.34, 0.01), 0.0, 1.0), 2.2);
    vec3 coreCol = mix(baseCol, vec3(1.0), 0.76);
    vec3 col = mix(baseCol * 1.08, coreCol, coreMask * (0.68 + bass * 0.32));

    // Gentle bottom-edge bloom + soft top feather to preserve crisp white player text.
    float alpha = clamp(curtain * (0.62 + level * 0.32) + coreMask * (0.18 + bass * 0.24), 0.0, 0.90);

    // Half-level film dither against banding in wide dark gradients (matches glass.frag).
    float noise = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
    col = clamp(col + noise / 255.0, 0.0, 1.0);

    float gate = mask * energy * qt_Opacity;
    // Output premultiplied RGBA once (do NOT double-multiply alpha).
    fragColor = vec4(col * alpha * gate, alpha * gate);
}
