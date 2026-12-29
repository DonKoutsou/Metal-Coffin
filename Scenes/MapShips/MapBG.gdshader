shader_type canvas_item;

render_mode unshaded;

global uniform sampler2D TopographyVisualData: repeat_disable, filter_linear_mipmap;
global uniform sampler2D RegionVisualData: repeat_disable, filter_nearest_mipmap;
uniform sampler2D pattern : repeat_enable ,filter_nearest_mipmap;
uniform sampler2D grad : filter_nearest_mipmap;
uniform sampler2D clutter_grad : filter_nearest_mipmap;
uniform float RegionVis : hint_range(0.0, 1.0, 0.1);
uniform float PatternSize : hint_range(0.0, 1.0, 0.001);
uniform float PatternsScrollSpeed : hint_range(0.0, 1.0, 0.1);
//uniform float DitherSize : hint_range(0.0, 8000.0, 1.0);
uniform vec2 offset;
uniform float col;
uniform float z = 0.5;
uniform int colors : hint_range(1, 32);


const vec3 magic = vec3(
	0.06711056,
	0.00583715,
	52.9829189
);



void fragment()
{
	
	
	vec2 uv = (UV - vec2(0.5, 0.5) + offset) * z + vec2(0, 1.0);
	
	
	
	//vec2 pixelCoord = floor(uv * DitherSize);
	//float dither = fract(
		//52.9829189 * fract(
			//dot(pixelCoord, vec2(0.06711056, 0.00583715))
		//)
	//);
	vec3 heightT = texture(TopographyVisualData, uv).rgb;
	float height = 1.0 - heightT.r;
	float clutter = heightT.g;
	// Sample the screen pixel
	vec4 n = texture(grad, vec2(height, 0.0));
	vec4 cluttern = texture(clutter_grad, vec2(1.0 - clutter, 0.0));
	n = mix(n, cluttern, min(1.0, clutter * 20.0));
	
	float regionMask = 1.0 - height;
	regionMask = clamp(regionMask - 0.3, 0.0, 1.0);
	regionMask = clamp(regionMask * 500.0, 0.0, 1.0);
	
	float sharp = clamp(n.r - 0.4, 0.0, 1.0);
	
	vec4 regions = texture(RegionVisualData, uv);

	float p = texture(pattern, (uv / PatternSize) + (TIME * vec2(PatternsScrollSpeed, -PatternsScrollSpeed))).r;
	
	n = mix(n, regions, regionMask * RegionVis * p);
	// Dither each channel (r, g, and b) to the number of color quantizations via dither value
	vec4 quantized_col;
	for (int i = 0; i < 4; i++) {
		float raw_channel = n[i];
		quantized_col[i] = floor(raw_channel * float(colors)) / float(colors - 1);
	}
	
	//COLOR.rgb = n.rgb;
	COLOR.rgb = quantized_col.rgb;
	COLOR.a = col;
}
