
shader_type spatial;

render_mode
	unshaded,
	depth_draw_never,
	blend_mix,
	cull_front,
	fog_disabled;

uniform sampler2D cloud_noise : filter_nearest_mipmap, repeat_enable;
uniform float noise_texture_scale = 0.1;
uniform float cloud_scale = 0.25;
uniform float speed = 0.002;
uniform float cloud_cover = 0.2;
uniform float cloud_alpha = 8.0;
uniform float sky_tint = 0.5;
uniform float horizon_falloff_start = 100.0;
uniform float horizon_falloff_end = 1000.0;
uniform float fog_falloff_start : hint_range(0.0, 100000.0, 1.0) = 100.0;
uniform float fog_falloff_end : hint_range(0.0, 100000.0, 1.0) = 1000.0;

global uniform vec2 screen_size;
global uniform float cloud_dark = 0.5;
global uniform float cloud_light = 0.3;
global uniform vec3 fog_color : source_color;

global uniform vec4 sky_top_color : source_color =
	vec4(0.385, 0.454, 0.55, 1.0);

global uniform vec4 sky_horizon_color : source_color =
	vec4(0.646, 0.656, 0.67, 1.0);

uniform float inv_sky_curve = 4.0;
uniform int dither_size : hint_range(1, 10) = 1;


global uniform vec2 Cloud_Offset;
varying vec2 local_offset;
varying vec3 world_pos;

const mat2 m = mat2(
	vec2(1.6, 1.2),
	vec2(-1.2, 1.6)
);


float noise(vec2 p) {
	return texture(
		cloud_noise,
		p * noise_texture_scale
	).r * 2.0 - 1.0;
}

float fbm(vec2 n) {
	float total = 0.0;
	float amplitude = 0.1;

	for (int i = 0; i < 3; i++) {
		total += noise(n) * amplitude;
		n = m * n;
		amplitude *= 0.4;
	}

	return total;
}

uniform float reference_resolution = 1080.0;

float bayer4x4(vec2 pos)
{
	const float matrix[16] = {
		 0.0,  8.0,  2.0, 10.0,
		12.0,  4.0, 14.0,  6.0,
		 3.0, 11.0,  1.0,  9.0,
		15.0,  7.0, 13.0,  5.0
	};

	float scale = screen_size.y / reference_resolution;

	ivec2 scaled = ivec2(
		floor(pos / (float(dither_size) * scale))
	);

	ivec2 index_pos = scaled % 4;

	int index = index_pos.y * 4 + index_pos.x;

	return matrix[index] / 16.0;
}

void vertex() {
	local_offset = vec2(COLOR.r + COLOR.g);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 camPos = CAMERA_POSITION_WORLD;
	camPos.y = world_pos.y;
	
	float distance_to_camera = length(
	world_pos.xz - camPos.xz
	);
	
	if (distance_to_camera >= horizon_falloff_end) {
		discard;
	}
	
	// World-space cloud coordinates.
	vec2 p = world_pos.xz;
	p.y *= -1.0;

	vec2 cOffset =
		(Cloud_Offset + local_offset) * vec2(-1.0, 1.0) * speed;

	vec2 time = cOffset;
	vec2 uv = p;

	float q = fbm(uv * cloud_scale * 0.5);

	// Ridged noise shape.
	float r = 0.0;

	uv *= cloud_scale;
	uv -= q - time;

	float weight = 0.8;

	for (int i = 0; i < 4; i++) {
		r += abs(weight * noise(uv));
		uv = m * uv + time;
		weight *= 0.7;
	}

	// Noise shape.
	float f = 0.0;

	uv = p;
	uv *= cloud_scale;
	uv -= q - time;

	weight = 0.7;

	for (int i = 0; i < 4; i++) {
		f += weight * noise(uv);
		uv = m * uv + time;
		weight *= 0.6;
	}

	f *= r + f;

	// Noise colour.
	float c = 0.0;

	time = cOffset * 2.0;
	uv = p;
	uv *= cloud_scale * 2.0;
	uv -= q - time;

	weight = 0.4;

	for (int i = 0; i < 3; i++) {
		c += weight * noise(uv);
		uv = m * uv + time;
		weight *= 0.6;
	}

	// Noise ridge colour.
	float c1 = 0.0;

	time = cOffset * 3.0;
	uv = p;
	uv *= cloud_scale * 3.0;
	uv -= q - time;

	weight = 0.4;

	for (int i = 0; i < 3; i++) {
		c1 += abs(weight * noise(uv));
		uv = m * uv + time;
		weight *= 0.6;
	}

	c += c1;

	// Cloud colour.
	vec3 cloudcolour =
		vec3(1.1, 1.1, 0.9) *
		clamp(cloud_dark + cloud_light * c, 0.0, 1.0);

	// Cloud opacity.
	f = cloud_cover + cloud_alpha * f * r;

	float opacity = clamp(c, 0.0, 1.0);
	
	

	float distance_fade = 1.0 - smoothstep(
	horizon_falloff_start,
	horizon_falloff_end,
	distance_to_camera
	);
	
	opacity *= distance_fade;
	//vec2 pixel_pos = FRAGCOORD.xy;
	//float threshold = bayer4x4(pixel_pos);

	// Dithered transparency
	//if (opacity <= threshold || opacity <= 0.0) {
	//	discard;
	//}
	
	float fog = 1.0 - smoothstep(
		fog_falloff_start,
		fog_falloff_end,
		distance_to_camera
	);

	// Camera-to-fragment direction in world space.
	//vec3 ray_dir = normalize(
	//	(INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz
	//);
	vec3 ray_dir = normalize(
		world_pos - CAMERA_POSITION_WORLD
	);

	// Reconstruct the sky gradient for cloud tinting.
	float v_angle = clamp(ray_dir.y, -1.0, 1.0);

	vec3 originalSky = mix(
		sky_top_color.rgb,
		sky_horizon_color.rgb,
		clamp(
			pow(1.0 - v_angle, inv_sky_curve),
			0.0,
			1.0
		)
	);

	vec3 final_color = clamp(
		sky_tint * originalSky + cloudcolour,
		0.0,
		1.0
	);

	ALBEDO = mix(final_color, fog_color.rgb, fog);
	ALPHA = opacity;
}
