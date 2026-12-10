#version 330 compatibility

/*
    Buffy Ultra - terrain.

    Adds to the vanilla look:
    1. A sharper texture, so stone, wood and dirt show more detail.
    2. Relief light: the texture takes light as if it had bumps.
    3. A very small colour change per block, so big walls are not flat.
    4. Heat on lava: the cracks move and the block glows and breathes.
    5. The vanilla lightmap and a weak sun direction, as before.
*/

uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform vec3 sunPosition;
uniform mat4 gbufferModelViewInverse;
uniform float frameTimeCounter;

/* RENDERTARGETS: 0 */
layout(location = 0) out vec4 fragColor;

in vec2 texcoord;
in vec2 lmcoord;
in vec4 vColor;
in vec3 worldNormal;
in vec3 worldPos;
flat in int blockId;

float luma(vec3 c) {
    return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void main() {
    // One screen pixel in texture space. Used to read the near pixels.
    // The clamp keeps far blocks sharp and stops the relief from shaking.
    vec2 tx = clamp(fwidth(texcoord), vec2(0.0004), vec2(0.02));
    float closeUp = 1.0 - smoothstep(0.004, 0.02, max(tx.x, tx.y));

    bool lava = (blockId == 10007);

    // Lava: the picture moves a little, as if it were boiling.
    vec2 uv = texcoord;
    if (lava) {
        float t = frameTimeCounter;
        uv += vec2(sin(t * 1.30 + worldPos.z * 1.7 + worldPos.y * 0.9),
                   cos(t * 1.10 + worldPos.x * 1.5 - worldPos.y * 1.1)) * 0.018;
    }

    vec4 center = texture(gtexture, uv);
    vec3 left = texture(gtexture, uv - vec2(tx.x, 0.0)).rgb;
    vec3 right = texture(gtexture, uv + vec2(tx.x, 0.0)).rgb;
    vec3 down = texture(gtexture, uv - vec2(0.0, tx.y)).rgb;
    vec3 up = texture(gtexture, uv + vec2(0.0, tx.y)).rgb;

    // 1. Sharpen. The weights add up to 1, so the brightness stays the same.
    vec3 albedo = center.rgb * 1.9 - (left + right + down + up) * 0.225;
    albedo = clamp(albedo, 0.0, 1.0) * vColor.rgb;

    if (center.a * vColor.a < 0.1) {
        discard;
    }

    vec3 light = texture(lightmap, lmcoord).rgb;
    vec3 color = albedo * light;

    vec3 n = normalize(worldNormal);

    // 2. Relief light. The change of brightness inside the texture leans the
    // face a little, so the sun touches the high parts of the texture.
    vec2 grad = vec2(luma(right) - luma(left), luma(up) - luma(down)) * 2.0 * closeUp;
    vec3 refAxis = abs(n.y) > 0.92 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0);
    vec3 tang = normalize(cross(refAxis, n));
    vec3 bitan = cross(n, tang);
    vec3 nDetail = normalize(n + (tang * grad.x + bitan * grad.y) * 0.9);

    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    float sunUp = smoothstep(0.0, 0.35, sunDir.y);

    float d = max(dot(n, sunDir), 0.0);
    float dDetail = max(dot(nDetail, sunDir), 0.0);

    // Soft shape of the faces, as before.
    color *= 1.0 + sunUp * (d - 0.55) * 0.22;

    // The relief, by sun light and by sky light.
    color *= 1.0 + sunUp * (dDetail - d) * 0.60;
    color *= 1.0 + (dDetail - d) * 0.30 * clamp(lmcoord.y, 0.0, 1.0);

    // 3. A small colour change per block. Life on big surfaces.
    float h = hash(floor(worldPos.xz) + floor(worldPos.y) * 3.7);
    color *= 0.982 + 0.036 * h;

    // 4. Heat on lava. It glows, it breathes, and the edges are warmer.
    if (lava) {
        float t = frameTimeCounter;
        float breathe = 0.5 + 0.5 * sin(t * 1.7 + worldPos.x * 0.6 + worldPos.z * 0.45);
        float crack = clamp(luma(albedo) * 1.6, 0.0, 1.0);

        color *= 1.18 + 0.16 * breathe;
        color += vec3(0.34, 0.10, 0.01) * (0.35 + 0.65 * breathe);
        color += vec3(1.00, 0.42, 0.06) * crack * 0.22 * (0.6 + 0.4 * breathe);
        color = clamp(color, 0.0, 1.0);
    }

    fragColor = vec4(color, center.a * vColor.a);
}
