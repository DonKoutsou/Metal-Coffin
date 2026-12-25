shader_type canvas_item;

render_mode blend_mix;

// === TEXTURES ===
uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
// === CLOUD SETTINGS ===
uniform float density : hint_range(0.0, 3.0) = 0.25;
uniform vec2 Camera_Offset;
uniform vec2 Offset;
uniform float Light = 1.0;
uniform float Alpha = 1.0;
// === SHADOW SETTINGS ===
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.15;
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
	// === SHADOW (SCREEN SPACE) ===
	vec2 cloud_uv = (UV + motion);
	cloud_uv = rotate(cloud_uv - center, rotation_angle) + center;

	float raw_shadow_noise = textureLod(noise_texture, cloud_uv, shadow_blur).r;
	float shadow_noise = smoothstep(0.4, 0.7, raw_shadow_noise) * 2.0 - 1.0;
	float shadow_alpha = clamp(shadow_noise, 0.0, 1.0) * density * shadow_strength;
	vec4 shadow = vec4(vec3(0.0), shadow_alpha);
	// === FINAL OUTPUT ===
	COLOR = shadow;
	COLOR.rgb *= Light;
	COLOR.a = clamp(COLOR.a * Alpha, 0.0, 5.0);
}
