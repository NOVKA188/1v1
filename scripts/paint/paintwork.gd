class_name Paintwork
extends RefCounted
## Everything somebody has painted: on their figure and on their weapons.

signal changed

const FORMAT := 1
const FIGURE := "res://scenes/player_body.tscn"
## More does not go to friends. A few drawings on every weapon take far less.
const MOST_BYTES := 100000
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


## If it takes more bytes than that, some of the weapons are left out. Those that come first
## in the list are the most important ones.
func to_bytes(most := MOST_BYTES, weapons: Array[String] = []) -> PackedByteArray:
	var names: Array[String] = [FIGURE]
	names.append_array(weapons)
	for title in paintings:
		if not title in names:
			names.append(title)
	names = names.filter(func(title: String) -> bool:
		return paintings.has(title) and not paintings[title].is_blank())
	while names:
		var values := {}
		for title in names:
			values[title] = paintings[title].to_values()
		var bytes := var_to_bytes([FORMAT, values])
		var packed := PackedByteArray([0, 0, 0, 0])
		packed.encode_u32(0, bytes.size())
		packed.append_array(bytes.compress(FileAccess.COMPRESSION_ZSTD))
		if packed.size() <= most:
			return packed
		names.pop_back()
	return PackedByteArray()


## Null if they are not a paintwork. They may come from anywhere. Nothing at all is a blank one.
static func from_bytes(packed: PackedByteArray) -> Paintwork:
	var paintwork := Paintwork.new()
	if packed.is_empty():
		return paintwork
	var length := packed.decode_u32(0) if packed.size() > 4 else 0
	if length < 1 or length > MOST_UNPACKED:
		return null
	var bytes := packed.slice(4).decompress(length, FileAccess.COMPRESSION_ZSTD)
	var values: Variant = bytes_to_var(bytes) if bytes.size() == length else null
	if not values is Array or not Form.fits(values, [TYPE_INT, TYPE_DICTIONARY]) or values[0] != FORMAT:
		return null
	for title: Variant in values[1]:
		var painting := Painting.from_values(values[1][title])
		if not title is String or painting == null:
			return null
		paintwork.paintings[title] = painting
	return paintwork


func _parts_for(painting: Painting, file: String) -> Array[PaintSheet.Part]:
	var sheet := PaintSheet.of(file)
	painting.fit(sheet)
	return sheet.parts
