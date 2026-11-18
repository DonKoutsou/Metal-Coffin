shader_type spatial;

render_mode world_vertex_coords;

uniform float NoiseScale;

uniform sampler2D heightMap : filter_linear_mipmap, repeat_enable;


varying vec2 wUv;
uniform vec2 H = vec2(1.0,1.0);
varying float origHeight;
uniform float Blend;
uniform float BlendOffset;

uniform sampler2D Col : filter_linear_mipmap, repeat_enable;
uniform sampler2D norm : hint_normal,filter_linear_mipmap, repeat_enable;

uniform sampler2D terainCol : filter_linear_mipmap, repeat_enable;
uniform sampler2D terainNorm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_dip: repeat_enable, filter_linear_mipmap;
uniform sampler2D NoiseTexture: repeat_enable, filter_linear_mipmap;  // Add noise texture
uniform sampler2D pathMap: repeat_enable, filter_linear_mipmap;

uniform float startingLOD = 80.0;
uniform float LOD = 1.0;
uniform float TXScale;
uniform float TerainScale;
uniform float maskLOD = 1.0;
uniform float BlendLod = 10.0;

uniform float blend_width : hint_range(0.01, 0.5) = 0.25;
uniform float blend_strength : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	wUv = ((vec2(VERTEX.x, VERTEX.z)) * NoiseScale) * 0.001;
	//wUv = (UV) * NoiseScale;
	
	float height = texture(heightMap, wUv).r;
	origHeight = VERTEX.y;
	
	vec4 path = texture(pathMap, wUv);
	float p = min(1, path.r + path.g);
	float h = (height - (p * 0.01) - 0.5) * 2.0;
	
	VERTEX.y += h * H.x;
}

void fragment() {
	vec2 uv = wUv;
	// Scale the UVs for the main textures
	vec2 uv1 = uv * TerainScale;
	vec2 uv2 = uv * TXScale;
	
	float fade_distance = length(VERTEX);
	float l = max(0, fade_distance - startingLOD);
	float lRev = clamp(BlendLod - l, 0.0, 10.0) * 0.1;
	
	float hDif = clamp((origHeight * Blend + BlendOffset) * lRev, 0, 1);
	
	vec4 ground_dip_mask = texture(ground_dip, uv1);
	
	vec4 texColor1 = texture(terainCol, uv1);
	vec4 texColor2 = texture(Col, uv2);
	
	vec4 path = texture(pathMap, wUv);
	float p = min(1, (path.r * 0.2) + path.g);
	float p2 = min(1, (path.r) + path.g);
	
	vec3 patternNoise = texture(NoiseTexture, uv).rgb; // Sample red channel for noise; adjust scale as needed
	vec4 fincol = mix(texColor1, texColor2, min(1,ground_dip_mask.r + patternNoise.g + p));
	
	ALBEDO.rgb = mix(fincol,  texColor2, hDif).rgb;
	
	vec4 texNorm1 = texture(terainNorm, uv1);
	vec4 texNorm2 = texture(norm, uv2);
	
	vec4 finnorm = mix(texNorm1, texNorm2, min(1,ground_dip_mask.r + patternNoise.g + p2));
	
	NORMAL_MAP = mix(finnorm, texNorm2, hDif).rgb;
	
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
    NORMAL = normalize(mix(
        NORMAL,
        target_normal,
        edge_blend
    ));
}

//void light() {
//	// Called for every pixel for every light affecting the material.
//	// Uncomment to replace the default light processing function with this one.
//}
