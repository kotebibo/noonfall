// Sprites of the world view: delvers, monsters and wardens.
//
// Gear tier (tools/art/layers/README.md, delver_gear/overlay.json): a delver's sheet is its
// tier-1 gear. For tiers 2 to 5 the overlay delver_gear/<class>_t<tier>_<animation> has the
// same layout and is sampled at the same texel. Overlay alpha 0 keeps the base; 255 takes the
// overlay; 253 takes it as a cloth key; 200 + e (and 160 + e as a cloth key) takes it only where
// the base texel, as baked, equals expect[e] (e 0 to 23: the palette, opaque; 24: transparent;
// 25: Leather cloth key; 26: Tan cloth key), so a race's head stays over tier gear worn under it.
//
// Look swap (Art Requirements rule 6, delver/looks.json): delver sheets are baked at look 0.
// A pixel with alpha 254 is hair and one with alpha 253 is cloth; its colour is exactly one
// "from" colour of that key, and is drawn with the matching "to" colour, opaque. Every other
// pixel is drawn as it is. The match is made against the baked colour, never a swapped one.
//
// Flash: the renderer's two-frame white hit flash (Art Requirements rule 11).
// Outline: a one-pixel rim outside the sprite (the local delver's outline, the roll's
// immune ticks). Fade: Soft Step's faded delver and the corpse that fades away.
// Shade (T-145): the dark of the floor at the body's feet (DarkLayer.body_shade): rgb the light's
// colour it adds, a how dark it is (Ink over the sprite's own pixels, never over its outline or rim).
// Rim: a faint cold one-pixel rim outside the sprite in the mood's dark, when it has no outline.
shader_type canvas_item;

uniform bool use_look = false;
uniform vec3 hair_from_0 = vec3(0.0);
uniform vec3 hair_to_0 = vec3(0.0);
uniform vec3 hair_from_1 = vec3(0.0);
uniform vec3 hair_to_1 = vec3(0.0);
uniform vec3 cloth_from_0 = vec3(0.0);
uniform vec3 cloth_to_0 = vec3(0.0);
uniform vec3 cloth_from_1 = vec3(0.0);
uniform vec3 cloth_to_1 = vec3(0.0);
uniform bool has_overlay = false;
uniform sampler2D gear_overlay : filter_nearest;
uniform vec3 palette[24];
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 outline_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;
uniform vec4 shade = vec4(0.0);
uniform vec4 rim = vec4(0.0);

const vec3 LEATHER = vec3(125.0, 82.0, 56.0) / 255.0;
const vec3 TAN = vec3(185.0, 134.0, 89.0) / 255.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

bool same(vec3 a, vec3 b) {
	return all(lessThan(abs(a - b), vec3(0.002)));
}

vec3 swap(vec3 c, vec3 f0, vec3 t0, vec3 f1, vec3 t1) {
	if (distance(c, f0) < 0.01) {
		return t0;
	}
	if (distance(c, f1) < 0.01) {
		return t1;
	}
	return c;
}

// The base texel with the tier overlay applied, still keyed (alpha 253 and 254 kept).
vec4 with_overlay(vec4 b, vec4 o) {
	int oa = int(round(o.a * 255.0));
	if (oa == 0) {
		return b;
	}
	if (oa == 255 || oa == 253) {
		return o;
	}
	if (oa < 160 || oa > 226 || (oa > 186 && oa < 200)) {
		return b;
	}
	bool cloth = oa < 200;
	int e = cloth ? oa - 160 : oa - 200;
	int ba = int(round(b.a * 255.0));
	bool shows = false;
	if (e == 24) {
		shows = ba == 0;
	} else if (e == 25) {
		shows = ba == 253 && same(b.rgb, LEATHER);
	} else if (e == 26) {
		shows = ba == 253 && same(b.rgb, TAN);
	} else {
		shows = ba == 255 && same(b.rgb, palette[e]);
	}
	return shows ? vec4(o.rgb, cloth ? 253.0 / 255.0 : 1.0) : b;
}

// A neighbour's alpha, or 0 outside the texture. (TEXTURE cannot be passed to a function.)
float inside(vec2 uv) {
	return step(0.0, uv.x) * step(0.0, uv.y) * step(uv.x, 1.0) * step(uv.y, 1.0);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (has_overlay) {
		c = with_overlay(c, texture(gear_overlay, UV));
	}
	int key = int(round(c.a * 255.0));
	if (key == 254) {
		if (use_look) {
			c.rgb = swap(c.rgb, hair_from_0, hair_to_0, hair_from_1, hair_to_1);
		}
		c.a = 1.0;
	} else if (key == 253) {
		if (use_look) {
			c.rgb = swap(c.rgb, cloth_from_0, cloth_to_0, cloth_from_1, cloth_to_1);
		}
		c.a = 1.0;
	}
	vec4 edge_colour = outline_color.a > 0.0 ? outline_color : rim;
	bool edge = false;
	if (c.a < 0.5 && edge_colour.a > 0.0) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec2 e = UV + vec2(px.x, 0.0);
		vec2 w = UV - vec2(px.x, 0.0);
		vec2 s = UV + vec2(0.0, px.y);
		vec2 n = UV - vec2(0.0, px.y);
		float near = texture(TEXTURE, e).a * inside(e) + texture(TEXTURE, w).a * inside(w)
				+ texture(TEXTURE, s).a * inside(s) + texture(TEXTURE, n).a * inside(n);
		if (has_overlay) {
			near += texture(gear_overlay, e).a * inside(e) + texture(gear_overlay, w).a * inside(w)
					+ texture(gear_overlay, s).a * inside(s) + texture(gear_overlay, n).a * inside(n);
		}
		if (near > 0.5) {
			c = edge_colour;
			edge = true;
		}
	}
	if (!edge && shade.a > 0.0) {
		c.rgb = c.rgb * (1.0 - shade.a) + vec3(0.071, 0.071, 0.110) * shade.a + shade.rgb;
	}
	c = c * tint;
	c.rgb = mix(c.rgb, vec3(1.0), flash * step(0.01, c.a));
	c.a *= fade;
	COLOR = c;
}
