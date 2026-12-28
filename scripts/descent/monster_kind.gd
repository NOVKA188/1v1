class_name MonsterKind
extends RefCounted
## What all monsters of one kind have in common.

## Games send each other these numbers, so a new one goes to the end.
enum { CRAWLER, STATUE, THROWER, BRUTE, GIANT, STALKER }

const NAMES: Array[String] = ["Crawler", "Statue", "Thrower", "Brute", "Giant", "Stalker"]
## Health that they start with, what one attack takes, and how fast they come, in m/s. The last one
## does not die, but once it has lost all of this it has had enough for a while.
const HEALTH: Array[float] = [40.0, 150.0, 70.0, 400.0, 3600.0, 650.0]
## The biggest one gets so much more for each one who comes along, as a share.
const FOR_EACH_FRIEND := 0.65
const DAMAGE: Array[float] = [14.0, 40.0, 22.0, 45.0, 30.0, 60.0]
const SPEED: Array[float] = [8.5, 12.0, 4.0, 5.0, 3.0, 9.4]
## How high it stands, in metres.
const HEIGHT: Array[float] = [0.95, 1.86, 2.1, 2.15, 6.2, 2.66]
## Its skin, and whatever shines on it.
const COLORS: Array[Color] = [Color("2a2622"), Color("b9b4a8"), Color("33323a"), Color("3a2624"), Color("17181c"), Color("060607")]
const LIGHTS: Array[Color] = [Color("ff5a2a"), Color("cfd6e0"), Color("ffb23e"), Color("ff3024"), Color("fff0c4"), Color("dfe6ee")]
## How far the body reaches from its spine, in metres, and how big its head is.
const THICKNESS: Array[float] = [0.42, 0.4, 0.4, 0.75, 1.1, 0.36]
const HEAD: Array[float] = [0.24, 0.22, 0.3, 0.32, 0.9, 0.21]
## How hard it is to push them around. A figure like yours has 1.
const WEIGHT: Array[float] = [0.7, 3.0, 1.2, 4.0, 40.0, 3.0]
## Only these get up walls and onto whatever stands around.
const CLIMBERS: Array[int] = [CRAWLER]
