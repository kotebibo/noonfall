class_name Pal
## "Noonfall 24" (Art Requirements) plus the presentation colours built on it. Signal red,
## Frost cyan and Lantern yellow mean danger, cold and safety, and nothing else.

const INK := Color("12121c")
const DEEP := Color("1f2238")
const SLATE := Color("343b5c")
const STEEL := Color("566a8c")
const ICE := Color("8fb0c8")
const RIME := Color("d6eef2")
const WHITE := Color("ffffff")
const IRON := Color("8a8f9e")
const MAROON := Color("3a1c24")
const BRICK := Color("7a2e2b")
const EMBER := Color("c2512e")
const FLAME := Color("ee8a34")
const LANTERN := Color("f9d25c")
const BARK := Color("4a2f2a")
const LEATHER := Color("7d5238")
const TAN := Color("b98659")
const FAIR := Color("e9c39a")
const PINE := Color("1f3d33")
const GOBLIN := Color("3f7d45")
const VENOM := Color("9bcf5a")
const SIGNAL := Color("e02f4f")
const FROST := Color("2fd0e8")
const SOUL_DARK := Color("5b3a8c")
const SOUL_LIGHT := Color("a57be0")

## Party slots (Controls and Feel, projector): blue circle, orange triangle, green square,
## pink diamond, yellow star.
const SLOT_COLOURS: Array[Color] = [
	Color("5fb0e8"), Color("ee8a34"), Color("9bcf5a"), Color("e07bd0"), Color("f9d25c"),
]
const SLOT_MARKERS: Array[String] = ["circle", "triangle", "square", "diamond", "star"]

## Ground shadows: Ink at 40%.
const SHADOW := Color(0.0706, 0.0706, 0.1098, 0.4)

## The palette by name, as the art's maps write it ("soul_light", "rime").
const NAMES: Dictionary = {
	"ink": INK, "deep": DEEP, "slate": SLATE, "steel": STEEL, "ice": ICE, "rime": RIME, "white": WHITE,
	"iron": IRON, "maroon": MAROON, "brick": BRICK, "ember": EMBER, "flame": FLAME, "lantern": LANTERN,
	"bark": BARK, "leather": LEATHER, "tan": TAN, "fair": FAIR, "pine": PINE, "goblin": GOBLIN,
	"venom": VENOM, "signal": SIGNAL, "frost": FROST, "soul_dark": SOUL_DARK, "soul_light": SOUL_LIGHT,
}


static func named(colour_name: String, fallback: Color = WHITE) -> Color:
	return NAMES.get(colour_name.to_lower(), fallback)


## The telegraph fill for a damage type: red for physical, cold in Frost cyan; the other
## elements are not in the slice and fall back to their nearest palette colour.
static func element(damage_type: String) -> Color:
	match damage_type:
		"cold":
			return FROST
		"fire":
			return FLAME
		"lightning":
			return LANTERN
		"earth":
			return TAN
		"poison":
			return VENOM
		"holy":
			return RIME
		"dark":
			return SOUL_LIGHT
	return SIGNAL


## An essence orb's colour (the orb sprites are a grey key multiplied by it). Red essences use
## Ember, because Signal red is kept for danger.
static func essence(colour: String, clock: float = 0.0) -> Color:
	match colour:
		"green":
			return VENOM
		"grey":
			return IRON.lightened(0.25)
		"red":
			return EMBER.lightened(0.15)
		"white":
			return RIME
		"rainbow":
			var ramp: Array[Color] = [SOUL_LIGHT, ICE, VENOM, FLAME, FAIR]
			var at := fposmod(clock * 1.5, float(ramp.size()))
			var i := int(at)
			return ramp[i].lerp(ramp[(i + 1) % ramp.size()], at - float(i))
	return SOUL_LIGHT
