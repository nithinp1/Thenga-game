## Send real Godot input events at a fixed frame rate. This same route can be
## recorded with Godot's Movie Maker. It never controls the desktop mouse.
extends SceneTree

var game
var p
var hz := 30.0
var frames := 0
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Frame %d • "%frames+note)

func send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	send(event)

func tap(code: Key) -> void:
	key(code,true)
	key(code,false)

func click(which:=MOUSE_BUTTON_LEFT, where:=Vector2.ZERO) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = which
		event.position = where
		event.pressed = down
		send(event)

func point_at(yaw: float, pitch: float) -> void:
	var event := InputEventMouseMotion.new()
	event.screen_relative = Vector2(p.yaw-yaw,p.pitch-pitch)/p.sensitivity
	event.relative = event.screen_relative
	send(event)

func frame() -> void:
	game._process(1.0/hz)
	frames += 1
	await process_frame

func wait_for(seconds: float) -> void:
	for i in roundi(seconds*hz):
		await frame()

func pan(yaw: float, pitch: float, seconds: float) -> void:
	var initial := Vector2(p.yaw,p.pitch)
	var count := roundi(seconds*hz)
	for j in count:
		var t := smoothstep(0,count,j+1)
		var next := initial.lerp(Vector2(yaw,pitch),t)
		point_at(next.x,next.y)
		await frame()

func circle_to(theta: float) -> void:
	var diff := wrapf(theta-p.angle,-PI,PI)
	var side := KEY_D if diff>0 else KEY_A
	key(side,true)
	await wait_for(absf(diff)/p.TURN_SPEED)
	key(side,false)
	await wait_for(0.28)
	check(absf(wrapf(p.angle-theta,-PI,PI))<0.08,"Circle to a stem")

func trim(index: int) -> void:
	var v: Vector3 = p.to_local(game.palm.spot(index))-p.eyes.position
	var yaw := atan2(-v.x,-v.z)
	var pitch := atan2(v.y,Vector2(v.x,v.z).length())
	await pan(yaw,pitch,0.47)
	await wait_for(0.29)
	check(p.aimed_stem()==index,"Reticle over band")
	click()
	await wait_for(0.59)
	check(game.palm.cut[index],"Single click sliced frond")

func pick(index: int) -> void:
	var fruit: MeshInstance3D = game.palm.nuts[index]
	if p.pitch<0.1:
		await pan(0.0,0.9,0.86)
		await wait_for(0.12)
	var v: Vector3 = p.to_local(fruit.global_position)-p.eyes.position
	var yaw := atan2(-v.x,-v.z)
	var pitch := atan2(v.y,Vector2(v.x,v.z).length())
	await pan(yaw,pitch,0.45)
	await wait_for(0.21)
	check(p.aimed_nut()==index,"Target coconut %d"%index)
	click()
	await wait_for(1.53)
	check(p.held==fruit,"Cut and catch fruit %d"%index)

