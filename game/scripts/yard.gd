@tool
extends Node3D

const MeshBuilder = preload("res://art/mesh_builder.gd")
const Plants = preload("res://art/foliage.gd")
const Home = preload("res://art/homestead.gd")
const Route = preload("res://scripts/route.gd")
const Landmarks = preload("res://art/landmarks.gd")
const Chicken = preload("res://art/Chicken.glb")
const UP = Vector3.UP
var rng := RandomNumberGenerator.new()
var hens: Array[Node3D] = []
var time := 0.0
var evening := false
var level_id := 0
var level: Dictionary
var house_position := Vector3.ZERO
var house_angle := 0.0
var roof_position := Vector3.ZERO
var well_position := Vector3.ZERO
var basket_position := Vector3(-1.84,0,2.76)
var scooter_position := Vector3(-3.22,0,0.42)
var scooter_angle := -0.51
var mirrors: Array[MeshInstance3D] = []
var hen_scare := 0.0

func _ready() -> void:
	level_id = Route.index(int(get_tree().get_meta("guest",0)))
	level = Route.STOPS[level_id]
	evening = level_id in [Route.Stop.FERRY,Route.Stop.FESTIVAL]
	basket_position = level.basket
	scooter_position = level.bike
	scooter_angle = level.tilt
	well_position = level.well
	house_position = Vector3(level.house,0,-7.25)
	house_angle = -0.12 if level.house<0 else 0.12
	roof_position = house_position+Vector3(0,0,0.55).rotated(UP,house_angle)
	rng.seed = 19478+level_id*723
	_daylight()
	_village()
	_garden()
	Landmarks.build(self)
	_landing_surfaces()
	if not Engine.is_editor_hint():
		_chickens()
	else:
		set_process(false)

func _daylight() -> void:
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://art/monsoon.gdshader")
	sky_mat.set_shader_parameter("evening",evening)
	sky_mat.set_shader_parameter("rain",level_id==Route.Stop.MONSOON)
	sky_mat.set_shader_parameter("festival",level_id==Route.Stop.FESTIVAL)
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffe0d4") if evening else Color("edefff")
	env.ambient_light_energy = 0.47
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = Color("ffc799") if evening else Color("a6d9dd")
	env.fog_density = 0.009
	env.fog_sky_affect = 0.0
	env.fog_light_energy = 1.0
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.look_at(Vector3(-0.81,-0.49,0.37) if evening else Vector3(0.58,-0.74,-0.43),UP)
	sun.light_color = Color("ffcb90") if evening else Color("ffefd1")
	sun.light_energy = 1.32 if evening else 1.045
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.86
	sun.directional_shadow_max_distance = 37
	sun.shadow_normal_bias = 0.85
	sun.shadow_blur = 1.65
	var fill := DirectionalLight3D.new()
	add_child(fill)
	fill.look_at(Vector3(-0.33,-0.53,0.62),UP)
	fill.light_color = Color("fff2dc")
	fill.light_energy = 0.37
	if evening: fill.look_at(Vector3(0.48,-0.73,-0.47),UP)
	if level_id==Route.Stop.MONSOON:
		env.fog_light_color = Color("b3ced8")
		env.fog_density = 0.023
		env.ambient_light_color = Color("c5d7e9")
		env.ambient_light_energy = 0.68
		sun.light_color = Color("cde3f7")
		sun.light_energy = 0.64
		sun.shadow_opacity = 0.44
		fill.light_energy = 0.26
	elif level_id==Route.Stop.FESTIVAL:
		env.fog_light_color = Color("8e80ba")
		env.fog_density = 0.013
		env.ambient_light_color = Color("b6c4fe")
		env.ambient_light_energy = 0.56
		sun.light_color = Color("ffbe82")
		sun.light_energy = 0.8
		fill.light_color = Color("a7c5fc")
		fill.light_energy = 0.36

