@tool
## The tree is the reference frame for both the camera and the work.
## Tilting this node moves everything attached to it together.
extends Node3D

const MeshBuilder = preload("res://art/mesh_builder.gd")
const Fruit = preload("res://art/coconut.gd")
const Plants = preload("res://art/foliage.gd")
const Route = preload("res://scripts/route.gd")
const Visitor = preload("res://art/palm_visitors.gd")
const Bee = preload("res://art/Bee.glb")
const UP = Vector3.UP
const CROWN_Y := 9.68
const HIVE_Y := 5.32
const GUST_PERIOD := 8.6
const GUST_WARNING := 2.3
const GUST_LENGTH := 0.74
const SQUIRREL_ARC := 0.56
const TRIM_ANGLES := [0.76, -1.16, -3.04]
const CUT_POINT := Vector3(0,0.094,0.205)
const LENGTH := 3.18
const LIFT := 1.91
const SAG := 3.45

var rng := RandomNumberGenerator.new()
var dry: Array[Node3D] = []
const NUT_ANGLES := [-0.66, -0.18, 0.31, 1.28, 1.83, 2.38, -2.53, -2.08, -1.61]
var nuts: Array[MeshInstance3D] = []
var skins: Array[TriangleMesh] = []
var bands: Array[TriangleMesh] = []
var stems: Array[TriangleMesh] = []
var cut: Array[bool] = []
var bees: Array[Node3D] = []
var time := 0.0
var balance := 0.0
var number := 0
var delivered := 0
var threat := Route.Threat.HIVE
var windy := false
var squirrel: Visitor
var ribbons: Visitor
var prototype: Node3D
var letter: String:
	get: return Route.LETTERS[number]

func _ready() -> void:
	if prototype:
		_copy_crown()
		prototype = null
		return
	rng.seed = 973
	_trunk()
	_crown()
	if Engine.is_editor_hint(): _hive()

# Mesh and aim data are read-only. All moving parts, including each of
# the nine nuts, have their own node and can be picked independently.
func _copy_crown() -> void:
	for part in prototype.get_children():
		var copy := part.duplicate(0)
		add_child(copy)
		if part is MeshInstance3D and part in prototype.nuts: nuts.append(copy)
		elif part in prototype.dry:
			dry.append(copy)
			cut.append(false)
	skins.assign(prototype.skins)
	bands.assign(prototype.bands)
	stems.assign(prototype.stems)

func prepare(level: Dictionary, id: int, rain: bool) -> void:
	number = id
	position = level.roots[id]
	threat = level.threats[id]
	windy = rain or threat==Route.Threat.WIND
	for nut in nuts: nut.set_meta("tree",number)
	var paint := MeshBuilder.new()
	for h in [1.02,1.13]:
		paint.rod(core(h),core(h+0.061),radius(h)+0.012,Route.COLOURS[id],-1,32,false)
	paint.attach(self,"Painted rings")
	if threat==Route.Threat.HIVE: _hive()
	if threat==Route.Threat.SQUIRREL:
		squirrel = Visitor.new()
		add_child(squirrel)
		squirrel.build_squirrel()
	if windy:
		ribbons = Visitor.new()
		add_child(ribbons)
		ribbons.position = core(6.46)+Vector3.RIGHT*radius(6.46)
		ribbons.build_ribbons()
	animate_visitors()

func squirrel_angle() -> float:
	return 1.72*sin((time+number)*1.32)

func squirrel_y() -> float:
	return 5.12+0.61*sin((time+number)*2.64)

func squirrel_near(height: float) -> bool:
	return squirrel!=null and height>1.34 and height<6.1

func squirrel_bump(height: float, angle: float) -> bool:
	return squirrel_near(height) and absf(height+1.22-squirrel_y())<0.61 \
		and absf(wrapf(angle-squirrel_angle(),-PI,PI))<SQUIRREL_ARC

func gust_in() -> float:
	return GUST_PERIOD-fposmod(time,GUST_PERIOD) if windy else INF

func gale() -> bool:
	return windy and gust_in()<=GUST_LENGTH

func gust_strength() -> float:
	if not windy: return 0.0
	var left := gust_in()
	return smoothstep(0.0,0.32,left)*(1.0-smoothstep(GUST_LENGTH,GUST_WARNING,left))

