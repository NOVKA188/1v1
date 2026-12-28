@abstract
class_name Gun
extends Resource
## What one gun does, in numbers. Every type of gun is a script that fills them
## in, so a number changed in the menu can always find its way back.
##
## Each gun has one job, written down as its role. It should be the best choice
## there and nowhere else.

const HELP := {
	damage = "Health a hit takes. You start with 100",
	head_bonus = "A hit on the head does this many times as much",
	fire_rate = "Shots per second, at most",
	charge_time = "Hold the button, and one more bullet gets ready each time this has passed. Damage, recoil, push and kickback are for one bullet",
	zoom = "How many times closer things look while you hold {zoom}",
	shots = "Shots it holds when full",
	reload_time = "How long it takes to load it, or one shot if they go in one by one",
	spread = "How far shots stray from where you aim",
	zoom_spread = "Share of that which is left while you hold {zoom}",
	recoil = "How far a shot throws your aim up. It comes back by itself",
	push = "How hard a hit pushes whoever it hits",
	kickback = "How hard a shot pushes you back while you are in the air",
	pace_alone = "In a match with abilities, this is your only gun. There it fires and loads this many times as fast",
	might_alone = "And there, each of its hits takes this many times as much health from others",
	pellets = "Pellets in one shot. Each does this damage",
	heavy_damage = "Health a heavy strike takes. Hold {zoom} for one. From behind it always kills",
	heavy_delay = "It lands this long after you press the button",
	heavy_push = "How hard a heavy strike throws whoever it hits",
	swing_time = "A swing sends back every rocket, grenade or bolt that gets within reach during this time",
	home_run = "A shot that a heavy strike sends back flies this many times as fast, and hurts them this many times as much",
	heavy_pause = "Then you can strike again this long after you pressed it",
	behind_bonus = "From behind, a slash does this many times as much",
	reach = "How far it reaches from your eyes",
	full_range = "Up to here a hit does full damage. At twice that, half",
	flight_speed = "How fast the shot flies",
	drop = "How hard it is pulled down",
	fuse = "It bounces, and goes off after this long. 0 goes off on touch",
	blast_damage = "Health taken right next to the blast. A direct hit does the damage above",
	blast_radius = "How far the blast reaches. It gets weaker on the way",
	blast_push = "How hard the blast throws you and them",
}

## How far a turn of one step goes around in the spread. Shots placed like this
## never line up.
const GOLDEN_TURN := 2.399963
const SPREAD_STEPS := 12
## A scope is up once somebody has zoomed in this far, from 0 to 1.
const SCOPED := 0.6
## The most that anybody can hold, and how much each further bullet adds, as a share of
## the first.
const HEAVIEST := 1.6
const ONE_MORE := 0.3

const OUT := preload("res://audio/load_out.wav")
const IN := preload("res://audio/load_in.wav")
const SNAP := preload("res://audio/load_snap.wav")
const SHOT_IN := preload("res://audio/shot_in.wav")
## And from when it is thrown around.
const TUMBLE := preload("res://audio/tumble.wav")
const CAUGHT := preload("res://audio/gun_catch.wav")

var title := ""
var role := ""
## The colour of its shots, and of the coloured parts of the gun.
var color := Color.WHITE
var model: PackedScene
var sound: AudioStream
var volume_db := -8.0
## How much a shot shakes your hands and your view, and how far it blows somebody apart.
## 0 is nothing.
var heft := 0.5
## What is left of whoever it kills. Each kind is a script in scripts/bodies.
var leaves: GDScript = LimpBody
## Zooming in with this gun covers everything around what you see.
var has_scope := false
## Its shots go in one after the other, and not all of them at the end.
var loads_singly := false
## What you hear while it is being loaded, and between two shots. Each sound comes when
## that share of the time has passed.
var loading_sounds := {0.1: OUT, 0.57: IN, 0.92: SNAP}
var resting_sounds := {}
## Seconds it takes to show it off, and what you hear after so many of them.
var trick_time := 1.6
var trick_sounds := {}
## Whether that has to wait until the gun can fire again.
var trick_waits := true
## Where shots are scarce, a box of them holds so many for this gun. 0 is one magazine.
var in_a_box := 0:
	get:
		return in_a_box if in_a_box > 0 else shots
## Metres between which this gun beats the others. The opponent chooses by it.
var best_from := 0.0
var best_to := 10.0

@export_range(1.0, 150.0, 1.0) var damage := 10.0
@export_range(0.2, 20.0, 0.05, "suffix:/s") var fire_rate := 1.0
@export_range(1.0, 10.0, 0.05, "suffix:×") var zoom := 1.0
@export_range(1, 60, 1) var shots := 10
@export_range(0.1, 8.0, 0.05, "suffix:s") var reload_time := 2.0
@export_range(0.0, 15.0, 0.1, "suffix:°") var spread := 0.0
@export_range(0.0, 1.0, 0.05) var zoom_spread := 0.25
@export_range(0.0, 20.0, 0.5, "suffix:°") var recoil := 0.0
@export_range(0.0, 20.0, 0.5, "suffix:m/s") var kickback := 0.0
@export_range(0.5, 3.0, 0.05, "suffix:×") var pace_alone := 1.0
@export_range(0.5, 3.0, 0.05, "suffix:×") var might_alone := 1.0


## Fires one shot from where the shooter's eyes are. The number counts their shots.
@abstract func shoot(shooter: Fighter, eyes: Vector3, aim: Vector3, number: int) -> void


## How many times as much as usual it hurts others in this match.
func might(shooter: Fighter) -> float:
	return might_alone if shooter.has_one_gun() else 1.0


## How far shots stray for somebody who has zoomed in that far, from 0 to 1. A revolver
## lets that many bullets go at once.
func spread_at(zoomed: float, _bullets := 1) -> float:
	return spread * lerpf(1.0, zoom_spread, zoomed)


## The heft of a shot with that many bullets.
func heft_of(bullets: int) -> float:
	return minf(heft * (1.0 + ONE_MORE * (bullets - 1)), HEAVIEST)


## Where one shot of many goes. They fill the spread evenly and in a fixed order,
## so there is no luck in it.
static func _strayed(aim: Vector3, index: int, count: int, degrees: float) -> Vector3:
	if degrees <= 0.0:
		return aim
	var out := tan(deg_to_rad(degrees)) * sqrt((index % count + 0.5) / count)
	var side := aim.cross(Vector3.UP if absf(aim.y) < 0.99 else Vector3.RIGHT).normalized()
	return (aim + side.rotated(aim, index * GOLDEN_TURN) * out).normalized()
