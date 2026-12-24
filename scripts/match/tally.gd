class_name Tally
extends RefCounted
## What one side has done in a match.

## The other one died of your hit.
var kills := 0
## You died, whoever did it.
var deaths := 0
## The other one blew themselves up in a life in which you had hurt them.
var assists := 0


func _init(killed := 0, died := 0, assisted := 0) -> void:
	kills = killed
	deaths = died
	assists = assisted


func counts() -> Array[int]:
	return [kills, deaths, assists]
