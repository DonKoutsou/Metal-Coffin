shader_type canvas_item;
render_mode unshaded;
uniform vec2 res = vec2(864, 486);
//uniform float Scanres = 500;
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, repeat_disable, filter_nearest_mipmap;
uniform int mask_type : hint_range(0, 2) = 0;

global uniform bool DoGlitch;

group_uniforms Vignette;
uniform float vignette_strength : hint_range(0., 10., 0.01) = 1.;
uniform float vignette_spread : hint_range(0.0, 1.0, 0.01) = 0.45;
uniform float vignette_harshness : hint_range(0.1, 50.0, 0.01) = 2.0;
uniform float vignette_roundness : hint_range(0.0, 0.5, 0.01) = 0.08;

uniform float image_flicker : hint_range(0., 1., .01) = 1.;
uniform float skip : hint_range(0., 10.0, .001) = 1.;

uniform float color_offset_multiplier: hint_range(0.0, 0.1) =  0.004;
//uniform float black_offset_multiplier: hint_range(0.0, 0.1) = 0.1;
//uniform float color_offset: hint_range(-0.1, 0.1) = 0.005;
//uniform float blur_amount: hint_range(0.0, 3.0, 0.1);

uniform float hardScan : hint_range(-12.0, -1.0) = -8.0;
uniform float hardPix : hint_range(-4.0, 0.0) = -2.0;

uniform vec2 warp = vec2(64.0, 24.0);

uniform float maskDark : hint_range(0.0, 1.0) = 0.5;
uniform float maskLight : hint_range(1.0, 2.0) = 1.5;

uniform float scanlines_opacity: hint_range(0., 2., .001) = 1.;
uniform float scanlines_opacity2: hint_range(0., 2., .001) = 1.;
uniform float scanlines_speed: hint_range(0., 5., .01) = 1.;
uniform float scanline_thickness: hint_range(0., .6, .01) = 0.5;
uniform float scanlines_spacing: hint_range(0.3, 3., .01) = 1.;
uniform float static_chromatic_aberration : hint_range(0.0, 1.0) = 0.1;

uniform float scanline_glitch_strength : hint_range(0.0, 0.1, 0.001) = 0.015;
uniform float scanline_glitch_speed : hint_range(0.0, 20.0, 0.1) = 5.0;
uniform float scanline_glitch_frequency : hint_range(0.0, 100.0, 0.1) = 20.0;
uniform float scanline_glitch_randomness : hint_range(0.0, 1.0, 0.01) = 0.5;

uniform float static_lines : hint_range(0.0, 10.0) = 0.25;
uniform float ststic_lines_time : hint_range(0.0, 5.0, 0.1);
uniform float static_lines_opacity : hint_range(0.0, 1.0, 0.01);
uniform float static_lines_size : hint_range(0.0, 20.0, 0.1) = 0.25;

float ToLinear(float c)
{ 
	return c * c;
}

float ToLinearSlow(float c){ 
	return (c <= 0.04045) ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4); 
}

vec3 ToLinear(vec3 c)
{ 
	return vec3(ToLinear(c.r), ToLinear(c.g), ToLinear(c.b));
}

vec3 ToSrgb(vec3 c) {
	return sqrt(max(c, vec3(0.0)));
}

vec3 ToSrgbSlow(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(
		c * 12.92,
		1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055,
		greaterThanEqual(c, vec3(0.0031308))
	);
}

float ramp(float y, float start, float end)
{
	float inside = step(start, y) - step(end, y);
	float fact = (y-start)/(end-start) * inside;
	return (1.-fact) * inside;
}

float stripes(vec2 uv)
{
	return ramp(mod(uv.y * 4. * scanlines_spacing + TIME * scanlines_speed / (2. * scanlines_spacing) + sin(TIME * scanlines_speed + sin(TIME * scanlines_speed * 0.63 * scanlines_spacing)), 1.), scanline_thickness, .6);
}

