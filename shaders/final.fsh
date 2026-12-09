#version 330 compatibility

/*
    Buffy Ultra - final pass. It does all the screen work in one place:
    shadows, ambient occlusion, water reflections, bloom, light shafts,
    sky, fog, grade.

    It reads colortex0 (the scene drawn by the gbuffers) and writes
    to the screen. No extra buffer is needed, so there is nothing
    that can be lost between passes.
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
uniform vec3 moonPosition;
uniform vec3 skyColor;
uniform vec3 fogColor;
uniform float viewWidth;
uniform float viewHeight;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float far;
uniform int isEyeInWater;

layout(location = 0) out vec4 fragColor;

in vec2 texcoord;

// How bright a shadowed block stays. 1.0 means no shadow at all.
const float AMBIENT = 0.84;

vec3 toWorld(vec3 viewDir) {
    return normalize(mat3(gbufferModelViewInverse) * viewDir);
}

vec3 viewPosFromDepth(vec2 uv, float d) {
    vec4 clip = vec4(uv * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
    vec4 view = gbufferProjectionInverse * clip;
    return view.xyz / view.w;
}

vec3 screenDir(vec2 uv, float depth) {
    return toWorld(viewPosFromDepth(uv, depth));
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
    s += shadowTap(base);
    s += shadowTap(base + vec4( size * base.w, 0.0, 0.0, 0.0));
    s += shadowTap(base + vec4(-size * base.w, 0.0, 0.0, 0.0));
    s += shadowTap(base + vec4(0.0,  size * base.w, 0.0, 0.0));
    s += shadowTap(base + vec4(0.0, -size * base.w, 0.0, 0.0));
    s += shadowTap(base + vec4( size * base.w,  size * base.w, 0.0, 0.0));
    s += shadowTap(base + vec4(-size * base.w,  size * base.w, 0.0, 0.0));
    s += shadowTap(base + vec4( size * base.w, -size * base.w, 0.0, 0.0));
    s += shadowTap(base + vec4(-size * base.w, -size * base.w, 0.0, 0.0));
    return s / 9.0;
}

// Small ambient occlusion from the depth buffer.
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

    for (int i = 0; i < 8; i++) {
        float a = float(i) * 0.7853981 + 0.39;
        vec2 off = vec2(cos(a), sin(a)) * vec2(1.0 / viewWidth, 1.0 / viewHeight) * 26.0;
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

    return clamp(1.0 - occ * 0.035, 0.80, 1.0);
}

// Screen space reflection. Returns the sky color when it finds nothing.
vec3 traceReflection(vec3 origin, vec3 dir) {
    vec3 p = origin;
    float stepLen = 0.22;

    for (int i = 0; i < 24; i++) {
        p += dir * stepLen;
        stepLen *= 1.15;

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

// Only the bright part of the scene makes bloom.
vec3 brightAt(vec2 uv) {
    vec3 c = texture(colortex0, clamp(uv, 0.0, 1.0)).rgb;
    return max(c - 0.62, 0.0);
}

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(41.31, 289.17))) * 43758.5453);
}

vec3 stars(vec3 dir) {
    if (dir.y < 0.02) {
        return vec3(0.0);
    }

    vec2 grid = vec2(atan(dir.z, dir.x) * 9.0, dir.y * 160.0);
    vec2 cell = floor(grid);
    float r = hash21(cell);

    if (r < 0.972) {
        return vec3(0.0);
    }

    vec2 f = fract(grid) - 0.5;
    float bright = smoothstep(0.22, 0.0, length(f)) * (0.4 + 0.6 * hash21(cell + 7.13));
    float twinkle = 0.75 + 0.25 * sin(frameTimeCounter * 2.0 + r * 60.0);
    return vec3(0.95, 0.97, 1.0) * bright * twinkle * 1.6;
}

vec3 skyGradient(vec3 dir) {
    float up = clamp(dir.y, 0.0, 1.0);

    vec3 horizon = skyColor;
    vec3 zenith = skyColor * vec3(0.44, 0.68, 1.14);
    vec3 col = mix(horizon, zenith, pow(up, 0.40));
    col = mix(fogColor, col, smoothstep(-0.12, 0.03, dir.y));

    vec3 sunDir = toWorld(sunPosition);
    vec3 moonDir = toWorld(moonPosition);

    float sunUp = smoothstep(-0.10, 0.28, sunDir.y);
    vec3 sunTint = mix(vec3(1.00, 0.50, 0.20), vec3(1.00, 0.95, 0.84), sunUp);
    float sd = max(dot(dir, sunDir), 0.0);

    col += sunTint * (pow(sd, 8.0) * 0.18 + pow(sd, 64.0) * 0.45) * sunUp;
    col += sunTint * smoothstep(0.99955, 0.99985, sd) * 1.8 * sunUp;

    float moonUp = smoothstep(-0.05, 0.15, moonDir.y);
    float md = max(dot(dir, moonDir), 0.0);
    col += vec3(0.55, 0.66, 1.00) * pow(md, 150.0) * 0.8 * moonUp;
    col += vec3(0.92, 0.95, 1.00) * smoothstep(0.99965, 0.99990, md) * 1.5 * moonUp;

    float night = 1.0 - smoothstep(-0.02, 0.18, sunDir.y);
    col += stars(dir) * night * (1.0 - rainStrength) * smoothstep(0.0, 0.25, dir.y);

    float grey = dot(col, vec3(0.299, 0.587, 0.114));
    col = mix(col, vec3(grey) * 0.92, rainStrength * 0.55);

    return col;
}

void main() {
    vec2 uv = texcoord;
    vec3 color = texture(colortex0, uv).rgb;
    float depth = texture(depthtex0, uv).r;
    vec3 viewPos = viewPosFromDepth(uv, depth);
    vec2 px = vec2(1.0 / viewWidth, 1.0 / viewHeight);

    vec3 sunDir = toWorld(sunPosition);

    // ---- bloom: 24 reads in two rings ----
    vec3 bloom = brightAt(uv) * 1.4;
    float weight = 1.4;

    for (int i = 0; i < 8; i++) {
        float a = float(i) * 0.7853981;
        bloom += brightAt(uv + vec2(cos(a), sin(a)) * 4.0 * px);
        weight += 1.0;
    }
    for (int i = 0; i < 16; i++) {
        float a = float(i) * 0.3926991 + 0.19;
        bloom += brightAt(uv + vec2(cos(a), sin(a)) * 13.0 * px) * 0.55;
        weight += 0.55;
    }
    bloom /= weight;

    // ---- light shafts toward the sun ----
    vec3 rays = vec3(0.0);
    float sunUp = smoothstep(-0.05, 0.20, sunDir.y);
    vec4 sunClip = gbufferProjection * vec4(sunPosition, 1.0);

    if (sunClip.w > 0.0 && sunUp > 0.01) {
        vec2 sunUV = sunClip.xy / sunClip.w * 0.5 + 0.5;
        float inView = step(0.0, sunUV.x) * step(sunUV.x, 1.0) * step(0.0, sunUV.y) * step(sunUV.y, 1.0);

        if (inView > 0.5) {
            vec2 dir = (sunUV - uv) * 0.85;
            float wsum = 0.0;

            for (int i = 0; i < 14; i++) {
                float t = float(i) / 14.0;
                float w = 1.0 - t * 0.85;
                rays += brightAt(uv + dir * t) * w;
                wsum += w;
            }
            rays /= max(wsum, 0.0001);
        }
    }

    // ---- shadows and corners on solid ground ----
    if (depth < 1.0) {
        vec3 worldPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
        float sh = softShadow(worldPos);
        color *= mix(AMBIENT, 1.0, sh);
        if (isEyeInWater == 0) {
            color *= ambientOcclusion(uv, depth, viewPos);
        }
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

    // ---- sky and distance fog ----
    if (depth > 0.9999 && isEyeInWater == 0) {
        color = skyGradient(screenDir(uv, 1.0));
    } else {
        float dist = length(viewPos);
        float fog = smoothstep(far * 0.58, far * 0.99, dist);
        color = mix(color, fogColor, fog * 0.85);
    }

    if (isEyeInWater == 1) {
        float dist = length(viewPos);
        vec3 waterFog = vec3(0.09, 0.26, 0.40);
        color = mix(color, waterFog, clamp(1.0 - exp(-dist * 0.10), 0.0, 1.0));
    }

    // ---- add the glow on top ----
    color += bloom * 1.05;
    color += rays * 1.6 * sunUp * (1.0 - rainStrength) * (1.0 - depth * 0.45);

    // ---- color grade ----
    color = clamp(color, 0.0, 1.0);
    color *= 1.10;

    float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
    color = mix(vec3(luma), color, 1.14);
    color = clamp(color, 0.0, 1.0);
    color = mix(color, color * color * (3.0 - 2.0 * color), 0.10);

    // ---- vignette ----
    vec2 vd = uv - 0.5;
    color *= 1.0 - dot(vd, vd) * 0.24;

    // ---- tiny dither against banding in the sky ----
    float d = fract(sin(dot(uv * vec2(viewWidth, viewHeight), vec2(12.9898, 78.233))) * 43758.5453);
    color += (d - 0.5) * 0.004;

    fragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
}
