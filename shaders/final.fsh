#version 330 compatibility

/*
    Buffy Ultra - final pass.

    It adds: soft shadows, the new sky, distance fog, water caustics, sun
    shafts under the water, a vivid color grade and a soft vignette.

    It reads colortex0 (the scene, drawn by the gbuffers) and writes
    to the screen. Nothing is kept between passes, so no picture can
    be lost or smeared.
*/

uniform sampler2D colortex0;
uniform sampler2D depthtex0;
uniform sampler2D shadowtex0;

uniform mat4 gbufferProjection;
uniform mat4 gbufferProjectionInverse;
uniform mat4 gbufferModelViewInverse;
uniform mat4 shadowModelView;
uniform mat4 shadowProjection;

uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform vec3 skyColor;
uniform vec3 fogColor;
uniform float frameTimeCounter;
uniform float rainStrength;
uniform float far;
uniform float viewWidth;
uniform float viewHeight;
uniform int isEyeInWater;

layout(location = 0) out vec4 fragColor;

in vec2 texcoord;

// How bright a shadowed block stays. 1.0 means no shadow at all.
// 0.72 makes the shadows clear without making them black.
const float AMBIENT = 0.72;

// Colour of the shadow. A little blue reads as "sky light", not as dirt.
const vec3 SHADOW_TINT = vec3(0.94, 0.98, 1.06);

// Saturation of the colour grade. 1.0 is the game colour, 1.32 is vivid.
const float VIVID = 1.32;

// Water. A small factor means clear water that you can see through.
const float WATER_FOG = 0.045;

// Water colour. Dark blue when you look down, bright cyan when you look up.
const vec3 WATER_DEEP = vec3(0.030, 0.170, 0.330);
const vec3 WATER_SHALLOW = vec3(0.150, 0.470, 0.620);

vec3 toWorld(vec3 viewDir) {
    return normalize(mat3(gbufferModelViewInverse) * viewDir);
}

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

// Nine taps. worldPos is already lifted off the surface, so the surface
// does not shadow itself (no noise on slopes).
float softShadow(vec3 worldPos) {
    vec4 base = shadowProjection * (shadowModelView * vec4(worldPos, 1.0));
    base.z -= 0.0015;
    if (base.w <= 0.0) {
        return 1.0;
    }

    // Nine taps in a 3x3 block. A clean edge, no noise on slopes.
    float size = 1.2 / 2048.0;
    float s = 0.0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec4 o = vec4(size * float(x) * base.w, size * float(y) * base.w, 0.0, 0.0);
            s += shadowTap(base + o);
        }
    }
    return s / 9.0;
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

    col += sunTint * (pow(sd, 8.0) * 0.16 + pow(sd, 64.0) * 0.40) * sunUp;
    col += sunTint * smoothstep(0.99955, 0.99985, sd) * 1.6 * sunUp;

    float moonUp = smoothstep(-0.05, 0.15, moonDir.y);
    float md = max(dot(dir, moonDir), 0.0);
    col += vec3(0.55, 0.66, 1.00) * pow(md, 150.0) * 0.7 * moonUp;
    col += vec3(0.92, 0.95, 1.00) * smoothstep(0.99965, 0.99990, md) * 1.4 * moonUp;

    float night = 1.0 - smoothstep(-0.02, 0.18, sunDir.y);
    col += stars(dir) * night * (1.0 - rainStrength) * smoothstep(0.0, 0.25, dir.y);

    float grey = dot(col, vec3(0.299, 0.587, 0.114));
    col = mix(col, vec3(grey) * 0.92, rainStrength * 0.55);

    return col;
}

// Soft light shapes on the sea floor. Not lines: round patches that bend,
// stay wide apart and fade out a few blocks from the eye.
float caustics(vec3 p) {
    float t = frameTimeCounter * 0.25;
    vec2 q = p.xz * 0.22 + vec2(t * 0.09, -t * 0.06);

    // Bend the space, so the shapes never make a straight grid.
    q += vec2(sin(q.y * 0.70 + t), cos(q.x * 0.60 - t)) * 1.10;

    float a = sin(q.x * 1.05 + q.y * 0.35 + t * 0.50);
    float b = sin(q.x * 0.62 - q.y * 1.10 + t * 0.40 + 1.3);

    // One soft round shape per crossing. No thin lines.
    float l = pow(0.5 + 0.5 * a * b, 7.0);
    return clamp(l, 0.0, 1.0);
}

// Sun shafts under the water: long bands between the eye and the sun.
float sunShafts(vec2 uv) {
    vec3 sunDir = normalize(sunPosition);
    float up = smoothstep(-0.02, 0.20, toWorld(sunDir).y);
    if (up <= 0.0) {
        return 0.0;
    }

    vec4 clip = gbufferProjection * vec4(sunDir * 100.0, 1.0);
    if (clip.w <= 0.0) {
        return 0.0;
    }
    vec2 sunUV = (clip.xy / clip.w) * 0.5 + 0.5;
    vec2 dir = sunUV - uv;
    float dist = clamp(length(dir), 0.0, 1.0);

    // The open water on the way to the sun lets the light through.
    float open = 0.0;
    for (int i = 1; i <= 10; i++) {
        vec2 suv = clamp(uv + dir * (float(i) / 10.0) * 0.9, vec2(0.002), vec2(0.998));
        open += step(0.9999, texture(depthtex0, suv).r);
    }
    open /= 10.0;

    // Two layers of thin streaks, moving slowly. The sharp power makes the
    // light come in bands, as it does through real water.
    float t = frameTimeCounter;
    float b1 = 0.5 + 0.5 * sin(dist * 17.0 - t * 0.45);
    float b2 = 0.5 + 0.5 * sin(dist * 39.0 + t * 0.30 + 1.7);
    float bands = pow(b1, 3.0) * 0.75 + pow(b2, 7.0) * 0.45 + 0.12;

    float falloff = pow(1.0 - dist, 1.10);
    return open * bands * falloff * up * (1.0 - rainStrength * 0.7);
}

