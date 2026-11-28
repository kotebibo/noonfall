// Weapon trails recoloured for the weapon's tier (assets/sprites/fx/map_combat.json, _doc.tier_key):
// a tier-keyed strip is drawn in five key colours (slot 0 core, 1 bright, 2 mid, 3 tail, 4 edge),
// and each key colour is swapped by exact match for that slot of the tier's ramp. Every other
// pixel, and the strip's alpha, is drawn as it is. Tier 1's ramp is the key, so it changes nothing.
shader_type canvas_item;

uniform vec3 key_0 = vec3(1.0);
uniform vec3 key_1 = vec3(1.0);
uniform vec3 key_2 = vec3(1.0);
uniform vec3 key_3 = vec3(1.0);
uniform vec3 key_4 = vec3(1.0);
uniform vec3 to_0 = vec3(1.0);
uniform vec3 to_1 = vec3(1.0);
uniform vec3 to_2 = vec3(1.0);
uniform vec3 to_3 = vec3(1.0);
uniform vec3 to_4 = vec3(1.0);

bool same(vec3 a, vec3 b) {
	return distance(a, b) < 0.01;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (same(c.rgb, key_0)) {
		c.rgb = to_0;
	} else if (same(c.rgb, key_1)) {
		c.rgb = to_1;
	} else if (same(c.rgb, key_2)) {
		c.rgb = to_2;
	} else if (same(c.rgb, key_3)) {
		c.rgb = to_3;
	} else if (same(c.rgb, key_4)) {
		c.rgb = to_4;
	}
	COLOR = c * COLOR;
}
