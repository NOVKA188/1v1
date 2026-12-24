extends "res://tests/fight_case.gd"
## Health packs: whom they help, how much, and when they are back.


func test_a_pack_heals_once_and_comes_back() -> void:
	await _empty_floor()
	var pack := _pack(Vector3.ZERO, 50.0)
	pack.back_after = 2.0
	var hurt := _fighter(Vector3.ZERO)
	hurt.health = 20.0
	await _physics_ticks(2)
	_near(hurt.health, 70.0, 0.001, "health")
	_check(pack.wait_left > 0.0, "then it is gone")
	await _wait(1.0)
	_near(hurt.health, 70.0, 0.001, "health a second later")
	await _wait(1.1)
	_near(hurt.health, 100.0, 0.001, "health once it was back")


func test_it_waits_for_somebody_who_needs_it() -> void:
	await _empty_floor()
	var pack := _pack(Vector3.ZERO, 50.0)
	var fine := _fighter(Vector3.ZERO)
	await _physics_ticks(5)
	_check(pack.wait_left == 0.0, "full health leaves it alone")
	fine.health = 90.0
	await _physics_ticks(2)
	_near(fine.health, 100.0, 0.001, "health is only filled up")


func test_the_big_one_goes_beyond_full_health() -> void:
	await _empty_floor()
	var pack := _pack(Vector3.ZERO, 50.0)
	pack.most = 150.0
	var lucky := _fighter(Vector3.ZERO)
	await _physics_ticks(2)
	_near(lucky.health, 150.0, 0.001, "health")
	pack.renew()
	await _physics_ticks(2)
	_check(pack.wait_left == 0.0, "but no further")


func test_you_have_to_touch_it() -> void:
	await _empty_floor()
	var pack := _pack(Vector3.ZERO, 50.0)
	var near := _fighter(Vector3(pack.width * 0.5 + PlayerMover.RADIUS + 0.2, 0, 0))
	near.health = 20.0
	await _physics_ticks(5)
	_near(near.health, 20.0, 0.001, "health beside it")


func test_it_counts_in_shares_of_the_health_you_start_with() -> void:
	await _empty_floor()
	_pack(Vector3.ZERO, 50.0)
	var tough := _fighter(Vector3.ZERO)
	tough.rules.health = 200.0
	tough.health = 20.0
	await _physics_ticks(2)
	_near(tough.health, 120.0, 0.001, "health")


func test_without_them_nothing_happens() -> void:
	await _empty_floor()
	var pack := _pack(Vector3.ZERO, 50.0)
	pack.visible = false
	var hurt := _fighter(Vector3.ZERO)
	hurt.health = 20.0
	await _physics_ticks(5)
	_near(hurt.health, 20.0, 0.001, "health")


func _pack(at: Vector3, amount: float) -> HealthPack:
	var pack := HealthPack.new()
	pack.amount = amount
	pack.position = _origin() + at
	stage.add_child(pack)
	return pack
