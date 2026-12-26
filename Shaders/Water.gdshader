shader_type spatial;
render_mode cull_back, vertex_lighting;

group_uniforms Colors;
uniform vec3 albedo : source_color;
uniform vec4 color_deep : source_color; // Deep depth color
uniform vec4 color_shallow : source_color; // Shallow depth color
uniform vec4 color_bay : source_color; // Shallow depth color

group_uniforms Noise;
uniform sampler2D wave : filter_nearest_mipmap;
uniform sampler2D wave_normal : hint_normal, filter_nearest_mipmap;
uniform float wave_normal_str : hint_range(0.0, 1.0, 0.1);
uniform sampler2D wave_normal2 : hint_normal, filter_nearest_mipmap;
uniform float wave_normal_str2 : hint_range(0.0, 1.0, 0.1);
uniform vec2 wave_direction = vec2(2.0,0.0); // Direction of wave 1
uniform vec2 wave_direction2 = vec2(0.0,1.0); // Direction of wave 2
uniform float time_scale : hint_range(0.0, 0.2, 0.005) = 0.025; // Rate of movement multiplied by TIME
uniform float noise_scale = 10.0;
uniform float height_scale = 0.15;
uniform float TimeMulti : hint_range(0.0, 10.0, 0.1) = 1.0;

group_uniforms Depth;
uniform float beers_law = 2.0; // Beer's law application
uniform float depth_offset = -0.75; // Offset

uniform sampler2D DEPTH_TEXTURE : hint_depth_texture, filter_nearest_mipmap;
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_nearest_mipmap;



global uniform float Time;
global uniform float FADE_DISTANCE_START;
global uniform float FADE_DISTANCE_END;

float edge(float depth){
	depth = 2.0 * depth - 1.0;
	return depth;
}

void vertex() {
	float noise_value = texture(wave, vec2(VERTEX.x, VERTEX.z) * noise_scale).r;
	float w = sin(VERTEX.x * 0.2 + VERTEX.y * 0.2 + (Time * TimeMulti) + noise_value * 10.0) * height_scale;
	VERTEX.y += w;
}

void fragment() {
	float fade_distance = length(VERTEX);

	// Use interleaved gradient noise, which is fast but still looks good.
	const vec3 magic = vec3(0.06711056, 0.00583715, 52.9829189);
	float fade = clamp(smoothstep(FADE_DISTANCE_END, FADE_DISTANCE_START, fade_distance), 0.0, 1.0);
	// Use a hard cap to prevent a few stray pixels from remaining when past the fade-out distance.
	if (fade < 0.001 || fade < fract(magic.z * fract(dot(FRAGCOORD.xy, magic.xy)))) {
		discard;
	}

	// Depth variables and calc
	float depth_texture = texture(DEPTH_TEXTURE, SCREEN_UV).r * 2.0 - 1.0;
	float depth = PROJECTION_MATRIX[3][2] / (depth_texture + PROJECTION_MATRIX[2][2]);
	float depth_blend = exp((depth+VERTEX.z + depth_offset) * -beers_law);
	depth_blend = clamp(1.0 - depth_blend, 0.0, 1.0);	
	float depth_blend_power = clamp(pow(depth_blend, 50.0), 0.0, 1.0);

	// Retrieving depth color and applying the deep and shallow colors
	vec3 screen_color = textureLod(SCREEN_TEXTURE, SCREEN_UV, depth_blend_power * 2.5).rgb;
	vec3 depth_color = mix(color_shallow.rgb, color_deep.rgb, depth_blend_power);
	
	vec3 color = mix(screen_color * depth_color, depth_color * 0.25, depth_blend_power * 0.5);
	color = mix(color_bay.rgb, color, clamp(pow(depth_blend, 3) * 500.0, 0, 1.0));
	// Getting edge depth calc
	float z_depth = edge(texture(DEPTH_TEXTURE, SCREEN_UV).x);
	float z_pos = edge(FRAGCOORD.z);
	float z_dif = z_depth - z_pos;
	
	// Time calculations for wave (normal map) movement
	vec2 time = (TIME * wave_direction) * time_scale; // Movement rate of first wave
	vec2 time2 = (TIME * wave_direction2) * time_scale; // Movement rate of second wave

	ALBEDO = clamp(albedo + color,vec3(0.0),vec3(1.0));
	ALPHA = clamp(pow(depth_blend, 1) * 5.0, 0, 1.0);
	
	float off = Time * TimeMulti * 0.01;
	float off2 = Time * TimeMulti;
	NORMAL_MAP = mix(texture(wave_normal, UV * 5.0 - off), texture(wave_normal2, UV * 5.0 - off), (sin(off2) + 1.0) / 2.0).rgb;
	NORMAL_MAP_DEPTH = mix(wave_normal_str, wave_normal_str2, (sin(off2) + 1.0) / 2.0) * 2.0;
	//ROUGHNESS = 0.5;
	//SPECULAR = 1.0;
}
