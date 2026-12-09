#version 330 compatibility

// Buffy Ultra - shadow pass vertex shader.
// Iris renders the world from the sun here. Plants and water are skipped
// so that lake bottoms stay lit.

in vec2 mc_Entity;

out vec2 texcoord;
out vec4 vColor;
out float skipShadow;

vec3 distortShadowClipPos(vec3 p) {
    float f = length(p.xy) + 0.1;
    p.xy /= f;
    p.z *= 0.5;
    return p;
}

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    vColor = gl_Color;

    // ID 10005 is water, set in block.properties.
    int id = int(mc_Entity.x + 0.5);
    skipShadow = (id == 10005) ? 1.0 : 0.0;

    gl_Position = ftransform();
    gl_Position.xyz = distortShadowClipPos(gl_Position.xyz);
}
