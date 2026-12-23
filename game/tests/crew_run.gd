## Drive distinct game processes through the actual loopback transport.
extends SceneTree
var room
var game
var p
var team
var role := 1
var port := 36436
var failures := 0
var checks := 0
var pictures := false
var since := 0
var quick := false
var rejoin := false
var expected := 2
var cutter := 1
var runner := 2
var start_msec := 0
var stopped := false
var previous := 0
var held_keys := {}

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, words: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Seat %d • %s"%[role,words])

func frame() -> void:
	await process_frame
	if not is_instance_valid(current_scene) or not current_scene.is_node_ready(): return
	game = current_scene
	p = game.player
	team = game.crew
	# A rendered test window can lose focus when another client opens.
	# Godot then releases synthetic keys. Restore the driver's held buttons.
	for code in held_keys.keys():
		if not Input.is_physical_key_pressed(code): key(code,true)
	var now := Time.get_ticks_usec()
	var dt := clampf((now-previous)/1000000.0,0.001,0.065)
	previous = now
	game._process(dt)

func wait_for(seconds: float) -> void:
	var until := Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<until: await frame()

func snap(tag: String) -> void:
	if not pictures: return
	await frame()
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://../playtests/")
	DirAccess.make_dir_recursive_absolute(path)
	root.get_texture().get_image().save_png(path+"coop-%d-%s.png"%[role,tag])

func send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func key(code: Key, down: bool) -> void:
	if down: held_keys[code] = true
	else: held_keys.erase(code)
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	send(event)

func tap(code: Key) -> void:
	key(code,true)
	key(code,false)

func _run() -> void:
	if not OS.get_cmdline_user_args().has("--playtest"):
		quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seat="): role = int(arg.trim_prefix("--seat="))
		if arg.begins_with("--port="): port = int(arg.trim_prefix("--port="))
		if arg.begins_with("--size="): expected = int(arg.trim_prefix("--size="))
		if arg=="--quick": quick = true
		if arg=="--rejoin": rejoin = true
		if arg=="--guest-climbs":
			cutter = 2
			runner = 1
	Engine.max_fps = 75
	pictures = DisplayServer.get_name()!="headless"
	since = Time.get_ticks_msec()
	room = root.get_node_or_null("CrewRoom")
	if not room:
		room = load("res://crew/room.gd").new()
		room.name = "CrewRoom"
		root.add_child(room)
	room.loopback = true
	room.port = port
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	await frame()
	tap(KEY_M)
	await wait_for(0.07)
	await snap("setup")
	var names := ["Achu","Maya","Manu","Vinu"]
	game.panel.name_field.text = names[role-1]
	if role==1:
		_press("host")
		check(room.hosting,"Host button")
		room.pin = "5823"
	else:
		game.panel.address.text = "127.0.0.1:"+str(port)+"#5823"
		_press("join")
		check(room.connecting or room.connected,"Join button")
	var end := Time.get_ticks_msec()+10000
	while room.players.size()<expected and Time.get_ticks_msec()<end:
		await frame()
	check(room.players.size()==expected,"Players present "+room.status)
	if not room.connected:
		_finish()
		return
	if role!=1: _press("ready")
	await wait_for(0.55)
	await snap("lobby")
	if role==1: _press("start")
	end = Time.get_ticks_msec()+8000
	while (not is_instance_valid(team) or not team.has_world) and Time.get_ticks_msec()<end: await frame()
	if not is_instance_valid(team):
		check(false,"Enter crew shift")
		_finish()
		return
	check(team.has_world and team.workers.size()==expected,"One crew")
	await wait_for(0.20)
	await snap("yard")
	start_msec = Time.get_ticks_msec()
	await _sound_check()
	if quick: await _smoke()
	elif rejoin: await _rejoin()
	else: await _play()
	_finish()

