class_name Painting
extends RefCounted
## What somebody painted on one model: which colours, and for every texel of its sheet the
## number of the one that is there.

## Number 0 stands for no paint, and a number has to fit into a byte.
const MOST_COLORS := 255
const LARGEST := 1024
## Of a painting as plain values: its colours, the size of its sheet, how the parts lie on
## it, and the texels.
const FORM := [TYPE_PACKED_BYTE_ARRAY, TYPE_VECTOR2I, TYPE_DICTIONARY, TYPE_PACKED_BYTE_ARRAY]

var colors := PackedColorArray()
var texels := PackedByteArray()
var size := Vector2i.ZERO
## See PaintSheet.plan().
var plan := {}

var _picture_shown: ImageTexture
var _palette: ImageTexture


func _init(sheet: PaintSheet = null) -> void:
	if sheet:
		size = sheet.size
		plan = sheet.plan()
		texels.resize(size.x * size.y)


func is_blank() -> bool:
	return texels.count(0) == texels.size()


## The number of a colour here. If there are too many already, it is the one closest to it.
func number_of(color: Color) -> int:
	var plain := Color.from_rgba8(color.r8, color.g8, color.b8)
	var known := colors.find(plain)
	if known >= 0:
		return known + 1
	if colors.size() < MOST_COLORS:
		colors.append(plain)
		return colors.size()
	var closest := 0
	for i in colors.size():
		if _distance(colors[i], plain) < _distance(colors[closest], plain):
			closest = i
	return closest + 1


## Null where nothing is painted.
func color_of(number: int) -> Variant:
	return colors[number - 1] if number in range(1, colors.size() + 1) else null


func set_paint(new_colors: PackedColorArray, new_texels: PackedByteArray) -> void:
	colors = new_colors
	texels = new_texels


## Hangs it into a material that is only used for one model.
func show_in(material: ShaderMaterial) -> void:
	if _picture_shown == null:
		_picture_shown = ImageTexture.create_from_image(_picture())
		_palette = ImageTexture.create_from_image(_row_of_colors())
	material.set_shader_parameter(&"paint", _picture_shown)
	material.set_shader_parameter(&"paint_colors", _palette)
	material.set_shader_parameter(&"is_painted", true)


## Hangs whatever is in one material into another one.
static func copy(from: ShaderMaterial, to: ShaderMaterial) -> void:
	for value: StringName in [&"paint", &"paint_colors", &"is_painted"]:
		to.set_shader_parameter(value, from.get_shader_parameter(value))


## Shows what has been painted since then, wherever it hangs.
func refresh() -> void:
	if _picture_shown:
		_picture_shown.update(_picture())
		_palette.update(_row_of_colors())


## Paint for an older version of a model moves to where the same parts are now.
func fit(sheet: PaintSheet) -> void:
	if plan == sheet.plan():
		return
	var moved := PackedByteArray()
	moved.resize(sheet.size.x * sheet.size.y)
	for part in sheet.parts:
		var old := _spot(plan.get(part.title))
		if old:
			_move(old, part, sheet.size.x, moved)
	texels = moved
	size = sheet.size
	plan = sheet.plan()
	_picture_shown = null


func to_values() -> Array:
	var bytes := PackedByteArray()
	for color in colors:
		bytes.append_array([color.r8, color.g8, color.b8])
	return [bytes, size, plan, texels.duplicate()]


## Null unless the values can be those of a painting. They may come from anywhere.
static func from_values(values: Variant) -> Painting:
	if not values is Array or not Form.fits(values, FORM):
		return null
	var area: Vector2i = values[1]
	if area.x < 1 or area.y < 1 or area.x > LARGEST or area.y > LARGEST or values[3].size() != area.x * area.y:
		return null
	var painting := Painting.new()
	var bytes: PackedByteArray = values[0]
	for i in mini(bytes.size() / 3, MOST_COLORS):
		painting.colors.append(Color.from_rgba8(bytes[i * 3], bytes[i * 3 + 1], bytes[i * 3 + 2]))
	painting.size = area
	painting.plan = values[2]
	painting.texels = values[3]
	return painting


## The first one stands for no paint.
func _row_of_colors() -> Image:
	var row := Image.create_empty(MOST_COLORS + 1, 1, false, Image.FORMAT_RGBA8)
	for i in colors.size():
		row.set_pixel(i + 1, 0, colors[i])
	return row


func _picture() -> Image:
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, texels)


## Null if there is none, or none that lies on this sheet.
func _spot(entry: Variant) -> PaintSheet.Spot:
	if not entry is Array or not Form.fits(entry, [TYPE_VECTOR2I, TYPE_VECTOR3I]):
		return null
	var count: Vector3i = entry[1]
	if count != count.clampi(1, LARGEST):
		return null
	var spot := PaintSheet.Spot.new()
	spot.corner = entry[0]
	spot.count = count
	return spot if Rect2i(Vector2i.ZERO, size).encloses(Rect2i(spot.corner, spot.size())) else null


func _move(from: PaintSheet.Spot, to: PaintSheet.Spot, width: int, into: PackedByteArray) -> void:
	for side in PaintSheet.SIDES:
		var there := to.area(side)
		var here := from.area(side)
		# A part may have become longer in another direction.
		var is_turned := to.axes(side) != from.axes(side)
		for y in there.size.y:
			for x in there.size.x:
				var share := (Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(there.size)
				if is_turned:
					share = Vector2(share.y, share.x)
				var at := here.position + Vector2i(share * Vector2(here.size))
				into[(there.position.y + y) * width + there.position.x + x] = texels[at.y * size.x + at.x]


static func _distance(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length_squared()
