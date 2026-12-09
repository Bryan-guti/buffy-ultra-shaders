#version 330 compatibility

// Buffy Ultra - composite1 pass vertex shader

out vec2 texcoord;

void main() {
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
}
