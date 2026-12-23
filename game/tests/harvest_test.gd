## Closed-loop checks for the harvest. All launch targeting here belongs to
## the test driver. The game never draws or computes a predicted landing.
extends SceneTree

var job
var p
var palm
var h
var failures := 0
var passed := 0
var photos := false
var step := 1.0/60.0

func _initialize() -> void:
	photos = DisplayServer.get_name()!="headless"
	call_deferred("_run")

func check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)
	else:
		passed += 1

func advance(seconds: float, up:=0.0, side:=0.0, brace:=false) -> void:
	for i in roundi(seconds/step): job.advance(step,up,side,brace)

func snap(label: String) -> void:
	if not photos: return
	job.hud.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var base := ProjectSettings.globalize_path("res://../playtests/")
	DirAccess.make_dir_recursive_absolute(base)
	root.get_texture().get_image().save_png(base+"harvest-"+label+".png")

func fresh() -> void:
	if is_instance_valid(job):
		job.queue_free()
		await process_frame
	job = load("res://main.tscn").instantiate()
	root.add_child(job)
	current_scene = job
	p = job.player
	palm = job.palm
	h = job.harvest
	await process_frame

func circle(theta: float) -> void:
	var diff := wrapf(theta-p.angle,-PI,PI)
	advance(absf(diff)/p.TURN_SPEED,0,signf(diff))
	advance(0.33)

func face(point: Vector3) -> void:
	var v: Vector3 = p.to_local(point)-p.eyes.position
	var yaw := atan2(-v.x,-v.z)
	var pitch := atan2(v.y,Vector2(v.x,v.z).length())
	p.look(Vector2(p.yaw-yaw,p.pitch-pitch)/p.sensitivity)
	advance(0.05)

func up_tree() -> void:
	advance(2.23,1)
	circle(1.05)
	advance(4.0,1)
	check(p.at_crown(),"Reach fruit")

func focus(index: int) -> void:
	p.centre_view()
	circle(palm.NUT_ANGLES[index]+0.16)
	face(palm.nuts[index].global_position)
	check(p.aimed_nut()==index,"Coconut %d can be targeted"%index)

func harvest(index: int) -> void:
	focus(index)
	p.click(0)
	advance(1.45)
	check(p.held==palm.nuts[index],"Catch %d"%index)
	check(not palm.attached(index),"Remove fruit from stalk %d"%index)

func throw_at(point: Vector3) -> void:
	# Hold the button, then iterate the aim in this test only.
	p.click(0)
	advance(0.97)
	for i in 7:
		var offset: Vector3 = point-p.eyes.global_position
		var sec: float = offset.length()/p.FULL_SPEED
		for k in 6:
			sec = ((offset+Vector3.UP*4.905*sec*sec).length()-0.44)/p.FULL_SPEED
		face(point+Vector3.UP*4.905*sec*sec)
	p.release_throw()

func vertical_throw(point: Vector3) -> void:
	# Test the shape of one obstacle without requiring the player's aim.
	var sample := MeshInstance3D.new()
	job.add_child(sample)
	sample.global_position = point+Vector3.UP*7
	h._launch(sample,sample.global_position,Vector3.DOWN*11)
	advance(2.8)
	check(h.flying.is_empty(),"Bounce finished at "+str(point))

func check_yard() -> void:
	await fresh()
	vertical_throw(h.yard.scooter_position)
	check(h.dents==1 and h.repairs()==40 and p.delivered==1,"Scooter dent once per fruit")
	vertical_throw(Vector3(-5.66,0,-6.7))
	check(h.tiles==1 and h.lost==1 and h.repairs()==90,"House roof breaks")
	vertical_throw(h.Flight.WELL)
	check(h.tiles==2 and h.lost==2 and h.repairs()==140,"Tiled well roof breaks")
	vertical_throw(Vector3(10,0,0))
	check(h.lost==3 and p.delivered==4 and h.last_result.begins_with("Over"),"Over the wall")
	var bird: Node3D = h.yard.hens[0]
	bird.position = Vector3(2.84,0,1.66)
	vertical_throw(bird.position)
	check(h.bruised==1 and h.last_result.begins_with("Feathers"),"Chicken startles and coconut bruises")
	vertical_throw(Vector3(5.32,0,4.4))
	check(h.pay()==-40 and p.delivered==6,"Net bill counts each impact only once")
	job.action("sound")
	check(not job.sound.voices and not job.sound.muted,"Effects-only audio")
	h.uncle.bonk()
	check(not job.sound.mouth_shapes.is_empty() and not job.sound.speech.playing,"Voices off, captions and mouth on")
	job.action("sound")
	check(job.sound.muted,"Master mute")
	job.action("sound")
	check(job.sound.voices and not job.sound.muted,"All audio on")
	for key in job.sound.Lines.MOUTH:
		var clip = load("res://audio/voices/"+key+".wav")
		check(clip!=null and clip.get_length()<h.CAPTION_TIME,"Voice file and caption duration "+key)

