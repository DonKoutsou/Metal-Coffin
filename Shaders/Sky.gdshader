
// NOTE: Shader automatically converted from Godot Engine 4.7.2.rc's ProceduralSkyMaterial.

shader_type sky;

render_mode use_half_res_pass;

uniform vec4 sky_top_color : source_color = vec4(0.385, 0.454, 0.55, 1.0);
uniform vec4 sky_horizon_color : source_color = vec4(0.646, 0.656, 0.67, 1.0);
uniform float inv_sky_curve : hint_range(1, 100) = 4.0;
uniform vec4 ground_bottom_color : source_color = vec4(0.2, 0.169, 0.133, 1.0);
uniform vec4 ground_horizon_color : source_color = vec4(0.646, 0.656, 0.67, 1.0);
uniform float inv_ground_curve : hint_range(1, 100) = 30.0;
uniform float sun_angle_max = 0.877;
uniform float inv_sun_curve : hint_range(1, 100) = 22.78;
uniform float exposure : hint_range(0, 128) = 1.0;

group_uniforms CLOUDS;
uniform bool add_clouds = true;
uniform float cloud_scale : hint_range(0.0, 1.0, 0.01) = 0.25;
uniform float speed : hint_range(0.0, 0.25, 0.001) = 0.002;
uniform float cloud_dark : hint_range(0.0, 1.0, 0.01) = 0.5;
uniform float cloud_light : hint_range(0.0, 1.0, 0.01) = 0.3;
uniform float cloud_cover : hint_range(0.0, 1.0, 0.01) = 0.2;
uniform float cloud_alpha : hint_range(0.0, 10.0, 0.01) = 8.0;
uniform float sky_tint : hint_range(0.0, 1.0, 0.001) = 0.5;
uniform float height_offset : hint_range(0.0, 1.0, 0.001) = 0.2;
uniform float sky_contribution : hint_range(0.0, 1.0, 0.1) = 0.5;

group_uniforms MOUNTAINS;
uniform bool add_mountains = true;
uniform float mountain_height : hint_range(0.0, 0.5) = 0.12;
uniform float mountain_scale : hint_range(0.1, 20.0) = 3.0;
uniform float mountain_roughness : hint_range(0.0, 2.0) = 0.6;
uniform float mountain_offset : hint_range(-0.5, 0.5) = 0.0;
uniform float mountain_softness : hint_range(0.0001, 0.05) = 0.003;

global uniform vec2 Cloud_Offset;

const mat2 m = mat2(vec2( 1.6, 1.2), vec2(-1.2, 1.6));

vec2 hash( vec2 p ) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}
float noise( in vec2 p ) {
	const float K1 = 0.366025404; // (sqrt(3)-1)/2;
	const float K2 = 0.211324865; // (3-sqrt(3))/6;
	vec2 i = floor(p + (p.x + p.y)*K1);
	vec2 a = p - i + (i.x + i.y) * K2;
	vec2 o = (a.x > a.y) ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	vec2 b = a - o + K2;
	vec2 c = a - 1.0 + 2.0 * K2;
	vec3 h = max(0.5 - vec3(dot(a, a), dot(b, b), dot(c, c)), 0.0 );
	vec3 n = h * h * h * h * vec3(dot(a, hash(i + 0.0)), dot(b, hash(i + o)), dot(c, hash(i + 1.0)));
	return dot(n, vec3(70.0));
}
float fbm(vec2 n) {
	float total = 0.0, amplitude = 0.1;
	for (int i = 0; i < 7; i++) {
		total += noise(n) * amplitude;
		n = m * n;
		amplitude *= 0.4;
	}
	return total;
}

float mountain_height_at(vec3 dir) {
    // Convert horizontal direction to an angle around the horizon.
    float angle = atan(dir.z, dir.x);

    // Periodic coordinates prevent a visible seam
    // where the panorama wraps around.
    vec2 p = vec2(cos(angle), sin(angle)) * mountain_scale;

    float large = fbm(p);
    float detail = noise(p * 3.0) * 0.15;
    float ridges = 1.0 - abs(noise(p * 1.7));

    float shape = large
        + detail * mountain_roughness
        + ridges * 0.15;

    return mountain_offset + mountain_height * (0.5 + shape);
}

