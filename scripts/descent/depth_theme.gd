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


static func of(number: int) -> DepthTheme:
	return ALL[mini(number, ALL.size()) - 1].call()


static var ALL: Array[Callable] = [_offices, _storage, _baths, _boilers, _foundations, _bottom]


static func _offices() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Offices"
	theme.wall = Color("8f98ab")
	theme.ground = Color("6b7486")
	theme.lines = Color("565e6e")
	theme.things = [Color("a97c50"), Color("7d8aa5"), Color("5f6b84")]
	theme.lamp = Color("dfe9ff")
	theme.fog = Color("8d9bb8")
	theme.wall_pattern = ArenaBlock.Pattern.BEAMS
	theme.wall_lines = Color("6f788b")
	theme.rooms = [Kind.DESKS, Kind.DESKS, Kind.PILLARS, Kind.CHAMBERS, Kind.BLOCK]
	return theme


static func _storage() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Storage"
	theme.wall = Color("8c8273")
	theme.ground = Color("68635c")
	theme.lines = Color("524e48")
	theme.things = [Color("c9682f"), Color("2f8189"), Color("b2413d"), Color("a38a4f")]
	theme.lamp = Color("ffdca8")
	theme.fog = Color("a8957a")
	theme.wall_pattern = ArenaBlock.Pattern.TILES
	theme.wall_lines = Color("6d655a")
	theme.rooms = [Kind.SHELVES, Kind.SHELVES, Kind.CONTAINERS, Kind.CONTAINERS, Kind.GALLERY]
	return theme


static func _baths() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Baths"
	theme.wall = Color("9dbdbd")
	theme.ground = Color("7ba2a4")
	theme.lines = Color("5d8688")
	theme.things = [Color("cfe3df"), Color("5b8f95"), Color("d8c9a8")]
	theme.lamp = Color("bff5ea")
	theme.fog = Color("8fbdb8")
	theme.wall_pattern = ArenaBlock.Pattern.SLABS
	theme.wall_lines = Color("6f9596")
	theme.holes = DeadlyPlace.Kind.SHARKS
	theme.rooms = [Kind.HOLE, Kind.HOLE, Kind.PILLARS, Kind.CHAMBERS, Kind.GALLERY]
	return theme


static func _boilers() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Boilers"
	theme.wall = Color("7d564b")
	theme.ground = Color("5a443e")
	theme.lines = Color("43322e")
	theme.things = [Color("a4502f"), Color("555b66"), Color("8c6a3a")]
	theme.lamp = Color("ffb27a")
	theme.fog = Color("b57a5c")
	theme.wall_pattern = ArenaBlock.Pattern.BEAMS
	theme.wall_lines = Color("513730")
	theme.holes = DeadlyPlace.Kind.LAVA
	theme.rooms = [Kind.BLOCK, Kind.HOLE, Kind.PILLARS, Kind.GALLERY, Kind.CONTAINERS]
	return theme


static func _foundations() -> DepthTheme:
	var theme := DepthTheme.new()
	theme.title = "Foundations"
	theme.wall = Color("666873")
	theme.ground = Color("4c4e58")
	theme.lines = Color("393b44")
	theme.things = [Color("7a7c88"), Color("8d2f2f"), Color("5a5c68")]
	theme.lamp = Color("ff8a7a")
	theme.fog = Color("96747c")
	theme.rooms = [Kind.HOLE, Kind.CHAMBERS, Kind.PILLARS, Kind.SHELVES, Kind.BLOCK, Kind.GALLERY]
	return theme


## Whoever gets there finds only one room.
static func _bottom() -> DepthTheme:
	var theme := _foundations()
	theme.title = "The bottom"
	theme.wall = Color("5b5560")
	theme.ground = Color("47434c")
	theme.lines = Color("37343c")
	return theme
