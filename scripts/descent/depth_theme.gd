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
	theme.echoes = Vector3(0.4, 0.7, 0.18)
	theme.rooms = [Kind.DESKS, Kind.DESKS, Kind.PILLARS, Kind.CHAMBERS, Kind.BLOCK]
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
	theme.echoes = Vector3(0.64, 0.5, 0.22)
	theme.rooms = [Kind.SHELVES, Kind.SHELVES, Kind.CONTAINERS, Kind.CONTAINERS, Kind.GALLERY]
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
	theme.echoes = Vector3(0.85, 0.15, 0.3)
	theme.rooms = [Kind.HOLE, Kind.HOLE, Kind.PILLARS, Kind.CHAMBERS, Kind.GALLERY]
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
	theme.extra = Fittings.Extra.FURNACES
	theme.air = preload("res://audio/air_boilers.wav")
	theme.far = preload("res://audio/far_steam.wav")
	theme.echoes = Vector3(0.72, 0.35, 0.24)
	theme.rooms = [Kind.BLOCK, Kind.HOLE, Kind.PILLARS, Kind.GALLERY, Kind.CONTAINERS]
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