# Place two workers beside each other for a slip and a staged yard drop.
# Every rescue, pickup, disconnect and payment then goes through normal input.
func _rejoin() -> void:
	var seat: int = room.local_id
	var at := Vector3(-3.15,0,4.76)
	if room.hosting:
		await wait_for(0.52)
		for slot in [1,2]:
			var actor = team.workers[slot]
			actor.height = 4.14
			actor.angle = 0.36+slot*0.75
			actor.reached_top = false
			actor.hand_goal = actor.height
			actor.phase = p.Phase.CLIMB
			actor._pose(0.12)
		var slipping = team.workers[2]
		slipping._slip()
		await wait_for(0.29)
		key(KEY_SPACE,true)
		await wait_for(0.62)
		key(KEY_SPACE,false)
		slipping.phase = p.Phase.YARD
		slipping.height = 0
		slipping.ground = at+Vector3.RIGHT*0.75
		slipping._pose(0)
		var nut = game.palm.detach(5,game.harvest)
		game.harvest._launch(nut,at+Vector3.UP*1.4,Vector3.DOWN,1)
	var end := Time.get_ticks_msec()+6500
	while p.delivered<1 and Time.get_ticks_msec()<end: await frame()
	check(team.stats[1].saves==1 and team.workers[2].falls==0,"Rescue reaches everyone")
	await wait_for(0.69)
	if seat==2:
		check(team.loose_near(p)!=null,"Good landing is collectible on a guest")
		view(PI/2,-1.1)
		await wait_for(0.24)
		await snap("pickup")
		tap(KEY_E)
		await wait_for(0.54)
		check(p.collected(),"Guest picked up the loose nut")
		await snap("collected")
		tap(KEY_ESCAPE)
		await wait_for(0.08)
		_press("confirm")
		await wait_for(0.08)
		_press("leave")
		await wait_for(0.85)
		check(not room.connected and game.crew==null,"Return to offline play")
		tap(KEY_M)
		await wait_for(0.22)
		game.panel.name_field.text = "Ravi"
		game.panel.address.text = "127.0.0.1:"+str(port)+"#5823"
		_press("join")
		end = Time.get_ticks_msec()+7000
		while (not is_instance_valid(team) or not team.has_world) and Time.get_ticks_msec()<end: await frame()
		check(is_instance_valid(team) and team.has_world,"Re-enter live job")
		if not is_instance_valid(team): return
		check(p.delivered==1 and team.stats[1].saves==1 and not p.held,"Rebuilt the yard with no stale ownership")
		var fruit = team.loose_near()
		check(fruit!=null,"The old carry is on the ground")
		if fruit:
			var target: Vector3 = fruit.global_position
			await walk_to(Vector3(target.x,0,target.z))
			tap(KEY_E)
			await wait_for(0.39)
			check(p.collected(),"Recovered the disconnected player's fruit")
			var dest: Vector3 = game.yard.basket_position
			await walk_to(dest+Vector3(-0.95,0,0.18))
			tap(KEY_E)
	else:
		end = Time.get_ticks_msec()+7000
		while room.players.size()==expected and Time.get_ticks_msec()<end: await frame()
		check(room.players.size()==expected-1,"Only the guest disconnected")
		while room.players.size()<expected and Time.get_ticks_msec()<end: await frame()
		check(room.label(2)=="Ravi" and team.workers.has(2),"Replacement in the same room")
	end = Time.get_ticks_msec()+12000
	while game.harvest.baskets<1 and Time.get_ticks_msec()<end: await frame()
	check(p.delivered==1 and game.harvest.pay()==80 and game.harvest.baskets==1,"Recovered fruit paid once")
	await wait_for(1.0 if room.hosting else 0.45)

func _smoke() -> void:
	tap(KEY_1)
	key(KEY_W,true)
	await wait_for(0.68)
	key(KEY_W,false)
	await wait_for(0.17)
	check(p.ground.length()<4.0,"Walk in the yard")
	for actor in team.workers.values():
		check(actor.ground.length()<4.1,"See moving mate "+str(actor.slot))
	await snap("walk")
	await wait_for(0.42 if role!=1 else 1.0)

func _press(label: String) -> void:
	for rect in game.panel.actions:
		if game.panel.actions[rect]==label:
			var event := InputEventMouseButton.new()
			event.pressed = true
			event.position = rect.get_center()
			event.button_index = MOUSE_BUTTON_LEFT
			root.push_input(event,true)
			event.pressed = false
			root.push_input(event,true)
			return
	# The headless display driver never draws buttons.
	if not pictures: game.panel._action(label)
	else: check(false,"Button absent: "+label)

