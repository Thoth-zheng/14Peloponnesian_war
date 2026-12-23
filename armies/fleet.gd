class_name Fleet
extends Force

const STOP_DISTANCE := 22.0
const TICK_TIME := 0.25

enum State { TRAVELING, FIGHTING, SIEGING, DEAD }

var target: Node2D
var state: State = State.TRAVELING
var opponent = null
var speed := 25.0

var _tween: Tween
var _tick := 0.0

func _ready() -> void:
	super._ready()
	area_entered.connect(_on_area_entered)

func _face_target() -> void:
	if target != null and is_instance_valid(target):
		face_position(target.global_position)

func _process(delta: float) -> void:
	match state:
		State.FIGHTING:
			_process_fight(delta)
		State.SIEGING:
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

func _on_area_entered(area: Area2D) -> void:
	if state != State.TRAVELING:
		return
	if area is Fleet:
		_begin_fight(area)

func _begin_fight(other: Fleet) -> void:
	if other == self or other.state != State.TRAVELING:
		return
	if other.attacker_faction == attacker_faction:
		return
	if opponent != null or other.opponent != null:
		return

	opponent = other
	other.opponent = self
	state = State.FIGHTING
	other.state = State.FIGHTING
	face_position(other.global_position)
	other.face_position(global_position)
	_tick = 0.0
	other._tick = 0.0

	if _tween != null:
		_tween.kill()
		_tween = null
	if other._tween != null:
		other._tween.kill()
		other._tween = null

func _process_fight(delta: float) -> void:
	if opponent == null or not is_instance_valid(opponent):
		_resume_travel()
		return
	if get_instance_id() > opponent.get_instance_id():
		return

	_tick += delta
	if _tick < TICK_TIME:
		return
	_tick = 0.0

	if opponent == null or not is_instance_valid(opponent):
		_resume_travel()
		return

	var opponent_ref = opponent
	take_casualties(1)
	if opponent_ref != null and is_instance_valid(opponent_ref):
		opponent_ref.take_casualties(1)

	if state == State.FIGHTING and (opponent == null or not is_instance_valid(opponent)):
		_resume_travel()

func _resume_travel() -> void:
	opponent = null
	_tick = 0.0
	if state == State.DEAD:
		return
	if target == null or not is_instance_valid(target):
		_die()
		return
	state = State.TRAVELING
	_travel_to_target()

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
	if opponent != null and is_instance_valid(opponent):
		opponent.opponent = null
	opponent = null
	state = State.DEAD
	if _tween != null:
		_tween.kill()
		_tween = null
	super._die()

func _absorb() -> void:
	if is_dead:
		return
	state = State.DEAD
	opponent = null
	if _tween != null:
		_tween.kill()
		_tween = null
	is_dead = true
	_finish_remove()
