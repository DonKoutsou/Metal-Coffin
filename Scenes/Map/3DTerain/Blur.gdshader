
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled,
    depth_draw_never, depth_test_disabled;

uniform sampler2D screen_texture :
    hint_screen_texture, repeat_disable, filter_linear;

uniform sampler2D depth_texture :
    hint_depth_texture, repeat_disable, filter_nearest;

uniform float focus_distance : hint_range(0.1, 500.0) = 30.0;
uniform float focus_range : hint_range(0.1, 100.0) = 15.0;
uniform float blur_strength : hint_range(0.0, 40.0) = 6.0;

const int SAMPLES = 16;
const float GOLDEN_ANGLE = 2.39996323;

void vertex() {
    // Fullscreen quad
    POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
    vec2 uv = SCREEN_UV;

    // Read depth
    float depth = texture(depth_texture, uv).r;

    // Compatibility uses OpenGL NDC (-1 to 1)
    vec3 ndc = vec3(uv, depth) * 2.0 - 1.0;

    vec4 view_pos = INV_PROJECTION_MATRIX *
        vec4(ndc, 1.0);

    float linear_depth = -view_pos.z / view_pos.w;

    // Calculate circle of confusion
    float coc = clamp(
        abs(linear_depth - focus_distance) /
        max(focus_range, 0.001),
        0.0,
        1.0
    );

    float radius = coc * blur_strength;

    vec3 original = texture(screen_texture, uv).rgb;

    if (radius < 0.1) {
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

            vec3 sample_color =
                texture(screen_texture, sample_uv).rgb;

            sum += sample_color;
            weight_sum += 1.0;
        }

        ALBEDO = sum / weight_sum;
    }
}
