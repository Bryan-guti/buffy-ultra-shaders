#version 330 compatibility

// Buffy Ultra - lit geometry:
// entities, hand, most particles, weather.

out vec2 texcoord;
out vec2 lmcoord;
out vec4 vColor;

void main() {
    gl_Position = ftransform();
    vColor = gl_Color;
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
}
