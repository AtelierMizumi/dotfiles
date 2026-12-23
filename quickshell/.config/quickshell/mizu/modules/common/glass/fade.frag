#version 440

// Text that is longer than its place fades out at the end instead of being cut or pushing anything (Slot.qml).

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float fadeFrom;   // 0..1, where the fade starts
};
layout(binding = 1) uniform sampler2D source;

void main() {
    float keep = 1.0 - smoothstep(fadeFrom, 1.0, qt_TexCoord0.x);
    fragColor = texture(source, qt_TexCoord0) * keep * qt_Opacity;
}
