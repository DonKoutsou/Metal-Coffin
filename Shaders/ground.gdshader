shader_type canvas_item;

// Color textures
uniform sampler2D GroundTexture: repeat_enable, filter_linear_mipmap;
//uniform sampler2D GroundTextureMask: repeat_enable, filter_nearest_mipmap_anisotropic;
uniform sampler2D GroundTexture2: repeat_enable, filter_linear_mipmap;
//uniform sampler2D GroundTexture3: repeat_enable, filter_linear_mipmap;
uniform sampler2D GroundTexture4: repeat_enable, filter_linear_mipmap;

global uniform sampler2D PathMap: repeat_enable, filter_linear_mipmap;

uniform sampler2D ground_dip: repeat_enable, filter_linear_mipmap;
global uniform sampler2D TopographyVisualData: repeat_disable, filter_linear_mipmap;
uniform sampler2D gr : filter_nearest_mipmap, repeat_disable;
uniform sampler2D maskgr : filter_linear_mipmap, repeat_disable;

//uniform sampler2D NoiseTexture: repeat_enable, filter_linear_mipmap;  // Add noise texture
// Normal texture
uniform sampler2D GroundNormalTexture: hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D GroundNormal2Texture: hint_normal, filter_linear_mipmap, repeat_enable;
//uniform sampler2D GroundNormal3Texture: hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D GroundNormal4Texture: hint_normal, filter_linear_mipmap, repeat_enable;
uniform float NormalD = 1.0;
uniform float Light = 1.0;
uniform float SeaLight = 1.0;
uniform float LOD = 10.0;
uniform float Path_LOD = 10.0;
// Custom offset for camera movement
uniform vec2 offset;
uniform vec2 Scale1;
uniform vec2 Scale2;
uniform vec2 Scale3;
uniform vec2 Scale4;

//uniform float z = 0.5;

uniform float z = 0.5;

void fragment() {
	vec2 uv = (UV - vec2(0.5, 0.5) + offset) * z + vec2(0, 1.0);
	// Scale the UVs for the main textures
	vec2 uv1 = uv * Scale1;
	vec2 uv2 = uv * Scale2;
	vec2 uv3 = uv * Scale3;
	vec2 uv4 = uv * Scale4;
	vec2 uvnoise = uv;
	// Sample noise texture
	//float t = abs(1.0 - texture(GroundTextureMask, uv).r) * 5.0;
	
	float h = texture(TopographyVisualData, uvnoise).r;
	//float texColormask = clamp(t, 0.0, 1.0);
	vec3 patternNoise = texture(maskgr, vec2(1.0 - h, 0.0)).rgb; // Sample red channel for noise; adjust scale as needed

	// Normalize noise to [0, 1] if necessary
	// patternNoise = (patternNoise + 1.0) / 2.0; // Uncomment if your noise texture has values in range [-1, 1]

	// Sample colors from the textures
	
	float lod = (1.0 - (h * 2.0 - 0.5));
	vec4 texColor1 = textureLod(GroundTexture, uv1, lod * LOD);
	vec4 texColor2 = textureLod(GroundTexture2, uv2, lod * LOD);
	//vec4 texColor3 = textureLod(GroundTexture3, uv3, lod * LOD);
	vec4 texColor4 = textureLod(GroundTexture4, uv4, lod * LOD);
	
	vec4 ground_dip_mask = textureLod(ground_dip, uv1, lod * LOD);
	
	vec3 texNormal1 = textureLod(GroundNormalTexture, uv1, lod * LOD).rgb;
	vec3 texNormal2 = textureLod(GroundNormal2Texture, uv2, lod * LOD).rgb;
	//vec3 texNormal3 = textureLod(GroundNormal3Texture, uv3, lod * LOD).rgb;
	//texNormal1.b = clamp(texNormal1.b + patternNoise, 0, 1);
	//texNormal2.b = clamp(texNormal2.b + patternNoise, 0, 1);
	// Blend colors based on sampled noise
	vec4 p = textureLod(PathMap, uvnoise, Path_LOD);
	float path = min(1.0, p.r + p.g);
	
	vec4 fincol = mix(texColor1, texColor2, min(1,ground_dip_mask.r + patternNoise.g + path));
	//vec4 water = mix(vec4(1.0), texture(gr, uvnoise), texColor3.r);
	//fincol = mix(fincol, water, patternNoise.b);
	fincol = mix(fincol, texColor4, patternNoise.r);
	
	vec3 finNorm = mix(texNormal1, texNormal2, patternNoise.g +  path);
	//finNorm = mix(finNorm, texNormal3, patternNoise.b);
	vec3 seaCol = texture(gr, vec2(1.0 - h, 0.0)).rgb;
	seaCol = clamp(pow(seaCol, vec3(SeaLight)), vec3(0.0), vec3(1.0));
	
	COLOR.rgb = mix(fincol.rgb, seaCol, patternNoise.b) ;
	//COLOR.rgb *= Light * (1.0 - lod);
	//COLOR = t;
	NORMAL_MAP = finNorm * (1.0 - patternNoise.b);
	//NORMAL_MAP += texture(NoiseTexture3, uv1).rgb;
	NORMAL_MAP_DEPTH = NormalD * (1.0 - lod) * (1.0 - patternNoise.b);
	
}