float flat_stripes(vec2 uv)
{
    float line = mod(
        uv.y * 4.0 * scanlines_spacing
        + TIME * scanlines_speed / (2.0 * scanlines_spacing)
        + sin(TIME * scanlines_speed
        + sin(TIME * scanlines_speed * 0.63 * scanlines_spacing)),
        1.0
    );

    return step(scanline_thickness, line);
}



//vec3 to_indexed_palette(vec3 color) {
	//vec3 quant = floor(color * ColorAmm + 0.5) / ColorAmm;
	//return quant;
//}

float rounded_rect_sdf_aspect(vec2 uv, float radius) {
	float aspect = res.x / res.y;

	// Center UV around 0 and scale X by aspect.
	vec2 p = uv * 2.0 - 1.0;
	p.x *= aspect;

	// The screen is now a wide rounded rectangle in corrected space.
	vec2 half_size = vec2(aspect, 1.0);

	vec2 q = abs(p) - (half_size - vec2(radius));

	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
}



vec3 Fetch(vec2 base, vec2 off, vec2 inv_res) {
	vec2 uv = (base + off + vec2(0.5)) * inv_res;

	if (max(abs(uv.x - 0.5), abs(uv.y - 0.5)) > 0.5) {
		return vec3(0.0);
	}

	return texture(SCREEN_TEXTURE, uv).rgb;
}

vec2 Dist(vec2 pos){
	pos *= res;
	return (vec2(0.5) - (pos - floor(pos)));
}

float Gaus(float pos, float scale){ return exp2(scale * pos * pos); }

vec3 Horz3(vec2 base,float yoff,vec2 inv_res,float wx0,float wx1,float wx2,float wx_sum) 
{
	vec3 b = Fetch(base, vec2(-1.0, yoff), inv_res);
	vec3 c = Fetch(base, vec2( 0.0, yoff), inv_res);
	vec3 d = Fetch(base, vec2( 1.0, yoff), inv_res);

	return (b * wx0 + c * wx1 + d * wx2) / wx_sum;
}

vec3 Tri(vec2 pos){
	vec2 pixel_pos = pos * res;
	float fy = fract(pixel_pos.y);
	float dy = 0.5 - fy;

	float y0 = (floor(pixel_pos.y) - 1.0 + 0.5) / res.y;
	float y1 = (floor(pixel_pos.y)       + 0.5) / res.y;
	float y2 = (floor(pixel_pos.y) + 1.0 + 0.5) / res.y;

	float wy0 = Gaus(dy - 1.0, hardScan);
	float wy1 = Gaus(dy,       hardScan);
	float wy2 = Gaus(dy + 1.0, hardScan);

	vec3 a = ToLinear(texture(SCREEN_TEXTURE, vec2(pos.x, y0)).rgb);
	vec3 b = ToLinear(texture(SCREEN_TEXTURE, vec2(pos.x, y1)).rgb);
	vec3 c = ToLinear(texture(SCREEN_TEXTURE, vec2(pos.x, y2)).rgb);

	return a * wy0 + b * wy1 + c * wy2;
}

vec2 Warp(vec2 pos){
pos = pos * 2.0 - 1.0;
pos *= vec2(1.0 + (pos.y * pos.y) * 1.0 / warp.x, 1.0 + (pos.x * pos.x) * 1.0/ warp.y);

return pos * 0.5+0.5;

}
vec2 warp2(vec2 uv){
	vec2 delta = uv - 0.5;
	float delta2 = dot(delta.xy, delta.xy);
	float delta4 = delta2 * delta2;
	float delta_offset = delta4 * warp.x;

	return uv + delta * delta_offset;
}

