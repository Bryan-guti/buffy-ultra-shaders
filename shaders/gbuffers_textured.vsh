#version 330 compatibility

// Buffy Ultra - textured geometry without lightmap:
// clouds, sun, moon, world border, unlit particles.

out vec2 texcoord;
out vec4 vColor;

void main() {
    gl_Position = ftransform();
    vColor = gl_Color;
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
}
