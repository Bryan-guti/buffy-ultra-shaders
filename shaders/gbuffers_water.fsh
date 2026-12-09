#version 330 compatibility

/*
    Buffy Ultra - water.

    Four moving wave layers plus rain ripples make the normal.
    The normal and a mask go to colortex1, so composite.fsh can add
    screen space reflections on top.
*/

uniform sampler2D gtexture;
uniform sampler2D lightmap;
uniform sampler2D shadowtex0;

uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 skyColor;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float viewWidth;
uniform float viewHeight;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;

/* RENDERTARGETS: 0,1 */
layout(location = 0) out vec4 fragColor;
layout(location = 1) out vec4 fragWater;

in vec2 texcoord;
in vec2 lmcoord;
in vec4 vColor;
in vec3 worldPos;
in vec3 worldNormal;

vec3 distortShadowClipPos(vec3 p) {
    float f = length(p.xy) + 0.1;
    p.xy /= f;
    p.z *= 0.5;
    return p;
}

float shadowAt(vec3 feetPos) {
    vec4 clip = shadowProjection * (shadowModelView * vec4(feetPos, 1.0));
    clip.z -= 0.0012;
    vec3 ndc = distortShadowClipPos(clip.xyz) / clip.w;
    vec3 sp = ndc * 0.5 + 0.5;

    if (sp.x < 0.0 || sp.x > 1.0 || sp.y < 0.0 || sp.y > 1.0 || sp.z > 1.0) {
        return 1.0;
    }

    float texel = 1.6 / 2048.0;
    float s = 0.0;
    s += step(sp.z, texture(shadowtex0, sp.xy + vec2(0.0, 0.0)).r);
    s += step(sp.z, texture(shadowtex0, sp.xy + vec2(texel, 0.0)).r);
    s += step(sp.z, texture(shadowtex0, sp.xy + vec2(-texel, 0.0)).r);
    s += step(sp.z, texture(shadowtex0, sp.xy + vec2(0.0, texel)).r);
    s += step(sp.z, texture(shadowtex0, sp.xy + vec2(0.0, -texel)).r);
    return s * 0.2;
}

vec3 waveNormal(vec3 base, vec3 pos) {
    float t = frameTimeCounter;
    vec2 p = pos.xz;
    vec2 g = vec2(0.0);

    g += vec2( 0.75,  0.35) * cos(dot(p, vec2( 0.75,  0.35)) * 0.55 + t * 1.10) * 0.50;
    g += vec2(-0.42,  0.68) * cos(dot(p, vec2(-0.42,  0.68)) * 0.95 + t * 1.70) * 0.36;
    g += vec2( 0.30, -0.82) * cos(dot(p, vec2( 0.30, -0.82)) * 1.80 + t * 2.40) * 0.25;
    g += vec2(-0.88, -0.25) * cos(dot(p, vec2(-0.88, -0.25)) * 3.30 + t * 3.30) * 0.14;

    // Rain makes small fast rings.
    g += rainStrength * vec2(cos(p.y * 6.0 + t * 9.0), cos(p.x * 6.0 - t * 8.0)) * 0.22;

    return normalize(base + vec3(g.x, 0.0, g.y) * 0.20);
}

void main() {
    vec4 albedo = texture(gtexture, texcoord) * vColor;
    vec3 light = texture(lightmap, lmcoord).rgb;

    vec3 n = waveNormal(normalize(worldNormal), worldPos);

    // Eye direction in world space, from the screen position.
    vec2 uv = gl_FragCoord.xy / vec2(viewWidth, viewHeight);
    vec4 clip = vec4(uv * 2.0 - 1.0, gl_FragCoord.z * 2.0 - 1.0, 1.0);
    vec4 vpos = gbufferProjectionInverse * clip;
    vec3 viewDir = normalize(mat3(gbufferModelViewInverse) * normalize(vpos.xyz / vpos.w));

    vec3 sunDir = normalize(mat3(gbufferModelViewInverse) * sunPosition);
    vec3 moonDir = normalize(mat3(gbufferModelViewInverse) * moonPosition);

    float sunUp = smoothstep(-0.05, 0.22, sunDir.y);
    float moonUp = smoothstep(-0.05, 0.15, moonDir.y);

    float sunShade = shadowAt(worldPos);
    float moonShade = sunShade;

    vec3 color = albedo.rgb * light;

    // Sky reflection, stronger at shallow angles.
    float fres = pow(1.0 - clamp(dot(-viewDir, n), 0.0, 1.0), 3.0);
    vec3 skyRefl = skyColor * (0.9 + 0.5 * max(dot(n, sunDir), 0.0));
    color = mix(color, skyRefl, clamp(fres, 0.0, 1.0) * 0.62);

    // Sun glint.
    vec3 halfSun = normalize(sunDir - viewDir);
    float specSun = pow(max(dot(n, halfSun), 0.0), 320.0);
    color += vec3(1.0, 0.93, 0.78) * specSun * 3.0 * sunUp * sunShade;

    // Moon glint.
    vec3 halfMoon = normalize(moonDir - viewDir);
    float specMoon = pow(max(dot(n, halfMoon), 0.0), 200.0);
    color += vec3(0.70, 0.82, 1.0) * specMoon * 1.6 * moonUp * moonShade;

    // Very soft bright band where the sky meets the water.
    color += skyColor * pow(fres, 6.0) * 0.25;

    fragColor = vec4(color, albedo.a);
    fragWater = vec4(n * 0.5 + 0.5, 1.0);
}
