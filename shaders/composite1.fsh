#version 330 compatibility

/*
    Buffy Ultra - composite1 pass.

    Copies the lit scene to colortex0 and makes a wide bloom in colortex3
    (25 texture reads in two rings).
*/

uniform sampler2D colortex2;
uniform float viewWidth;
uniform float viewHeight;

/* RENDERTARGETS: 0,3 */
layout(location = 0) out vec4 fragColor;
layout(location = 1) out vec4 fragBloom;

in vec2 texcoord;

void main() {
    vec3 color = texture(colortex2, texcoord).rgb;
    fragColor = vec4(color, 1.0);

    vec2 px = vec2(1.0 / viewWidth, 1.0 / viewHeight);
    float thr = 0.62;

    vec3 bloom = vec3(0.0);
    float weight = 0.0;

    // Inner ring, 8 reads.
    for (int i = 0; i < 8; i++) {
        float a = float(i) * 0.7853981;
        vec2 off = vec2(cos(a), sin(a)) * 3.5 * px;
        bloom += max(texture(colortex2, texcoord + off).rgb - thr, 0.0);
        weight += 1.0;
    }

    // Outer ring, 16 reads.
    for (int i = 0; i < 16; i++) {
        float a = float(i) * 0.3926991 + 0.19;
        vec2 off = vec2(cos(a), sin(a)) * 12.0 * px;
        bloom += max(texture(colortex2, texcoord + off).rgb - thr, 0.0) * 0.6;
        weight += 0.6;
    }

    // The pixel itself counts a bit more.
    bloom += max(color - thr, 0.0) * 1.4;
    weight += 1.4;

    fragBloom = vec4(bloom / weight, 1.0);
}
