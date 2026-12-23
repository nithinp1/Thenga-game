## The actual in-game workers form the lineup, using the main yard camera.
## Only create a character when a seat is occupied. No second render pass.
extends Node3D
const Actor = preload("res://crew/worker.gd")
const Body = preload("res://scripts/body.gd")
var cast := {}
var motion := {}
var job
var view_before := Transform3D.IDENTITY
var body_visible := false
var age := 0.0

func show_crew(main) -> void:
	job = main
	view_before = job.player.eyes.transform
	body_visible = job.player.body.visible
	job.player.body.visible = false
	# Opening M while walking pauses solo work. Preserve the exact camera
	# and position so Back to solo returns the player to the same spot.
	job.player.eyes.global_transform = Transform3D(Basis(Vector3.RIGHT,-0.188),Vector3(0,1.61,7.7))
	job.player.eyes.make_current()
	pose(0.0)

func _add_avatar(slot: int) -> void:
	var person := Actor.new()
	var mesh := Body.new()
	mesh.name = "Body"
	person.add_child(mesh)
	var eye := Camera3D.new()
	eye.name = "Eyes"
	person.add_child(eye)
	# Actors use the same tree-relative node paths as the actual player.
	job.add_child(person)
	cast[slot] = person
	motion[slot] = 0.0

func pose(dt: float) -> void:
	age += dt
	var room = job.room
	var camera: Camera3D = job.player.eyes
	var area: Vector2 = job.panel.size
	var offset := 0
	for slot in range(1,5):
		var occupied: bool = room.players.has(slot) if room.connected else slot==1
		if not occupied:
			if cast.has(slot): cast[slot].visible = false
			continue
		if not cast.has(slot): _add_avatar(slot)
		var person = cast[slot]
		person.visible = true
		var chosen: int = room.skin_for(slot) if room.connected else room.my_skin()
		if person.body.skin!=chosen:
			person.body.dress(chosen,false)
			motion[slot] = 0.56
		motion[slot] = maxf(0.0,motion[slot]-dt)
		var sway := sin(PI*float(motion[slot])/0.56)
		var distance := 3.41+0.065*sin(slot*2.4)
		var x: float = job.panel.lineup_x(offset)
		var ray := camera.project_ray_normal(Vector2(x,area.y*0.5))
		var point := camera.global_position+ray*(distance/maxf(0.01,-ray.z))
		person.position = Vector3(point.x,1.61,point.z)
		person.rotation.y = PI+atan2(-person.position.x,distance)+sin(age*0.66+slot*1.8)*0.042+sway*0.32
		person.body.position = Vector3(0,0,-0.795)
		person.eyes.position = Vector3(0,0,-0.135)
		person.time = age
		person.pitch = -0.036+0.044*sin(age*1.7+slot*2.1)
		person.calling = 0.2 if sway>0.35 or fposmod(age-slot*2,10.0)<1.15 else 0.0
		person.body.visible = true
		person.body.walk(person)
		person.body.shirt.position.y += 0.008*sin(age*1.94+slot)
		offset += 1

func close() -> void:
	for actor in cast.values(): actor.queue_free()
	cast.clear()
	if is_instance_valid(job):
		job.player.eyes.transform = view_before
		job.player.body.visible = body_visible
		if job.player.yard_started: job.player.wear_preference()
	queue_free()
