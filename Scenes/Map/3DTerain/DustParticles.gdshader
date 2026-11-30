shader_type spatial;

render_mode blend_mix, ambient_light_disabled;

uniform sampler2D albedo : source_color, filter_nearest_mipmap;
uniform vec3 albedo2 : source_color;
uniform float t : hint_range(0.0, 1.0, 0.01);

uniform bool billboard = false;
uniform bool particle_billboard = false;
uniform bool y_billboard = false;
uniform bool keep_scale;

//uniform int light_steps : hint_range(2, 8) = 4;
uniform int dither_size : hint_range(1, 10) = 1;
uniform float alpha_scale : hint_range(0.0, 1.0) = 1.0;

float bayer4x4(ivec2 pos)
{
	const float matrix[16] = {
		 0.0,  8.0,  2.0, 10.0,
		12.0,  4.0, 14.0,  6.0,
		 3.0, 11.0,  1.0,  9.0,
		15.0,  7.0, 13.0,  5.0
	};

	ivec2 scaled = pos / dither_size;

	int index =
		(scaled.y % 4) * 4 +
		(scaled.x % 4);

	return matrix[index] / 16.0;
}

void vertex() {
	if (y_billboard)
	{
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], MODEL_MATRIX[1], vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, MODEL_MATRIX[1].xyz)), 0.0), MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0 / length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
	else if (billboard)
	{
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
	else if (particle_billboard)
	{
		mat4 mat_world = mat4(
			normalize(INV_VIEW_MATRIX[0]),
			normalize(INV_VIEW_MATRIX[1]),
			normalize(INV_VIEW_MATRIX[2]),
			MODEL_MATRIX[3]);
		mat_world = mat_world * mat4(
			vec4(cos(INSTANCE_CUSTOM.x), -sin(INSTANCE_CUSTOM.x), 0.0, 0.0),
			vec4(sin(INSTANCE_CUSTOM.x), cos(INSTANCE_CUSTOM.x), 0.0, 0.0),
			vec4(0.0, 0.0, 1.0, 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat_world;
	}
	if (keep_scale)
	{
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
		}
}

void fragment() {
	vec4 albedo_tex = texture(albedo, UV);
	ALBEDO = albedo2;
	// Use texture alpha * material alpha
	float final_alpha = albedo_tex.a * alpha_scale;

	// Screen-space dithering
	ivec2 pixel_pos = ivec2(FRAGCOORD.xy);
	float threshold = bayer4x4(pixel_pos);

	// Dithered transparency
	if (final_alpha <= threshold || final_alpha <= t) {
		discard;
	}
	ALPHA = 1.0;
	ALPHA_SCISSOR_THRESHOLD = 1.0;
}

//void light() {
//	// Called for every pixel for every light affecting the material.
//	// Uncomment to replace the default light processing function with this one.
//}
