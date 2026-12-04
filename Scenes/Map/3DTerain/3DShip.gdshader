shader_type spatial;

render_mode wireframe;

uniform sampler2D bc : repeat_disable, filter_nearest_mipmap;
uniform sampler2D orm : repeat_disable, filter_nearest_mipmap;
uniform sampler2D norm : repeat_disable, hint_normal,filter_nearest_mipmap_anisotropic;


uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 wire_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float wire_width : hint_range(0.0, 40.0) = 5.0;
uniform float wire_smoothness : hint_range(0.0, 0.1) = 0.01;
uniform bool filtered = false;
global uniform bool TriDTopography;
const vec3 vectors[3] = {
	vec3(1.0, 0.0 ,0.0),
	vec3(0.0, 1.0 ,0.0),
	vec3(0.0, 0.0 ,1.0)
};

varying vec3 baryCoord;

void vertex()
{
	baryCoord = vectors[VERTEX_ID % 3];
}

void fragment() {

	vec4 col = texture(bc, UV);
	vec4 data = texture(orm, UV);
	vec4 n = texture(norm, UV);
	
	ALBEDO = col.rgb;
	NORMAL_MAP = n.rgb;
	ROUGHNESS = data.g;
	METALLIC = data.b;

}
