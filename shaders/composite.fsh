#version 330 compatibility

/*
    Buffy Ultra - composite pass.

    1. Soft shadows from the 2048 shadow map.
    2. Cheap SSAO in the corners.
    3. Screen space reflections on the water.

    Reads colortex0 (scene) and colortex1 (water normal + mask).
    Writes colortex2.
*/

uniform sampler2D colortex0;
uniform sampler2D colortex1;
uniform sampler2D depthtex0;
uniform sampler2D shadowtex0;

uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelView;
uniform mat4 gbufferModelViewInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;

uniform vec3 sunPosition;
uniform vec3 skyColor;
uniform float viewWidth;
uniform float viewHeight;
uniform float rainStrength;
uniform int isEyeInWater;

/* RENDERTARGETS: 2 */
layout(location = 0) out vec4 fragColor;

in vec2 texcoord;

// How bright a shadowed block stays. 1.0 means no shadow at all.
const float AMBIENT = 0.82;

vec3 viewPosFromDepth(vec2 uv, float d) {
    vec4 clip = vec4(uv * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
    vec4 view = gbufferProjectionInverse * clip;
    return view.xyz / view.w;
}

vec3 distortShadowClipPos(vec3 p) {
    float f = length(p.xy) + 0.1;
    p.xy /= f;
    p.z *= 0.5;
    return p;
}

float shadowTap(vec4 clip) {
    vec3 ndc = distortShadowClipPos(clip.xyz) / clip.w;
    vec3 sp = ndc * 0.5 + 0.5;

    if (sp.x < 0.0 || sp.x > 1.0 || sp.y < 0.0 || sp.y > 1.0 || sp.z > 1.0) {
        return 1.0;
    }
    return step(sp.z, texture(shadowtex0, sp.xy).r);
}

// Nine taps in a small square.
float softShadow(vec3 worldPos) {
    vec4 base = shadowProjection * (shadowModelView * vec4(worldPos, 1.0));
    base.z -= 0.0012;
    if (base.w <= 0.0) {
        return 1.0;
    }

    float size = 2.4 / 2048.0;
    float s = 0.0;
    s += shadowTap(base + vec4( size * base.w, 0.0, 0.0, 0.0));
    s += shadowTap(base + vec4(-size * base.w, 0.0, 0.0, 0.0));
    s += shadowTap(base + vec4(0.0,  size * base.w, 0.0, 0.0));
    s += shadowTap(base + vec4(0.0, -size * base.w, 0.0, 0.0));
    s += shadowTap(base + vec4( size * base.w,  size * base.w, 0.0, 0.0));
    s += shadowTap(base + vec4(-size * base.w,  size * base.w, 0.0, 0.0));
    s += shadowTap(base + vec4( size * base.w, -size * base.w, 0.0, 0.0));
    s += shadowTap(base + vec4(-size * base.w, -size * base.w, 0.0, 0.0));
    s += shadowTap(base);
    return s / 9.0;
}

// Small ambient occlusion from the depth buffer. No extra buffers needed.
float ambientOcclusion(vec2 uv, float depth, vec3 viewPos) {
    if (depth >= 1.0) {
        return 1.0;
    }

    vec3 n = normalize(cross(dFdx(viewPos), dFdy(viewPos)));
    if (dot(n, -normalize(viewPos)) < 0.0) {
        n = -n;
    }

    float radius = 0.85;
    float occ = 0.0;

    const vec2 dirs[8] = vec2[](
        vec2( 0.94,  0.34), vec2( 0.34,  0.94), vec2(-0.34,  0.94), vec2(-0.94,  0.34),
        vec2(-0.94, -0.34), vec2(-0.34, -0.94), vec2( 0.34, -0.94), vec2( 0.94, -0.34)
    );

    for (int i = 0; i < 8; i++) {
        vec2 off = dirs[i] * vec2(1.0 / viewWidth, 1.0 / viewHeight) * 26.0;
        float d = texture(depthtex0, uv + off).r;
        if (d >= 1.0) {
            continue;
        }
        vec3 p = viewPosFromDepth(uv + off, d);
        vec3 diff = p - viewPos;
        float len = length(diff);
        if (len < 0.0001 || len > radius * 4.0) {
            continue;
        }
        float facing = max(0.0, dot(n, diff / len));
        occ += facing * (1.0 - smoothstep(0.0, radius * 4.0, len));
    }

    float ao = 1.0 - occ * 0.035;
    return clamp(ao, 0.80, 1.0);
}

// Screen space reflection. Returns the sky color when it finds nothing.
vec3 traceReflection(vec3 origin, vec3 dir) {
    vec3 p = origin;
    float stepLen = 0.22;

    for (int i = 0; i < 28; i++) {
        p += dir * stepLen;
        stepLen *= 1.13;

        vec4 clip = gbufferProjection * vec4(p, 1.0);
        if (clip.w <= 0.0) {
            break;
        }
        vec3 ndc = clip.xyz / clip.w;
        vec2 suv = ndc.xy * 0.5 + 0.5;
        if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) {
            break;
        }
        if (length(p - origin) < 0.45) {
            continue;
        }

        float sd = texture(depthtex0, suv).r;
        float rz = ndc.z * 0.5 + 0.5;

        if (sd < 1.0 && rz > sd + 0.0004) {
            vec2 edge2 = min(suv, 1.0 - suv);
            float edge = smoothstep(0.0, 0.10, min(edge2.x, edge2.y));
            return mix(skyColor, texture(colortex0, suv).rgb, edge);
        }
    }

    return skyColor;
}

void main() {
    vec2 uv = texcoord;
    vec3 color = texture(colortex0, uv).rgb;
    float depth = texture(depthtex0, uv).r;
    vec3 viewPos = viewPosFromDepth(uv, depth);

    // ---- shadows ----
    if (depth < 1.0) {
        vec3 worldPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
        float sh = softShadow(worldPos);
        color *= mix(AMBIENT, 1.0, sh);
    }

    // ---- ambient occlusion ----
    if (isEyeInWater == 0) {
        color *= ambientOcclusion(uv, depth, viewPos);
    }

    // ---- water reflections ----
    vec4 waterData = texture(colortex1, uv);
    if (waterData.a > 0.5 && depth < 1.0 && isEyeInWater == 0) {
        vec3 worldNormal = normalize(waterData.rgb * 2.0 - 1.0);
        vec3 viewNormal = normalize(mat3(gbufferModelView) * worldNormal);
        vec3 rayDir = reflect(normalize(viewPos), viewNormal);

        vec3 refl = traceReflection(viewPos, rayDir);

        float fres = pow(1.0 - clamp(dot(-normalize(viewPos), viewNormal), 0.0, 1.0), 3.0);
        color = mix(color, refl, clamp(fres, 0.0, 1.0) * 0.55);
    }

    fragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
}
