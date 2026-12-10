shader_type canvas_item;
// Lab f765 (T3), variante B: devolve a cor final a paleta. Espelha LutF765.mapear (GDScript, testada no GUT).
// LUT 3D achatada (N*N x N), amostrada por texelFetch = nearest, sem filtro. Dither Bayer 4x4 so em cor fora de
// celula da paleta (A da LUT = 0); celula com cor da paleta devolve a cor (zona morta, sem pontilhado).
// `ativo` = false (Q2 do G1) deixa passar a tela inteira: usado durante tinta fria do relogio e fade de bioma.

uniform sampler2D lut : filter_nearest, repeat_disable;
uniform sampler2D tela : hint_screen_texture, filter_nearest, repeat_disable;
uniform int n = 64;
uniform int deslocamento = 2;
uniform float dither_amp = 0.0627451;
uniform bool ativo = true;

const float BAYER[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

vec4 busca(ivec3 c8) {
	ivec3 c = c8 >> deslocamento;
	return texelFetch(lut, ivec2(c.b * n + c.r, c.g), 0);
}

void fragment() {
	vec4 entrada = textureLod(tela, SCREEN_UV, 0.0);
	if (ativo) {
		ivec3 c8 = ivec3(round(entrada.rgb * 255.0));
		vec4 base = busca(c8);
		if (base.a > 0.5) {
			COLOR = vec4(base.rgb, entrada.a);
		} else {
			ivec2 p = ivec2(FRAGCOORD.xy) & ivec2(3);
			float limiar = BAYER[p.y * 4 + p.x] / 16.0 - 0.5 + 1.0 / 32.0;
			ivec3 d8 = clamp(ivec3(round((entrada.rgb + vec3(limiar * dither_amp)) * 255.0)), ivec3(0), ivec3(255));
			COLOR = vec4(busca(d8).rgb, entrada.a);
		}
	} else {
		COLOR = entrada;
	}
}
