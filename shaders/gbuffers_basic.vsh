#version 330 compatibility

// Buffy Ultra - basic geometry (lines, debug overlay, sky fallback)

out vec4 vColor;

void main() {
    gl_Position = ftransform();
    vColor = gl_Color;
}
