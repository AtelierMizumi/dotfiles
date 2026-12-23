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

    // Spatially separated frequency zones (tighter spread so bass/mid/treble read distinctly):
    // Left = bass, Center = mid, Right = treble, blended smoothly with zero hard edges.
    float wBass   = exp(-pow((uv.x - 0.18) / 0.24, 2.0));
    float wMid    = exp(-pow((uv.x - 0.50) / 0.22, 2.0));
    float wTreble = exp(-pow((uv.x - 0.82) / 0.24, 2.0));
    float wSum = max(wBass + wMid + wTreble, 0.001);
    float localBand = (bass * wBass + mid * wMid + treble * wTreble) / wSum;

    // Gentle low-frequency horizon tilt drifting slowly left <-> right.
    float tilt = (0.05 + mid * 0.08) * sin(uv.x * 2.8 + t)
               + (0.02 + treble * 0.06) * cos(uv.x * 4.4 - t * 1.25);

    // Local band energy pushes its own region of the soft curtain upward.
    float level = clamp(localBand * 1.10, 0.0, 1.15);
    float reach = 0.62 + level * 0.44;
    float raw = clamp((reach + tilt - up) / max(reach, 0.01), 0.0, 1.0);

    // Gentler power curve gives a thicker, softer gradient transition without harsh glare.
    float curtain = pow(raw, 1.45);

    // Horizontal color sweep tracks the 3 zones with tighter transitions.
    float drift = 0.08 * sin(t * 0.55);
    vec3 baseCol = mix(color0.rgb, color1.rgb, smoothstep(0.16, 0.56, uv.x + drift));
    baseCol = mix(baseCol, color2.rgb, smoothstep(0.48, 0.88, uv.x - drift * 0.5) * 0.85);

    // Softer Gemini Live vertical ramp: local band lifts its own bottom core cleanly.
    float coreMask = pow(clamp(1.0 - up / max(0.38 + localBand * 0.34, 0.01), 0.0, 1.0), 1.8);
    vec3 coreCol = mix(baseCol, vec3(1.0), 0.42);
    vec3 col = mix(baseCol * 0.90, coreCol, coreMask * (0.42 + localBand * 0.36));

    // Lower min & max brightness; stronger audio reactivity on each zone's floor.
    float alpha = clamp(curtain * (0.20 + level * 0.62) + coreMask * (0.04 + localBand * 0.32), 0.0, 0.62);

    // Half-level film dither against banding in wide dark gradients (matches glass.frag).
    float noise = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
    col = clamp(col + noise / 255.0, 0.0, 1.0);

    float gate = mask * energy * qt_Opacity;
    // Output premultiplied RGBA once (do NOT double-multiply alpha).
    fragColor = vec4(col * alpha * gate, alpha * gate);
}