func _village() -> void:
	var m := MeshBuilder.new()
	m.box(Vector3(0,-0.16,0),Vector3(100,0.3,100),Color.WHITE)
	var earth := ShaderMaterial.new()
	earth.shader = preload("res://art/earth.gdshader")
	earth.set_shader_parameter("rain",level_id==Route.Stop.MONSOON)
	var roots := PackedVector2Array()
	for root in level.roots: roots.append(Vector2(root.x,root.z))
	while roots.size()<4: roots.append(Vector2(90,90))
	earth.set_shader_parameter("roots",roots)
	m.attach(self,"Red earth",earth)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	m = MeshBuilder.new()
	# Main house and a few neighbours beyond the laterite boundary.
	m.frame = Transform3D(Basis(UP,house_angle),house_position)
	Home.house(m,rng,level.paint,true)
	for p in [Vector3(10,0,-19),Vector3(-12,0,16),Vector3(16,0,9),Vector3(-21,0,-7)]:
		if _on_water(p): continue
		m.frame = Transform3D(Basis(UP,rng.randf_range(-0.48,0.48)),p)
		Home.house(m,rng,Color("ffd599").lerp(Color("95d3bb"),rng.randf()),false)
	m.frame = Transform3D(Basis(UP,0.48),well_position)
	Home.well(m)
	m.frame = Transform3D(Basis(UP,scooter_angle),scooter_position)
	Home.scooter(m)
	for side in [-1.0,1.0]:
		var piece := MeshBuilder.new()
		Home.mirror(piece,side)
		var mirror := piece.attach(self,"WingMirror")
		mirror.transform = m.frame * Transform3D(Basis.IDENTITY,Vector3(0.38,1.365,0.36*side))
		mirrors.append(mirror)
	m.frame = Transform3D(Basis(UP,0.25),basket_position)
	Home.basket(m)
	for side in 4:
		m.frame = Transform3D(Basis(UP,side*PI/2),Vector3.ZERO)
		var z := 11.0 if side==2 else 9.0
		for j in range(-11,11):
			if side==0 and j in [-4,-3,-2,-1]:
				continue
			if side==1 and level_id==Route.Stop.FERRY:
				m.box(Vector3(j+0.5,0.16,z),Vector3(1.0,0.32,0.44),Color("985741"))
				continue
			for y in 3:
				m.box(Vector3(j+0.5+(y%2)*0.12,0.19+y*0.36,z),Vector3(0.994,0.354,0.28),Color("a74d33").darkened(rng.randf()*0.27))
			m.box(Vector3(j+0.5,1.115,z),Vector3(1.0,0.107,0.354),Color("e29c6a"))
			if (j+9)%4==0:
				m.box(Vector3(j,0.69,z),Vector3(0.45,1.38,0.45),Color("e3b788"))
				m.box(Vector3(j,1.4,z),Vector3(0.56,0.115,0.56),Home.RED)
	m.frame = Transform3D.IDENTITY
	for j in 50:
		var pos := Plants.radial(j*2.4) * rng.randf_range(62,93)
		m.oval(pos - UP*3, Vector3(28,rng.randf_range(12,30),24),Color("3c7c7d"),11,8)
	var foliage_rng := RandomNumberGenerator.new()
	foliage_rng.seed = 688
	for j in 115:
		var pos := Plants.radial(j*2.4) * rng.randf_range(14,48)
		if _on_water(pos): continue
		var h := rng.randf_range(3,8)
		m.rod(pos,pos+UP*h,0.3,Home.WOOD,0.16,6,false)
		for k in 3:
			var q := pos + UP*h + Plants.radial(k*2.094)*1.7
			q += UP*rng.randf_range(-0.85,0.85)
			var tint := Color("256e48").lerp(Color("88b03d"),rng.randf())
			m.oval(q,Vector3(2.24,1.78,2.24),tint.darkened(0.11),8,5)
			if pos.length()<26:
				m.rod(pos+UP*(h*0.54),q,0.092,Home.WOOD,0.045,6,false)
				for n in 9:
					var ring := Plants.radial(n*2.4)*foliage_rng.randf_range(1.37,1.93)
					var clump := q+ring+UP*foliage_rng.randf_range(-0.75,1.6)
					var r := foliage_rng.randf_range(0.82,1.44)
					m.oval(clump,Vector3(r,0.88*r,r),tint.lerp(Color("b9db39"),foliage_rng.randf()*0.26),7,4)
	# A line of electric poles along the lane.
	for x in [-21,-7,7,21]:
		var p := Vector3(x,0,11.4)
		m.rod(p,p+UP*6.7,0.12,Color("777565"),0.077)
		m.box(p+UP*6.31,Vector3(0.09,0.1,1.57),Home.SHADE)
		for dz in [-0.6,0.0,0.6]:
			var q := p+Vector3(0,6.47,dz)
			m.rod(q-UP*0.15,q,0.065,Home.SHADE)
			for k in 10:
				var a := Vector3(1.4*k,-sin(k*PI/10)*0.55,0)
				var b := Vector3(1.4*(k+1),-sin((k+1)*PI/10)*0.55,0)
				m.rod(q+a,q+b,0.012,Home.SHADE,-1,4,false)
	m.attach(self,"Neighbourhood")

func _on_water(point: Vector3) -> bool:
	return level_id==Route.Stop.FERRY and point.x>8.7 and point.x<27 and absf(point.z)<23

func _clearance(point: Vector3, gap: float) -> bool:
	for root in level.roots:
		if point.distance_to(root)<gap: return false
	return point.distance_to(basket_position)>gap*0.84 and point.distance_to(scooter_position)>gap*0.85

