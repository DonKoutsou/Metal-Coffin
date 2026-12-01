
shader_type spatial;

render_mode unshaded, fog_disabled, cull_disabled,
    depth_draw_never, depth_test_disabled;

uniform sampler2D screen_texture :
    hint_screen_texture, repeat_disable, filter_linear;

uniform sampler2D depth_texture :
    hint_depth_texture, repeat_disable, filter_nearest;

group_uniforms Near_DOF;

uniform bool near_blur_enabled = true;

uniform float near_blur_start :
    hint_range(0.0, 50000.0, 0.1) = 5.0;

uniform float near_blur_end :
    hint_range(0.0, 50000.0, 0.1) = 20.0;

uniform float near_blur_strength :
    hint_range(0.0, 40.0, 0.1) = 6.0;


group_uniforms Far_DOF;

uniform bool far_blur_enabled = true;

uniform float far_blur_start :
    hint_range(0.0, 50000.0, 0.1) = 60.0;

uniform float far_blur_end :
    hint_range(0.0, 50000.0, 0.1) = 100.0;

uniform float far_blur_strength :
    hint_range(0.0, 40.0, 0.1) = 8.0;

uniform bool blur_sky = false;


group_uniforms Quality;

uniform bool depth_aware_blur = true;

uniform float depth_tolerance :
    hint_range(0.01, 100.0, 0.01) = 2.0;


group_uniforms Debug;

uniform bool debug_focus = false;
uniform bool debug_depth = false;

uniform float debug_depth_distance :
    hint_range(1.0, 50000.0) = 100.0;

group_uniforms;


const int SAMPLES = 16;
const float GOLDEN_ANGLE = 2.39996323;


// Convert depth buffer to camera-space distance.
float get_linear_depth(vec2 uv, mat4 inv_proj) {
    float depth = texture(depth_texture, uv).r;

    // Compatibility renderer (OpenGL NDC).
    vec3 ndc = vec3(uv, depth) * 2.0 - 1.0;

    vec4 view_pos = inv_proj * vec4(ndc, 1.0);

    return max(-view_pos.z / view_pos.w, 0.0);
}


// Calculate foreground blur factor.
float get_near_blur(float depth) {
    if (!near_blur_enabled) {
        return 0.0;
    }

    float end = max(
        near_blur_end,
        near_blur_start + 0.001
    );

    return 1.0 - smoothstep(
        near_blur_start,
        end,
        depth
    );
}


// Calculate background blur factor.
float get_far_blur(float depth) {
    if (!far_blur_enabled) {
        return 0.0;
    }

    float end = max(
        far_blur_end,
        far_blur_start + 0.001
    );

    return smoothstep(
        far_blur_start,
        end,
        depth
    );
}


void vertex() {
    // Godot 4.3+ reverse-Z fullscreen quad.
    POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}


void fragment() {
    vec2 uv = SCREEN_UV;

    float raw_depth = texture(depth_texture, uv).r;

    vec3 original = texture(screen_texture, uv).rgb;

    // Reverse-Z: untouched background depth is zero.
    bool is_sky = raw_depth <= 0.0;

    float linear_depth = get_linear_depth(
        uv,
        INV_PROJECTION_MATRIX
    );

    float near_factor = get_near_blur(linear_depth);
    float far_factor = get_far_blur(linear_depth);

    if (is_sky) {
        near_factor = 0.0;
        far_factor = blur_sky && far_blur_enabled
            ? 1.0 : 0.0;
    }

    float near_radius =
        near_factor * near_blur_strength;

    float far_radius =
        far_factor * far_blur_strength;

    float radius = max(near_radius, far_radius);


    if (debug_depth) {

        float d = is_sky ? 1.0 : clamp(
            linear_depth / debug_depth_distance,
            0.0,
            1.0
        );

        ALBEDO = vec3(d);

    } else if (debug_focus) {

        // Red   = foreground blur
        // Green = sharp focus
        // Blue  = background blur

        float n = near_blur_strength > 0.0
            ? near_factor : 0.0;

        float f = far_blur_strength > 0.0
            ? far_factor : 0.0;

        ALBEDO = vec3(
            n,
            1.0 - max(n, f),
            f
        );

    } else if (radius < 0.1) {

        ALBEDO = original;

    } else {

        vec2 pixel_size = 1.0 /
            vec2(textureSize(screen_texture, 0));

        vec3 sum = original;
        float weight_sum = 1.0;

        for (int i = 0; i < SAMPLES; i++) {

            float fi = float(i) + 0.5;
            float angle = fi * GOLDEN_ANGLE;
            float r = sqrt(fi / float(SAMPLES));

            vec2 offset = vec2(
                cos(angle),
                sin(angle)
            ) * r * radius * pixel_size;

            vec2 sample_uv = clamp(
                uv + offset,
                vec2(0.0),
                vec2(1.0)
            );

            float weight = 1.0;

            if (depth_aware_blur) {

                float sample_raw_depth =
                    texture(depth_texture, sample_uv).r;

                bool sample_is_sky =
                    sample_raw_depth <= 0.0;

                if (is_sky != sample_is_sky) {

                    weight = 0.0;

                } else if (!is_sky) {

                    float sample_depth =
                        get_linear_depth(
                            sample_uv,
                            INV_PROJECTION_MATRIX
                        );

                    float difference = abs(
                        sample_depth - linear_depth
                    );

                    weight = 1.0 - smoothstep(
                        depth_tolerance,
                        depth_tolerance * 2.0,
                        difference
                    );
                }
            }

            vec3 sample_color =
                texture(screen_texture, sample_uv).rgb;

            sum += sample_color * weight;
            weight_sum += weight;
        }

        ALBEDO = sum / max(weight_sum, 0.001);
    }
}
