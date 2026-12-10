#version 330 compatibility

// Buffy Ultra - terrain. Vanilla transform plus wind on plants and leaves.

uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform float frameTimeCounter;

in vec2 mc_Entity;

out vec2 texcoord;
out vec2 lmcoord;
out vec4 vColor;
out vec3 worldNormal;
out vec3 worldPos;
flat out int blockId;

void main() {
    vec4 viewPos = gl_ModelViewMatrix * gl_Vertex;
    vec3 wPos = (gbufferModelViewInverse * viewPos).xyz;

    // IDs 10001-10004 are plants and 10006 is tree leaves, set in block.properties.
    int id = int(mc_Entity.x + 0.5);
    bool plant = (id >= 10001 && id <= 10004);
    bool leaf = (id == 10006);

    // The fragment shader needs the id to heat the lava.
    blockId = id;

    if (plant) {
        float h = clamp(wPos.y - floor(wPos.y), 0.0, 1.0);
        float amp = 0.075 * (0.25 + 0.75 * h);
        float t = frameTimeCounter;
        wPos.x += sin(wPos.x * 0.8 + wPos.z * 0.6 + t * 1.9) * amp;
        wPos.z += cos(wPos.z * 0.7 - wPos.x * 0.5 + t * 1.5) * amp * 0.8;
        wPos.y += sin(wPos.x * 1.3 + t * 2.2) * amp * 0.25;
        viewPos = gbufferModelView * vec4(wPos, 1.0);
    }

    // Leaves move a little. The wind comes in slow gusts, not all at once.
    if (leaf) {
        float t = frameTimeCounter;
        float amp = 0.030;
        float gust = 0.65 + 0.35 * sin(t * 0.35 + wPos.x * 0.05 + wPos.z * 0.04);
        wPos.x += sin(wPos.z * 1.7 + wPos.y * 0.9 + t * 1.6) * amp * gust;
        wPos.y += sin(wPos.x * 2.1 + t * 1.3) * amp * 0.50 * gust;
        wPos.z += cos(wPos.x * 1.5 - wPos.y * 0.7 + t * 1.9) * amp * 0.80 * gust;
        viewPos = gbufferModelView * vec4(wPos, 1.0);
    }

    gl_Position = gl_ProjectionMatrix * viewPos;
    vColor = gl_Color;

    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;

    worldPos = wPos;

    vec3 n = gl_NormalMatrix * gl_Normal;
    if (length(n) > 0.0001) {
        worldNormal = normalize(mat3(gbufferModelViewInverse) * n);
    } else {
        worldNormal = vec3(0.0, 1.0, 0.0);
    }
}