vec3 Mask(vec2 pos){
	if(mask_type == 0){
		float line = maskLight, odd = fract(pos.x / 6.0) < 0.5 ? 1.0 : 0.0;
		if (fract((pos.y + odd) / 2.0) < 0.5) line = maskDark;
		pos.x = fract(pos.x / 3.0);
		return vec3(pos.x < 0.333 ? maskLight : pos.x < 0.666 ? maskDark : maskDark) * line;
	} else if(mask_type == 1) {
		pos.x += pos.y * 3.0; pos.x = fract(pos.x / 6.0);
		return vec3(pos.x < 0.333 ? maskLight : pos.x < 0.666 ? maskDark : maskDark);
	} else {
		pos.xy = floor(pos.xy * vec2(1.0, 0.5));
		pos.x += pos.y * 3.0; pos.x = fract(pos.x / 6.0);
		return vec3(pos.x < 0.333 ? maskLight : pos.x < 0.666 ? maskDark : maskDark);
	}
}

float onOff(float a, float b, float c){
	return step(c, sin(TIME + a * cos(TIME * b)));
}

float border (vec2 uv){
	float radius = min(warp.x, 0.08);
	radius = max(min(min(abs(radius * 2.0), abs(1.0)), abs(1.0)), 1e-5);
	vec2 abs_uv = abs(uv * 2.0 - 1.0) - vec2(1.0, 1.0) + radius;
	float dist = length(max(vec2(0.0), abs_uv)) / radius;
	float square = smoothstep(0.96, 1.0, dist);
	return clamp(1.0 - square, 0.0, 1.0);
}

