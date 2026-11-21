shader_type spatial;

render_mode world_vertex_coords;

//GLOBALS
global uniform sampler2D PathMap: repeat_enable, filter_linear_mipmap;

//MAPS
group_uniforms Maps;
uniform sampler2D heightMap : filter_linear_mipmap, repeat_enable;
uniform float NoiseScale;
uniform sampler2D Sand_BCR : filter_linear_mipmap, repeat_enable;
uniform sampler2D norm : hint_normal,filter_linear_mipmap, repeat_enable;
uniform float TXScale;
uniform sampler2D terainCol : filter_linear_mipmap, repeat_enable;
uniform sampler2D terainNorm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float TerainScale;
uniform sampler2D ground_dip: repeat_enable, filter_linear_mipmap;
uniform sampler2D NoiseTexture: repeat_enable, filter_linear_mipmap;  // Add noise texture


uniform float Blend;
uniform float BlendOffset;
uniform vec2 H = vec2(1.0,1.0);

global uniform bool TriDTopography;
group_uniforms LOD;
global uniform float FADE_DISTANCE_START;
global uniform float FADE_DISTANCE_END;
uniform float startingLOD = 80.0;
uniform float LOD = 1.0;
uniform sampler2D gr : filter_linear_mipmap, repeat_enable;

uniform float maskLOD = 1.0;
uniform float BlendLod = 10.0;
uniform float blend_width : hint_range(0.01, 0.5) = 0.25;
uniform float blend_strength : hint_range(0.0, 1.0) = 1.0;

//Varyings
varying vec2 wUv;
varying float origHeight;
varying float height;

void vertex() {
	wUv = ((vec2(VERTEX.x, VERTEX.z)) * NoiseScale) * 0.001;
	//wUv = (UV) * NoiseScale;
	
	height = texture(heightMap, wUv).r;
	origHeight = VERTEX.y;
	
	vec4 path = texture(PathMap, wUv);
	float p = min(1, path.r + path.g);
	float h = (height - (p * 0.01) - 0.5) * 2.0;
	
	VERTEX.y += h * H.x;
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
		float lRev = clamp(BlendLod - l, 0.0, 10.0) * 0.1;
	
		float hDif = clamp((origHeight * Blend + BlendOffset) * lRev, 0, 1);
		
		vec4 ground_dip_mask = texture(ground_dip, uv1);
		
		vec4 texColor1 = texture(terainCol, uv1);
		vec4 texColor2 = texture(Sand_BCR, uv2);
		
		vec4 path = texture(PathMap, wUv);
		float p = min(1, (path.r * 0.2) + path.g);
		float p2 = min(1, (path.r) + path.g);
		
		vec3 patternNoise = texture(NoiseTexture, uv).rgb; // Sample red channel for noise; adjust scale as needed
		vec4 fincol = mix(texColor1, texColor2, min(1,ground_dip_mask.r + patternNoise.g + p));
		
		ALBEDO.rgb = mix(fincol,  texColor2, hDif).rgb;
		
		vec4 texNorm1 = texture(terainNorm, uv1);
		vec4 texNorm2 = texture(norm, uv2);
		
		vec4 finnorm = mix(texNorm1, texNorm2, min(1,ground_dip_mask.r + patternNoise.g + p2));
		
		NORMAL_MAP = mix(finnorm, texNorm2, hDif).rgb;
		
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