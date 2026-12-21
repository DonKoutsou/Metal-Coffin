shader_type spatial;

render_mode world_vertex_coords;

uniform sampler2D rock_texture : filter_nearest_mipmap;
uniform sampler2D sand_texture : filter_nearest_mipmap;
uniform float threashold : hint_range(0.0, 10.0, 0.1);

varying float height;
varying float terHeight;

void vertex() {
	height = VERTEX.y / 4.0;
}

void fragment() {
	ALBEDO.rgb = mix(texture(sand_texture, UV), texture(rock_texture, UV), clamp(height - threashold, 0.0, 1.0)).rgb;
}

//void light() {
//	// Called for every pixel for every light affecting the material.
//	// Uncomment to replace the default light processing function with this one.
//}
