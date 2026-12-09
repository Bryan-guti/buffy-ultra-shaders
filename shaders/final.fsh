#version 330 compatibility

/*
    Buffy Ultra - final pass.

    1. Sky gradient with sun disc, moon and stars.
    2. Distance fog.
    3. Bloom plus light shafts toward the sun (made here, no extra pass).
    4. Color grade, vignette and dither.
*/

uniform sampler2D colortex2;
uniform sampler2D depthtex0;

uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;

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

vec3 toWorld(vec3 viewDir) {
    return normalize(mat3(gbufferModelViewInverse) * viewDir);
}

vec3 screenDir(vec2 uv, float depth) {
    vec4 clip = vec4(uv * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
    vec4 view = gbufferProjectionInverse * clip;
    return toWorld(view.xyz / view.w);
}

float screenDist(vec2 uv, float depth) {
    vec4 clip = vec4(uv * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
    vec4 view = gbufferProjectionInverse * clip;
    return length(view.xyz / view.w);
}

// Only the bright part of the scene makes bloom.
vec3 brightAt(vec2 uv) {
    vec3 c = texture(colortex2, clamp(uv, 0.0, 1.0)).rgb;
    return max(c - 0.62, 0.0);
}

float hash21(vec2 p) {
    return fract(sin(dot(p, vec2(41.31, 289.17))) * 43758.5453);
}

vec3 stars(vec3 dir) {
    // Only the upper part of the sky gets stars.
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
    float d = length(f);
    float bright = smoothstep(0.22, 0.0, d) * (0.4 + 0.6 * hash21(cell + 7.13));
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

    // Wide warm glow, then the hard disc of the sun.
    col += sunTint * (pow(sd, 8.0) * 0.18 + pow(sd, 64.0) * 0.45) * sunUp;
    col += sunTint * smoothstep(0.99955, 0.99985, sd) * 1.8 * sunUp;

    float moonUp = smoothstep(-0.05, 0.15, moonDir.y);
    float md = max(dot(dir, moonDir), 0.0);
    col += vec3(0.55, 0.66, 1.00) * pow(md, 150.0) * 0.8 * moonUp;
    col += vec3(0.92, 0.95, 1.00) * smoothstep(0.99965, 0.99990, md) * 1.5 * moonUp;

    // Stars only at night and when it is not raining.
    float night = 1.0 - smoothstep(-0.02, 0.18, sunDir.y);
    col += stars(dir) * night * (1.0 - rainStrength) * smoothstep(0.0, 0.25, dir.y);

    float grey = dot(col, vec3(0.299, 0.587, 0.114));
    col = mix(col, vec3(grey) * 0.92, rainStrength * 0.55);

    return col;
}

void main() {
    vec2 uv = texcoord;
    vec3 color = texture(colortex2, uv).rgb;
    float depth = texture(depthtex0, uv).r;

    vec3 sunDir = toWorld(sunPosition);
    vec2 px = vec2(1.0 / viewWidth, 1.0 / viewHeight);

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

    color += bloom * 1.05;

    // ---- light shafts toward the sun ----
    vec4 sunClip = gbufferProjection * vec4(sunPosition, 1.0);
    if (sunClip.w > 0.0) {
        vec2 sunUV = sunClip.xy / sunClip.w * 0.5 + 0.5;
        float inView = step(0.0, sunUV.x) * step(sunUV.x, 1.0) * step(0.0, sunUV.y) * step(sunUV.y, 1.0);

        if (inView > 0.5) {
            vec2 dir = (sunUV - uv) * 0.85;
            float sunUp = smoothstep(-0.05, 0.20, sunDir.y);
            vec3 rays = vec3(0.0);
            float wsum = 0.0;

            for (int i = 0; i < 14; i++) {
                float t = float(i) / 14.0;
                float w = 1.0 - t * 0.85;
                rays += brightAt(uv + dir * t) * w;
                wsum += w;
            }

            rays /= max(wsum, 0.0001);
            color += rays * 1.6 * sunUp * (1.0 - rainStrength) * (1.0 - depth * 0.45);
        }
    }

    // ---- sky and distance fog ----
    if (depth > 0.9999 && isEyeInWater == 0) {
        color = skyGradient(screenDir(uv, 1.0));
    } else {
        float dist = screenDist(uv, depth);
        float fog = smoothstep(far * 0.58, far * 0.99, dist);
        color = mix(color, fogColor, fog * 0.85);
    }

    if (isEyeInWater == 1) {
        // Under water the whole screen turns blue-green and fog comes close.
        float dist = screenDist(uv, depth);
        vec3 waterFog = vec3(0.09, 0.26, 0.40);
        color = mix(color, waterFog, clamp(1.0 - exp(-dist * 0.10), 0.0, 1.0));
    }

    // ---- color grade ----
    // A small lift keeps the dark blocks readable.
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
