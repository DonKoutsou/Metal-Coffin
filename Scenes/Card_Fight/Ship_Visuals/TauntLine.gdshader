shader_type canvas_item;

uniform vec3 arrow_col : source_color;
uniform float scroll_speed : hint_range(-10.0, 10.0) = 1.0;

void fragment() {
    vec2 uv = UV;
    uv.x -= TIME * scroll_speed;

    COLOR.rgb = arrow_col;
	COLOR.a = texture(TEXTURE, uv).a * COLOR.a;
}