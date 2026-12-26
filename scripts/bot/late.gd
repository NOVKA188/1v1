class_name Late
extends RefCounted
## Something that changes, as somebody knows it who takes a moment to notice that. Nobody
## knows about anything in the moment in which it happens.

## What it was, the oldest first, and since when.
var _was: Array = []
var _since: Array[float] = []


func _init(value: Variant) -> void:
	start_over(value)


## From here on they know that it is like this.
func start_over(value: Variant) -> void:
	_was = [value]
	_since = [-INF]


## What it is by now.
func tell(value: Variant, now: float) -> void:
	if value != _was[-1]:
		_was.append(value)
		_since.append(now)


## What it was back then. Nobody may ask for anything earlier afterwards.
func at(then: float) -> Variant:
	while _since.size() > 1 and _since[1] <= then:
		_was.pop_front()
		_since.pop_front()
	return _was[0]
