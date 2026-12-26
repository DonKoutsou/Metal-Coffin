shader_type spatial;

render_mode world_vertex_coords;

uniform sampler2D rock_texture : filter_nearest_mipmap;
uniform sampler2D sand_texture : filter_nearest_mipmap;
uniform float threashold : hint_range(0.0, 10.0, 0.1);

varying float height;
varying vec3 world_pos;

//Globals
uniform float FADE_HEIGHT_START;
uniform float FADE_HEIGHT_END;

void vertex() {
	world_pos = VERTEX;
	height = VERTEX.y / 4.0;
}

void fragment() {
	// Interleaved gradient noise.
	const vec3 magic = vec3(
		0.06711056,
		0.00583715,
		52.9829189
	);
	
	float fade = 1.0 - smoothstep(
		FADE_HEIGHT_START,
		FADE_HEIGHT_END,
		world_pos.y
	);

	// Hard cap and dithering.
	if (fade < 0.001 ||fade < fract(magic.z * fract(dot(FRAGCOORD.xy * 0.1, magic.xy)))) {
		discard;
	}

	vec3 model_scale = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);
	ALBEDO.rgb = mix(texture(sand_texture, UV), texture(rock_texture, UV), clamp(height - threashold, 0.0, 1.0)).rgb;
}
