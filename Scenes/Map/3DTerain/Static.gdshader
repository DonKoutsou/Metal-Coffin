shader_type canvas_item;

//Noise Texture
uniform sampler2D Noise : filter_nearest ,repeat_enable;

//Settings
uniform float Transparency = 4.0;
uniform float Slow = 25.0;
uniform float NoiseSize;

//Shader Code
void fragment() {
	
	COLOR.rgb = mix(texture(TEXTURE, UV).rgb, texture(Noise, texture(Noise, UV * NoiseSize).xy + TIME / Slow).rgb, Transparency);
}