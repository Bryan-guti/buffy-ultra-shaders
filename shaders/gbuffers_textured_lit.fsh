#version 330 compatibility

// Buffy Ultra - lit geometry. Light comes from the vanilla lightmap.

uniform sampler2D gtexture;
uniform sampler2D lightmap;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 fragColor;

in vec2 texcoord;
in vec2 lmcoord;
in vec4 vColor;

void main() {
    vec4 albedo = texture(gtexture, texcoord) * vColor;
    if (albedo.a < 0.02) {
        discard;
    }

    vec3 light = texture(lightmap, lmcoord).rgb;
    fragColor = vec4(albedo.rgb * light, albedo.a);
}
