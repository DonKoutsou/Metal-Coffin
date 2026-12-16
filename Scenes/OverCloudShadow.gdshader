shader_type canvas_item;

// === TEXTURES ===
uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform sampler2D shadow_text : repeat_disable, filter_linear_mipmap;
uniform vec2 shadow_tex_scale;
uniform vec2 shadow_tex_offset;
// === CLOUD SETTINGS ===
uniform float density : hint_range(0.0, 3.0) = 0.25;
uniform vec2 Camera_Offset;
uniform vec2 Offset;
uniform vec2 WindDir;
uniform float Light = 1.0;
uniform float Alpha = 1.0;
uniform float LOD = 1.0;
// === SHADOW SETTINGS ===
uniform float shadow_parallax_amount : hint_range(-1.0, 1.0) = 0.5;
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
    vec2 motion = (-Offset - Cloud_Offset + Camera_Offset);
    vec2 center = vec2(0.5);

    vec2 screen_uv = SCREEN_UV;

    // === SHADOW LAYER ===
    vec2 shadow_uv = (UV + motion) * (vec2(1,1) - abs(WindDir));
    // Apply parallax before rotation
    shadow_uv += (screen_uv - 0.5) * shadow_parallax_amount;
    shadow_uv = rotate(shadow_uv - center, rotation_angle) + center;

    vec4 main_noise = texture(noise_texture, shadow_uv) * 2.0 - 1.0;
    float main_alpha = clamp(main_noise.r, 0.0, 1.0) * density;
    vec4 cloud = vec4(main_noise.rgb, main_alpha);

    // === FINAL OUTPUT ===
	vec2 uv = (UV + shadow_tex_offset) * shadow_tex_scale;
	float c = 1.0 - cloud.a;
	c = clamp(c * Light, 0.0, 1.0);
	COLOR.a = min(textureLod(shadow_text, uv - (c * Alpha), c * LOD).a, COLOR.a);
	//COLOR.a = min(COLOR.a, Alpha);
}