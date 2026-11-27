shader_type canvas_item;

render_mode blend_mix;

// === TEXTURES ===
uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_texturenormal : repeat_enable, filter_linear_mipmap;

// === CLOUD SETTINGS ===
uniform float density : hint_range(0.0, 3.0) = 0.25;
uniform vec2 Camera_Offset;
uniform vec2 Offset;
uniform vec2 WindDir;
uniform float NormalStr = 0.5;
uniform float Light = 1.0;
uniform float Alpha = 1.0;
// === SHADOW SETTINGS ===
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.15;
uniform float shadow_parallax_amount : hint_range(-1.0, 1.0) = 0.5;
uniform float shadow_blur : hint_range(0.0, 10.0) = 1.0;
// === ROTATION ===
uniform float rotation_angle = 0.0; // In radians

global uniform vec2 Cloud_Offset;

// Rotate a 2D vector around the center (0.5, 0.5)
vec2 rotate(vec2 uv, float angle) {
    float s = sin(angle);
    float c = cos(angle);
    mat2 rot = mat2(vec2(c, s), vec2(-s, c));
    return rot * uv;
}

void fragment() {
    vec2 motion = -Offset - Cloud_Offset + Camera_Offset;
    vec2 center = vec2(0.5);

    vec2 screen_uv = SCREEN_UV;

    // === SHADOW LAYER ===
    vec2 shadow_uv = (UV + motion) * (vec2(1,1) - abs(WindDir));
    // Apply parallax before rotation
    shadow_uv += (screen_uv - 0.5) * shadow_parallax_amount;
    shadow_uv = rotate(shadow_uv - center, rotation_angle) + center;

    vec4 main_noise = texture(noise_texture, shadow_uv) * 2.0 - 1.0;
    vec3 normal_noise = texture(noise_texturenormal, shadow_uv).rgb;
    float main_alpha = clamp(main_noise.r, 0.0, 1.0) * density;
    vec4 cloud = vec4(main_noise.rgb, main_alpha);

    // === SHADOW (SCREEN SPACE) ===
    vec2 cloud_uv = (UV + motion);
    cloud_uv = rotate(cloud_uv - center, rotation_angle) + center;

    float raw_shadow_noise = textureLod(noise_texture, cloud_uv, shadow_blur).r;
    float shadow_noise = smoothstep(0.4, 0.7, raw_shadow_noise) * 2.0 - 1.0;
    float shadow_alpha = clamp(shadow_noise, 0.0, 1.0) * density * shadow_strength;
    vec4 shadow = vec4(vec3(0.0), shadow_alpha);

    // === NORMAL MAP ADJUST ===
    normal_noise.b = clamp(normal_noise.b + shadow_noise, 0.0, 1.0);

    // === FINAL OUTPUT ===
    COLOR = mix(shadow, cloud, cloud.a);
	COLOR.rgb *= Light;
	COLOR.a = min(1, COLOR.a * Alpha);
    NORMAL_MAP = normal_noise;
    NORMAL_MAP_DEPTH = NormalStr;
}
