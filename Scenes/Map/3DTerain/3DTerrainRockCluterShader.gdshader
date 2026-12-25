shader_type spatial;

render_mode world_vertex_coords;

uniform sampler2D rock_texture : filter_nearest_mipmap;
uniform sampler2D sand_texture : filter_nearest_mipmap;
uniform float threashold : hint_range(0.0, 10.0, 0.1);

uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform float noise_texture_scale = 0.1;
uniform float cloud_scale : hint_range(0.0, 1.0, 0.01) = 0.25;
uniform float speed : hint_range(0.0, 100.0, 0.001) = 0.002;
uniform float cloud_cover : hint_range(0.0, 1.0, 0.01) = 0.2;
uniform float cloud_alpha : hint_range(0.0, 10.0, 0.01) = 8.0;
uniform float height_offset : hint_range(0.0, 1.0, 0.001) = 0.2;
global uniform vec2 Cloud_Offset;

uniform float cloud_dark : hint_range(0.0, 1.0, 0.01) = 0.5;
uniform float cloud_light : hint_range(0.0, 1.0, 0.01) = 0.3;
uniform float Sky_Height = 500.0;
const mat2 m = mat2(vec2( 1.6, 1.2), vec2(-1.2, 1.6));

varying float height;
varying vec3 world_pos;
varying float terHeight;
uniform float clip_threshold : hint_range(0.0, 1.0) = 0.35;

float noise(vec2 p) {
	return texture(
		cloud_noise,
		p * noise_texture_scale
	).r * 2.0 - 1.0;
}

float fbm(vec2 n) {
	float total = 0.0, amplitude = 0.1;
	for (int i = 0; i < 7; i++) {
		total += noise(n) * amplitude;
		n = m * n;
		amplitude *= 0.4;
	}
	return total;
}

float calculate_cloud_opacity(vec3 dir, vec3 cloud_world_pos) {
	vec3 normal = normalize(dir);

	if (normal.y <= 0.0) {
		return 0.0;
	}

	vec2 p = cloud_world_pos.xz;
	//p.y *= -1.0;

	vec2 uv = p;

	vec2 cOffset = Cloud_Offset * vec2(-1.0, 1.0) * speed;
	vec2 time = cOffset;

	float q = fbm(uv * cloud_scale * 0.5);

	// Ridged noise shape.
	float r = 0.0;
	uv *= cloud_scale;
	uv -= q - time;

	float weight = 0.8;

	for (int i = 0; i < 8; i++) {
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

	for (int i = 0; i < 8; i++) {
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

	for (int i = 0; i < 7; i++) {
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

	for (int i = 0; i < 7; i++) {
		c1 += abs(weight * noise(uv));
		uv = m * uv + time;
		weight *= 0.6;
	}

	c += c1;

	float horizon_fall_off = max(normal.y, 0.0);

	float opacity = clamp(
		cloud_cover + cloud_alpha * f * r + c,
		0.0,
		1.0
	) * horizon_fall_off;

	return opacity;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = VERTEX.y / 4.0;
}

void fragment() {
	// Project the mesh fragment onto the cloud plane.
	//vec3 cloud_world_pos = vec3(
	//	world_pos.x,
	//	world_pos.y,
	//	world_pos.z
	//);
//
	//// Sample cloud density at this fixed world position.
	//float cloud_opacity = calculate_cloud_opacity(
	//	vec3(0.0, 1.0, 0.0),
	//	cloud_world_pos
	//);
//
	//float cloud_mask = clamp(
	//	cloud_opacity * 2.0,
	//	0.0,
	//	1.0
	//);
//
	//if (cloud_mask > clip_threshold) {
	//	discard;
	//}
	
	ALBEDO.rgb = mix(texture(sand_texture, UV), texture(rock_texture, UV), clamp(height - threashold, 0.0, 1.0)).rgb;
}

//void light() {
//	// Called for every pixel for every light affecting the material.
//	// Uncomment to replace the default light processing function with this one.
//}
