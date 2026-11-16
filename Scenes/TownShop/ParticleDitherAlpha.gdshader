shader_type canvas_item;

void fragment() {
	if (COLOR.a < 0.8)
		COLOR.a = 0.0;
	else
		COLOR.a = 1.0;
}
