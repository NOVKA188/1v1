class_name PaintPost
extends RefCounted
## Takes what people have painted to one other game, and gathers what comes from there. It
## travels in small pieces that only fill up what the packets have left, so that no shot
## gets there later because of it.

## Everything that somebody has painted is here now.
signal arrived(seat: int, paint: PackedByteArray)

## Bytes that a message with a piece has around it.
const WRAPPING := 64
## Smaller pieces are not worth a message, unless it is the last one.
const LEAST := 64

## What still has to go there, by the seats of those who painted it. Only the first one is
## on its way.
var _leaving: Dictionary[int, PackedByteArray] = {}
var _sent := 0
## What is here of each so far.
var _coming: Dictionary[int, PackedByteArray] = {}


## If older paint of theirs is still on its way, this takes its place.
func post(seat: int, paint: PackedByteArray) -> void:
	_take_back(seat)
	_leaving[seat] = paint


## Somebody has left.
func forget(seat: int) -> void:
	_take_back(seat)
	_coming.erase(seat)


## The next piece for a message with that many bytes at most: whose it is, how many there
## are altogether, where this piece begins, and the piece. Empty if there is none.
func next(room: int) -> Array:
	if _leaving.is_empty():
		return []
	var seat: int = _leaving.keys()[0]
	var paint := _leaving[seat]
	var left := paint.size() - _sent
	var length := mini(room - WRAPPING, left)
	if length < mini(left, LEAST):
		return []
	var piece := [seat, paint.size(), _sent, paint.slice(_sent, _sent + length)]
	_sent += length
	if length == left:
		_take_back(seat)
	return piece


## A piece is here. They come in order, but nobody knows who has sent them.
func take(seat: int, total: int, start: int, piece: PackedByteArray) -> void:
	var so_far: PackedByteArray = _coming.get(seat, PackedByteArray()) if start > 0 else PackedByteArray()
	_coming.erase(seat)
	if start != so_far.size() or start + piece.size() > total or total > Paintwork.MOST_BYTES:
		return
	so_far.append_array(piece)
	if so_far.size() == total:
		arrived.emit(seat, so_far)
	else:
		_coming[seat] = so_far


func _take_back(seat: int) -> void:
	if _leaving.has(seat):
		if _leaving.keys()[0] == seat:
			_sent = 0
		_leaving.erase(seat)
