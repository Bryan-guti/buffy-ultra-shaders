#version 330 compatibility

/*
    Buffy Ultra - water and other translucent blocks.

    The top of the water moves up and down, so the surface has real waves
    and not only a painted normal. Lava is not touched here.
*/

uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform float frameTimeCounter;

in vec2 mc_Entity;

out vec2 texcoord;
out vec2 lmcoord;
out vec4 vColor;
out vec3 worldPos;
out vec3 worldNormal;

void main() {
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    vColor = gl_Color;

    vec4 viewPos = gl_ModelViewMatrix * gl_Vertex;
    worldPos = (gbufferModelViewInverse * viewPos).xyz;

    vec3 n = gl_NormalMatrix * gl_Normal;
    if (length(n) > 0.0001) {
        worldNormal = normalize(mat3(gbufferModelViewInverse) * n);
    } else {
        worldNormal = vec3(0.0, 1.0, 0.0);
    }

    // ID 10005 is water, set in block.properties.
    int id = int(mc_Entity.x + 0.5);
    gl_Position = gl_ProjectionMatrix * viewPos;

    if (id == 10005 && worldNormal.y > 0.6) {
        float t = frameTimeCounter;
        vec2 p = worldPos.xz;

        // Three slow waves, all with a different size and speed.
        float w = sin(p.x * 0.9 + t * 1.6) * 0.055
                + sin(p.y * 1.3 - t * 2.1) * 0.035
                + sin((p.x + p.y) * 0.45 + t * 1.1) * 0.045;

        worldPos.y += w;
        viewPos = gbufferModelView * vec4(worldPos, 1.0);
        gl_Position = gl_ProjectionMatrix * viewPos;
    }
}
