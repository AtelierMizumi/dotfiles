#version 440

// One glass pane: fill, corner and border from a single signed distance, so they cannot disagree.
// Bake it with scripts/dev/build-shaders.sh. Qt hands colours over with alpha already multiplied in.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float cornerRadius;
    float cornerPower;   // 2 = circle, about 2.6 = a corner that eases into the straight part
    float rimWidth;      // device pixels
    vec2 paneSize;
    vec4 tintA;          // at the top
    vec4 tintB;          // at the bottom
    vec4 rimColor;
};

void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * paneSize;
    // One device pixel in the pane's own units, at any monitor or item scale.
    float px = max(length(vec2(dFdx(p.x), dFdy(p.x))), 1e-4);

    vec2 halfSize = paneSize * 0.5;
    float r = clamp(cornerRadius, 0.001, max(0.001, min(halfSize.x, halfSize.y)));
    vec2 q = abs(p) - halfSize + r;

    float d;
    vec2 n;
    if (min(q.x, q.y) <= 0.0) {
        d = max(q.x, q.y) - r;
        n = q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
    } else {
        float k = pow(pow(q.x, cornerPower) + pow(q.y, cornerPower), 1.0 / cornerPower);
        vec2 g = pow(q / k, vec2(cornerPower - 1.0));
        float slope = max(length(g), 1e-4);
        d = (k - r) / slope;      // divided by the slope, the border is equally thick all the way round
        n = g / slope;
    }
    n *= sign(p + 1e-6);

    float body = clamp(0.5 - d / px, 0.0, 1.0);
    float line = body - clamp(0.5 - d / px - rimWidth, 0.0, 1.0);
    // Light from above: full at the top, a third at the sides, a little more at the bottom.
    float lit = 0.34 + 0.66 * smoothstep(0.0, 1.0, -n.y) + 0.22 * smoothstep(0.0, 1.0, n.y);

    vec4 fill = mix(tintA, tintB, qt_TexCoord0.y) * body;
    vec4 rim = rimColor * lit * line;
    vec4 color = rim + fill * (1.0 - rim.a);
    // Half a level of noise against bands in the wide, dark gradients.
    float noise = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
    color.rgb = clamp(color.rgb + noise / 255.0 * body, 0.0, 1.0);

    fragColor = (paneSize.x <= 0.0 || paneSize.y <= 0.0) ? vec4(0.0) : color * qt_Opacity;
}
