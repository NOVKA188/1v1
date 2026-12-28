class_name DepthTheme
extends RefCounted
## What one floor looks like, and which kinds of rooms it has.

const Kind := RoomPlan.Kind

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
## The more often one of these is in here, the more often there is such a room.
var rooms: Array[Kind] = []
## What there is to look at only here.
var extra := Fittings.Extra.NONE
## What the air sounds like, and what can be heard from far away only here.
var air: AudioStream
var far: AudioStream
## How big it sounds, how much of the high notes the walls keep, and how much comes back from them,
## each from 0 to 1.
var echoes := Vector3.ZERO


static func of(number: int) -> DepthTheme:
	return ALL[mini(number, ALL.size()) - 1].call()


static var ALL: Array[Callable] = [_offices, _storage, _baths, _boilers, _foundations, _bottom]


static func _offices() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Offices"
	theme.wall = Color("8f98ab")
	theme.ground = Color("6b7486")
	theme.lines = Color("565e6e")
	theme.things = [Color("66523f"), Color("6b7382"), Color("525b6b")]
	theme.lamp = Color("dfe9ff")
	theme.fog = Color("8d9bb8")
	theme.wall_pattern = ArenaBlock.Pattern.BEAMS
	theme.wall_lines = Color("6f788b")
	theme.extra = Fittings.Extra.PAPERS
	theme.air = preload("res://audio/air_offices.wav")
	theme.far = preload("res://audio/far_phone.wav")
	theme.echoes = Vector3(0.4, 0.7, 0.18)
	theme.rooms = [Kind.DESKS, Kind.DESKS, Kind.PILLARS, Kind.CHAMBERS, Kind.BLOCK]
	return theme


static func _storage() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Storage"
	theme.wall = Color("8c8273")
	theme.ground = Color("68635c")
	theme.lines = Color("524e48")
	theme.things = [Color("6a4838"), Color("3f5052"), Color("5e3a37"), Color("65604a")]
	theme.lamp = Color("ffdca8")
	theme.fog = Color("a8957a")
	theme.wall_pattern = ArenaBlock.Pattern.TILES
	theme.wall_lines = Color("6d655a")
	theme.extra = Fittings.Extra.CHAINS
	theme.air = preload("res://audio/air_storage.wav")
	theme.far = preload("res://audio/far_chains.wav")
	theme.echoes = Vector3(0.64, 0.5, 0.22)
	theme.rooms = [Kind.SHELVES, Kind.SHELVES, Kind.CONTAINERS, Kind.CONTAINERS, Kind.GALLERY]
	return theme


static func _baths() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Baths"
	theme.wall = Color("9dbdbd")
	theme.ground = Color("7ba2a4")
	theme.lines = Color("5d8688")
	theme.things = [Color("a9b8b3"), Color("4f7276"), Color("a89d84")]
	theme.lamp = Color("bff5ea")
	theme.fog = Color("8fbdb8")
	theme.wall_pattern = ArenaBlock.Pattern.SLABS
	theme.wall_lines = Color("6f9596")
	theme.holes = DeadlyPlace.Kind.SHARKS
	theme.extra = Fittings.Extra.PUDDLES
	theme.air = preload("res://audio/air_baths.wav")
	theme.far = preload("res://audio/far_splash.wav")
	theme.echoes = Vector3(0.85, 0.15, 0.3)
	theme.rooms = [Kind.HOLE, Kind.HOLE, Kind.PILLARS, Kind.CHAMBERS, Kind.GALLERY]
	return theme


static func _boilers() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Boilers"
	theme.wall = Color("7d564b")
	theme.ground = Color("5a443e")
	theme.lines = Color("43322e")
	theme.things = [Color("633f31"), Color("4a4d54"), Color("5f5039")]
	theme.lamp = Color("ffb27a")
	theme.fog = Color("b57a5c")
	theme.wall_pattern = ArenaBlock.Pattern.BEAMS
	theme.wall_lines = Color("513730")
	theme.holes = DeadlyPlace.Kind.LAVA
	theme.extra = Fittings.Extra.FURNACES
	theme.air = preload("res://audio/air_boilers.wav")
	theme.far = preload("res://audio/far_steam.wav")
	theme.echoes = Vector3(0.72, 0.35, 0.24)
	theme.rooms = [Kind.BLOCK, Kind.HOLE, Kind.PILLARS, Kind.GALLERY, Kind.CONTAINERS]
	return theme


static func _foundations() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Foundations"
	theme.wall = Color("666873")
	theme.ground = Color("4c4e58")
	theme.lines = Color("393b44")
	theme.things = [Color("64656d"), Color("542c2b"), Color("4c4d55")]
	theme.lamp = Color("ff8a7a")
	theme.fog = Color("96747c")
	theme.extra = Fittings.Extra.COCOONS
	theme.air = preload("res://audio/air_foundations.wav")
	theme.far = preload("res://audio/far_voices.wav")
	theme.echoes = Vector3(0.86, 0.5, 0.28)
	theme.rooms = [Kind.HOLE, Kind.CHAMBERS, Kind.PILLARS, Kind.SHELVES, Kind.BLOCK, Kind.GALLERY]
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