func _sound_check() -> void:
	check(not room.talk_enabled and team.voice.mic==null,"Microphone opt-in")
	var tone := PackedVector2Array()
	tone.resize(960)
	for i in 960:
		var sample := 0.136*sin(TAU*440*i/48000.0)
		tone[i] = Vector2(sample,sample)
	var packet: PackedByteArray = team.voice.encode(tone)
	for i in 13:
		team.voice._send(packet)
		await wait_for(0.021)
	await wait_for(0.10)
	check(team.voice.received_frames>=2 and team.voice.played_frames>=2,"Voice reaches other clients")
	check(team.voice.peak>0.10,"Voice samples audible")
	check(team.voice.mic==null,"No microphone used")

func button(which: MouseButton, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = which
	ev.pressed = down
	send(ev)

func click(which:=MOUSE_BUTTON_LEFT) -> void:
	button(which,true)
	button(which,false)

func view(yaw: float, pitch: float) -> void:
	var ev := InputEventMouseMotion.new()
	ev.screen_relative = Vector2(wrapf(p.yaw-yaw,-PI,PI),p.pitch-pitch)/p.sensitivity
	ev.relative = ev.screen_relative
	send(ev)

func face(point: Vector3) -> void:
	var dir: Vector3 = point-p.eyes.global_position
	if p.phase!=p.Phase.YARD: dir = p.global_basis.inverse()*dir
	view(atan2(-dir.x,-dir.z),atan2(dir.y,Vector2(dir.x,dir.z).length()))

func walk_to(point: Vector3) -> void:
	var end := Time.get_ticks_msec()+4300
	key(KEY_W,true)
	while p.ground.distance_to(point)>0.42 and Time.get_ticks_msec()<end:
		var dir: Vector3 = point-p.ground
		view(atan2(-dir.x,-dir.z),-0.13)
		await frame()
	key(KEY_W,false)
	await wait_for(0.33)
	check(p.ground.distance_to(point)<0.71,"Reached yard destination "+str(p.ground))

func circle(theta: float) -> void:
	var diff := wrapf(theta-p.angle,-PI,PI)
	var side := KEY_D if diff>0 else KEY_A
	key(side,true)
	await wait_for(absf(diff)/p.TURN_SPEED)
	key(side,false)
	await wait_for(0.39)

func _play() -> void:
	tap(KEY_T)
	await frame()
	check(game.panel.typing,"Text chat opens")
	var before: Vector3 = p.ground
	key(KEY_W,true)
	await wait_for(0.22)
	key(KEY_W,false)
	check(p.ground.distance_to(before)<0.04,"Typing never walks")
	game.panel.chat_box.text = "Let's harvest!"
	tap(KEY_ENTER)
	await wait_for(0.16)
	if game.panel.typing: game.panel._send_chat(game.panel.chat_box.text)
	check(not game.panel.typing,"Return to play")
	tap(KEY_ESCAPE)
	await wait_for(0.27)
	check(game.panel.page=="crew" and not paused,"Live menu")
	await snap("menu")
	tap(KEY_ESCAPE)
	await wait_for(0.18)
	if room.local_id==cutter: await _climb()
	elif room.local_id==runner: await _receive()
	else: await _observe()
	var timeout := Time.get_ticks_msec()+13000
	while not team.done and Time.get_ticks_msec()<timeout: await frame()
	check(team.done,"Crew returns to the ground")
	await wait_for(0.38)
	await snap("bill")
	print("Seat ",role," delivery ",p.delivered," / relay ",game.harvest.relays," / basket ",game.harvest.baskets," / pay ",game.harvest.pay())
	check(p.delivered==6 and game.harvest.relays==6,"One payment per pass")
	check(game.harvest.pay()==740 and game.harvest.baskets==6,"Matching itemised bill")
	check(team.stats[cutter].cuts==6 and team.stats[runner].catches==6,"Individual contributions")
	await wait_for(1.56 if role==1 else 0.52)
	if role==1 and team.done: tap(KEY_R)
	timeout = Time.get_ticks_msec()+7500
	while (room.epoch!=2 or not is_instance_valid(team) or team.epoch!=2 or not team.has_world) and Time.get_ticks_msec()<timeout: await frame()
	await wait_for(0.65)
	check(room.epoch==2 and game.yard.evening and p.delivered==0,"Same crew, fresh evening job")
	await snap("evening")
	await wait_for(0.62 if role==1 else 0.18)

func _climb() -> void:
	await walk_to(Vector3(0,0,1.43))
	tap(KEY_E)
	await wait_for(1.51)
	check(p.phase==p.Phase.CLIMB,"Mount from ground")
	await circle(1.13)
	if cutter==2:
		tap(KEY_C)
		await wait_for(0.17)
		var timeout := Time.get_ticks_msec()+11000
		while not p.at_crown() and Time.get_ticks_msec()<timeout:
			click(MOUSE_BUTTON_LEFT if p.next_hand==0 else MOUSE_BUTTON_RIGHT)
			await wait_for(0.34)
	else:
		key(KEY_W,true)
		await wait_for(4.55)
		key(KEY_W,false)
	check(p.at_crown(),"Arrived at the crown")
	if not p.at_crown(): return
	tap(KEY_F)
	await wait_for(0.28)
	face(game.palm.spot(0))
	await wait_for(0.18)
	click()
	await wait_for(0.93)
	check(game.palm.cut[0],"Crew trim")
	for index in [0,1,2,3,4,5]:
		tap(KEY_F)
		await circle(game.palm.NUT_ANGLES[index]+0.15)
		face(game.palm.nuts[index].global_position)
		await wait_for(0.25)
		if index==0: await snap("target")
		check(p.aimed_nut()==index,"Aim nut %d"%index)
		click()
		await wait_for(1.53)
		check(p.held==game.palm.nuts[index],"Hold nut %d"%index)
		if not p.held: return
		await circle(-0.63)
		tap(KEY_F)
		await wait_for(0.24)
		if index==0:
			tap(KEY_2)
			await snap("held")
		button(MOUSE_BUTTON_LEFT,true)
		var end := Time.get_ticks_msec()+1010
		while Time.get_ticks_msec()<end:
			face(team.workers[runner].eyes.global_position+Vector3.UP*0.50)
			await frame()
		button(MOUSE_BUTTON_LEFT,false)
		await wait_for(1.83)
		print("Pass ",index+1," ",game.harvest.last_result," / brace ",team.workers[runner].braced," at ",team.workers[runner].ground," / origin ",p.eyes.global_position)
		check(p.delivered==index+1,"Banked %d"%index)
	await circle(-1.24)
	key(KEY_S,true)
	await wait_for(4.18)
	key(KEY_S,false)

func _receive() -> void:
	await walk_to(Vector3(-0.66,0,2.84))
	check(p.at_basket(),"Beside basket")
	tap(KEY_1)
	key(KEY_SPACE,true)
	var previous_count := 0
	var deadline := Time.get_ticks_msec()+73000
	var saw_mate := false
	var previous_landing := 0
	while p.delivered<6 and Time.get_ticks_msec()<deadline:
		if p.delivered!=previous_landing:
			previous_landing = p.delivered
			print("Received ",previous_landing," ",game.harvest.last_result," / space ",Input.is_physical_key_pressed(KEY_SPACE)," / braced ",p.braced)
		var mate = team.workers.get(cutter)
		if mate and not p.held:
			face(mate.eyes.global_position)
			if mate.at_crown() and not saw_mate:
				saw_mate = true
				await snap("mate")
		if p.held:
			if previous_count==0:
				tap(KEY_F)
				await wait_for(0.31)
				await snap("catch")
			await wait_for(0.28)
			tap(KEY_E)
			previous_count += 1
			await wait_for(0.14)
		await frame()
	key(KEY_SPACE,false)
	check(previous_count==6,"Caught six passes: "+str(previous_count))

func _observe() -> void:
	var deadline := Time.get_ticks_msec()+73000
	while p.delivered<6 and Time.get_ticks_msec()<deadline:
		if team.workers.has(cutter):
			face(team.workers[cutter].eyes.global_position)
		await frame()

func _finish() -> void:
	print("THENGA network seat %d   %d checks   %d failed"%[role,checks,failures])
	if is_instance_valid(game): game.reloading = true
	room.leave()
	if is_instance_valid(game): game.queue_free()
	await create_timer(0.22).timeout
	quit(1 if failures else 0)
