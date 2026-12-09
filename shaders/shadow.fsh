#version 330 compatibility

// Buffy Ultra - shadow pass fragment shader.
// The resolution and the distance of the shadow map live here.

const int shadowMapResolution = 2048;
const float shadowDistance = 192.0;
const float shadowDistanceRenderMul = 1.0;

uniform sampler2D gtexture;

in vec2 texcoord;
in vec4 vColor;
in float skipShadow;

layout(location = 0) out vec4 fragColor;

void main() {
    vec4 albedo = texture(gtexture, texcoord) * vColor;

    // Cutout blocks (leaves, crops, grass) must not cast a full shadow.
    if (albedo.a < 0.1) {
        discard;
    }
    if (skipShadow > 0.5) {
        discard;
    }

    fragColor = vec4(albedo.rgb, 1.0);
}
