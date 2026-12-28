extends GunModel
## A big fuse, which you hold in front of you at both of its ends. It just fits between the numbers
## at the bottom of the screen.

const RIGHT := Vector3(-0.18, -0.055, 0.012)
const LEFT := Vector3(-0.36, -0.055, 0.012)


func hand() -> Vector3:
	return RIGHT


func fist() -> Vector3:
	return RIGHT


func helping_hand() -> Vector3:
	return LEFT


func help() -> float:
	return 1.0
