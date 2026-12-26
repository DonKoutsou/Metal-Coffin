
shader_type canvas_item;

// --- Constants --- //
const float TWO_PI = 6.28318530718;

// --- Uniforms --- //
uniform float speed: hint_range(0.0, 10.0, 0.1) = 2.0;
uniform float angle: hint_range(0.0, 360.0, 1.0) = 0.0;

group_uniforms line;
//uniform vec4 line_color: source_color = vec4(0.0, 1.0, 1.0, 0.85);

group_uniforms trail;
uniform vec4 trail_color: source_color = vec4(0.0, 1.0, 1.0, 0.20);
uniform float trail_length: hint_range(0.0, 1.0, 0.1) = 0.10;

// --- Functions --- //
vec2 rotate(vec2 _pos, float _angle) {
	return vec2(
		_pos.x * cos(_angle) - _pos.y * sin(_angle),
		_pos.x * sin(_angle) + _pos.y * cos(_angle)
	);
}

void fragment() {
	float rotation = radians(-angle) - TIME * speed;

	vec2 pos = rotate(UV - 0.5, rotation);

	float angle_pos = (atan(pos.y, pos.x) + PI) / TWO_PI;
	float len = step(0.5, 0.945 - distance(pos, vec2(0.0)));

	COLOR *= trail_color;
	COLOR.a *= smoothstep(1.0 - trail_length, 1.0, angle_pos);
	//COLOR = mix(COLOR, line_color, step(0.998, angle_pos));
	COLOR *= len;
}