func update_wind(dt: float, braced: bool) -> void:
	time += dt
	balance = move_toward(balance, 1.0 if braced else 0.0, dt * 3.8)
	var wind := 1.0 - balance * 0.78
	var t := time+number*1.43
	rotation.z = (0.029*sin(t*1.14) + 0.009*sin(t*2.07))*wind-0.055*gust_strength()
	rotation.x = 0.023*cos(t*0.72)*wind
	animate_visitors()

func animate_visitors() -> void:
	if squirrel: squirrel.scurry(time+number,core(squirrel_y()),squirrel_angle(),radius(squirrel_y()))
	if ribbons: ribbons.flutter(time,gust_strength())
	for i in bees.size():
		var phase := time * (1.68 + i*0.1) + i*2.094
		var bee := bees[i]
		bee.position = core(HIVE_Y) + Vector3(0.32*cos(phase),0.18*sin(phase*2.1),0.34+0.235*sin(phase))
		bee.rotation.y = -phase

## Local centreline at a given height. Also used for hand placement.
func core(y: float) -> Vector3:
	return Vector3(0.38*pow(y/10.0,2)-0.22*sin(y*0.48), y, 0.12*sin(y*0.53))

func radius(y: float) -> float:
	return 0.242 - 0.006 * y + 0.14 * exp(-3.25*y) + 0.038 * smoothstep(8.83,9.75,y)

func _trunk() -> void:
	var m := MeshBuilder.new()
	var rings: Array[PackedVector3Array] = []
	var count := 52
	# Raised growth rings interrupt the taper of the trunk.
	for k in 66:
		for fraction in [0.0,0.1,0.88]:
			var y: float = (k + fraction) * 0.158
			var row := PackedVector3Array()
			for i in count:
				var a := i*TAU/count
				var h := y - 0.017*sin(3*a+3*y)
				var r := radius(h) + (0.006 if fraction > 0.8 else -0.003) + 0.004*cos(7*a+y)
				row.append(core(h)+Plants.radial(a)*r)
			rings.append(row)
	m.skin_rings(rings)
	var bark := ShaderMaterial.new()
	bark.shader = preload("res://art/bark.gdshader")
	m.attach(self,"Ringed coconut trunk",bark)

func _crown() -> void:
	var m := MeshBuilder.new()
	for i in 21:
		var t := i/21.0
		m.frame = Transform3D(Basis(UP,i*2.4+0.16),core(10.07+t*0.45))
		Plants.frond(m,rng,4.05-t*2.42,1.54+t*5.3,3.25-t*0.94,false,28)
	for i in NUT_ANGLES.size():
		var theta: float = NUT_ANGLES[i]
		var radial := Plants.radial(theta)
		var fruit := MeshInstance3D.new()
		fruit.name = "TenderCoconut%d" % (i+1)
		fruit.mesh = Fruit.make(i)
		fruit.position = core(9.88+0.085*(i%2))+radial*(0.487 if i%2 else 0.576)
		fruit.basis = Basis(UP,theta)*Basis(Vector3.RIGHT,0.25)
		add_child(fruit)
		nuts.append(fruit)
		skins.append(_surface(fruit))
		m.frame = Transform3D.IDENTITY
		var tip := fruit.position+fruit.basis.y*0.17
		var base := core(10.28)+radial*0.238
		m.rod(base,tip,0.032,Color("9aaf35"),0.016)
		m.rod(base+radial*0.035,base+radial*0.16-UP*0.045,0.012,Color("ebbb41"),0.007,6)
	m.attach(self,"Green fronds and stems")
	for i in TRIM_ANGLES.size():
		var root := Node3D.new()
		add_child(root)
		root.name = "DryFrond%d" % (i+1)
		root.rotation.y = TRIM_ANGLES[i]
		root.position = core(CROWN_Y) + root.basis.z*0.174
		dry.append(root)
		cut.append(false)
		var leaf := MeshBuilder.new()
		Plants.frond(leaf,rng,LENGTH,LIFT,SAG,true,29)
		leaf.rod(CUT_POINT,Vector3(0,0.183,0.40),0.078,Color("985023"),0.054,12)
		var band := MeshBuilder.new()
		# A light strip of exposed fibre is the sweet spot for the blade.
		var axis := Vector3(0,0.45,1).normalized()
		band.rod(CUT_POINT-axis*0.056,CUT_POINT+axis*0.056,0.098,Color("ffde39"),0.092,12)
		for side in [-1,1]:
			var p: Vector3 = CUT_POINT + axis*side*0.058
			band.rod(p-axis*0.007,p+axis*0.007,0.10,Color("6c3014"),-1,12)
		bands.append(_surface(band.attach(root,"Cut point")))
		var frond := leaf.attach(root,"Amber stem")
		stems.append(_surface(frond))
		var stump := MeshBuilder.new()
		stump.rod(Vector3(0,-0.036,-0.075),CUT_POINT,0.112,Color("985023"),0.079,12)
		stump.rod(CUT_POINT,CUT_POINT+axis*0.008,0.078,Color("ffe18b"),-1,12)
		var left := stump.attach(self,"Cut base %d"%i)
		left.transform = root.transform

