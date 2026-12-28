class_name DepthTheme
extends RefCounted
## What one floor looks like, and what its rooms were for.

var title := ""
var wall := Color.WHITE
var wall_pattern := ArenaBlock.Pattern.NONE
var wall_lines := Color.BLACK
var ground := Color.WHITE
## The lines between the slabs of the ground.
var lines := Color.BLACK
## Things that stand around, in several colours.
var things: Array[Color] = []
## The light of its lamps, and the fog in that light.
var lamp := Color.WHITE
var fog := Color.GRAY
## What is at the bottom of its holes.
var holes := DeadlyPlace.Kind.VOID
## If one of these is in here twice, there are twice as many such rooms.
var purposes: Array[Purpose] = []
## What hallways and the first room look like, and who puts something at the wall of a hallway.
var ways: Purpose
var beside: Array[Callable] = []
## The plates above its doors, see-through if there are none, and what their letters are written in.
var plate := Color.TRANSPARENT
var ink := Color.WHITE
## How far the eye is open in the sign that somebody has left everywhere, from 0 to 1.
var omen := 0.0
## What there is to look at only here.
var extra := Fittings.Extra.NONE
## What the air sounds like, and what can be heard from far away only here.
var air: AudioStream
var far: AudioStream
## And what somebody hears behind them when a room is not the same any more.
var turns: AudioStream
## How big it sounds, how much of the high notes the walls keep, and how much comes back from them,
## each from 0 to 1.
var echoes := Vector3.ZERO


static func of(number: int) -> DepthTheme:
	return ALL[mini(number, ALL.size()) - 1].call()


static var ALL: Array[Callable] = [_offices, _storage, _baths, _boilers, _foundations, _bottom]


static func _offices() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Offices"
	theme.wall = Color("545b6a")
	theme.ground = Color("3d4350")
	theme.lines = Color("2f343e")
	theme.things = [Color("4a3a2c"), Color("424955"), Color("353b47")]
	theme.lamp = Color("b2bfda")
	theme.fog = Color("566079")
	theme.wall_pattern = ArenaBlock.Pattern.BEAMS
	theme.wall_lines = Color("404653")
	theme.extra = Fittings.Extra.PAPERS
	theme.air = preload("res://audio/air_offices.wav")
	theme.far = preload("res://audio/far_phone.wav")
	theme.turns = preload("res://audio/turns_offices.wav")
	theme.echoes = Vector3(0.4, 0.7, 0.18)
	theme.omen = 0.1
	theme.purposes = Offices.purposes()
	theme.ways = Offices.ways()
	theme.beside = Offices.beside()
	theme.plate = Color("22304a")
	theme.ink = Color("b9bfc9")
	return theme


static func _storage() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Storage"
	theme.wall = Color("524c43")
	theme.ground = Color("3c3934")
	theme.lines = Color("2c2a27")
	theme.things = [Color("4b3227"), Color("2c393b"), Color("442927"), Color("464233")]
	theme.lamp = Color("cfad7c")
	theme.fog = Color("665944")
	theme.wall_pattern = ArenaBlock.Pattern.TILES
	theme.wall_lines = Color("3e3933")
	theme.extra = Fittings.Extra.CHAINS
	theme.air = preload("res://audio/air_storage.wav")
	theme.far = preload("res://audio/far_chains.wav")
	theme.turns = preload("res://audio/turns_storage.wav")
	theme.echoes = Vector3(0.64, 0.5, 0.22)
	theme.omen = 0.3
	theme.purposes = Storage.purposes()
	theme.ways = Storage.ways()
	theme.beside = Storage.beside()
	theme.plate = Color("a8842b")
	theme.ink = Color("1a1916")
	return theme


static func _baths() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Baths"
	theme.wall = Color("506363")
	theme.ground = Color("3e5456")
	theme.lines = Color("2d4042")
	theme.things = [Color("57615e"), Color("2f4144"), Color("5a5446")]
	theme.lamp = Color("95c3b9")
	theme.fog = Color("4d6864")
	theme.wall_pattern = ArenaBlock.Pattern.SLABS
	theme.wall_lines = Color("384d4e")
	theme.holes = DeadlyPlace.Kind.SHARKS
	theme.extra = Fittings.Extra.PUDDLES
	theme.air = preload("res://audio/air_baths.wav")
	theme.far = preload("res://audio/far_splash.wav")
	theme.turns = preload("res://audio/turns_baths.wav")
	theme.echoes = Vector3(0.85, 0.15, 0.3)
	theme.omen = 0.5
	theme.purposes = Baths.purposes()
	theme.ways = Baths.ways()
	theme.beside = Baths.beside()
	theme.plate = Color("8b9c98")
	theme.ink = Color("14292c")
	return theme


static func _boilers() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Boilers"
	theme.wall = Color("69483f")
	theme.ground = Color("4c3934")
	theme.lines = Color("382a27")
	theme.things = [Color("533529"), Color("3e4147"), Color("504330")]
	theme.lamp = Color("ffb27a")
	theme.fog = Color("98664d")
	theme.wall_pattern = ArenaBlock.Pattern.BEAMS
	theme.wall_lines = Color("442e28")
	theme.holes = DeadlyPlace.Kind.LAVA
	theme.air = preload("res://audio/air_boilers.wav")
	theme.far = preload("res://audio/far_steam.wav")
	theme.turns = preload("res://audio/turns_boilers.wav")
	theme.echoes = Vector3(0.72, 0.35, 0.24)
	theme.omen = 0.75
	theme.purposes = Boilers.purposes()
	theme.ways = Boilers.ways()
	theme.beside = Boilers.beside()
	theme.plate = Color("2b2728")
	theme.ink = Color("b3a58c")
	return theme


static func _foundations() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Foundations"
	theme.wall = Color("4e4f57")
	theme.ground = Color("3a3b43")
	theme.lines = Color("2b2d34")
	theme.things = [Color("4c4d53"), Color("402121"), Color("3a3b41")]
	theme.lamp = Color("ff8a7a")
	theme.fog = Color("72585e")
	theme.extra = Fittings.Extra.COCOONS
	theme.air = preload("res://audio/air_foundations.wav")
	theme.far = preload("res://audio/far_voices.wav")
	theme.turns = preload("res://audio/turns_foundations.wav")
	theme.echoes = Vector3(0.86, 0.5, 0.28)
	theme.omen = 1.0
	theme.purposes = Foundations.purposes()
	theme.ways = Foundations.ways()
	theme.beside = Foundations.beside()
	theme.ink = Color("26272d")
	return theme


## Whoever gets there finds only one room.
static func _bottom() -> DepthTheme:
	var theme := _foundations()
	theme.title = "The bottom"
	theme.echoes = Vector3(0.93, 0.4, 0.3)
	theme.wall = Color("5b5560")
	theme.ground = Color("47434c")
	theme.lines = Color("37343c")
	return theme
