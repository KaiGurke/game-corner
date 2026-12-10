shader_type spatial;
// Soft surface rim (Valorant-like): glow on mesh edges, dissolves into the surface, gone at feet.
render_mode unshaded, cull_back, depth_draw_opaque, shadows_disabled, blend_add;

uniform vec4 outline_color : source_color = vec4(1.0, 0.92, 0.15, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform float rim_power : hint_range(1.0, 8.0) = 3.0;
uniform float rim_feather : hint_range(0.0, 1.0) = 0.55;
uniform float outline_width : hint_range(0.0, 0.08) = 0.012;
/// World-space Y range of the whole character.
uniform float height_min = 0.0;
uniform float height_max = 2.0;
uniform float feet_cut : hint_range(0.0, 0.5) = 0.06;
uniform float feet_full : hint_range(0.1, 0.8) = 0.38;

varying float v_world_y;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_y = world_pos.y;
	VERTEX += NORMAL * outline_width * max(intensity, 0.001);
}

void fragment() {
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndotv, rim_power);
	// Soft dissolve into the model face (not a hard outline stroke).
	float edge = smoothstep(0.0, max(rim_feather, 0.001), rim);
	edge = pow(edge, 1.2);

	float hspan = max(height_max - height_min, 0.001);
	float h01 = clamp((v_world_y - height_min) / hspan, 0.0, 1.0);
	// Fully invisible at feet → full strength by lower torso.
	float vertical = smoothstep(feet_cut, feet_full, h01);

	float a = outline_color.a * intensity * edge * vertical;
	if (a < 0.012) {
		discard;
	}
	ALBEDO = outline_color.rgb * a;
	ALPHA = a;
}
