#version 330 compatibility

// Buffy Ultra - terrain. Vanilla lightmap plus a weak sun direction.

uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform vec3 sunPosition;
uniform mat4 gbufferModelViewInverse;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 fragColor;

in vec2 texcoord;
in vec2 lmcoord;
in vec4 vColor;
in vec3 worldNormal;

void main() {
    vec4 albedo = texture(gtexture, texcoord) * vColor;
    if (albedo.a < 0.1) {
        discard;
    }

    vec3 light = texture(lightmap, lmcoord).rgb;
    vec3 color = albedo.rgb * light;

    // The real shadows come later, in composite. This term only shapes faces.
    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float sunUp = smoothstep(0.0, 0.35, sunDir.y);
    float d = max(dot(worldNormal, sunDir), 0.0);
    color *= 1.0 + sunUp * (d - 0.55) * 0.22;

    fragColor = vec4(color, albedo.a);
}