func button(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	send(event)

## Test-only player. Compensate for gravity by adjusting the mouse.
func aim_throw(point: Vector3) -> void:
	var start := Vector2(p.yaw,p.pitch)
	var count := roundi(1.06*hz)
	button(true)
	for i in count:
		var offset: Vector3 = point-p.eyes.global_position
		var duration: float = offset.length()/p.FULL_SPEED
		for j in 5:
			duration = ((offset+Vector3.UP*4.905*duration*duration).length()-0.44)/p.FULL_SPEED
		var v: Vector3 = p.basis.inverse()*(offset+Vector3.UP*4.905*duration*duration)
		var yaw := atan2(-v.x,-v.z)
		var pitch := atan2(v.y,Vector2(v.x,v.z).length())
		var t := smoothstep(0,count*0.75,i+1)
		point_at(lerp_angle(start.x,yaw,t),lerpf(start.y,pitch,t))
		await frame()
	button(false)
	await wait_for(0.82)
	check(not p.held,"Throw releases on mouse up")

func hit_customer(times: int) -> void:
	var customer = game.harvest.uncle
	var end := frames+roundi(hz*7.0)
	while customer.rest<1.47 and frames<end:
		await frame()
	await aim_throw(customer.head.global_position)
	check(customer.hits==times,"Direct hit %d"%times)

func _run() -> void:
	if not OS.get_cmdline_user_args().has("--playtest"):
		push_error("Run with -- --playtest")
		quit(1)
		return
	var record := OS.get_cmdline_user_args().has("--demo")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--hz="):
			hz = float(argument.trim_prefix("--hz="))
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	p = game.player
	await process_frame
	if not record:
		tap(KEY_C)
		check(p.manual,"C enables manual")
		tap(KEY_E)
		await wait_for(1.5)
		click()
		await wait_for(0.41)
		click(MOUSE_BUTTON_RIGHT)
		await wait_for(0.41)
		check(absf(p.height-0.94)<0.01,"Two mouse buttons advance two steps")
		tap(KEY_ESCAPE)
		var h: float = p.height
		await wait_for(0.15)
		check(game.menu and is_equal_approx(h,p.height),"Escape pauses the climb")
		tap(KEY_ESCAPE)
		check(not game.menu,"Resume")
		key(KEY_S,true)
		await wait_for(1.7)
		key(KEY_S,false)
		check(p.phase==p.Phase.YARD,"Manual dismount without trimming")
		tap(KEY_C)
		check(not p.manual,"C restores smooth")
	await wait_for(1.74)
	key(KEY_W,true)
	await wait_for(2.29)
	check(p.height>1.45,"W starts and climbs")
	await pan(0.0,0.69,0.71)
	await wait_for(0.63)
	key(KEY_W,false)
	check(p.phase==p.Phase.SLIP,"Bee hazard")
	key(KEY_SPACE,true)
	await wait_for(0.4)
	check(p.braced and p.caught==1,"Space catches and braces")
	key(KEY_SPACE,false)
	await circle_to(1.08)
	key(KEY_W,true)
	await pan(-0.06,0.13,0.66)
	await wait_for(0.66)
	await pan(0,0.39,0.59)
	await wait_for(1.33)
	key(KEY_W,false)
	check(p.at_crown(),"At the work area")
	await trim(0)
	await wait_for(0.22)
	await circle_to(-0.77)
	await pick(0)
	tap(KEY_Q)
	await wait_for(0.79)
	await aim_throw(game.yard.basket_position+Vector3.UP*0.37)
	check(game.harvest.baskets==1,"Basket bonus")
	await wait_for(0.68)
	await pick(1)
	await aim_throw(game.yard.mirrors[0].global_position)
	check(game.harvest.mirrors_broken==1,"Mirror broken")
	await wait_for(1.63)
	await pick(2)
	await hit_customer(1)
	await wait_for(1.5)
	await pick(8)
	await hit_customer(2)
	await wait_for(1.04)
	key(KEY_SPACE,true)
	await wait_for(1.34)
	key(KEY_SPACE,false)
	check(p.at_crown() and p.caught==1,"Block the chappal")
	await wait_for(0.42)
	await pan(0.0,0.85,0.8)
	await circle_to(-1.83)
	await pick(7)
	await pan(2.68,-0.98,0.56)
	click()
	await wait_for(1.56)
	check(p.delivered==5,"All five coconuts landed")
	await pan(0.0,-1.07,0.92)
	await wait_for(0.36)
	key(KEY_S,true)
	await wait_for(1.41)
	await pan(0,-0.068,1.08)
	await wait_for(1.86)
	key(KEY_S,false)
	check(p.phase==p.Phase.DONE,"Completed job by keyboard and mouse")
	await wait_for(2.92)
	if not record:
		tap(KEY_R)
		await process_frame
		await process_frame
		game = current_scene
		check(game and game.palm.remaining()==3 and game.player.height==0,"R restarts")
		check(game and game.player.delivered==0 and not game.harvest.uncle.hot,"Fresh harvest and different customer")
	print("THENGA input   %d frames   %d checks    %d failed"%[frames,checks,failures])
	if is_instance_valid(game):
		game.queue_free()
	await process_frame
	quit(1 if failures else 0)
