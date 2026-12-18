shader_type canvas_item;

render_mode unshaded;

global uniform sampler2D TopographyVisualData: repeat_disable, filter_linear_mipmap;
global uniform sampler2D RegionVisualData: repeat_disable, filter_linear_mipmap;
uniform sampler2D grad : filter_nearest_mipmap;

uniform vec2 offset;
uniform float col;
uniform float z = 0.5;
uniform int colors : hint_range(1, 32);


void fragment()
{
	vec2 uv = (UV - vec2(0.5, 0.5) + offset) * z + vec2(0, 1.0);
	
	float height = 1.0 - texture(TopographyVisualData, uv).r;

	// Sample the screen pixel
	vec4 n = texture(grad, vec2(height, 0.0));

	// Dither each channel (r, g, and b) to the number of color quantizations via dither value
	vec4 quantized_col;
	for (int i = 0; i < 4; i++) {
		float raw_channel = n[i];
		quantized_col[i] = floor(raw_channel * float(colors)) / float(colors - 1);
	}
	
	//COLOR.rgb = n.rgb;
	COLOR.rgb = quantized_col.rgb;
	COLOR.rgb = mix(COLOR.rgb, texture(RegionVisualData, uv).rgb, 0.2);
	COLOR.a = col;
}
