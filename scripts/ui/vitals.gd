extends Control
## Your health on the left with your cards next to it, and what is left in the gun you hold on
## the right.

const LOW_COLOR := Color("ff6a50")
const LOW_SHARE := 0.35
## While you have more than you started with, and for a moment after healing.
const HEALED_COLOR := Color("86f0b4")
const GLOW_SECONDS := 0.7
const FREE_COLOR := Color("f0b445")

var _glow := 0.0

@onready var _player: Fighter = owner.player


func _ready() -> void:
	# Nobody here counts the shots of others.
	%Shots.visible = _player is Player
	%ShotsBar.visible = _player is Player
	%Cards.who = _player
	# Your own abilities have signs that also tell when they are ready.
	%Cards.with_abilities = not _player is Player
	%Reserve.visible = false
	_player.healed.connect(func(_amount: float) -> void: _glow = 1.0)


func _process(delta: float) -> void:
	var most := _player.most_health()
	var left := maxf(_player.health, 0.0)
	# The last sliver of health is still health.
	%Health.text = str(ceili(left))
	%HealthBar.max_value = most
	%HealthBar.value = left
	var color := LOW_COLOR if left < most * LOW_SHARE else HEALED_COLOR if left > most else Color.WHITE
	_glow = move_toward(_glow, 0.0, delta / GLOW_SECONDS)
	color = color.lerp(HEALED_COLOR, _glow)
	%Health.modulate = color
	%HealthBar.modulate = color

	var gun := _player.gun()
	var loaded := _player.guns.loaded[_player.guns.current]
	%Shots.text = str(loaded)
	var is_free := _player.fires_for_free() and loaded > 0
	%Shots.modulate = LOW_COLOR if loaded == 0 else FREE_COLOR if is_free else Color.WHITE
	%ShotsBar.max_value = gun.shots
	%ShotsBar.value = _player.guns.filled(gun) * gun.shots
	%ShotsBar.modulate = gun.color
	var spare := _player.guns.spare[_player.guns.current]
	var is_empty := loaded == 0 and spare == 0
	%GunName.text = "Loading" if _player.guns.is_loading else "Free shots" if is_free else "Nothing left" if is_empty else gun.title
	# A blade never runs out, and what somebody carries does not fire at all.
	var counts := not (gun is Blade or gun is Burden)
	if not counts:
		%GunName.text = gun.title
	%Reserve.visible = counts and spare != GunState.ENDLESS and _player is Player
	%Reserve.text = "/ %d" % spare
	%Reserve.modulate = LOW_COLOR if spare == 0 else Color.WHITE
	%Shots.self_modulate.a = 1.0 if counts else 0.0
	%ShotsBar.self_modulate.a = 1.0 if counts else 0.0