func _garden() -> void:
	var m := MeshBuilder.new()
	for j in 3:
		var tree := Plants.grove_tree(j+793)
		for k in 14:
			var p := Plants.radial(j*0.5 + k*2.4) * rng.randf_range(11,34)
			if _on_water(p) or not _clearance(p,5.3): continue
			_plant(tree,p,rng.randf_range(0.75,1.9))
	var banana := Plants.banana(431)
	for p in [Vector3(-6,0,4),Vector3(6.5,0,0.65),Vector3(7.18,0,-5.6),Vector3(-1,0,-9),Vector3(7.8,0,7.2)]:
		if not _clearance(p,3.4) or p.distance_to(well_position)<2.4: continue
		if _on_water(p+Vector3.RIGHT*2.5) or p.distance_to(house_position)<5.4: continue
		for k in 3:
			_plant(banana,p+Plants.radial(k*2.4)*0.93,rng.randf_range(0.8,1.45))
	for j in 440:
		var p := Vector3(rng.randf_range(-8,8),0,rng.randf_range(-8,8))
		if not _clearance(p,1.93) or absf(p.x+0.27*p.z)<0.95:
			continue
		var h := clampf((p.length()-2.0)*0.045,0.045,0.29)*rng.randf_range(0.5,1.4)
		for k in 6:
			var a := Plants.radial(k*2.4)
			var b := a.cross(UP)
			var root := p+a*h*0.28
			m.tri(root-b*h*0.12,root+b*h*0.12,root+(a+UP*rng.randf_range(0.5,1.6))*h,Color("678c29").lerp(Color("c9d742"),rng.randf()))
	for j in 300:
		var p := Plants.radial(j*2.4)*rng.randf_range(0.35,6)
		var w := rng.randf_range(0.012,0.065)
		m.oval(p, Vector3(w,w*0.24,w*0.71),Color("b86843").lerp(Color("eab577"),rng.randf()),5,3)
	for j in 22:
		var p := Vector3(rng.randf_range(2.4,7.8),0,rng.randf_range(-8.3,-6.0))
		if j<9:
			p = Vector3(rng.randf_range(-7,-4.4),0,rng.randf_range(-2.4,0.45))
		if not _clearance(p,2.32) or p.distance_to(well_position)<2.08: continue
		m.oval(p+UP*0.48,Vector3(0.72,0.81,0.7),Color("327637").lerp(Color("76a73b"),rng.randf()),8,5)
		for k in 9:
			var flower := p+UP*rng.randf_range(0.6,1.21)+Plants.radial(k*2.4)*0.57
			m.oval(flower,Vector3(0.106,0.099,0.093),Color("ec3951").lerp(Color("ff8837"),rng.randf()),6,4)
	m.attach(self,"Courtyard garden")

func _plant(mesh: ArrayMesh, pos: Vector3, s: float) -> void:
	var plant := MeshInstance3D.new()
	plant.mesh = mesh
	plant.position = pos
	plant.scale = Vector3.ONE * s
	plant.rotation.y = rng.randf_range(-PI,PI)
	add_child(plant)

## Simple collision shapes stop fallen leaves passing through solid props.
func _landing_surfaces() -> void:
	var props := StaticBody3D.new()
	props.name = "Landing surfaces"
	add_child(props)
	for dimensions in [
		[scooter_position+Vector3.UP*0.39,Vector3(1.62,0.78,0.39),scooter_angle],
		[well_position+UP*0.45,Vector3(1.95,0.9,1.95),0.48],
		[well_position+UP*3.0,Vector3(2.9,0.29,1.58),0.48],
		[house_position+UP*1.6,Vector3(8.2,3.2,5.3),house_angle],
		[roof_position+UP*3.20,Vector3(9.5,0.18,8.0),house_angle],
		[roof_position+UP*0.23,Vector3(8.6,0.46,6.95),house_angle]
	]:
		var collider := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = dimensions[1]
		collider.shape = box
		collider.position = dimensions[0]
		collider.rotation.y = dimensions[2]
		props.add_child(collider)

func _chickens() -> void:
	for k in 3:
		var hen := Chicken.instantiate()
		add_child(hen)
		hen.scale = Vector3.ONE * (0.24 if k==0 else 0.155)
		hens.append(hen)
		var player: AnimationPlayer = hen.find_child("AnimationPlayer",true,false)
		player.get_animation("Walk").loop_mode = Animation.LOOP_LINEAR
		player.play("Walk")
		player.speed_scale = 0.84 + k*0.07

func _process(dt: float) -> void:
	time += dt
	hen_scare = maxf(0,hen_scare-dt)
	for k in hens.size():
		var hen := hens[k]
		var t := time*0.35 - k*0.67
		hen.position = Vector3(2.67 + cos(t)*1.25,0.015,1.2 + sin(t)*0.92)
		hen.rotation.y = atan2(-1.25*sin(t),0.92*cos(t))
		if hen_scare>0:
			hen.position += Vector3(1.0,0.41*absf(sin(hen_scare*13)),0.32*(k-1))*sin(hen_scare*PI/1.5)
			hen.rotation.y = PI/2 if hen_scare>0.75 else -PI/2
