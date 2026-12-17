extends Node3D
## 陆遥, first person. Ported from the author's quay.gd (Chapter 0): WASD, Shift run, C crouch, Space jump/mantle,
## mouse look, step-up, head bob. Numbers are the project's (AGENTS.md §5.2).

const WALK := 3.8
const RUN := 7.0
const CROUCH := 1.9
const GRAVITY := 22.0
const JUMP := 7.0
const STAND_H := 1.72
const CROUCH_H := 1.08

var body := CharacterBody3D.new()
var camera := Camera3D.new()
var capsule := CapsuleShape3D.new()
var shape := CollisionShape3D.new()
var crouching := false
var sprinting := false
var eye_h := 1.62
var bob := 0.0
var mantle_t := -1.0
var mantle_from := Vector3.ZERO
var mantle_to := Vector3.ZERO
var frozen := false
var fov_base := 66.0
var flying := false           # sightseeing only: noclip flight
var no_climb: Array[AABB] = []
var last_floor := Vector3.ZERO
var ladder = null             # 北岸 2.0: the ladder she is on (layout.json ladders entry + "ymax")
var speed_mul := 1.0          # wading
var placed_n := 0             # bumps on every teleport (the fall watch forgets its footing history)
const CLIMB := 2.4


func _ready():
	add_child(body)
	capsule.radius = 0.29
	capsule.height = STAND_H
	shape.shape = capsule
	shape.position.y = STAND_H * 0.5
	body.add_child(shape)
	body.floor_snap_length = 0.23
	body.add_child(camera)
	camera.position.y = eye_h
	camera.near = 0.045
	camera.far = 3000
	camera.fov = 66
	camera.current = true


func place(p: Vector3, yaw: float, pitch := 0.0):
	body.position = p + Vector3.UP * 0.05
	body.rotation.y = yaw
	body.velocity = Vector3.ZERO
	camera.rotation.x = pitch
	mantle_t = -1.0
	ladder = null
	last_floor = body.position
	placed_n += 1
	set_crouch(false)


func face(t: Vector3):
	var p := body.position
	body.rotation.y = atan2(-(t.x - p.x), -(t.z - p.z))
	var eye := p + Vector3(0, eye_h, 0)
	camera.rotation.x = asin(clampf((t - eye).normalized().y, -0.99, 0.99))


func eye_pos() -> Vector3:
	return body.position + Vector3(0, eye_h, 0)


func chest_pos() -> Vector3:
	return body.position + Vector3(0, eye_h * 0.72, 0)


func set_crouch(c: bool):
	if c == crouching:
		return
	if not c and body.test_move(body.global_transform, Vector3.UP * (STAND_H - CROUCH_H)):
		return
	crouching = c
	capsule.height = CROUCH_H if c else STAND_H
	shape.position.y = capsule.height * 0.5


func jump():
	if ladder != null:
		let_go()
		return
	if mantle_t >= 0.0 or frozen:
		return
	if try_mantle():
		return
	if body.is_on_floor():
		body.velocity.y = JUMP


func try_mantle() -> bool:
	var fwd := -body.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var probe := fwd * 0.45
	var xf := body.global_transform
	if not body.test_move(xf, probe):
		return false
	for i in range(5, 22):
		var h := i * 0.1
		var up := Vector3.UP * (h + 0.04)
		if body.test_move(xf, up):
			return false
		if not body.test_move(xf.translated(up), probe):
			var spot := body.position + fwd * 0.5 + Vector3.UP * maxf(0.05, h - 0.15)
			for b in no_climb:
				if b.grow(0.06).has_point(spot):
					return false
			mantle_from = body.position
			mantle_to = body.position + up + fwd * 0.55
			mantle_t = 0.0
			return true
	return false


func look(d: Vector2):
	body.rotate_y(-d.x * 0.0022)
	camera.rotation.x = clampf(camera.rotation.x - d.y * 0.0022, -1.52, 1.52)


func set_flying(on: bool):
	flying = on
	shape.disabled = on
	body.velocity = Vector3.ZERO


func fly(dt: float):
	var x := int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A))
	var z := int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W))
	var y := int(Input.is_key_pressed(KEY_SPACE)) - int(Input.is_key_pressed(KEY_C))
	var speed := 30.0 if Input.is_key_pressed(KEY_SHIFT) else 8.0
	var dir := camera.global_basis * Vector3(x, 0, z) + Vector3.UP * y
	if dir.length() > 0.001:
		body.position += dir.normalized() * speed * dt
	var turn := Vector2(int(Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_LEFT)), int(Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_UP)))
	if turn != Vector2.ZERO:
		look(turn * dt * 900.0)


## Ladders: E mounts (plant.gd), W/S climb, Space lets go, she steps off by herself at the top and the bottom.
func mount(l: Dictionary, from_top: bool):
	ladder = l
	mantle_t = -1.0
	body.velocity = Vector3.ZERO
	body.rotation.y = float(l.yaw)
	var y := float(l.y1) - 0.7 if from_top else float(l.y0) + 0.02
	body.position = Vector3(float(l.x), y, float(l.z))


