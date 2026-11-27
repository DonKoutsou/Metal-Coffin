shader_type spatial;

render_mode world_vertex_coords, vertex_lighting;

uniform float PathIn :hint_range(0.0, 1.0, 0.01);
uniform vec2 H = vec2(1.0,1.0);
uniform float startingLOD = 80.0;
uniform float LOD = 1.0;
uniform float maskLOD = 1.0;
uniform float PathLOD = 1.0;

uniform float b;

group_uniforms Textures;
uniform sampler2D GroundTexture: repeat_enable, filter_linear_mipmap;
uniform sampler2D GroundNormalTexture: hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec2 Scale1;
uniform sampler2D GroundNormal2Texture: hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D GroundTexture2: repeat_enable, filter_linear_mipmap;
uniform vec2 Scale2;
uniform sampler2D GroundNormal3Texture: hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D GroundTexture3: repeat_enable, filter_linear_mipmap;
uniform vec2 Scale3;
uniform sampler2D GroundNormal4Texture: repeat_enable, filter_linear_mipmap;
uniform sampler2D GroundTexture4: repeat_enable, filter_linear_mipmap;
uniform vec2 Scale4;
uniform sampler2D GroundNormal5Texture: hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D GroundTexture5: repeat_enable, filter_linear_mipmap;
uniform vec2 Scale5;

uniform sampler2D heightMap : filter_linear_mipmap, repeat_disable;
uniform float NoiseScale;
uniform sampler2D gr : filter_linear_mipmap, repeat_enable;
uniform sampler2D NoiseTexture: repeat_disable, filter_linear_mipmap;  // Add noise texture
uniform float NormalD;

group_uniforms Detail;
uniform sampler2D ground_dip: repeat_enable, filter_linear_mipmap;
uniform vec2 dispScale;
uniform float dispAmm :hint_range(0.0, 1.0, 0.01);
uniform float WaterDispAmm :hint_range(0.0, 1.0, 0.01);

//Globals
global uniform float FADE_DISTANCE_START;
global uniform float FADE_DISTANCE_END;
global uniform bool TriDTopography;
global uniform sampler2D PathMap: repeat_enable, filter_linear_mipmap;
//Varying
varying vec2 wUv;
varying float height ;
uniform vec2 of;

void vertex() {
	wUv = ((vec2(VERTEX.x, VERTEX.z)) * NoiseScale) * 0.001  + of;
	//wUv = (UV) * NoiseScale;
	
	vec3 patternNoise = texture(NoiseTexture, wUv).rgb; // Sample red channel for noise; adjust scale as needed
	float groundMask = 1.0 - min(1, patternNoise.g);
	float waterMask = patternNoise.b;
	//height = textureLod(heightMap, wUv, p *2.0).r;
	height = texture(heightMap, wUv).r;
	
	vec2 uv1 = wUv * dispScale;
	float disp = 1.0 - texture(ground_dip, uv1).r;
	float p = 0.0;
	if (!TriDTopography)
	{
		vec4 path = texture(PathMap, wUv);
		p = min(1, path.r + path.g);
	}
	
	height += ((disp - 0.5) * 2.0) * dispAmm * groundMask;
	height -= WaterDispAmm * waterMask;
	//height -= max(0.03, disp * dispAmm * 5.0) * waterMask;
	//height += disp * dispAmm * 0.1 * (1.0 - patternNoise.b);
	
	float h = (height- (p * PathIn) - 0.5) * 2.0;
	
	VERTEX.y = h * H.x;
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
	vec2 uv1 = uv * Scale1;
	vec2 uv2 = uv * Scale2;
	vec2 uv3 = uv * Scale3;
	vec2 uv4 = uv * Scale4;
	vec2 uv5 = uv * Scale5;
	vec2 uvnoise = uv;
	float l = max(0, fade_distance - startingLOD);
	if (TriDTopography)
	{
		vec3 patternNoise = textureLod(NoiseTexture, uvnoise, l * maskLOD).rgb; // Sample red channel for noise; adjust scale as needed

		float groundMask = patternNoise.g;
		vec3 sand = texture(GroundTexture2, uv2).rgb;
		sand = vec3(sand.r + sand.g + sand.b) / 3.0;
		
		ALBEDO.rgb = mix(texture(gr, vec2(1.0 - height, 0)).rgb, sand, groundMask);
		
		vec3 texNormal2 = texture(GroundNormal2Texture, uv2).rgb;
		NORMAL_MAP = texNormal2 * groundMask;
		NORMAL_MAP_DEPTH = NormalD;
	}
	else
	{
		
		vec3 patternNoise = textureLod(NoiseTexture, uvnoise, l * maskLOD).rgb; // Sample red channel for noise; adjust scale as needed
		// Sample colors from the textures
		vec4 texColor1 = texture(GroundTexture, uv1);
		vec4 texColor2 = texture(GroundTexture2, uv2);
		vec4 texColor3 = texture(GroundTexture3, uv3);
		vec4 texColor4 = texture(GroundTexture4, uv4);
		vec4 texColor5 = texture(GroundTexture5, uv5);
		
		vec4 ground_dip_mask = texture(ground_dip, uv1);
		
		vec3 texNormal1 = texture(GroundNormalTexture, uv1).rgb;
		vec3 texNormal2 = texture(GroundNormal2Texture, uv2).rgb;
		vec3 texNormal3 = texture(GroundNormal3Texture, uv3).rgb;
		vec3 texNormal4 = texture(GroundNormal4Texture, uv4).rgb;
		vec3 texNormal5 = texture(GroundNormal5Texture, uv5).rgb;
		

		vec4 path = textureLod(PathMap, wUv, l * PathLOD);
		float p = min(1, (path.r ) + path.g);
		float p2 = min(1, (path.r) + path.g);
		//texNormal1.b = clamp(texNormal1.b + patternNoise, 0, 1);
		//texNormal2.b = clamp(texNormal2.b + patternNoise, 0, 1);
		// Blend colors based on sampled noise
		float groundMask = 1.0 - min(1, patternNoise.r + patternNoise.g + patternNoise.b);
		vec4 fincol = mix(texColor1, texColor2, min(1,(ground_dip_mask.r * groundMask)+ patternNoise.g));
		//vec4 fincol = mix(texColor1, texColor2, patternNoise.g);
		
		fincol = mix(fincol, texColor3, patternNoise.b);
		fincol = mix(fincol, texColor4, patternNoise.r);
		fincol = mix(fincol, texColor5, p);
		
		vec3 finNorm = mix(texNormal1, texNormal2, min(1,(ground_dip_mask.r * groundMask)+ patternNoise.g));
		finNorm = mix(finNorm, texNormal3, patternNoise.b);
		finNorm = mix(finNorm, texNormal4, patternNoise.r);
		finNorm = mix(finNorm, texNormal5, min(1, p2));
		
		ALBEDO.rgb = fincol.rgb;
		NORMAL_MAP = finNorm;
		NORMAL_MAP_DEPTH = NormalD;
	}
}