func _run() -> void:
	await fresh()
	advance(0.45)
	await snap("01-yard")
	up_tree()
	await snap("02-crown")
	focus(3)
	await snap("03-target")
	p.click(0)
	advance(0.20)
	check(not p.held,"Wait for actual blade contact")
	await snap("04-swing")
	advance(0.29)
	check(p.held==palm.nuts[3],"Catch after cutting")
	await snap("05-hand")
	advance(1.2)
	await snap("06-yard-view")
	advance(0.52,-1)
	check(p.at_crown() and p.held!=null,"Prevent accidental descent with a coconut")
	p.click(0)
	advance(0.36)
	await snap("07-power")
	job.set_menu(true)
	var paused: float = p.time
	advance(1.0)
	check(p.time==paused and not p.charging,"Pause cancels charge")
	job.set_menu(false)
	p.release_throw()
	check(p.held!=null,"No throw on unpause")
	p.click(0)
	p.release_throw()
	check(not p.held and h.flying.size()==1,"One quick throw")
	advance(0.44)
	await snap("08-flight")
	advance(2.62)
	check(p.delivered==1,"The first hit counts once")
	print("First throw   ",h.last_result)
	harvest(4)
	p.click(1)
	advance(2.5)
	check(p.delivered==2,"Drop at feet")
	harvest(5)
	circle(-0.74)
	p.centre_view()
	h.warn()
	advance(1.04)
	await snap("09-warning")
	throw_at(h.yard.basket_position+Vector3.UP*0.36)
	advance(1.1)
	await snap("10-basket")
	print("Basket attempt   ",h.last_result)
	check(p.delivered==3,"Order filled")
	check(h.baskets>=1,"Basket accepts a direct shot")
	for index in [6,7,8,0,1,2]:
		harvest(index)
		p.click(1)
		advance(1.7)
	check(p.delivered==9 and p.nearest_nut()==-1,"Every visible fruit can be harvested")
	check(h.earnings()==(9-h.lost-h.bruised)*50+h.baskets*30,"Harvest and bonus total")
	circle(-1.52)
	advance(4.5,-1)
	check(p.phase==p.Phase.DONE,"Coconuts alone finish the job")
	await snap("11-receipt")
	await fresh()
	up_tree()
	# Test a moving customer and an actual mirror with world-space throws.
	harvest(3)
	circle(-1.34)
	p.centre_view()
	h.uncle.rest = 4.0
	var first_mirror: Node3D = h.yard.mirrors[0]
	throw_at(first_mirror.global_position)
	advance(0.92)
	await snap("12-mirror")
	print("Mirror attempt   ",h.last_result)
	check(h.mirrors_broken==1 and not first_mirror.visible,"Mirror comes off on contact")
	check(h.repairs()==120,"Mirror repair counted once")
	advance(2.0)
	harvest(4)
	circle(-1.36)
	p.centre_view()
	h.uncle.rest = 5.0
	throw_at(h.uncle.head.global_position)
	advance(1.0)
	print("First customer hit   ",h.last_result)
	await snap("13-uncle")
	check(h.uncle.hits==1 and not h.uncle.preparing,"First hit gets a warning")
	advance(2.8)
	harvest(5)
	circle(-1.36)
	p.centre_view()
	h.uncle.rest = 5.0
	throw_at(h.uncle.head.global_position)
	advance(1.37)
	await snap("14-rage")
	check(h.uncle.hits==2 and h.uncle.preparing,"Second hit escalates")
	advance(1.14,0,0,true)
	await snap("15-shoe")
	advance(1.18,0,0,true)
	check(h.shoe_left==0 and p.at_crown(),"Brace to prevent a slipper knockdown")
	h.uncle.bonk()
	advance(2.45)
	check(p.phase==p.Phase.SLIP,"Missed chappal defence triggers a slip")
	advance(0.1,0,0,true)
	check(p.phase==p.Phase.CLIMB and p.caught==1,"Catch a chappal slip")
	check(not p.message.contains("hive"),"No hive warning after the slipper")
	circle(1.26)
	advance(5.0,-1)
	await snap("16-bill")
	await check_yard()
	root.get_tree().set_meta("guest",1)
	await fresh()
	advance(0.33)
	await snap("17-evening")
	up_tree()
	harvest(4)
	circle(0.78)
	p.centre_view()
	advance(0.33)
	await snap("18-evening-aim")
	throw_at(h.yard.basket_position+Vector3.UP*0.32)
	advance(1.15)
	check(h.baskets==1 and h.pay()==80,"Evening basket and bonus")
	harvest(5)
	circle(0.89)
	p.centre_view()
	throw_at(h.yard.mirrors[1].global_position)
	advance(1.2)
	check(h.mirrors_broken==1 and h.pay()==10,"Mirror moved with scooter")
	await snap("19-sasi-mirror")
	advance(1.75)
	h.uncle.bonk()
	advance(0.82)
	await snap("20-sasi")
	h.uncle.bonk()
	check(not h.uncle.preparing,"Patient uncle gives one more warning")
	h.uncle.bonk()
	check(h.uncle.preparing,"Third hit angers patient uncle")
	var earlier: float = h.uncle.wind_up()
	for i in range(4,10):
		h.uncle.bonk()
		check(h.uncle.wind_up()<earlier and h.uncle.wind_up()>0.6,"Escalates on hit %d"%i)
		earlier = h.uncle.wind_up()
	advance(0.86)
	check(h.shoe_left>0,"Final chappal in flight")
	advance(1.35,0,1)
	check(p.at_crown() and p.message=="Dodged!","Dodge by circling")
	print("THENGA harvest   ",passed," passed    ",failures," failed")
	job.queue_free()
	await create_timer(0.15).timeout
	quit(1 if failures else 0)
