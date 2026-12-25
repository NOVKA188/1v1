class_name Paintwork
extends RefCounted
## Everything somebody has painted: on their figure and on their weapons.

signal changed

const FORMAT := 1
const FIGURE := "res://scenes/player_body.tscn"
## More does not go to friends. A hundred strokes on each weapon take half of that.
const MOST_BYTES := 250000
## No sheets are larger than this altogether, whatever the bytes say.
const MOST_UNPACKED := 4000000

## By the files that the models are in.
var paintings: Dictionary[String, Painting] = {}


func is_blank() -> bool:
	return paintings.values().all(func(painting: Painting) -> bool: return painting.is_blank())


## Paints a weapon that was just made, before it does anything. Its materials become its
## own, so others of its kind keep their colours.
func put_on(weapon: Node3D) -> void:
	var painting: Painting = paintings.get(weapon.scene_file_path)
	if painting == null:
		return
	var own := {}
	for part in _parts_for(painting, weapon.scene_file_path):
		var instance: MeshInstance3D = weapon.get_node(part.title)
		var shared := instance.material_override
		if not own.has(shared):
			own[shared] = shared.duplicate()
			painting.show_in(own[shared])
		instance.material_override = own[shared]
		part.show_on(instance)


## The whole figure has one material, and that is its own already.
func put_on_figure(figure: Node3D, skin: ShaderMaterial) -> void:
	var painting: Painting = paintings.get(FIGURE)
	skin.set_shader_parameter(&"is_painted", painting != null)
	if painting:
		for part in _parts_for(painting, FIGURE):
			part.show_on(figure.get_node(part.title))
		painting.show_in(skin)


## Puts the paint of one part of the figure on a shape like it, such as an arm in first
## person.
func put_part_on(title: String, instance: MeshInstance3D) -> void:
	var painting: Painting = paintings.get(FIGURE)
	instance.material_override.set_shader_parameter(&"is_painted", painting != null)
	if painting:
		for part in _parts_for(painting, FIGURE):
			if part.title == title:
				part.show_piece_on(instance, instance.mesh.get_aabb())
		painting.show_in(instance.material_override)


## The painting of the model in that file, ready to be worked on.
func painting_for(file: String) -> Painting:
	if not paintings.has(file):
		paintings[file] = Painting.new(PaintSheet.of(file))
	return paintings[file]


## Models that somebody only looked at.
func forget_blank() -> void:
	for file: String in paintings.keys():
		if paintings[file].is_blank():
			paintings.erase(file)


## Everything that is not blank, in plain values. Painting on does not change them.
func to_values() -> Dictionary:
	var values := {}
	for file in paintings:
		if not paintings[file].is_blank():
			values[file] = paintings[file].to_values()
	return values


## They may come from anywhere. Whatever is no painting is left out, so the others are not
## lost with it.
static func from_values(values: Dictionary) -> Paintwork:
	var paintwork := Paintwork.new()
	for file: Variant in values:
		var painting := Painting.from_values(values[file])
		if file is String and painting:
			paintwork.paintings[file] = painting
	return paintwork


## If it takes more bytes than that, some of the weapons are left out.
func to_bytes(most := MOST_BYTES) -> PackedByteArray:
	var values := to_values()
	while values:
		var bytes := var_to_bytes([FORMAT, values])
		var packed := PackedByteArray([0, 0, 0, 0])
		packed.encode_u32(0, bytes.size())
		packed.append_array(bytes.compress(FileAccess.COMPRESSION_ZSTD))
		if packed.size() <= most:
			return packed
		var weapons := values.keys().filter(func(file: String) -> bool: return file != FIGURE)
		values.erase(weapons.back() if weapons else FIGURE)
	return PackedByteArray()


## Null if they are not a paintwork. Nothing at all is a blank one.
static func from_bytes(packed: PackedByteArray) -> Paintwork:
	if packed.is_empty():
		return Paintwork.new()
	var length := packed.decode_u32(0) if packed.size() > 4 else 0
	if length < 1 or length > MOST_UNPACKED:
		return null
	var bytes := packed.slice(4).decompress(length, FileAccess.COMPRESSION_ZSTD)
	var values: Variant = bytes_to_var(bytes) if bytes.size() == length else null
	if not values is Array or not Form.fits(values, [TYPE_INT, TYPE_DICTIONARY]) or values[0] != FORMAT:
		return null
	return from_values(values[1])


func _parts_for(painting: Painting, file: String) -> Array[PaintSheet.Part]:
	var sheet := PaintSheet.of(file)
	painting.fit(sheet)
	return sheet.parts
