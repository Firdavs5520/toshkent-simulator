shader_type spatial;
// Do'kon jalyuzisi (MR 347): faqat kechasi ko'rinadi (night >= 0.5). INSTANCE_CUSTOM.a < 0.18 bo'lgan
// do'konlar 24/7 ochiq: ularning jalyuzisi hech qachon tushmaydi. Kunduzi tepalar nolga yig'iladi (chizilmaydi).
render_mode cull_back;

uniform float night = 0.0;

varying float ly;

void vertex() {
	ly = VERTEX.y;
	if (night < 0.5 || INSTANCE_CUSTOM.a < 0.18) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	// gofrirovka: har 8 sm da gorizontal qovurg'a, pastda chang
	float rib = 0.5 + 0.5 * sin(ly * 78.5);
	float base = COLOR.r;
	ALBEDO = vec3(base * (0.82 + 0.18 * rib));
	METALLIC = 0.55;
	ROUGHNESS = 0.5 + 0.2 * (1.0 - rib);
	NORMAL_MAP = vec3(0.5, 0.5 + 0.35 * cos(ly * 78.5), 1.0);
}
