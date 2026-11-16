shader_type canvas_item;

instance uniform float speed : hint_range(0.0, 1.0, 0.01);
instance uniform float offset : hint_range(0.0, 100.0, 0.01);

void fragment() {
	vec2 uv = UV + vec2((TIME + offset) * speed, 0);
	COLOR = texture(TEXTURE, uv);
}
