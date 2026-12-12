#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    vec4 primaryColor;
    vec4 secondaryColor;
    float innerRadius;
    float maxMagnitude;
    float barCount;
    float rounded;
    vec4 bars0;
    vec4 bars1;
    vec4 bars2;
    vec4 bars3;
    vec4 bars4;
    vec4 bars5;
    vec4 bars6;
    vec4 bars7;
};

float getBar(int idx) {
    int i = clamp(idx, 0, 31);
    int g = i / 4;
    int r = i - g * 4;
    vec4 v = vec4(0.0);
    if (g == 0) v = bars0;
    else if (g == 1) v = bars1;
    else if (g == 2) v = bars2;
    else if (g == 3) v = bars3;
    else if (g == 4) v = bars4;
    else if (g == 5) v = bars5;
    else if (g == 6) v = bars6;
    else v = bars7;
    if (r == 0) return v.x;
    if (r == 1) return v.y;
    if (r == 2) return v.z;
    return v.w;
}

void main() {
    vec2 p = (qt_TexCoord0 - vec2(0.5)) * resolution;
    float dist = length(p);
    float count = clamp(barCount, 4.0, 32.0);

    if (dist < innerRadius - 2.0 || dist > innerRadius + maxMagnitude + 4.0) {
        fragColor = vec4(0.0);
        return;
    }

    float angle = atan(p.y, p.x);
    if (angle < 0.0) angle += 6.28318530718;
    float sector = 6.28318530718 / count;
    float idxF = floor(angle / sector);
    int idx = int(clamp(idxF, 0.0, count - 1.0));
    float centerAngle = (idxF + 0.5) * sector;

    // Local coordinates rotated to bar radial axis
    float ca = cos(centerAngle);
    float sa = sin(centerAngle);
    vec2 lp = vec2(p.x * ca + p.y * sa, -p.x * sa + p.y * ca);

    float val = clamp(getBar(idx), 0.02, 1.0);
    float barLen = val * maxMagnitude;
    float arcW = (innerRadius + barLen * 0.35) * sector * 0.56;
    float halfW = max(1.5, arcW * 0.5);
    float r = (rounded > 0.5) ? halfW : 0.5;

    vec2 boxCenter = vec2(innerRadius + barLen * 0.5, 0.0);
    vec2 q = abs(lp - boxCenter) - vec2(barLen * 0.5, halfW) + vec2(r);
    float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;

    float mask = 1.0 - smoothstep(-0.75, 0.75, d);
    float radialT = clamp((dist - innerRadius) / max(1.0, maxMagnitude), 0.0, 1.0);
    vec4 col = mix(primaryColor, secondaryColor, radialT * 0.6);
    float finalAlpha = mask * col.a * qt_Opacity;
    fragColor = vec4(col.rgb * finalAlpha, finalAlpha);
}
