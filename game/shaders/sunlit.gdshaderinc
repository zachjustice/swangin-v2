// The ambient color paints the shadow. Preserve cast shadows while grouping
// curved faces into two broad values. Lamps keep their distance falloff.
void light() {
	float facing = dot(NORMAL, LIGHT);
	float key = smoothstep(-.07, .14, facing) * (.84 + .16 * max(facing, 0.));
	float paint = LIGHT_IS_DIRECTIONAL ? .28 * key : .17 * max(facing, 0.);
	DIFFUSE_LIGHT += paint * ATTENUATION * LIGHT_COLOR / PI;
}
