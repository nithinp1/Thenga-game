## Connect player decisions, the palm, sound and feedback.
extends Node3D

const Route = preload("res://scripts/route.gd")
const Palm = preload("res://scripts/palm.gd")

@onready var player = $Climber
@onready var palm = $Palm
@onready var hud = $Interface/HUD
@onready var sound = $Sound
@onready var harvest = $Harvest
@onready var yard = $Yard

var menu := false
var job_time := 0.0
var last_cut_time := -5.0
var automated := false
var room
var crew
var panel
var reloading := false
var bill_wait := 0.0
var palms: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	$Yard.process_mode = Node.PROCESS_MODE_PAUSABLE
	$Palm.process_mode = Node.PROCESS_MODE_PAUSABLE
	$Sound.process_mode = Node.PROCESS_MODE_PAUSABLE
	$Harvest.process_mode = Node.PROCESS_MODE_PAUSABLE
	_plant_palms()
	player.effect.connect(sound.play)
	player.trimmed.connect(_cut)
	player.finished.connect(_finish)
	hud.setup(self)
	automated = DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().has("--playtest")
	_load_settings()
	room = get_node_or_null("/root/CrewRoom")
	if not room:
		room = preload("res://crew/room.gd").new()
		add_child(room)
	room.start_job.connect(_load_shift)
	room.ended.connect(_left_room)
	if room.in_game:
		crew = preload("res://crew/shift.gd").new()
		add_child(crew)
		crew.setup(self,room)
	panel = preload("res://crew/panel.gd").new()
	$Interface.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.setup(self)
	if not automated:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if room.lobby_visible: panel.open_lobby()
	panel.update_cursor()
	if crew: room.yard_ready(crew.epoch)
	if automated:
		set_process(false)

func _plant_palms() -> void:
	palms.append(palm)
	# Copy before adding any tree-specific wildlife.
	for i in range(1,yard.level.roots.size()):
		var extra := Palm.new()
		extra.name = "Palm"+Route.LETTERS[i]
		extra.process_mode = Node.PROCESS_MODE_PAUSABLE
		extra.prototype = palm
		add_child(extra)
		palms.append(extra)
	for i in palms.size():
		palms[i].prepare(yard.level,i,yard.level_id==Route.Stop.MONSOON)
	harvest.set_palms(palms)

func choose_level(id: int) -> void:
	if crew or reloading: return
	get_tree().set_meta("guest",Route.index(id))
	_load_shift()

func _load_shift() -> void:
	if reloading: return
	reloading = true
	_save_settings()
	get_tree().paused = false
	get_tree().call_deferred("reload_current_scene")

func _left_room(_reason: String) -> void:
	if crew:
		get_tree().set_meta("guest",0)
		_load_shift()

func _process(delta: float) -> void:
	if reloading: return
	if crew:
		var blocked: bool = panel.blocked() or crew.done
		var v := 0.0
		var side := 0.0
		if not blocked:
			v = float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S))
			side = float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
		# Right mouse raises empty hands in the yard. Space still braces a
		# climber, including in manual mode where the mouse alternates hands.
		var grip := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) if player.phase==player.Phase.YARD else Input.is_physical_key_pressed(KEY_SPACE)
		crew.advance(minf(delta,0.065),v,side,not blocked and grip,
			not blocked and Input.is_physical_key_pressed(KEY_SHIFT),
			not blocked and Input.is_physical_key_pressed(KEY_E))
		return
	if menu or room.lobby_visible:
		return
	var vertical := float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S))
	var around := float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
	player.sprint = Input.is_physical_key_pressed(KEY_SHIFT)
	advance(minf(delta,0.065),vertical,around,Input.is_physical_key_pressed(KEY_SPACE))

func advance(dt: float, vertical: float, around: float, grip: bool) -> void:
	if menu:
		return
	if not player.yard_started and (vertical!=0 or around!=0): player.enter_yard()
	if player.yard_started and player.phase!=player.Phase.DONE: job_time += dt
	player.tick(dt,vertical,around,grip)
	for tree in palms:
		tree.update_wind(dt,tree==player.palm and player.phase==player.Phase.CLIMB and player.braced)
	if panel and not automated: panel.update_cursor()
	harvest.tick(dt)
	if can_settle():
		bill_wait += dt
		if not harvest.ground_fruit.nearest() or bill_wait>=harvest.ground_fruit.SWEEP_SECONDS:
			_settle()
	else:
		bill_wait = 0.0
	sound.update_hazards(player)
	hud.queue_redraw()

# A solo player can bank fruit after descending. Enter always lets a
# finished climber take the receipt without waiting for the extra time.
func can_settle() -> bool:
	return not crew and player.phase==player.Phase.YARD and harvest.filled() \
		and not player.held and not player.airborne() and harvest.flying.is_empty()

func _settle() -> void:
	if not can_settle(): return
	player.yard_started = false
	player.yaw = 0
	player.pitch = 0.35
	player._change(player.Phase.DONE)
	player._pose(0)
	player.finished.emit()

func _cut(index: int, slot:=1) -> void:
	var cutter = crew.workers.get(slot,player) if crew else player
	var spot: Vector3 = cutter.palm.spot(index)
	var leaf: RigidBody3D = cutter.palm.sever(index,cutter.angle)
	if leaf == null:
		return
	last_cut_time = player.time
	leaf.contact_monitor = true
	leaf.max_contacts_reported = 2
	leaf.body_entered.connect(func(_body): sound.play("rustle"),CONNECT_ONE_SHOT)
	_chips(spot)
	if crew: crew.trimmed(slot,index,cutter.palm.number)
	else: player.say("Clean cut   +₹20",0.92)

