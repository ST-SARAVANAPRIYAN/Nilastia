#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 resolution;
    vec4 primaryColor;
    vec4 secondaryColor;
    float time;
    float style;
    float rounding;
    float spacing;
    float blurEnabled;
    float barCount;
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

float sampleSmooth(float t, float count) {
    float f = clamp(t, 0.0, 1.0) * (count - 1.0);
    int i0 = int(floor(f));
    int i1 = min(int(count) - 1, i0 + 1);
    float frac = f - float(i0);
    float s = frac * frac * (3.0 - 2.0 * frac);
    return mix(getBar(i0), getBar(i1), s);
}

float sdRoundedBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + vec2(r);
    return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 px = uv * resolution;
    float h = resolution.y;
    float w = resolution.x;

    // yB: 0 at bottom, 1 at top
    float yB = 1.0 - uv.y;
    vec4 col = mix(secondaryColor, primaryColor, clamp(yB * 1.15, 0.0, 1.0));
    float alpha = 0.0;
    float glow = 0.0;

    int mode = int(style + 0.5);
    float count = clamp(barCount, 4.0, 32.0);

    if (mode == 3) {
        // Bass Pulse Aura: rich, clearly visible dual-layer horizon aura
        float bass = (bars0.x + bars0.y + bars0.z + bars0.w) * 0.25;
        float mid = (bars2.x + bars2.y + bars3.x + bars3.y) * 0.25;
        float high = (bars5.x + bars5.y + bars6.x + bars6.y) * 0.25;
        float centerDist = abs(uv.x - 0.5) * 2.0;
        float wave = 0.06 * sin(uv.x * 10.0 + time * 2.4) * (0.35 + mid)
                   + 0.03 * cos(uv.x * 22.0 - time * 3.1) * (0.2 + high);
        float horizon = clamp(0.16 + bass * 0.52 + wave - centerDist * 0.08, 0.04, 0.85);
        float d = max(0.0, yB - horizon);
        float body = exp(-d * 4.8) * (0.48 + 0.52 * bass);
        float crest = (1.0 - smoothstep(0.0, 0.035, abs(yB - horizon))) * (0.55 + 0.45 * bass);
        alpha = clamp(body + crest * 0.65, 0.0, 1.0);
        col = mix(secondaryColor, primaryColor, clamp(bass * 0.8 + yB * 0.7, 0.0, 1.0));
    } else if (mode == 1) {
        // Seamless Flowing Mirror Wave (zero gap in the middle)
        float mirFrac = 1.0 - abs(uv.x - 0.5) * 2.0;
        float val = sampleSmooth(mirFrac, count);
        float wave = 0.016 * sin(mirFrac * 14.0 - time * 3.0) * (0.25 + val);
        float targetY = clamp(0.04 + val * 0.84 + wave, 0.02, 0.96);
        float dist = abs(yB - targetY);
        float lineMask = 1.0 - smoothstep(0.008, 0.024, dist);
        float fillMask = (yB < targetY) ? (0.24 + 0.42 * (yB / max(0.01, targetY))) : 0.0;
        glow = (blurEnabled > 0.5) ? exp(-dist * 24.0) * 0.5 : 0.0;
        alpha = clamp(max(lineMask, fillMask) + glow, 0.0, 1.0);
    } else {
        // Mode 0: Smooth Gradient Bars, Mode 2: Segmented Cyber Bars
        float sideFrac = -1.0;
        float sideX = 0.0;
        float sideW = w * 0.48;
        if (uv.x <= 0.48) {
            sideFrac = uv.x / 0.48;
            sideX = px.x;
        } else if (uv.x >= 0.52) {
            sideFrac = (1.0 - uv.x) / 0.48;
            sideX = w - px.x;
        }

        if (sideFrac >= 0.0) {
            float slotW = sideW / count;
            float idxF = floor(sideX / slotW);
            int idx = int(clamp(idxF, 0.0, count - 1.0));
            float val = clamp(getBar(idx), 0.02, 1.0);
            float barH = val * h * 0.92;
            float gap = clamp(spacing * 3.0, 2.0, slotW * 0.45);
            float barW = max(2.0, slotW - gap);
            float r = min(rounding * 4.0, barW * 0.5);

            vec2 center = vec2((idxF + 0.5) * slotW, h - barH * 0.5);
            vec2 p = vec2(sideX, px.y) - center;
            float d = sdRoundedBox(p, vec2(barW * 0.5, barH * 0.5), r);
            float barMask = 1.0 - smoothstep(-0.75, 0.75, d);

            if (mode == 2) {
                float segH = 8.0;
                float seg = mod(h - px.y, segH);
                barMask *= step(2.0, seg);
            }

            if (blurEnabled > 0.5 && d > 0.0) {
                glow = exp(-d * 0.08) * 0.35 * val;
            }
            alpha = clamp(barMask + glow, 0.0, 1.0);
        }
    }

    float edgeFade = smoothstep(0.0, 0.025, uv.x) * smoothstep(1.0, 0.975, uv.x);
    float baseAlpha = (mode == 3) ? max(0.85, col.a) : col.a;
    float finalAlpha = alpha * baseAlpha * qt_Opacity * edgeFade;
    fragColor = vec4(col.rgb * finalAlpha, finalAlpha);
}
