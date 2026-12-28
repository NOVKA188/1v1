class_name Form
## Values from outside, out of the network or a file, can be anything. This tells whether
## they are what they should be.


## One type for each value. Numbers without an end would do harm everywhere.
static func fits(values: Array, form: Array) -> bool:
	if values.size() != form.size():
		return false
	for i in form.size():
		if typeof(values[i]) != form[i] or not _has_an_end(values[i]):
			return false
	return true


static func _has_an_end(value: Variant) -> bool:
	if value is float:
		return is_finite(value)
	if value is Vector2 or value is Vector3:
		return value.is_finite()
	if value is PackedFloat32Array or value is PackedVector3Array:
		return Array(value).all(_has_an_end)
	return true
