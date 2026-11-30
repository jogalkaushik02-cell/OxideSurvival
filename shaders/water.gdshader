shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.10, 0.48, 0.55, 0.86);
uniform vec4 deep_color : source_color = vec4(0.015, 0.09, 0.20, 0.94);
uniform float wave_height = 0.16;
uniform float wave_speed = 0.9;
uniform float wave_scale = 0.42;

varying vec3 world_pos;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w = sin(wp.x * wave_scale + TIME * wave_speed)
		* cos(wp.z * wave_scale * 1.3 + TIME * wave_speed * 0.8);
	VERTEX.y += w * wave_height;
	world_pos = wp;
}

void fragment() {
	float dist = length(world_pos.xz - CAMERA_POSITION_WORLD.xz);
	float depth_fade = clamp(dist / 90.0, 0.0, 1.0);
	vec3 col = mix(shallow_color.rgb, deep_color.rgb, depth_fade);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(col, vec3(0.62, 0.78, 0.86), fresnel * 0.30);
	ALPHA = mix(shallow_color.a, deep_color.a, depth_fade);
	ROUGHNESS = 0.16;
	METALLIC = 0.0;
	SPECULAR = 0.55;
}