func let_go():
	var f := -body.global_basis.z
	ladder = null
	body.velocity = Vector3(-f.x, 0, -f.z) * 1.5


func step_off(p: Vector3, crouch: bool):
	ladder = null
	body.velocity = Vector3.ZERO
	body.position = p
	if crouch:
		set_crouch(true)
	last_floor = p


func climb(dt: float):
	var L: Dictionary = ladder
	var up := 0
	if not frozen:
		up = int(Input.is_key_pressed(KEY_W)) - int(Input.is_key_pressed(KEY_S))
		var turn := Vector2(int(Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_LEFT)), int(Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_UP)))
		if turn.y != 0.0:
			look(Vector2(0, turn.y) * dt * 900.0)
	var y0 := float(L.y0)
	var y1 := float(L.y1)
	var ymax := float(L.get("ymax", y1))
	var y := body.position.y + up * CLIMB * dt
	if up > 0 and y >= y1 - 0.25 and ymax >= y1:
		step_off(Vector3(float(L.top_out[0]), float(L.top_out[1]), float(L.top_out[2])), L.get("crouch_top", false))
		return
	if up < 0 and y <= y0 + 0.01:
		step_off(Vector3(float(L.bot_out[0]), float(L.bot_out[1]), float(L.bot_out[2])), L.get("crouch_bot", false))
		return
	body.position = Vector3(float(L.x), clampf(y, y0, ymax), float(L.z))
	body.velocity = Vector3.ZERO
	var low: bool = (L.get("crouch_top", false) and body.position.y > y1 - 1.4) or (L.get("crouch_bot", false) and body.position.y < y0 + 0.9)
	if low != crouching:
		crouching = low
		capsule.height = CROUCH_H if low else STAND_H
		shape.position.y = capsule.height * 0.5
	if up != 0:
		bob += dt * 3.0


func move(dt: float):
	if flying:
		fly(dt)
		return
	if ladder != null:
		climb(dt)
		eye_h = move_toward(eye_h, (CROUCH_H if crouching else STAND_H) - 0.1, dt * 4.0)
		camera.position.y = eye_h + sin(bob) * 0.02
		return
	if mantle_t >= 0.0:
		mantle_t += dt / 0.5
		var k := clampf(mantle_t, 0.0, 1.0)
		var up := ease(clampf(k / 0.6, 0.0, 1.0), 0.5)
		var fw := clampf((k - 0.45) / 0.55, 0.0, 1.0)
		body.position = Vector3(lerpf(mantle_from.x, mantle_to.x, fw), lerpf(mantle_from.y, mantle_to.y, up), lerpf(mantle_from.z, mantle_to.z, fw))
		body.velocity = Vector3.ZERO
		if k >= 1.0:
			mantle_t = -1.0
	else:
		var x := 0
		var z := 0
		if not frozen:
			var turn := Vector2(int(Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_LEFT)), int(Input.is_key_pressed(KEY_DOWN)) - int(Input.is_key_pressed(KEY_UP)))
			if turn != Vector2.ZERO:
				look(turn * dt * 900.0)
			set_crouch(Input.is_key_pressed(KEY_C))
			x = int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A))
			z = int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W))
		sprinting = Input.is_key_pressed(KEY_SHIFT) and not crouching and z < 0 and not frozen
		var speed := (CROUCH if crouching else (RUN if sprinting else WALK)) * speed_mul
		var v := body.basis * Vector3(x, 0, z).normalized() * speed
		var acc := 27.0 if body.is_on_floor() else 8.0
		body.velocity.x = move_toward(body.velocity.x, v.x, dt * acc)
		body.velocity.z = move_toward(body.velocity.z, v.z, dt * acc)
		body.velocity.y -= dt * GRAVITY
		var forward := Vector3(body.velocity.x, 0, body.velocity.z) * dt
		if body.is_on_floor() and forward.length_squared() > 0.000001 and body.test_move(body.global_transform, forward):
			var probe := forward.normalized() * maxf(forward.length(), 0.2)    # look a step ahead, not one frame
			for lift_h: float in [0.16, 0.3, 0.45]:
				var lift := Vector3.UP * lift_h
				if not body.test_move(body.global_transform, lift) and not body.test_move(body.global_transform.translated(lift), probe):
					body.position += lift
					break
		body.move_and_slide()
		if body.is_on_floor():
			last_floor = body.position
	eye_h = move_toward(eye_h, (CROUCH_H if crouching else STAND_H) - 0.1, dt * 4.0)
	var hs := Vector2(body.velocity.x, body.velocity.z).length()
	if body.is_on_floor() and hs > 0.5:
		bob += dt * hs * 2.2
	camera.position.y = eye_h + sin(bob) * 0.03 * minf(1.0, hs / 4.0)
	camera.fov = lerpf(camera.fov, fov_base + 6.0 if sprinting and hs > 4.0 else fov_base, dt * 6.0)
