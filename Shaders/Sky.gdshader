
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

group_uniforms SUN;

uniform sampler2D sun_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_sun_texture = false;
uniform float sun_radius : hint_range(0.01, 20.0) = 1.0;
uniform float sun_brightness : hint_range(0.0, 100.0) = 5.0;
uniform float sun_glow_size : hint_range(0.0, 45.0) = 15.0;
uniform float sun_glow_strength : hint_range(0.0, 10.0) = 1.0;
uniform float sun_glow_curve : hint_range(1.0, 100.0) = 8.0;

group_uniforms MOON;

uniform sampler2D moon_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform bool use_moon_texture = true;
uniform float moon_radius : hint_range(0.01, 20.0) = 2.0;
uniform float moon_brightness : hint_range(0.0, 10.0) = 1.0;
uniform float moon_glow_size : hint_range(0.0, 45.0) = 5.0;
uniform float moon_glow_strength : hint_range(0.0, 10.0) = 0.1;
uniform float moon_glow_curve : hint_range(1.0, 100.0) = 4.0;
uniform float moon_rotation : hint_range(-180.0, 180.0) = 0.0;

group_uniforms CLOUDS;
uniform bool add_clouds = true;
uniform sampler2D cloud_noise : filter_linear_mipmap, repeat_enable;
uniform float noise_texture_scale = 0.1;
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

float noise(vec2 p) {
    return texture(
        cloud_noise,
        p * noise_texture_scale
    ).r * 2.0 - 1.0;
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


vec3 draw_celestial_body(vec3 background,vec3 view_dir,vec3 light_dir,vec3 light_color,sampler2D body_texture,bool use_texture,float angular_radius,float brightness,float glow_size,float glow_strength,float glow_curve,float rotation) {
    vec3 dir = normalize(light_dir);
    float alignment = dot(view_dir, dir);

    float radius = radians(angular_radius);
    float outer_radius = radius + radians(glow_size);

    float disc_edge = cos(radius);
    float glow_edge = cos(outer_radius);

    // Skip pixels outside the celestial body and its glow.
    if (alignment <= glow_edge) {
        return background;
    }

    // Atmospheric glow.
    float glow = smoothstep(glow_edge,disc_edge,alignment);

    glow = pow(glow, glow_curve);

    background += light_color * glow * glow_strength;

    // Outside the actual disc.
    if (alignment < disc_edge) 
	{
        return background;
    }

    // Construct a local coordinate system.
    vec3 reference_up = vec3(0.0, 1.0, 0.0);

    // Avoid a degenerate cross product near the poles.
    if (abs(dot(dir, reference_up)) > 0.999) {reference_up = vec3(0.0, 0.0, 1.0);}

    vec3 right = normalize(cross(dir, reference_up));
    vec3 up = normalize(cross(right, dir));

    // Project the viewing direction onto the texture plane.
    vec2 projected = vec2(dot(view_dir, right),-dot(view_dir, up));

    projected /= alignment * tan(radius);

    // Optional texture rotation.
    float a = radians(rotation);
    float c = cos(a);
    float s = sin(a);

    projected = mat2(vec2(c, s),vec2(-s, c)) * projected;

    vec2 uv = projected * 0.5 + 0.5;

    vec4 body = vec4(1.0);

    if (use_texture) {
        body = texture(body_texture, uv);
    }

    vec3 body_color = body.rgb * light_color * brightness;

    return mix(background, body_color, body.a);
}

vec4 calculate_clouds(vec3 dir) {
    vec3 normal = normalize(dir);

    // Skip clouds below the horizon.
    if (normal.y <= 0.0) {
        return vec4(0.0);
    }

    // Prevent division by zero.
    vec3 plane_intersect =normal / max(normal.y + height_offset, 0.0001);

    vec2 p = plane_intersect.xz;
    p.y *= -1.0;

    vec2 uv = p;

    vec2 cOffset = Cloud_Offset * vec2(-1.0, 1.0);
    vec2 time = cOffset;

    float q = fbm(uv * cloud_scale * 0.5);

    // Ridged noise shape.
    float r = 0.0;
    uv *= cloud_scale;
    uv -= q - time;

    float weight = 0.8;

    for (int i = 0; i < 8; i++) {
        r += abs(weight * noise(uv));
        uv = m * uv + time;
        weight *= 0.7;
    }

    // Noise shape.
    float f = 0.0;
    uv = p;
    uv *= cloud_scale;
    uv -= q - time;
    weight = 0.7;

    for (int i = 0; i < 8; i++) {
        f += weight * noise(uv);
        uv = m * uv + time;
        weight *= 0.6;
    }

    f *= r + f;

    // Noise colour.
    float c = 0.0;
    time = cOffset * 2.0;
    uv = p;
    uv *= cloud_scale * 2.0;
    uv -= q - time;
    weight = 0.4;

    for (int i = 0; i < 7; i++) {
        c += weight * noise(uv);
        uv = m * uv + time;
        weight *= 0.6;
    }

    // Noise ridge colour.
    float c1 = 0.0;
    time = cOffset * 3.0;
    uv = p;
    uv *= cloud_scale * 3.0;
    uv -= q - time;
    weight = 0.4;

    for (int i = 0; i < 7; i++) {
        c1 += abs(weight * noise(uv));
        uv = m * uv + time;
        weight *= 0.6;
    }

    c += c1;

    // Calculate cloud colour.
    vec3 cloudcolour = vec3(1.1, 1.1, 0.9) * clamp(cloud_dark + cloud_light * c, 0.0, 1.0);

    // Calculate cloud opacity.
    float horizon_fall_off = max(normal.y, 0.0);

    f = cloud_cover + cloud_alpha * f * r;

    float opacity = clamp(f + c, 0.0, 1.0) * horizon_fall_off;

    return vec4(cloudcolour, opacity);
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
	vec3 originalSky = mix(sky_top_color.rgb, sky_horizon_color.rgb, clamp(pow(1.0 - v_angle, inv_sky_curve), 0.0, 1.0));
	vec3 sky = originalSky;

	if (LIGHT0_ENABLED) {
	    sky = draw_celestial_body(
	        sky,
	        EYEDIR,
	        LIGHT0_DIRECTION,
	        LIGHT0_COLOR,
	        sun_texture,
	        use_sun_texture,
	        sun_radius,
	        sun_brightness,
	        sun_glow_size,
	        sun_glow_strength,
	        sun_glow_curve,
	        0.0
	    );
	}

	if (LIGHT1_ENABLED) {
	    sky = draw_celestial_body(
	        sky,
	        EYEDIR,
	        LIGHT1_DIRECTION,
	        LIGHT1_COLOR,
	        moon_texture,
	        use_moon_texture,
	        moon_radius,
	        moon_brightness,
	        moon_glow_size,
	        moon_glow_strength,
	        moon_glow_curve,
	        moon_rotation
	    );
	}
	
	vec3 ground = mix(ground_bottom_color.rgb, ground_horizon_color.rgb, clamp(pow(1.0 + v_angle, inv_ground_curve), 0.0, 1.0));

	COLOR = mix(ground, sky, step(0.0, EYEDIR.y)) * exposure;
	if (add_clouds && EYEDIR.y > 0.0) {
	    vec4 clouds = calculate_clouds(EYEDIR);

	    vec3 cloudcolour = clamp(
	        sky_tint * originalSky + clouds.rgb,
	        0.0, 1.0
	    );

	    COLOR = mix(COLOR, cloudcolour, clamp(clouds.a * 2.0, 0, 1.0));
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
