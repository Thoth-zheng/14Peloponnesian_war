class_name Fleet
extends Force

const STOP_DISTANCE := 22.0
const TICK_TIME := 0.25

enum State { TRAVELING, SIEGING, DEAD }

var target: Node2D
var state: State = State.TRAVELING
var speed := 20.0

var _tween: Tween
var _tick := 0.0

func _face_target() -> void:
	if target != null and is_instance_valid(target):
		face_position(target.global_position)

func _process(delta: float) -> void:
	if state == State.SIEGING:
		_process_siege(delta)

func travel() -> void:
	if target == null:
		_die()
		return
	state = State.TRAVELING
	_travel_to_target()

func _travel_to_target() -> void:
	if target == null or not is_instance_valid(target):
		_die()
		return

	_face_target()
	var away := global_position - target.global_position
	var endpoint := target.global_position
	if away.length() > STOP_DISTANCE:
		endpoint = target.global_position + away.normalized() * STOP_DISTANCE

	var distance := global_position.distance_to(endpoint)
	if distance <= 0.1:
		_arrive()
		return

	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "global_position", endpoint, distance / speed).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_callback(_arrive)

func _arrive() -> void:
	_tween = null
	if state != State.TRAVELING:
		return
	if target == null or not is_instance_valid(target):
		_die()
		return

	if target.get_faction() == attacker_faction:
		_absorb_into_target()
		return

	state = State.SIEGING
	_tick = 0.0
	if target.get_strength() <= 0:
		_capture()

func _process_siege(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		_die()
		return
	if target.get_faction() == attacker_faction:
		_absorb_into_target()
		return
	if target.get_strength() <= 0:
		_capture()
		return

	_tick += delta
	if _tick < TICK_TIME:
		return
	_tick = 0.0

	var target_ref = target
	take_casualties(1)
	if target_ref != null and is_instance_valid(target_ref):
		target_ref.take_casualties(1)
		if state != State.DEAD and target_ref.get_strength() <= 0:
			_capture()

func _capture() -> void:
	if target == null or not is_instance_valid(target):
		_die()
		return
	target.faction = attacker_faction
	_absorb_into_target()

func _absorb_into_target() -> void:
	var restored := amount
	if not target.is_sea_zone():
		restored *= 2
	target.reinforce(restored)
	_absorb()

func _die() -> void:
	if is_dead:
		return
	state = State.DEAD
	if _tween != null:
		_tween.kill()
		_tween = null
	super._die()

func _absorb() -> void:
	if is_dead:
		return
	state = State.DEAD
	if _tween != null:
		_tween.kill()
		_tween = null
	is_dead = true
	_finish_remove()
