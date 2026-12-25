class_name Form
## Values from outside, out of the network or a file, can be anything. This tells whether
## they are what they should be.


## One type for each value. Numbers without an end would do harm everywhere.
static func fits(values: Array, form: Array) -> bool:
	if values.size() != form.size():
		return false
	for i in form.size():
		var value: Variant = values[i]
		if typeof(value) != form[i] or (value is float and not is_finite(value))\
				or ((value is Vector3 or value is Vector2) and not value.is_finite()):
			return false
	return true
