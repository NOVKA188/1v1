extends Control
## Who killed whom and with what, at the top right. New lines come in from the right below
## the others, and each goes after a while.

const SECONDS := 5.0
const FADE := 0.6
const MOST := 5
const GAP := 6.0
## A new line starts this far from its place and is there after this time.
const FAR := 120.0
const COMES := 0.18
## How quickly lines move up when one above them is gone.
const PACE := 14.0

var lines: Array[KillLine] = []

## A picture of each gun.
var _pictures := {}

@onready var _game: Match = owner.game
@onready var _player: Player = owner.player


func _ready() -> void:
	for gun in Settings.guns:
		_pictures[gun] = GunPicture.new(gun)
		add_child(_pictures[gun])
	_game.somebody_died.connect(_on_somebody_died)


func _process(delta: float) -> void:
	for i in range(lines.size() - 1, -1, -1):
		lines[i].age += delta
		if lines[i].age > SECONDS:
			lines[i].queue_free()
			lines.remove_at(i)
	for i in lines.size():
		var line := lines[i]
		var to_go := 1.0 - ease(minf(line.age / COMES, 1.0), 0.35)
		line.position.x = size.x - line.size.x + FAR * to_go
		line.position.y = lerpf(line.position.y, _place(i), 1.0 - exp(-PACE * delta))
		line.modulate.a = minf(1.0 - to_go, (SECONDS - line.age) / FADE)


func _on_somebody_died(who: Fighter, hit: Hit) -> void:
	var is_own := hit.shooter == who or hit.shooter == null
	var by := who if is_own else hit.shooter
	var line := KillLine.new("" if is_own else _name_of(by), by.color(), _pictures.get(hit.gun), hit,
			_name_of(who), who.color(), by == _player and not is_own)
	add_child(line)
	line.reset_size()
	line.modulate.a = 0.0
	line.position = Vector2(size.x, _place(lines.size()))
	lines.append(line)
	if lines.size() > MOST:
		lines.pop_front().queue_free()


func _place(row: int) -> float:
	return row * (lines[0].size.y + GAP) if lines else 0.0


func _name_of(fighter: Fighter) -> String:
	return "You" if fighter == _player else _game.their_name()
