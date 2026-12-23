## Deterministic integration tests. Use -- --playtest to bypass mouse capture
## and user preferences. With a display, also write real viewport captures.
extends SceneTree

var game
var p
var palm
var step := 1.0/60.0
var failures := 0
var passes := 0
var visual := false
var path := ""

func _initialize() -> void:
	visual = DisplayServer.get_name()!="headless"
	path = ProjectSettings.globalize_path("res://../playtests/")
	if visual: DirAccess.make_dir_recursive_absolute(path)
	call_deferred("_run")

func verify(ok: bool, note: String) -> void:
	if ok:
		passes += 1
	else:
		failures += 1
		push_error("FAILED  " + note)

func advance(seconds: float, up:=0.0, turn:=0.0, hold:=false) -> void:
	for i in roundi(seconds/step):
		game.advance(step,up,turn,hold)

func capture(file: String) -> void:
	if not visual or file=="":
		return
	game.hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	verify(img.save_png(path+file+".png")==OK,"Save "+file)

func _fresh() -> void:
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	p = game.player
	palm = game.palm
	await process_frame

func _run() -> void:
	await _fresh()
	advance(0.3)
	await capture("01-yard")
	game.set_menu(true)
	advance(1.0,1)
	verify(p.phase==p.Phase.YARD,"Pause freezes game")
	await capture("02-menu")
	game.set_menu(false)
	advance(2.0,1)
	verify(p.phase==p.Phase.CLIMB and p.height>0.5,"Climb from yard")
	await capture("03-climb")
	advance(0.86,1)
	verify(p.near_hive(),"Hive warning")
	p.pitch=0.62
	advance(0.02)
	await capture("04-hive")
	advance(0.9,1)
	verify(p.phase==p.Phase.SLIP,"Hit bees")
	await capture("05-slip")
	advance(0.14,0,0,true)
	verify(p.phase==p.Phase.CLIMB and p.caught==1,"Grip before deadline")
	var held: float = p.height
	advance(0.3,1,0,true)
	verify(is_equal_approx(held,p.height),"Bracing locks vertical position")
	advance(0.45,0,1)
	advance(4.0,1)
	verify(p.at_crown(),"Dodge and reach crown")
	await capture("06-crown")
	p.look(Vector2(0,1700))
	advance(0.41)
	await capture("07-height")
	p.centre_view()
	p.pitch=-0.18
	advance(0.04)
	p.click(0)
	advance(0.64)
	verify(palm.remaining()==3,"Miss leaves all fronds attached")
	await _trim_all(true)
	_pick_three()
	advance(1.45,-1)
	p.pitch=-0.78
	advance(0.04)
	await capture("11-descend")
	advance(3.5,-1)
	verify(p.phase==p.Phase.DONE,"Dismount after job")
	await capture("12-complete")
	# Let real physics frames elapse so all three loose fronds land.
	for i in 165: await physics_frame
	for frond in palm.dry:
		var rigid = frond.get_parent()
		verify(rigid is RigidBody3D and rigid.global_position.y<2.1 and rigid.global_position.y>-0.5,"Frond landed above ground")
	await capture("13-landing")
	await _fresh()
	game.action("mode")
	advance(1.52,1)
	verify(p.manual and p.height==0,"W only mounts in manual mode")
	p.click(1)
	advance(0.18)
	verify(p.height==0,"Wrong hand does not advance")
	p.click(0)
	advance(0.34)
	p.click(0)
	advance(0.34)
	verify(absf(p.height-p.HAND_STEP)<0.01,"Repeated click does not advance")
	advance(0.24)
	await capture("14-manual")
	advance(0.47,0,-1)
	for i in range(1,16):
		p.click(i%2)
		advance(0.38)
	advance(0.3)
	verify(p.at_crown(),"Alternating clicks reach the crown")
	await _trim_all(false)
	_pick_three()
	advance(4.31,-1)
	verify(p.phase==p.Phase.DONE,"Manual mode full job")
	await _fresh()
	advance(4.91,1)
	verify(p.phase==p.Phase.FALL,"An unanswered slip triggers the ragdoll")
	await capture("15-fall")
	advance(0.71,1)
	verify(p.phase==p.Phase.LAND and p.fall.landed,"Ragdoll lands")
	await capture("16-ground")
	advance(1.08,1)
	verify(p.falls==1 and p.height<1.5,"Missing a recovery returns player to base")
	advance(0.02)
	advance(0.46,0,1)
	advance(5.1,1)
	verify(p.at_crown(),"Retry after fall")
	if p.at_crown():
		_aim(0)
		p.click(0)
		advance(0.65)
		_turn_to(0)
		advance(6.7,-1)
		verify(palm.remaining()==2 and p.falls>=2,"Cuts persist through a fall")
	print("THENGA tests   ",passes," passed    ",failures," failed")
	game.queue_free()
	await create_timer(0.15).timeout
	quit(1 if failures else 0)

func _pick_three() -> void:
	for i in [0,1,2]:
		p.centre_view()
		_turn_to(palm.NUT_ANGLES[i]+0.13)
		var v: Vector3 = p.to_local(palm.nuts[i].global_position)-p.eyes.position
		var pitch := atan2(v.y,Vector2(v.x,v.z).length())
		var yaw := atan2(-v.x,-v.z)
		p.look(Vector2(p.yaw-yaw,p.pitch-pitch)/p.sensitivity)
		advance(0.1)
		p.click(0)
		advance(1.5)
		verify(p.held==palm.nuts[i],"Catch coconut in either climbing mode")
		p.click(1)
		advance(2.0)
	verify(p.delivered==3,"Harvest three after trimming")
	_turn_to(-1.4)

func _turn_to(theta: float) -> void:
	var diff: float = wrapf(theta-p.angle,-PI,PI)
	advance(absf(diff)/p.TURN_SPEED,0,signf(diff))
	advance(0.32)

func _aim(index: int) -> void:
	var v: Vector3 = p.to_local(palm.spot(index)) - p.eyes.position
	var yaw := atan2(-v.x,-v.z)
	var pitch := atan2(v.y,Vector2(v.x,v.z).length())
	p.look(Vector2(p.yaw-yaw,p.pitch-pitch)/p.sensitivity)
	advance(0.07)

func _trim_all(pictures: bool) -> void:
	if not p.at_crown():
		verify(false,"Cannot run cutting tests below crown")
		return
	for i in 3:
		var index: int = p.nearest_stem()
		if index<0: break
		_turn_to(palm.TRIM_ANGLES[index]+0.24)
		_aim(index)
		verify(p.aimed_stem()==index,"Stem within reach")
		if pictures and i==0: await capture("08-aim")
		p.click(0)
		p.click(0)
		advance(0.20)
		verify(palm.remaining()==3-i,"No cut before blade contact")
		if pictures and i==0: await capture("09-strike")
		advance(0.085)
		verify(palm.remaining()==2-i,"One frond at contact")
		if pictures and i==0: await capture("10-cut")
		advance(0.65)
		verify(palm.sever(index)==null,"Cannot trim a fallen frond twice")
	verify(palm.remaining()==0,"Three single-click cuts")
