#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 velocity;
};

layout(binding = 1) uniform sampler2D source;

void main() {
    float speed = length(velocity);
    if (speed < 0.0004) {
        fragColor = texture(source, qt_TexCoord0) * qt_Opacity;
        return;
    }

    // Clamp max UV streak to prevent extreme smearing on sudden jumps
    vec2 clampedVel = velocity * min(1.0, 0.12 / max(speed, 0.0001));
    vec2 stepUv = clampedVel * 0.50;

    // Centered 5-tap symmetric directional blur (premultiplied-alpha safe)
    vec4 acc = texture(source, qt_TexCoord0) * 0.30;
    acc += texture(source, clamp(qt_TexCoord0 - stepUv, 0.0, 1.0)) * 0.22;
    acc += texture(source, clamp(qt_TexCoord0 + stepUv, 0.0, 1.0)) * 0.22;
    acc += texture(source, clamp(qt_TexCoord0 - stepUv * 2.0, 0.0, 1.0)) * 0.13;
    acc += texture(source, clamp(qt_TexCoord0 + stepUv * 2.0, 0.0, 1.0)) * 0.13;

    fragColor = acc * qt_Opacity;
}