void main() {
    vec2 uv = texcoord;
    vec3 color = texture(colortex0, uv).rgb;
    float depth = texture(depthtex0, uv).r;
    vec3 viewPos = viewPosFromDepth(uv, depth);
    vec3 worldPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz;
    bool solid = depth < 0.9999;

    // How much the face looks up. Light on the sea floor only touches the
    // faces that look up, so walls stay clean.
    float upFace = 0.0;

    // ---- soft shadows ----
    if (solid) {
        // Flat normal of the surface, taken from the depth buffer.
        vec3 flatN = normalize(cross(dFdx(viewPos), dFdy(viewPos)));
        if (dot(flatN, -normalize(viewPos)) < 0.0) {
            flatN = -flatN;
        }

        vec3 worldN = toWorld(flatN);

        // Lift the sample off the block so it does not shadow itself.
        float sh = softShadow(worldPos + worldN * 0.12);
        color *= mix(AMBIENT * SHADOW_TINT, vec3(1.0), sh);

        upFace = clamp(worldN.y, 0.0, 1.0);
    }

    // ---- sky, or fog on the land ----
    if (!solid && isEyeInWater == 0) {
        color = skyGradient(toWorld(viewPosFromDepth(uv, 1.0)));
    } else {
        float fog = smoothstep(far * 0.58, far * 0.99, length(viewPos));
        color = mix(color, fogColor, fog * 0.85);
    }

    // ---- under the water ----
    if (isEyeInWater == 1) {
        vec3 eyeWorld = (gbufferModelViewInverse * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
        vec3 dirW = normalize(worldPos - eyeWorld);
        vec3 sunW = toWorld(normalize(sunPosition));

        float sunUp = smoothstep(-0.02, 0.20, sunW.y);
        float sunAmt = sunUp * (1.0 - rainStrength * 0.8);

        // 1. Water colour. Down is dark blue, up is bright cyan.
        float upness = clamp(dirW.y, -1.0, 1.0) * 0.5 + 0.5;
        vec3 waterCol = mix(WATER_DEEP, WATER_SHALLOW, upness);

        float wf = clamp(1.0 - exp(-length(viewPos) * WATER_FOG), 0.0, 1.0);
        color = mix(color, waterCol, wf);

        // 2. Big soft sun glow from above, with a small bright core.
        float sd = max(dot(dirW, sunW), 0.0);
        float glow = pow(sd, 3.0) * 0.30
                   + pow(sd, 24.0) * 0.55
                   + pow(sd, 400.0) * 0.90;
        color += vec3(0.72, 0.93, 1.00) * glow * sunAmt;

        // 3. Soft shapes of light on the floor. Close to the eye only, so the
        // pattern never shows as a grid in the distance.
        if (solid) {
            float near = 1.0 - smoothstep(6.0, 22.0, length(viewPos));
            color += vec3(1.00, 0.99, 0.94) * caustics(worldPos) * 0.10 * sunAmt * upFace * near;
        }

        // 4. Rays of light that fall from the sun through the water.
        color += vec3(0.62, 0.86, 1.00) * sunShafts(uv) * 0.55;
    }

    // ---- vivid color grade ----
    color = clamp(color, 0.0, 1.0);

    // 1. Saturation: more life in every block and in the sky.
    float luma = dot(color, vec3(0.2126, 0.7152, 0.0722));
    color = mix(vec3(luma), color, VIVID);
    color = clamp(color, 0.0, 1.0);
    luma = dot(color, vec3(0.2126, 0.7152, 0.0722));

    // 2. Gentle S curve: darker shade, brighter light, more contrast.
    color = color * color * (3.0 - 2.0 * color) * 0.5 + color * 0.5;

    // 3. Split tone: warm light, cool shadow.
    vec3 warm = vec3(1.030, 1.000, 0.968);
    vec3 cool = vec3(0.968, 0.992, 1.042);
    color *= mix(cool, warm, smoothstep(0.22, 0.78, luma));

    // 4. A little brightness, then keep the range in 0-1.
    color *= 1.05;
    color = clamp(color, 0.0, 1.0);

    // ---- soft vignette ----
    vec2 vd = uv - 0.5;
    color *= 1.0 - dot(vd, vd) * 0.16;

    // ---- tiny dither against banding in the sky ----
    float d = fract(sin(dot(uv * vec2(viewWidth, viewHeight), vec2(12.9898, 78.233))) * 43758.5453);
    color += (d - 0.5) * 0.003;

    fragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
}
