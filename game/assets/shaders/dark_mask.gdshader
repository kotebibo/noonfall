// The dark of a Bell floor (Light and Hunger, T-107): Ink over everything the sim does not count as
// lit. A point is lit inside a lit room, or within a light's radius (Sim.is_lit: torches 96 px,
// an unlit delver 32 px, flares, braziers, crystals). The mask is clear to the full radius and
// fades over the next 10 px in four pixel steps, so it never darkens a lit point.
shader_type canvas_item;

uniform vec2 origin;                 // the world position of the mask's top-left corner
uniform vec4 lights[48];             // x, y, radius, 0 in world pixels
uniform int light_count = 0;
uniform vec4 rooms[96];              // lit rectangles: x, y, w, h in world pixels
uniform int room_count = 0;
uniform vec4 shade : source_color = vec4(0.071, 0.071, 0.110, 0.9);

varying vec2 world;

void vertex() {
	world = origin + VERTEX;
}

void fragment() {
	vec2 p = floor(world) + 0.5;
	float lit = 0.0;
	for (int i = 0; i < room_count; i++) {
		vec4 r = rooms[i];
		if (p.x >= r.x && p.x < r.x + r.z && p.y >= r.y && p.y < r.y + r.w) {
			lit = 1.0;
			break;
		}
	}
	for (int i = 0; i < light_count; i++) {
		if (lit >= 1.0) {
			break;
		}
		float d = distance(p, lights[i].xy) - lights[i].z;
		lit = max(lit, 1.0 - clamp(d / 10.0, 0.0, 1.0));
	}
	lit = floor(lit * 4.0 + 0.5) / 4.0;
	COLOR = vec4(shade.rgb, shade.a * (1.0 - lit));
}