func _hive() -> void:
	var m := MeshBuilder.new()
	var center := core(HIVE_Y)+Vector3.BACK*0.293
	for i in 7:
		var r := 0.055 + 0.126*sin((i+0.35)*PI/7)
		m.oval(center+UP*(i-3)*0.051,Vector3(r,0.066,r*0.84),Color("ffb632").darkened(0.034*(6-i)),14,5)
	m.oval(center+Vector3(0,-0.033,0.138),Vector3(0.049,0.054,0.022),Color("432322"),11)
	m.attach(self,"Wild beehive")
	if Engine.is_editor_hint():
		return
	for j in 3:
		var bee := Bee.instantiate()
		add_child(bee)
		bees.append(bee)
		bee.scale = Vector3.ONE * 0.038
		var player: AnimationPlayer = bee.find_child("AnimationPlayer",true,false)
		player.get_animation("Flying").loop_mode = Animation.LOOP_LINEAR
		player.play("Flying")
		player.speed_scale = 1.37

## Cache mesh surfaces once when building the palm. An aim ray is cast in
## each part's local coordinates, so wind and circling need no mesh rebuild.
func _surface(part: MeshInstance3D) -> TriangleMesh:
	var shape := TriangleMesh.new()
	shape.create_from_faces(part.mesh.get_faces())
	return shape

func aim_depth(part: Node3D, shape: TriangleMesh, camera: Camera3D) -> float:
	var from := part.to_local(camera.global_position)
	var ray := part.global_basis.inverse()*(-camera.global_basis.z)
	var hit := shape.intersect_ray(from,ray)
	return INF if hit.is_empty() else from.distance_to(hit.position)

func attached(i: int) -> bool:
	return i>=0 and i<nuts.size() and nuts[i].get_parent()==self

func detach(i: int, destination: Node3D) -> MeshInstance3D:
	if not attached(i):
		return null
	var nut := nuts[i]
	nut.reparent(destination,true)
	return nut

func remaining() -> int:
	return cut.count(false)

func spot(i: int) -> Vector3:
	return dry[i].to_global(CUT_POINT)

## Detach into world space so a falling leaf no longer follows the swaying tree.
func sever(i: int, player_angle:=0.0) -> RigidBody3D:
	if i < 0 or i >= dry.size() or cut[i]:
		return null
	cut[i] = true
	var leaf := dry[i]
	var direction := leaf.global_basis.z
	leaf.get_node("Cut point").visible = false
	var fallen := RigidBody3D.new()
	fallen.name = "FallenFrond%d" % (i+1)
	fallen.mass = 2.6
	fallen.linear_damp = 0.42
	fallen.angular_damp = 1.2
	fallen.collision_mask = 3
	fallen.collision_layer = 2
	get_parent().add_child(fallen)
	fallen.global_transform = leaf.global_transform
	leaf.reparent(fallen,true)
	for k in 5:
		var t := k*0.23 + 0.07
		var shape := CollisionShape3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.115 if k==0 else 0.185
		shape.shape = ball
		shape.position = Plants.rib(t,LENGTH,LIFT,SAG)
		fallen.add_child(shape)
	# Push to the open side of the climber so the stem clears the face.
	var side := 1.0 if wrapf(TRIM_ANGLES[i]-player_angle,-PI,PI)>0.0 else -1.0
	fallen.linear_velocity = direction*0.58 + leaf.global_basis.x*side*1.49 + UP*0.14
	fallen.angular_velocity = leaf.global_basis.x*0.49 + direction*0.43
	return fallen
