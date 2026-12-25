shader_type canvas_item;
// Province look over the terrain (assets/map/carte.png): house colour, glowing house edges,
// dark lines between provinces of one house, out of play dimmed with a halo of the nearest
// house. The strengths are the « Carte » settings (MapView.set_look).
// idx_tex = assets/map/provinces.png: R = province index + 1 (0 = out of play, 255 = mountain
// inside the board); G = in a province, the nearest other province (0 = sea, outside; GAP and up = mountain gap),
// out of play, the nearest province; B = distance to that edge, in 1/8 map pixels.
// pal_tex: row 1 = owner colour, 2 = highlight (a = strength), 3 = hatching (a = strength):
// contested province, readable without the colour; 4 = outline of where a march can go (a = strength).
// Each fragment shades the four nearest index pixels and blends them (bilinear), so the
// borders stay smooth when zoomed in.

uniform sampler2D idx_tex : filter_nearest;
uniform sampler2D pal_tex : filter_nearest;
uniform float tint = 0.55;       // house colour over the terrain
uniform float glow = 0.75;       // glow along the edges of a house
uniform float glow_sat = 0.7;   // colour of the glow: 0 = muted, 1 = vivid
uniform float lines = 1.0;       // lines between provinces of the same house
uniform float dim = 0.9;        // out of play: darker and greyer
uniform float reach_w = 5.0;     // outline of where a march can go (map pixels, MapView.relayout)

const vec3 LW = vec3(0.3, 0.59, 0.11);
const int GAP = 56;               // MapData.GAP
const float BAND = 3.0;          // width of the light band along a house edge (map pixels)
// Saturation of the house colour inside a province: muted so units and names read over it;
// the edge band keeps the full colour (CK3 / Humankind: the border carries the house).
const float FILL_SAT = 0.55;

// The colour col at the lightness l of the terrain (keeps its light and shade).
vec3 wash(vec3 col, float l) {
	return clamp(col * (l / max(dot(col, LW), 0.05)) * 1.15, 0.0, 1.0);
}

vec3 owner(int id) {
	return texelFetch(pal_tex, ivec2(id, 1), 0).rgb;
}

// Glow colour of a house: its own hue, muted toward its grey by glow_sat.
vec3 glow_col(vec3 col) {
	return mix(vec3(dot(col, LW)), col, glow_sat);
}

