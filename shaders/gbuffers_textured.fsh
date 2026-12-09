#version 330 compatibility

// Buffy Ultra - textured geometry without lightmap

uniform sampler2D gtexture;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 fragColor;

in vec2 texcoord;
in vec4 vColor;

void main() {
    vec4 color = texture(gtexture, texcoord) * vColor;
    if (color.a < 0.02) {
        discard;
    }
    fragColor = color;
}
