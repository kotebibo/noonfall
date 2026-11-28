// The dark of the floors and its lights (T-107, T-149): one full-screen pass over the tiles and the
// floor's decals, under everything a player must read (DarkLayer).
//
// Two darks, one pass:
// - The rule's dark (Light and Hunger): Ink at 86% wherever the sim does not count a point as lit
//   (Sim.is_lit: a lit room, or within a sim light's radius: a delver's own light, a torch, a flare, a
//   brazier). It is clear to the full radius and fades over the next 10 px in four pixel steps, so it
//   never darkens a lit point. The walls round a lit room count as lit for the eye only: nothing stands
//   in a wall, and the floor beyond a doorway (a corridor, an unlit room) keeps the rule.
// - The mood (presentation only): a lit point is still dark by the floor's mood (Floor 1: 80%), less so
//   near a light, and takes the light's colour. Lights the sim does not count (crystals, wall torches,
//   effects) only ever lift the mood: they never light a point the rule keeps dark.
// Falloff is stepped in whole world pixels and bands, never a smooth gradient. Blended premultiplied:
// out = colour + scene x (1 - alpha), so one pass both darkens and adds the light's colour.
shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

const int MAX_LIGHTS = 48;
const int MAX_ROOMS = 32;
const int MAX_SHELLS = 32;
const int MAX_FLOORS = 48;
const float BANDS = 5.0;

uniform vec2 origin;                       // the world position of the mask's top-left corner
uniform vec4 lights[MAX_LIGHTS];           // x, y, glow radius, power (0 to 1)
uniform vec4 tints[MAX_LIGHTS];            // r, g, b, rule radius (0: a light the sim does not count)
uniform int light_count = 0;
uniform vec4 rooms[MAX_ROOMS];             // lit rooms: x, y, w, h in world pixels
uniform int room_count = 0;
uniform vec4 shells[MAX_SHELLS];           // the walls round a lit room: its rectangle grown to its walls
uniform int shell_count = 0;
uniform vec4 floors[MAX_FLOORS];           // unlit floor near a shell: corridors and unlit rooms
uniform int floor_count = 0;
uniform bool rule_on = true;               // the sim keeps a dark here
uniform bool all_lit = false;              // the whole place is lit for now (Firedamp's blast)
uniform float mood = 0.8;                  // the mood's darkness of a lit point far from every light
uniform float rule_alpha = 0.86;           // the rule's dark
uniform float glow = 0.16;                 // how much colour a light adds at its heart
uniform vec3 ink = vec3(0.071, 0.071, 0.110);

varying vec2 world;

void vertex() {
	world = origin + VERTEX;
}

bool inside(vec2 p, vec4 r) {
	return p.x >= r.x && p.x < r.x + r.z && p.y >= r.y && p.y < r.y + r.w;
}

void fragment() {
	vec2 p = floor(world) + 0.5;
	float rule = 1.0;
	if (rule_on && !all_lit) {
		rule = 0.0;
		for (int i = 0; i < room_count; i++) {
			if (inside(p, rooms[i])) {
				rule = 1.0;
				break;
			}
		}
		if (rule < 1.0) {
			for (int i = 0; i < shell_count; i++) {
				if (inside(p, shells[i])) {
					rule = 1.0;
					for (int k = 0; k < floor_count; k++) {
						if (inside(p, floors[k])) {
							rule = 0.0;
							break;
						}
					}
					break;
				}
			}
		}
	}
	float bright = 0.0;
	vec3 add = vec3(0.0);
	for (int i = 0; i < light_count; i++) {
		vec4 l = lights[i];
		float d = distance(p, l.xy);
		float rr = tints[i].w;
		if (rr > 0.0 && rule < 1.0) {
			rule = max(rule, 1.0 - clamp((d - rr) / 10.0, 0.0, 1.0));
		}
		float t = 1.0 - d / l.z;
		if (t > 0.0) {
			// Even bands from the heart out to the edge of the glow.
			float w = ceil(t * BANDS) / BANDS * l.w;
			bright += w;
			add += tints[i].rgb * w;
		}
	}
	rule = floor(rule * 4.0 + 0.5) / 4.0;
	float a = mix(rule_alpha, mood * (1.0 - clamp(bright, 0.0, 1.0)), rule);
	vec3 colour = ink * a + min(add, vec3(1.5)) * glow * rule;
	COLOR = vec4(colour, a);
}
