// Sprites of the world view: delvers, monsters and Hoarfang.
//
// Look swap (Art Requirements rule 6, delver/looks.json): delver sheets are baked at look 0.
// A pixel with alpha 254 is hair and one with alpha 253 is cloth; its colour is exactly one
// "from" colour of that key, and is drawn with the matching "to" colour, opaque. Every other
// pixel is drawn as it is. The match is made against the baked colour, never a swapped one.
//
// Flash: the renderer's two-frame white hit flash (Art Requirements rule 11).
// Outline: a one-pixel rim outside the sprite (the local delver's outline, the roll's
// immune ticks). Fade: Soft Step's faded delver and the corpse that fades away.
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
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 outline_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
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

// A neighbour's alpha, or 0 outside the texture. (TEXTURE cannot be passed to a function.)
float inside(vec2 uv) {
	return step(0.0, uv.x) * step(0.0, uv.y) * step(uv.x, 1.0) * step(uv.y, 1.0);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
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
	if (c.a < 0.5 && outline_color.a > 0.0) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec2 e = UV + vec2(px.x, 0.0);
		vec2 w = UV - vec2(px.x, 0.0);
		vec2 s = UV + vec2(0.0, px.y);
		vec2 n = UV - vec2(0.0, px.y);
		float near = texture(TEXTURE, e).a * inside(e) + texture(TEXTURE, w).a * inside(w)
				+ texture(TEXTURE, s).a * inside(s) + texture(TEXTURE, n).a * inside(n);
		if (near > 0.5) {
			c = outline_color;
		}
	}
	c = c * tint;
	c.rgb = mix(c.rgb, vec3(1.0), flash * step(0.01, c.a));
	c.a *= fade;
	COLOR = c;
}