func _chips(spot: Vector3, colour:=Color("ffda79")) -> void:
	var dust := CPUParticles3D.new()
	dust.amount = 19
	dust.one_shot = true
	dust.lifetime = 0.64
	dust.explosiveness = 1.0
	dust.direction = Vector3.UP
	dust.spread = 91
	dust.initial_velocity_min = 0.7
	dust.initial_velocity_max = 2.3
	dust.gravity = Vector3(0,-7.7,0)
	dust.angular_velocity_min = -350
	dust.angular_velocity_max = 350
	var flake := BoxMesh.new()
	flake.size = Vector3(0.012,0.037,0.008)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	flake.material = mat
	dust.mesh = flake
	add_child(dust)
	dust.global_position = spot
	dust.finished.connect(dust.queue_free)
	dust.emitting = true

func _finish() -> void:
	if crew and crew.defeat:
		sound.play("thud")
		sound.meme("violin")
	else: sound.play("win")
	if crew and panel: panel.clear_panels()
	if not automated:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and not automated:
		if crew and panel:
			if not crew.done: panel.open_menu()
		elif player.phase!=player.Phase.DONE and room and not room.lobby_visible:
			set_menu(true)

func set_menu(enabled: bool) -> void:
	menu = enabled
	if menu:
		player.charging = false
		player.charge = 0.0
	get_tree().paused = enabled
	if not automated:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if enabled or player.phase==player.Phase.DONE else Input.MOUSE_MODE_CAPTURED
	if not enabled:
		_save_settings()
	hud.queue_redraw()

func action(key: String) -> void:
	match key:
		"crew": panel.open_lobby()
		"mount": player.enter_yard()
		"pause": set_menu(true)
		"resume": set_menu(false)
		"mode":
			player.change_mode()
			_save_settings()
		"sound": sound.toggle()
		"memes":
			sound.toggle_memes()
			_save_settings()
		"motion": player.camera_motion = 1.0-player.camera_motion
		"slower": player.sensitivity = maxf(0.0007,player.sensitivity-0.0004)
		"faster": player.sensitivity = minf(0.0055,player.sensitivity+0.0004)
		"previous_level": choose_level(yard.level_id-1)
		"next_level": choose_level(yard.level_id+1)
		"restart":
			choose_level(yard.level_id+1 if player.phase==player.Phase.DONE else yard.level_id)
		"quit":
			_save_settings()
			get_tree().paused = false
			get_tree().quit()
		"fullscreen":
			if not automated:
				var full := DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	hud.queue_redraw()

func _crew_input(event: InputEvent) -> void:
	if crew.done:
		if room.hosting and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_R,KEY_ENTER]:
			room.begin(crew.defeat)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_C: action("mode")
			KEY_F11: action("fullscreen")
			KEY_E: crew.action("use")
			KEY_SPACE:
				if player.phase==player.Phase.YARD: crew.action("jump")
			KEY_Q: crew.action("warn")
			KEY_F: crew.action("focus")
			KEY_1,KEY_2,KEY_3,KEY_4: crew.action("call"+str(event.physical_keycode-KEY_1))
	if event is InputEventMouseMotion:
		crew.look(event.screen_relative)
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT: crew.action("left" if event.pressed else "release")
		if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:
			if player.phase!=player.Phase.YARD or player.held: crew.action("right")

func _input(event: InputEvent) -> void:
	if not is_node_ready() or reloading: return
	if panel and panel.handle(event): return
	if crew:
		_crew_input(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: set_menu(not menu)
			KEY_LEFT, KEY_RIGHT:
				if not menu and player.phase==player.Phase.YARD and not player.yard_started:
					choose_level(yard.level_id+(-1 if event.physical_keycode==KEY_LEFT else 1))
			KEY_C: action("mode")
			KEY_F11: action("fullscreen")
			KEY_F:
				if not menu: player.centre_view()
			KEY_Q:
				if not menu: harvest.warn()
			KEY_R:
				if menu or player.phase==player.Phase.DONE: action("restart")
			KEY_E, KEY_ENTER:
				if menu: action("resume")
				elif player.phase==player.Phase.DONE: action("restart")
				elif event.physical_keycode==KEY_ENTER and can_settle(): _settle()
				elif not player.yard_started: player.enter_yard()
				elif event.physical_keycode==KEY_E: player.start()
			KEY_SPACE:
				if not menu and player.phase==player.Phase.YARD:
					if not player.yard_started: player.enter_yard()
					player.jump()
	if menu or player.phase==player.Phase.DONE: return
	if player.phase==player.Phase.YARD and not player.yard_started: return
	if event is InputEventMouseMotion:
		player.look(event.screen_relative)
	if event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		player.release_throw()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_LEFT: player.click(0)
		if event.button_index==MOUSE_BUTTON_RIGHT: player.click(1)

func _load_settings() -> void:
	var data := ConfigFile.new()
	if automated or data.load("user://preferences.cfg")!=OK:
		return
	player.manual = data.get_value("controls","manual",false)
	player.sensitivity = clampf(data.get_value("controls","sensitivity",0.0023),0.0007,0.0055)
	player.camera_motion = data.get_value("controls","motion",1.0)
	sound.memes = data.get_value("audio","memes",true)
	sound.muted = data.get_value("audio","muted",false)
	sound.voices = data.get_value("audio","voices",true)
	AudioServer.set_bus_mute(0,sound.muted)

func _save_settings() -> void:
	if automated:
		return
	var data := ConfigFile.new()
	data.set_value("controls","manual",player.manual)
	data.set_value("controls","sensitivity",player.sensitivity)
	data.set_value("controls","motion",player.camera_motion)
	data.set_value("audio","memes",sound.memes)
	data.set_value("audio","muted",sound.muted)
	data.set_value("audio","voices",sound.voices)
	data.save("user://preferences.cfg")
