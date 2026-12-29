class_name Purpose
extends RefCounted
## What a room on a floor below was once for: the name on the plate above its doors, how high it is,
## what it is lined with, and who puts there what belongs into it.

const Pattern := ArenaBlock.Pattern

var title := ""
## What somebody has written over that name.
var changed_to := ""
## Gets a Furnisher and puts everything together with it.
var fill: Callable
var height := 4.4
## Its own ground, or see-through for that of its floor.
var ground := Color.TRANSPARENT
var ground_lines := Color.BLACK
var ground_pattern := Pattern.SLABS
## Its own ceiling, or see-through for that of its floor.
var ceiling := Color.TRANSPARENT
## What its walls are lined with up to this height, in metres. 0 for nothing.
var lining := Color.TRANSPARENT
var lining_lines := Color.BLACK
var lining_pattern := Pattern.NONE
var lining_height := 0.0
## What stands there tells what has happened, so there is one of them on each floor, and only further
## in. That is what can be heard from there as long as nobody is close, and how loud it is.
var tells := false
var voice: AudioStream
var voice_db := 0.0
## Makes what looks at whoever comes in there, from a RoomPlan and its FloorPlan.
var watcher := Callable()
## It is nothing without any part of it, so it only is where all of them have space.
var needs_all := false
## Boxes lie up on what somebody can walk up to there.
var has_deck := false
## Whatever hangs from its ceiling belongs to it, so no pipes and cables run there.
var has_own_ceiling := false


static func of(name: String, who_fills_it: Callable) -> Purpose:
	var purpose := Purpose.new()
	purpose.title = name
	purpose.fill = who_fills_it
	return purpose


func that_is(another_name: String) -> Purpose:
	changed_to = another_name
	return self


func high(metres: float) -> Purpose:
	height = metres
	return self


func on(color: Color, lines: Color, pattern := Pattern.SLABS) -> Purpose:
	ground = color
	ground_lines = lines
	ground_pattern = pattern
	return self


func under(color: Color) -> Purpose:
	ceiling = color
	return self


func lined(metres: float, color: Color, lines := Color.BLACK, pattern := Pattern.NONE) -> Purpose:
	lining_height = metres
	lining = color
	lining_lines = lines
	lining_pattern = pattern
	return self


func that_tells(sounds_like: AudioStream, volume_db: float) -> Purpose:
	tells = true
	voice = sounds_like
	voice_db = volume_db
	return self


func watched_by(who_looks: Callable) -> Purpose:
	watcher = who_looks
	return self


func with_all_of_it() -> Purpose:
	needs_all = true
	return self


func with_deck() -> Purpose:
	has_deck = true
	return self


func with_own_ceiling() -> Purpose:
	has_own_ceiling = true
	return self


## Everything that belongs there. The same luck always puts it together in the same way.
func put_together(furnisher: Furnisher) -> Array[Thing]:
	fill.call(furnisher)
	return furnisher.things