float noise(vec2 uv, float offset) {
	return (fract(sin(dot(uv * offset, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 2.0;
}

float scanline_glitch(vec2 uv) {
    // Identify the current scanline.
    float line = floor(uv.y * res.y);

    // Give each scanline its own random value.
    float random_offset = noise(vec2(line, floor(TIME * scanline_glitch_speed)), 1.0);

    // Animate the displacement.
    float wave = sin(line * scanline_glitch_frequency + TIME * scanline_glitch_speed);

    // Mix random and wave-based distortion.
    float distortion = mix(wave, random_offset, scanline_glitch_randomness);

    // Only activate occasionally, creating irregular sync instability.
    float activation = step(0.7, fract(sin(floor(TIME * scanline_glitch_speed) * 12.9898) * 43758.5453));

    return distortion * activation * scanline_glitch_strength;
}

vec3 rgb_to_yuv(vec3 rgb) {
	const mat3 RGB_TO_YUV = mat3(
		vec3(0.299, 0.587, 0.114),
		vec3(-0.14713, -0.28886, 0.436),
		vec3(.615, -0.51499, -0.10001)
		);
	return rgb * RGB_TO_YUV;
}

vec3 yuv_to_rgb(vec3 yuv) {
	const mat3 YUV_TO_RGB = mat3(
		vec3(1.0, 0.0, 1.13983),
		vec3(1.0, -0.39465, -0.58060),
		vec3(1.0, 2.03211, 0.0)
		);
	return clamp(yuv * YUV_TO_RGB, vec3(0.0), vec3(1.0));
}

float crt_screen_sdf(vec2 warped_uv) {
	float aspect = res.x / res.y;

	// Center around 0.
	vec2 p = warped_uv * 2.0 - 1.0;

	// Correct aspect so the corner radius is visually even.
	p.x *= aspect;

	float r = vignette_roundness;

	vec2 half_size = vec2(aspect, 1.0);
	vec2 q = abs(p) - (half_size - vec2(r));

	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

float crt_screen_mask(vec2 warped_uv) {
	float d = crt_screen_sdf(warped_uv);

	// Anti-alias the screen edge.
	float aa = max(fwidth(d), 0.001);

	// 1.0 inside screen, 0.0 outside.
	return 1.0 - smoothstep(-aa, aa, d);
}

float ScreenShapeVignette(vec2 warped_uv) {
	float d = crt_screen_sdf(warped_uv);

	// Distance from the inside edge of the warped CRT shape.
	float edge_dist = max(-d, 0.0);

	float spread = mix(0.001, 0.8, vignette_spread);

	float vig = 1.0 - smoothstep(0.0, spread, edge_dist);
	vig = pow(vig, vignette_harshness);

	return exp(-vignette_strength * 2.0 * vig);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment(){
	vec2 pos = Warp(SCREEN_UV);

	float screen_mask = crt_screen_mask(pos);

	if (screen_mask <= 0.001) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	}
	else{
		vec2 mask_pos = floor(pos * res);
		COLOR.rgb = Tri(pos) * Mask(mask_pos);
		
		COLOR.rgb -= sin(pos.y * 800.0) * scanlines_opacity2;
		//COLOR.rgb = Tri(pos);
		vec2 look = pos;
		float scanline_mask = stripes(pos);
		COLOR.rgb += scanline_mask * scanlines_opacity;

		if (DoGlitch)
		{
			// Generate horizontal sync distortion.
			float scanline_offset = scanline_glitch(pos);

			// Apply distortion primarily to bright scanlines.
			look.x += scanline_offset * scanline_mask;
			
			//Storing value to multiply by self instead of doing (pow(value, 2.0)
			float w = look.y - mod(TIME / 4.0, 1.0);
			float window = 1.0 / (1.0 + 20.0 * w * w) * image_flicker;
			look.x += sin(look.y * 10.0 + TIME) / 50.0 * onOff(4.0, 4.0, 0.3) * (1.0 + cos(TIME * 80.0)) * window;
			
			//Storing value to multiply by self instead of doing (pow(value, 2.0)
			float s = sin(TIME) * sin(TIME * 20.0) + (0.5 + 0.1 * sin(TIME * 200.0) * cos(TIME));
			float on = onOff(3.0, 3.0, 0.0001);
			float vShift = 0.4 * on * (s * s) * skip;
			look.y = mod(look.y + vShift, 1.0);

			float aberration_amount = 0.005 * window * 5.0;
			vec2 red_offset = vec2(-aberration_amount, 0.0);
			vec2 blue_offset = vec2(aberration_amount, 0.0);
			
			float col = max(w *  color_offset_multiplier,on * color_offset_multiplier);
			vec2 x_offset = vec2(
				noise(vec2(floor(UV.y * 487.0), fract(UV.y * 487.0)), TIME) * col,
				0.0
			);
			
			vec2 static_ca = vec2(static_chromatic_aberration, 0.0);

			COLOR.r = mix(COLOR.r, texture(SCREEN_TEXTURE, look + x_offset + red_offset - static_ca).r, 0.5);
			COLOR.g = mix(COLOR.g, texture(SCREEN_TEXTURE, look + x_offset).g, 0.5);
			COLOR.b = mix(COLOR.b, texture(SCREEN_TEXTURE, look + x_offset + blue_offset + static_ca).b, 0.5);
		}
		else
		{
			vec2 static_ca = vec2(static_chromatic_aberration, 0.0);
			COLOR.r = mix(COLOR.r, texture(SCREEN_TEXTURE, look - static_ca).r, 0.5);
			COLOR.g = mix(COLOR.g, texture(SCREEN_TEXTURE, look).g, 0.5);
			COLOR.b = mix(COLOR.b, texture(SCREEN_TEXTURE, look + static_ca).b, 0.5);
		}
		float t = TIME * ststic_lines_time;
		float frame = floor(t * 30.0);
		vec2 px = SCREEN_PIXEL_SIZE * max(static_lines_size, 0.001);
		float line = floor(pos.y / max(px.y, 0.00001));
		float density = clamp(static_lines * 0.015, 0.0, 1.0);
		float streak = step(1.0 - density, hash(vec2(line * 0.13, frame)));
		streak *= step(0.4, hash(vec2(floor(pos.x * 40.0), line + frame)));
		COLOR += streak * static_lines_opacity;

		COLOR.rgb *= ScreenShapeVignette(pos);
		COLOR.rgb = ToSrgb(COLOR.rgb);
		
		
	}
}
