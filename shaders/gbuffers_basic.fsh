#version 330 compatibility

// Buffy Ultra - basic geometry (no texture)

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 fragColor;

in vec4 vColor;

void main() {
    fragColor = vColor;
}
