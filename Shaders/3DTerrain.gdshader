shader_type spatial;

render_mode world_vertex_coords, vertex_lighting, depth_prepass_alpha;

uniform float PathIn :hint_range(0.0, 1.0, 0.01);
uniform float terain_height : hint_range(0.0, 500.0, 10.0);
uniform float startingLOD : hint_range(-50.0, 50.0, 0.1) = 80.0;
uniform float PathLOD :hint_range(0.0, 1.0, 0.001) = 1.0;
uniform vec2 of;

group_uniforms Textures;
uniform sampler2D GroundTexture: repeat_enable, filter_nearest_mipmap;
uniform sampler2D GroundNormalTexture: hint_normal, filter_nearest_mipmap, repeat_enable;
uniform vec2 Scale1;
uniform sampler2D GroundNormal2Texture: hint_normal, filter_nearest_mipmap, repeat_enable;
uniform sampler2D GroundTexture2: repeat_enable, filter_nearest_mipmap;
uniform vec2 Scale2;
uniform sampler2D GroundNormal4Texture: repeat_enable, filter_nearest_mipmap;
uniform sampler2D GroundTexture4: repeat_enable, filter_nearest_mipmap;
uniform vec2 Scale4;
uniform sampler2D GroundNormal5Texture: hint_normal, filter_nearest_mipmap, repeat_enable;
uniform sampler2D GroundTexture5: repeat_enable, filter_nearest_mipmap;
uniform vec2 Scale5;

global uniform sampler2D TopographyVisualData: repeat_disable, filter_linear_mipmap;
uniform float NoiseScale;
uniform sampler2D gr : filter_linear_mipmap, repeat_disable;
uniform sampler2D MaskGr : filter_linear_mipmap, repeat_disable;
uniform float NormalD;

group_uniforms Detail;
uniform sampler2D ground_dip: repeat_enable, filter_linear_mipmap;
uniform float ground_dip_displacement_ammount :hint_range(0.0, 1.0, 0.01);

//Globals
global uniform float FADE_DISTANCE_START;
global uniform float FADE_DISTANCE_END;
//global uniform bool TriDTopography;
global uniform sampler2D PathMap: repeat_disable, filter_linear_mipmap;

//Varying
varying vec2 wUv;
varying float height ;
varying float orig_height ;

float remap(float value, float in_min, float in_max, float out_min, float out_max) {
	return out_min + (value - in_min) * (out_max - out_min) / (in_max - in_min);
}

void vertex() {
	wUv = ((vec2(VERTEX.x, VERTEX.z)) * NoiseScale) * 0.001 + of;
	
	vec3 heightT = texture(TopographyVisualData, wUv).rgb;
	orig_height = heightT.r;
	
	float clutterHeight = heightT.g;
	orig_height = max(orig_height, clutterHeight);
	
	height = (orig_height - 0.5) * 2.0;
	height = remap(height, - 0.4, 1.0, 0.0, 1.0);
	
	vec3 patternNoise = texture(MaskGr, vec2(1.0 - orig_height, 0.0)).rgb; // Sample red channel for noise; adjust scale as needed
	float groundMask = 1.0 - patternNoise.g - patternNoise.b;
	
	vec2 uv1 = wUv * Scale1;
	float disp = 1.0 - texture(ground_dip, uv1).r;

	vec4 path = texture(PathMap, wUv);
	float path_mask = min(1, path.r + path.g);
	
	height += ((disp - 0.5) * 2.0) * ground_dip_displacement_ammount * groundMask * (1.0 - path_mask);
	
	float h = height - (path_mask * PathIn);
	
	VERTEX.y = h * terain_height;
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
	vec2 uv = wUv;
	vec2 uvnoise = uv;
	
	float l = max(0, fade_distance - startingLOD);
	vec3 patternNoise = texture(MaskGr, vec2(1.0 - orig_height, 0.0)).rgb; // Sample red channel for noise; adjust scale as needed
	
	//if (TriDTopography)
	//{
		//vec2 uv2 = uv * Scale2;
		//
		//vec4 path = texture(PathMap, wUv, 6.0);
		//float p = min(1, (path.r ) + path.g);
		//float groundMask = patternNoise.g;
		//
		//vec3 sand = texture(GroundTexture2, uv2).rgb;
		//sand = vec3(sand.r + sand.g + sand.b) / 3.0;
		//
		//ALBEDO.rgb = mix(texture(gr, vec2(1.0 - height, 0)).rgb, sand, groundMask);
		//
		//vec3 texNormal2 = texture(GroundNormal2Texture, uv2).rgb;
		//
		//NORMAL_MAP = texNormal2 * groundMask;
		//NORMAL_MAP_DEPTH = NormalD;
	//}
	//else
	//{
	vec4 ground_dip_mask = texture(ground_dip, uv * Scale1);
	vec4 path = textureLod(PathMap, wUv, l * PathLOD);
	float p = min(1, (path.r ) + path.g);
	float groundMask = 1.0 - min(1, patternNoise.r + patternNoise.g + patternNoise.b);
	
	vec2 uv1 = uv * Scale1;
	vec2 uv2 = uv * Scale2;
	vec2 uv4 = uv * Scale4;
	vec2 uv5 = uv * Scale5;

	// COLOR
	vec4 texColor1 = texture(GroundTexture, uv1);
	vec4 texColor2 = texture(GroundTexture2, uv2);
	vec4 texColor4 = texture(GroundTexture4, uv4);
	vec4 texColor5 = texture(GroundTexture5, uv5);

	vec4 fincol = mix(texColor1, texColor2, min(1,(ground_dip_mask.r * groundMask)+ patternNoise.g));
	fincol = mix(fincol, texColor4, patternNoise.r);
	fincol = mix(fincol, texColor5, p * (1.0 - patternNoise.b));
	
	ALBEDO.rgb = fincol.rgb;
	
	// NORMAL
	
	vec3 texNormal1 = texture(GroundNormalTexture, uv1).rgb;
	vec3 texNormal2 = texture(GroundNormal2Texture, uv2).rgb;
	vec3 texNormal4 = texture(GroundNormal4Texture, uv4).rgb;
	vec3 texNormal5 = texture(GroundNormal5Texture, uv5).rgb;
		
	vec3 finNorm = mix(texNormal1, texNormal2, min(1,(ground_dip_mask.r * groundMask)+ patternNoise.g));
	finNorm = mix(finNorm, texNormal4, patternNoise.r);
	finNorm = mix(finNorm, texNormal5, min(1, p));

	NORMAL_MAP = finNorm;
	NORMAL_MAP_DEPTH = NormalD;
	//}
	
}
