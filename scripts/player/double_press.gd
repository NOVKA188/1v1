class_name DoublePress
extends RefCounted
## Notices when a key is pressed twice in a row.

## Seconds between the two presses at most.
const LONGEST := 0.3

var _since := INF


## Once for every tick. Returns true at the second press. While it does not count, a
## press is forgotten.
func step(is_pressed: bool, counts: bool, delta: float) -> bool:
	_since = _since + delta if counts else INF
	if not (is_pressed and counts):
		return false
	var is_second := _since <= LONGEST
	_since = INF if is_second else 0.0
	return is_second
