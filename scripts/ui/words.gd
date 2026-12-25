class_name Words
## Writes values the way people do.


## Two places after the point at most, and none that say nothing.
static func number(value: float) -> String:
	return ("%.2f" % value).trim_suffix("0").trim_suffix(".0").trim_suffix(".")