void sky() {
	float v_angle = clamp(EYEDIR.y, -1.0, 1.0);
	vec3 sky = mix(sky_top_color.rgb, sky_horizon_color.rgb, clamp(pow(1.0 - v_angle, inv_sky_curve), 0.0, 1.0));

	if (LIGHT0_ENABLED) {
		float sun_angle = dot(LIGHT0_DIRECTION, EYEDIR);
		float sun_size = cos(LIGHT0_SIZE);
		if (sun_angle > sun_size) {
			sky = LIGHT0_COLOR * LIGHT0_ENERGY;
		} else if (sun_angle > sun_angle_max) {
			float c2 = (sun_size - sun_angle) / (sun_size - sun_angle_max);
			sky = mix(sky, LIGHT0_COLOR * LIGHT0_ENERGY, clamp(pow(1.0 - c2, inv_sun_curve), 0.0, 1.0));
		}
	}

	if (LIGHT1_ENABLED) {
		float sun_angle = dot(LIGHT1_DIRECTION, EYEDIR);
		float sun_size = cos(LIGHT1_SIZE);
		if (sun_angle > sun_size) {
			sky = LIGHT1_COLOR * LIGHT1_ENERGY;
		} else if (sun_angle > sun_angle_max) {
			float c2 = (sun_size - sun_angle) / (sun_size - sun_angle_max);
			sky = mix(sky, LIGHT1_COLOR * LIGHT1_ENERGY, clamp(pow(1.0 - c2, inv_sun_curve), 0.0, 1.0));
		}
	}
	
	vec3 ground = mix(ground_bottom_color.rgb, ground_horizon_color.rgb, clamp(pow(1.0 + v_angle, inv_ground_curve), 0.0, 1.0));

	COLOR = mix(ground, sky, step(0.0, EYEDIR.y)) * exposure;
	if(add_clouds){
		vec3 normal = normalize(EYEDIR);
		vec3 plane_intersect = normal / (normal.y + height_offset);
		
		vec2 p = plane_intersect.xz;
		p.y *= -1.0;
		vec2 uv = p;
		
		vec2 cOffset = Cloud_Offset * vec2(-1, 1); //From 2D to 3D
		vec2 time = cOffset;
		float q = fbm(uv * cloud_scale * 0.5);
		
		//ridged noise shape
		float r = 0.0;
		uv *= cloud_scale;
		uv -= q - time;
		float weight = 0.8;
		for(int i = 0; i < 8; i++){
			r += abs(weight*noise( uv ));
			uv = m*uv + time;
			weight *= 0.7;
		}
		
		//noise shape
		float f = 0.0;
		uv = p;
		uv *= cloud_scale;
		uv -= q - time;
		weight = 0.7;
		for(int i = 0; i < 8; i++){
			f += weight*noise( uv );
			uv = m*uv + time;
			weight *= 0.6;
		}
		
		f *= r + f;
		
		//noise colour
		float c = 0.0;
		time = cOffset * 2.0;
		uv = p;
		uv *= cloud_scale * 2.0;
		uv -= q - time;
		weight = 0.4;
		for(int i = 0; i < 7; i++){
			c += weight*noise( uv );
			uv = m*uv + time;
			weight *= 0.6;
		}
		
		//noise ridge colour
		float c1 = 0.0;
		time = cOffset * 3.0;
		uv = p;
		uv *= cloud_scale * 3.0;
		uv -= q - time;
		weight = 0.4;
		for (int i = 0; i < 7; i++){
			c1 += abs(weight*noise( uv ));
			uv = m*uv + time;
			weight *= 0.6;
		}
		
		c += c1;
		
		vec3 skycolour = COLOR;
		vec3 cloudcolour = vec3(1.1, 1.1, 0.9) * clamp((cloud_dark + cloud_light * c), 0.0, 1.0);
		float horizon_fall_off = max(normal.y, 0.0);

		f = cloud_cover + cloud_alpha * f * r;
		
		vec3 result = mix(skycolour, clamp(sky_tint * skycolour + cloudcolour, 0.0, 1.0), clamp(f + c, 0.0, 1.0) * horizon_fall_off);

		COLOR = result;
	}
	if (add_mountains) {
	    vec3 dir = normalize(EYEDIR);

	    // Distant mountains
	    float far_horizon = mountain_height_at(dir);

	    float far_mask = 1.0 - smoothstep(
	        far_horizon - mountain_softness,
	        far_horizon + mountain_softness,
	        dir.y
	    );

	    vec3 far_color = mix(
	        ground_horizon_color.rgb,
	        sky_horizon_color.rgb,
	        0.45
	    );

	    COLOR = mix(COLOR, far_color, far_mask);

	    // Closer mountains
	    float angle = atan(dir.z, dir.x);

	    vec2 p = vec2(
	        cos(angle + 0.7),
	        sin(angle + 0.7)
	    ) * mountain_scale * 1.5;

	    float near_horizon =
	        mountain_offset +
	        mountain_height * 0.65 +
	        fbm(p) * mountain_height * 0.8;

	    float near_mask = 1.0 - smoothstep(
	        near_horizon - mountain_softness,
	        near_horizon + mountain_softness,
	        dir.y
	    );

	    COLOR = mix(
	        COLOR,
	        ground_bottom_color.rgb,
	        near_mask
	    );
	}
}
