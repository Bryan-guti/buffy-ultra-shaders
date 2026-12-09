#version 330 compatibility

// Buffy Ultra - water and other translucent blocks.

uniform mat4 gbufferModelViewInverse;

out vec2 texcoord;
out vec2 lmcoord;
out vec4 vColor;
out vec3 worldPos;
out vec3 worldNormal;

void main() {
    gl_Position = ftransform();
    vColor = gl_Color;

    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;

    vec4 viewPos = gl_ModelViewMatrix * gl_Vertex;
    worldPos = (gbufferModelViewInverse * viewPos).xyz;

    vec3 n = gl_NormalMatrix * gl_Normal;
    if (length(n) > 0.0001) {
        worldNormal = normalize(mat3(gbufferModelViewInverse) * n);
    } else {
        worldNormal = vec3(0.0, 1.0, 0.0);
    }
}
