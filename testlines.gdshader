shader_type canvas_item;

uniform sampler2D heightData;
uniform sampler2D grad : filter_nearest_mipmap;

void fragment() {
    float height = 1.0 - texture(heightData, UV).r;
	
	COLOR.rgb = texture(grad, vec2(height, 0.0)).rgb;
}
