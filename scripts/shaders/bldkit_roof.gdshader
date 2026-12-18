// Ko'p qavatli uylarning tekis tomi (bld_kit.Batch.roof_cap). COLOR.rgb = binoning tom rangi (bitum, kulrang,
// kumush bo'yoq, qo'ng'ir ruberoid), COLOR.a = 1 tom yuzasi / 0 parapet qopqog'i (yamoq va dog' tushmaydi).
// Yamoqlar (yangi qora bitum), suv dog'lari va chang dunyo koordinatasidagi shovqindan: har tom boshqacha.
shader_type spatial;
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float gain = 2.7;   // roof_albedo.png qorong'i (o'rtacha 74): rangni shu ko'paytma bilan yoritamiz

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 t = texture(albedo_tex, UV).rgb;
	vec2 p = wp.xz;
	float roof = COLOR.a;
	// katta yamoqlar: 3-8 m li qora bitum bo'laklari, chetlari notekis
	float n = _sn(p * 0.16) * 0.7 + _sn(p * 0.9) * 0.3;
	float patch_m = smoothstep(0.66, 0.74, n) * roof;
	// suv yig'iladigan pastliklar va chang: yumshoq och-to'q dog'lar
	float st = _sn(p * 0.05 + vec2(3.7, 1.3)) * 0.6 + _sn(p * 0.37) * 0.4;
	vec3 c = t * COLOR.rgb * gain * vec3(1.04, 1.0, 0.94);   // biroz iliq: osmon yorug'ida tom muzdek ko'k ko'rinmasin
	c *= mix(1.0, 0.86 + 0.3 * st, roof);
	c = mix(c, t * gain * vec3(0.42, 0.41, 0.4), patch_m * 0.75);
	// namlikda tom qorayadi va yaltiraydi
	c *= 1.0 - 0.35 * wetness;
	ALBEDO = c;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	ROUGHNESS = mix(mix(0.93, 0.78, patch_m), 0.35, wetness * roof);
}
