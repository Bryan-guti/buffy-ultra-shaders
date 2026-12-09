#version 330 compatibility

/*
    Buffy Ultra - final pass.

    1. Sky gradient with sun disc, moon and stars.
    2. Distance fog.
    3. Bloom plus light shafts toward the sun.
    4. Color grade, vignette and dither.
*/

uniform sampler2D colortex0;
uniform sampler2D colortex3;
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
    col += sunTint * (pow(sd, 8.0) * 0.22 + pow(sd, 64.0) * 0.60) * sunUp;
    col += sunTint * smoothstep(0.99955, 0.99985, sd) * 2.2 * sunUp;

    float moonUp = smoothstep(-0.05, 0.15, moonDir.y);
    float md = max(dot(dir, moonDir), 0.0);
    col += vec3(0.55, 0.66, 1.00) * pow(md, 150.0) * 0.9 * moonUp;
    col += vec3(0.92, 0.95, 1.00) * smoothstep(0.99965, 0.99990, md) * 1.6 * moonUp;

    // Stars only at night and when it is not raining.
    float night = 1.0 - smoothstep(-0.02, 0.18, sunDir.y);
    col += stars(dir) * night * (1.0 - rainStrength) * smoothstep(0.0, 0.25, dir.y);

    float grey = dot(col, vec3(0.299, 0.587, 0.114));
    col = mix(col, vec3(grey) * 0.92, rainStrength * 0.55);

    return col;
}

void main() {
    vec2 uv = texcoord;
    vec3 color = texture(colortex0, uv).rgb;
    vec3 bloom = texture(colortex3, uv).rgb;
    float depth = texture(depthtex0, uv).r;

    vec3 sunDir = toWorld(sunPosition);

    // ---- bloom ----
    color += bloom * 1.35;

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
                vec2 suv = uv + dir * t;
                float w = 1.0 - t * 0.85;
                rays += texture(colortex3, clamp(suv, 0.0, 1.0)).rgb * w;
                wsum += w;
            }

            rays /= max(wsum, 0.0001);
            color += rays * 2.4 * sunUp * (1.0 - rainStrength) * (1.0 - depth * 0.45);
        }
    }

    // ---- sky and distance fog ----
    if (depth > 0.9999 && isEyeInWater == 0) {
        color = skyGradient(screenDir(uv, 1.0));
    } else {
        float dist = screenDist(uv, depth);
        float fog = smoothstep(far * 0.48, far * 0.97, dist);
        color = mix(color, fogColor, fog * 0.92);
    }

    if (isEyeInWater == 1) {
        // Under water the whole screen turns blue-green and fog comes close.
        float dist = screenDist(uv, depth);
        vec3 waterFog = vec3(0.09, 0.26, 0.40);
        color = mix(color, waterFog, clamp(1.0 - exp(-dist * 0.10), 0.0, 1.0));
    }

    // ---- color grade ----
    color = clamp(color, 0.0, 1.0);

    float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
    color = mix(vec3(luma), color, 1.18);
    color = clamp(color, 0.0, 1.0);
    color = mix(color, color * color * (3.0 - 2.0 * color), 0.22);
    color *= 1.04;

    // ---- vignette ----
    vec2 vd = uv - 0.5;
    color *= 1.0 - dot(vd, vd) * 0.32;

    // ---- tiny dither against banding in the sky ----
    float d = fract(sin(dot(uv * vec2(viewWidth, viewHeight), vec2(12.9898, 78.233))) * 43758.5453);
    color += (d - 0.5) * 0.004;

    fragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
}
