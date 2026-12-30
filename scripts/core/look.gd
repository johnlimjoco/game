extends RefCounted
## The colors of the whole game (see ART_STYLE.md): every kind of thing has exactly three, dark,
## middle and light. The shaders read them from a small picture, so changing a color here changes it
## everywhere. They find the kind by its place in KINDS, or by whichever is nearest to the color a
## thing was painted in (shaders/look.gdshaderinc).

## The first rows are used by name in the shaders: keep them in step with look.gdshaderinc.
const KINDS := {
	"grass": ["454f2e", "6d7a48", "8b9258"],
	"earth": ["55483c", "7d6a55", "988467"],
	"leaves": ["2c3d2c", "465c3b", "69794c"],
	"pine": ["243630", "385140", "527050"],
	"bush": ["33472e", "536a3e", "78884f"],
	"bark": ["3b2b23", "5d4232", "7f5e45"],
	"stone": ["58606a", "85898a", "adaca1"],
	"cloth": ["2b3d2d", "46603f", "68805a"],
	"body": ["2d2822", "50463a", "786a52"],
	"fur": ["101113", "1f1b1b", "4c3b2d"],  # The bear: nearly all of it the first.
	"floor": ["2c3626", "454f36", "646c48"],  # Of the forest.
	"snow": ["8a96a3", "b3bcc5", "d7dbdb"],
	# From here on found by color only.
	"cave": ["3b3637", "605857", "837a73"],
	"wood": ["4b3625", "715338", "967552"],
	"thatch": ["574a2f", "82704a", "a5946a"],
	"steel": ["565c66", "8d9398", "c6c9c5"],
	"bone": ["7d7560", "b3a888", "d8ceac"],
	"red": ["4f2b2d", "7f4545", "a76a62"],
	"moss skin": ["3c4a32", "5f764c", "879d69"],
	"rose skin": ["583941", "8e5f68", "b4888d"],
	"rust skin": ["5c4131", "926b4c", "ba946c"],
	"olive skin": ["4d5030", "7a8048", "a1a469"],
	"teal skin": ["314846", "4f7170", "7b9c97"],
	"troll": ["3d474c", "62707a", "8d9a9e"],
	"plum": ["2a2632", "433c4e", "645b72"],
	"water": ["2b4450", "466a78", "7796a0"],
	"ink": ["17151a", "28252b", "453f45"],
}

## The greens of the user's drawing (concepts/flat_sketch.jpg), for P in scenes/flat.tscn.
const DRAWING := {
	"grass": ["01944d", "37ac54", "79c942"], "earth": ["7a6140", "b3935c", "d6ba7c"],
	"leaves": ["0a6a4c", "1f9a50", "6cc344"], "pine": ["0b5a52", "16805a", "46ad5c"],
	"bush": ["01754b", "1f9a50", "79c942"], "bark": ["454636", "615d44", "847b55"],
	"stone": ["6b7a7a", "8fa39d", "bccabd"],
	"cloth": ["3f7a50", "558f54", "71a65a"], "body": ["3a5849", "4f6f57", "648468"],
}

static var drawing := false
static var _picture: ImageTexture


static func tones(kind: String) -> Array:
	return DRAWING[kind] if drawing and kind in DRAWING else KINDS[kind]


## Its place in KINDS, for shaders.
static func row(kind: String) -> int:
	return KINDS.keys().find(kind)


## Hand the shaders their colors. Call when a scene starts, and after changing `drawing`.
static func apply() -> void:
	var image := Image.create_empty(3, KINDS.size(), false, Image.FORMAT_RGBF)
	var row := 0
	for kind: String in KINDS:
		for k in 3:
			image.set_pixel(k, row, Color(tones(kind)[k]).srgb_to_linear())
		row += 1
	_picture = ImageTexture.create_from_image(image)
	RenderingServer.global_shader_parameter_set("look_tones", _picture)


## Where the hunter and the camera are, for things that open up when they would hide the hunter.
static func watch(hunter: Vector3, eye: Vector3) -> void:
	RenderingServer.global_shader_parameter_set("look_hunter", hunter)
	RenderingServer.global_shader_parameter_set("look_eye", eye)
