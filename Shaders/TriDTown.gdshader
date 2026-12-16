shader_type spatial;

render_mode world_vertex_coords;

//GLOBALS
global uniform sampler2D PathMap: repeat_enable, filter_linear_mipmap;

//MAPS
group_uniforms Maps;

global uniform sampler2D TopographyVisualData: repeat_enable, filter_linear_mipmap;
uniform float NoiseScale;
uniform sampler2D Sand_BCR : filter_linear_mipmap, repeat_enable;
uniform sampler2D norm : hint_normal,filter_linear_mipmap, repeat_enable;
uniform float TXScale;
uniform sampler2D terainCol : filter_linear_mipmap, repeat_enable;
uniform sampler2D terainNorm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float TerainScale;
uniform sampler2D path_BCR : filter_linear_mipmap, repeat_enable;
uniform sampler2D path_norm : hint_normal,filter_linear_mipmap, repeat_enable;
uniform float pathScale;

uniform sampler2D ground_dip: repeat_enable, filter_linear_mipmap;
uniform vec2 dispScale;
uniform float dispAmm :hint_range(0.0, 1.0, 0.01);
uniform sampler2D MaskGr : repeat_disable, filter_linear_mipmap;
//uniform sampler2D NoiseTexture: repeat_enable, filter_linear_mipmap;  // Add noise texture
uniform float WaterDispAmm :hint_range(0.0, 1.0, 0.01);
uniform float PathIn :hint_range(0.0, 1.0, 0.01);

uniform float Blend;
uniform float BlendOffset;
uniform vec2 H = vec2(1.0,1.0);


group_uniforms LOD;

uniform float startingLOD = 80.0;
uniform float LOD = 1.0;
uniform sampler2D gr : filter_linear_mipmap, repeat_enable;

uniform float maskLOD = 1.0;
uniform float BlendLod = 10.0;
uniform float blend_width : hint_range(0.01, 0.5) = 0.25;
uniform float blend_strength : hint_range(0.0, 1.0) = 1.0;
uniform float NormalD;
uniform bool City;
uniform vec2 of;
//Varyings
varying vec2 wUv;
varying float origHeight;
varying float heightData;
varying float height;

global uniform bool TriDTopography;
global uniform float FADE_DISTANCE_START;
global uniform float FADE_DISTANCE_END;
global uniform float Time;
uniform float cell_size = 10.0;
uniform vec2 grid_offset = vec2(0.0);

float remap(float value, float in_min, float in_max, float out_min, float out_max) {
    return out_min + (value - in_min) * (out_max - out_min) / (in_max - in_min);
}

void vertex() {
	vec3 origin;
	
	if (City)
	{
		vec3 local_pos = (inverse(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;

	    vec2 center = (floor((local_pos.xz + grid_offset) / cell_size)+ 0.5) * cell_size + grid_offset;

	    origin = (MODEL_MATRIX * vec4(center.x, 0.0, center.y, 1.0)).xyz;
	}
	else
	{
		origin = vec3(VERTEX.x, MODEL_MATRIX[3].y, VERTEX.z);
	}
	wUv = ((vec2(origin.xz)) * NoiseScale) * 0.001  + of;
	//wUv = (UV) * NoiseScale;
	origHeight = VERTEX.y;
	
	
	heightData = texture(TopographyVisualData, wUv).r;
	
	height = (heightData - 0.5) * 2.0;
	height = remap(height, - 0.4, 1.0, 0.0, 1.0);
	height = clamp(height, 0.0, 1.0);
	
	vec3 patternNoise = texture(MaskGr, vec2(1.0 - heightData, 0)).rgb; // Sample red channel for noise; adjust scale as needed
	float groundMask = 1.0 - min(1, patternNoise.g);
	float waterMask = patternNoise.b;
	//height = textureLod(heightMap, wUv, p *2.0).r;
	
	vec2 uv1 = wUv * dispScale;
	float disp = 1.0 - texture(ground_dip, uv1).r;
	float p = 0.0;
	if (!TriDTopography)
	{
		vec4 path = texture(PathMap, wUv);
		p = min(1, path.r + path.g) * (1.0 - waterMask);
	}
	
	height += ((disp - 0.5) * 2.0) * dispAmm * groundMask * ( 1.0 - waterMask);
	height -= WaterDispAmm * waterMask;
	//height -= max(0.03, disp * dispAmm * 5.0) * waterMask;
	//height += disp * dispAmm * 0.1 * (1.0 - patternNoise.b);
	
	float h = height - (p * PathIn);
	
	VERTEX.y += (h * H.x) - origin.y;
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
	// Scale the UVs for the main textures
	vec2 uv1 = uv * TerainScale;
	vec2 uv2 = uv * TXScale;
	
	float l = max(0, fade_distance - startingLOD);
	if (TriDTopography)
	{
		vec4 path = texture(PathMap, wUv, 6.0);
		float p = min(1, (path.r ) + path.g);
		//ALBEDO.rgb = vec3(1.0,1.0,1.0);
		ALBEDO.rgb = texture(gr, vec2(1.0 - height, 0)).rgb;
		ALBEDO.rgb -= vec3(1.0,1.0,1.0) * p * 0.5;
	}
	else
	{
		vec2 uv5 = uv * pathScale;
		
		float lRev = clamp(BlendLod - l, 0.0, 10.0) * 0.1;
	
		float hDif = clamp((origHeight * Blend + BlendOffset) * lRev, 0, 1);
		
		vec4 ground_dip_mask = texture(ground_dip, uv1);
		
		vec4 texColor1 = texture(terainCol, uv1);
		vec4 texColor2 = texture(Sand_BCR, uv2);
		vec4 texColor5 = texture(path_BCR, uv5);
		
		vec4 path = texture(PathMap, wUv);
		float p = min(1, (path.r ) + path.g);
		
		vec3 patternNoise = texture(MaskGr, vec2(1.0 - heightData, 0.0)).rgb; // Sample red channel for noise; adjust scale as needed
		float groundMask = 1.0 - min(1, patternNoise.r + patternNoise.g + patternNoise.b);
		
		vec4 fincol = mix(texColor1, texColor2, min(1,(ground_dip_mask.r * groundMask)+ patternNoise.g));
		fincol = mix(fincol, texColor5, p * (1.0 - patternNoise.b));
		
		ALBEDO.rgb = mix(fincol,  texColor2, hDif).rgb;
		
		vec3 texNorm1 = texture(terainNorm, uv1).rgb;
		vec3 texNorm2 = texture(norm, uv2).rgb;
		vec3 texNorm5 = texture(path_norm, uv5).rgb;
		
		vec3 finNorm = mix(texNorm1, texNorm2, min(1,(ground_dip_mask.r * groundMask)+ patternNoise.g));
		finNorm = mix(finNorm, texNorm5, min(1, p));
		
		NORMAL_MAP = finNorm;
		NORMAL_MAP_DEPTH = NormalD;
		
	}
	
	
	float edge_dist = min(UV.x, 1.0 - UV.x);
	float edge_blend = 1.0 - smoothstep(
        0.0, blend_width, edge_dist
    );
	edge_blend *= blend_strength;

    // World up converted into view space
    vec3 world_up = vec3(0.0, 1.0, 0.0);
    vec3 target_normal = normalize(
        (VIEW_MATRIX * vec4(world_up, 0.0)).xyz
    );

    // NORMAL is in view space in fragment()
    NORMAL = normalize(mix(NORMAL,target_normal,edge_blend));
}