class_name Rewind
extends Ability
## Takes you back along your own way to where you were a few seconds ago, and gives back some
## of the health that you have lost since then. Nothing hits you on the way.

## It remembers where you are every so many ticks.
const EVERY := 4
const TICKS := 120.0
## With less than this many seconds behind you, there is nothing to go back to.
const LEAST := 0.5
## Two places further apart than this, in metres, were on both sides of a gate or a jump.
const JUMP := 3.0


## Where they were, and how healthy.
class Moment:
	var state: MoveState
	var health := 0.0


@export_range(0.5, 10.0, 0.5, "suffix:s") var back := 3.0
@export_range(0.0, 200.0, 5.0) var healing := 40.0
@export_range(0.1, 1.0, 0.05, "suffix:s") var flight := 0.35


func _init() -> void:
	title = "Rewind"
	role = "Takes you back to where you were, with some of the health you had"
	color = Color("6ff0b0")
	sound = preload("res://audio/rewind.wav")
	rush = -6.0
	moves_you = true
	protects = true
	cooldown = 13.0


func help() -> Dictionary:
	return super().merged({
		back = "How far back in time it takes you",
		healing = "How much of the health you have lost since then comes back at most",
		flight = "How long you are on the way. Nothing hits you meanwhile",
	})


func facts() -> String:
	return "%s s back, up to %d health" % [Words.number(back), healing]


func _draw(on: CanvasItem, ink: Color) -> void:
	on.draw_arc(Vector2(12.5, 12.0), 8.6, -PI * 0.75, PI * 0.8, 28, ink, 2.4, true)
	on.draw_colored_polygon([Vector2(2.6, 9.4), Vector2(5.0, 1.8), Vector2(10.6, 7.4)], ink)
	on.draw_line(Vector2(12.5, 7.4), Vector2(12.5, 12.6), ink, 2.2, true)
	on.draw_line(Vector2(12.5, 12.6), Vector2(16.2, 14.4), ink, 2.2, true)


func watch(who: Fighter, notes: Dictionary, _delta: float) -> void:
	notes.ticks = notes.get(&"ticks", 0) + 1
	if notes.ticks % EVERY or who.use_of(self):
		return
	var moment := Moment.new()
	moment.state = who.state.copy()
	moment.health = who.health
	var moments: Array = notes.get_or_add(&"moments", [])
	moments.append(moment)
	while moments.size() > back * TICKS / EVERY:
		moments.pop_front()


## What it would take them back to right now. Null if they have only just appeared.
func where_it_leads(who: Fighter) -> Moment:
	var moments: Array = notes_of(who).get(&"moments", [])
	return moments[0] if moments.size() >= LEAST * TICKS / EVERY else null


func aim(who: Fighter, _way: Vector3) -> AbilityUse:
	var then := where_it_leads(who)
	return AbilityUse.new(who.position, then.state.position if then else who.position, then != null)


func start(who: Fighter, use: AbilityUse) -> void:
	Effects.ring(who, use.from + Vector3.UP, Vector3.UP, color.lerp(Color.WHITE, 0.4), 1.4, 0.4)
	Effects.ball(who, use.from + Vector3.UP, color, 0.8, 0.4, 0.4, 0.5)


func lasts() -> float:
	return flight


func show(who: Fighter, _use: AbilityUse) -> Node:
	return AbilityTrail.follow(who, color)


func go_on(who: Fighter, use: AbilityUse, move: MoveCommand, trigger: GunCommand, delta: float) -> bool:
	move.is_carried = true
	_take_hands_off(who, trigger)
	var moments: Array = notes_of(who).moments
	var place := (moments.size() - 1) * maxf(1.0 - use.seconds / flight, 0.0)
	var earlier: MoveState = moments[int(place)].state
	var later: MoveState = moments[ceili(place)].state
	var at := earlier.position
	if at.distance_to(later.position) < JUMP:
		at = at.lerp(later.position, place - int(place))
	if at.distance_to(who.position) < JUMP:
		who.carry_to(at, delta)
	else:
		who.put_at(at)
	return true


## A revolver would go off if its trigger was let go now.
func _take_hands_off(who: Fighter, trigger: GunCommand) -> void:
	who.guns.charged = 0
	trigger.fire = false
	trigger.second = false


func stop(who: Fighter, use: AbilityUse) -> void:
	Effects.ring(who, use.to + Vector3.UP, Vector3.UP, color.lerp(Color.WHITE, 0.4), 1.4, 0.4)
	if not who.decides_hits() or who.down:
		return
	var moments: Array = notes_of(who).moments
	var then: Moment = moments[0]
	who.go_back_to(then.state)
	who.heal(clampf(then.health - who.health, 0.0, healing))
	moments.clear()
