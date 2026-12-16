shader_type canvas_item;

uniform sampler2D heightData: filter_linear_mipmap;
uniform sampler2D heightFData: filter_linear_mipmap;
uniform sampler2D seaData: filter_linear_mipmap;

uniform sampler2D grad : filter_nearest_mipmap;

uniform bool Test;
uniform sampler2D testgrad : filter_nearest_mipmap;


void fragment() {
    float height = 1.0 - texture(heightData, UV).r;
	
	if (Test)
	{
		float h = 1.0 - texture(testgrad, vec2(height, 0.0)).r;
		COLOR.rgb = texture(grad, vec2(h, 0.0)).rgb;
	}
		
	else
		COLOR.rgb = texture(grad, vec2(height, 0.0)).rgb;
}