// Colour of the terrain c (lightness l) at an index pixel t, map position px.
vec3 shade(vec3 c, float l, vec4 t, vec2 px) {
	int id = int(round(t.r * 255.0));
	int nb = int(round(t.g * 255.0));
	float d = t.b * 255.0 / 8.0;   // 1 on the pixel next to the edge
	if (id == 255) {
		return c;
	}
	if (id == 0) {
		// out of play: dimmed, softly near the board; a halo of the nearest house spills out
		vec3 o = mix(c, mix(c, vec3(l), 0.35) * 0.8, dim * smoothstep(0.0, 6.0, d));
		if (nb > 0) {
			o = mix(o, glow_col(owner(nb)), clamp(glow * 0.35 * exp(-(d - 1.0) / 4.0), 0.0, 1.0));
		}
		return o;
	}
	vec3 col = owner(id);
	vec3 fill = mix(vec3(dot(col, LW)), col, FILL_SAT);
	vec3 o = mix(mix(c, vec3(l), min(1.0, tint * 1.45)), wash(fill, l), tint);
	vec4 hi = texelFetch(pal_tex, ivec2(id, 2), 0);
	o = mix(o, mix(hi.rgb, wash(hi.rgb, l), 0.5), hi.a);
	vec4 hatch = texelFetch(pal_tex, ivec2(id, 3), 0);
	if (hatch.a > 0.0) {
		float stripe = step(0.62, fract((px.x + px.y) / 22.0));   // map pixels: follows the zoom
		o = mix(o, hatch.rgb, hatch.a * stripe);
	}
	if (nb > 0 && nb < GAP && distance(owner(nb), col) < 0.01) {
		// same house on the other side: dark line in the house's shade, a light shoulder on each
		// side (roads are light, so a dark seam never reads as one)
		o = mix(o, col * 0.22, lines * 0.85 * (1.0 - smoothstep(1.3, 1.8, d)));
		o = mix(o, col * 0.4 + 0.6, lines * 0.3 * smoothstep(1.3, 1.8, d) * (1.0 - smoothstep(2.4, 3.0, d)));
	} else {
		// edge of the house (another house, the sea, outside or a mountain):
		// a light band of its own colour, then a glow fading inward
		float band = 1.0 - smoothstep(BAND - 0.5, BAND + 0.5, d);
		float fade = 0.5 * exp(-max(d - BAND, 0.0) / 5.0) * (1.0 - band);
		o = mix(o, glow_col(col), clamp(glow * fade, 0.0, 1.0));
		o = mix(o, mix(col, vec3(1.0), 0.12), clamp(glow * band, 0.0, 1.0));
		o *= 1.0 - 0.2 * min(glow, 1.0) * (1.0 - smoothstep(1.0, 1.8, d));   // crisp seam on the edge
	}
	// where a march can go, start included: light line inside the outer edge with a dark one on each
	// side, so it shows on any house colour; nothing between two provinces
	// of the zone nor round a mountain gap it encloses
	vec4 ring = texelFetch(pal_tex, ivec2(id, 4), 0);
	if (ring.a > 0.0 && (nb == 0 || texelFetch(pal_tex, ivec2(nb, 4), 0).a == 0.0)) {
		float aa = reach_w * 0.15;
		o = mix(o, vec3(0.05, 0.06, 0.08), 0.75 * (1.0 - smoothstep(reach_w * 1.5, reach_w * 1.9, d)));
		o = mix(o, ring.rgb, ring.a * smoothstep(reach_w * 0.2, reach_w * 0.2 + aa, d) * (1.0 - smoothstep(reach_w * 1.2 - aa, reach_w * 1.2, d)));
	}
	return o;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = dot(c.rgb, LW);
	ivec2 size = textureSize(idx_tex, 0);
	vec2 px = UV * vec2(size);
	vec2 p = px - 0.5;
	ivec2 i0 = ivec2(floor(p));
	vec2 f = fract(p);
	ivec2 hi = size - 1;
	vec4 ta = texelFetch(idx_tex, clamp(i0, ivec2(0), hi), 0);
	vec4 tb = texelFetch(idx_tex, clamp(i0 + ivec2(1, 0), ivec2(0), hi), 0);
	vec4 te = texelFetch(idx_tex, clamp(i0 + ivec2(0, 1), ivec2(0), hi), 0);
	vec4 tg = texelFetch(idx_tex, clamp(i0 + ivec2(1, 1), ivec2(0), hi), 0);
	if (ta.rg == tb.rg && ta.rg == te.rg && ta.rg == tg.rg) {
		// one province and one neighbour around: shaded once, at the blended distance
		ta.b = mix(mix(ta.b, tb.b, f.x), mix(te.b, tg.b, f.x), f.y);
		c.rgb = shade(c.rgb, l, ta, px);
	} else {
		vec3 a = shade(c.rgb, l, ta, px);
		vec3 b = shade(c.rgb, l, tb, px);
		vec3 e = shade(c.rgb, l, te, px);
		vec3 g = shade(c.rgb, l, tg, px);
		c.rgb = mix(mix(a, b, f.x), mix(e, g, f.x), f.y);
	}
	// frame around the whole map, as on the old painted map: dark wood, then a thin gold line
	vec2 tp = UV * vec2(textureSize(TEXTURE, 0));
	vec2 ts = vec2(textureSize(TEXTURE, 0));
	float d = min(min(tp.x, tp.y), min(ts.x - tp.x, ts.y - tp.y));   // texture pixels to the edge
	c.rgb = mix(c.rgb, vec3(0.80, 0.66, 0.36), 1.0 - smoothstep(0.5, 1.0, abs(d - 21.5)));
	c.rgb = mix(c.rgb, vec3(0.20, 0.10, 0.03), 1.0 - smoothstep(19.0, 20.0, d));
	COLOR = c;
}
