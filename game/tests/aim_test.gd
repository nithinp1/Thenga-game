## Check surface selection independently of the player's aim tolerances.
## Cast into the finished meshes. Only test a point if it's actually visible.
extends SceneTree

var shapes := {}
var job
var p
var palm
var tested := 0
var missed := 0
var blind_spots := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	job = load("res://main.tscn").instantiate()
	root.add_child(job)
	await process_frame
	p = job.player
	palm = job.palm
	for part in palm.find_children("*","MeshInstance3D",true,false):
		if part in palm.nuts or part.name in ["Amber stem","Cut point","Ringed coconut trunk"] or part.name.begins_with("Cut base "):
			var triangles := TriangleMesh.new()
			triangles.create_from_faces(part.mesh.get_faces())
			shapes[part] = triangles
	p.phase = p.Phase.CLIMB
	for height in [p.TOP,p.REACH,p.REACH+0.12]:
		p.height = height
		p.hand_goal = height
		for step in 48:
			p.angle = TAU*step/48.0
			p.centre_view()
			for frame in 12: job.advance(0.016,0,0,false)
			var old: int = tested
			for i in palm.nuts.size():
				if absf(wrapf(palm.NUT_ANGLES[i]-p.angle,-PI,PI))<=1.42:
					_check_skin(i)
			if old==tested: blind_spots += 1
	var failures := blind_spots+missed
	if tested<7000 or shapes.size()<19: failures += 1
	print("THENGA aim   %d visible rays   %d blind spots   %d failed"%[tested,blind_spots,failures])
	job.queue_free()
	await process_frame
	quit(1 if failures else 0)

func _front(ray: Vector3) -> MeshInstance3D:
	var nearest: MeshInstance3D
	var depth := INF
	for part in shapes:
		var origin: Vector3 = part.to_local(p.eyes.global_position)
		var hit: Dictionary = shapes[part].intersect_ray(origin,part.global_basis.inverse()*ray)
		if hit.is_empty(): continue
		var dist := origin.distance_to(hit.position)
		if dist<depth:
			depth = dist
			nearest = part
	return nearest

func _check_skin(i: int) -> void:
	var nut: MeshInstance3D = palm.nuts[i]
	var offset: Vector3 = nut.global_position-p.eyes.global_position
	if offset.length()>1.40: return
	var right := offset.cross(Vector3.UP).normalized()
	var up := right.cross(offset).normalized()
	# Centre, plus sixteen points near the outline.
	for n in 17:
		var a := TAU*n/16.0
		var ray := (offset+(0.108 if n>0 else 0.0)*(sin(a)*right+cos(a)*up)).normalized()
		var dir: Vector3 = p.global_basis.inverse()*ray
		var pitch := asin(dir.y)
		if absf(pitch)>1.44 or _front(ray)!=nut: continue
		p.pitch = pitch
		p.yaw = atan2(-dir.x,-dir.z)
		p.eyes.rotation = Vector3(p.pitch,p.yaw,0)
		tested += 1
		if p.aimed_nut()!=i:
			missed += 1
			if missed<=4: push_error("Missed coconut %d, angle %.3f, height %.2f"%[i,p.angle,p.height])
