@tool
## One recognisable landmark per property. Scenery sits at the edges of
## the working yard, leaving the paths between palms clear.
extends RefCounted

const Route = preload("res://scripts/route.gd")
const MeshBuilder = preload("res://art/mesh_builder.gd")
const Plants = preload("res://art/foliage.gd")
const UP := Vector3.UP
const WOOD := Color("77432b")
const COIR := Color("c89351")
const LEAF := Color("416f30")

static func build(yard) -> void:
	var m := MeshBuilder.new()
	match yard.level_id:
		Route.Stop.MANGO: _mango(m)
		Route.Stop.FERRY: _ferry(m,yard)
		Route.Stop.COIR: _coir(m)
		Route.Stop.MONSOON:
			_rain(yard)
			_umbrellas(m)
		Route.Stop.FESTIVAL: _festival(m,yard)
	m.attach(yard,"Local landmark")

static func _mango(m) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 308
	var base := Vector3(-9.5,0,1.24)
	var fork := base+Vector3(0.6,3.22,0.2)
	m.rod(base,fork,0.44,WOOD,0.24,14)
	for i in 13:
		var arm := Plants.radial(i*2.4)
		var middle := fork+arm*1.1+UP*0.42
		var top := middle+arm*rng.randf_range(0.73,2.31)+UP*rng.randf_range(0.69,2.8)
		m.rod(fork,middle,0.15,WOOD,0.112)
		m.rod(middle,top,0.112,WOOD,0.048)
		for k in 5:
			var tip := top+Plants.radial(k*2.4)*1.1
			m.oval(tip,Vector3(1.32,1.17,1.23),LEAF.lerp(Color("99bc31"),rng.randf()),10,7)
			var fruit := tip-UP*rng.randf_range(1.04,1.45)
			m.rod(tip,fruit,0.014,LEAF)
			for j in 2:
				m.oval(fruit+Vector3(j*0.124,-0.114*j,0),Vector3(0.093,0.144,0.087),Color("ffb526").lerp(Color("f6801a"),rng.randf()),9,6,Basis(Vector3.BACK,0.46))

static func _ferry(m, yard) -> void:
	var water := MeshBuilder.new()
	for i in 48:
		for j in 68:
			var p := Vector3(9.05+i*0.375,0.06,-22.5+j*0.66)
			var a := Vector3.RIGHT*0.375
			var b := Vector3.BACK*0.66
			water.quad(p,p+a,p+a+b,p+b,Color.WHITE)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/backwater.gdshader")
	water.attach(yard,"Backwaters",mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 22:
		m.box(Vector3(9.4+i*0.21,0.35,1.8),Vector3(0.201,0.101,2.23),WOOD.lightened(0.09*(i%3)))
	for z in [0.78,2.82]:
		for x in [9.65,11.75,13.67]:
			var post := Vector3(x,0,z)
			m.rod(post,post+UP*1.12,0.094,WOOD)
			for i in 4:
				m.rod(post+UP*(0.86+i*0.049),post+UP*(0.899+i*0.049),0.108,COIR)
	for k in 3:
		var centre: Vector3 = [Vector3(14.88,0.085,1.6),Vector3(20.4,0.08,-5.4),Vector3(22.5,0.08,6.1)][k]
		m.frame = Transform3D(Basis(UP,[0.08,-0.56,0.84][k]),centre)
		_canoe(m,k==1)
	m.frame = Transform3D.IDENTITY
	# A cantilever net and its stone counterweights beside the landing.
	var pivot := Vector3(9.95,3.58,-4.61)
	for side in [-1,1]:
		m.rod(pivot+Vector3(-0.64,-3.58,side*1.15),pivot,0.132,WOOD,0.084)
		var edge := pivot+Vector3(6.5,-2.02,side*3.61)
		m.rod(pivot,edge,0.105,COIR,0.048)
		m.rod(pivot+Vector3(0,2.74,0),edge,0.016,WOOD)
	m.rod(pivot+Vector3(0,2.74,0),pivot-Vector3(1.53,-0.68,0),0.047,WOOD)
	m.rod(pivot,pivot+UP*2.74,0.066,WOOD)
	m.rod(pivot,pivot+Vector3(-1.53,0.68,0),0.143,WOOD)
	for i in 5:
		var knot := pivot+Vector3(-1.34+i*0.182,0.55-i*0.079,0)
		m.rod(knot,knot-UP*1.43,0.012,WOOD)
		m.oval(knot-UP*1.43,Vector3(0.112,0.21,0.12),Color("484536"))
	for i in 25:
		var v := i/12.0-1.0
		for j in 10:
			var a := j/10.0
			var b := (j+1)/10.0
			m.rod(_net(pivot,a,v),_net(pivot,b,v),0.008,Color("644638"),-1,4,false)
			if i<24: m.rod(_net(pivot,b,v),_net(pivot,b,v+1.0/12),0.009,Color("644638"),-1,4,false)

static func _net(pivot: Vector3, t: float, side: float) -> Vector3:
	return pivot+Vector3(6.5*t,-2.02*t-(1.0-side*side)*1.18*sin(2.28*t),3.61*t*side)

static func _canoe(m, covered: bool) -> void:
	var hull := Color("312221")
	for k in 28:
		var t := k/14.0-1.0
		var u := (k+1)/14.0-1.0
		var a := Vector3(0.75*(1.01-t*t),0.46+0.66*pow(t,6),4.6*t)
		var b := Vector3(0.75*(1.01-u*u),0.46+0.66*pow(u,6),4.6*u)
		var c := a*Vector3(0,0,1)
		var d := b*Vector3(0,0,1)
		for side in [-1,1]:
			var reflect := Vector3(side,1,1)
			m.quad(a*reflect,b*reflect,d,c,hull)
			m.rod(a*reflect,b*reflect,0.047,Color("e18443"))
			m.rod(a*reflect-UP*0.084,b*reflect-UP*0.084,0.025,Color("f7ca56"))
		if k%4==2: m.box(a*Vector3(0,1,1)-UP*0.071,Vector3(2*a.x,0.12,0.27),WOOD)
	if covered:
		for i in 19:
			var a := i*PI/19
			var b := (i+1)*PI/19
			var v := Vector3(0.92*cos(a),0.67+1.53*sin(a),2.4)
			var w := Vector3(0.92*cos(b),0.67+1.53*sin(b),2.4)
			var back := Vector3(1,1,-1)
			m.quad(v,w,w*back,v*back,COIR.lightened(0.11*(i%3)))
			m.rod(v,w,0.045,WOOD)
			m.rod(v*back,w*back,0.045,WOOD)

static func _coir(m) -> void:
	# Rope wheels, spindles and a rack of freshly dyed cotton.
	for z in [-6.83,3.85]:
		var hub := Vector3(-8.49,1.15,z)
		for side in [-1,1]:
			m.rod(hub+Vector3(0,-1.15,0.68*side),hub,0.089,WOOD)
		m.rod(hub-Vector3.RIGHT*0.46,hub+Vector3.RIGHT*0.47,0.095,WOOD)
		for i in 32:
			var a := Vector3(0,cos(i*TAU/32),sin(i*TAU/32))
			var b := Vector3(0,cos((i+1)*TAU/32),sin((i+1)*TAU/32))
			for band in 6:
				var c := hub+Vector3.RIGHT*(band-2.5)*0.06
				m.rod(c+a,c+b,0.048,COIR if band in [1,2,3,4] else WOOD,-1,6,false)
			if i%4==0: m.rod(hub,hub+a,0.036,WOOD)
		for i in 24:
			var p := hub+Vector3(0.22, -1.05+0.132*(i%4),1.58+0.224*(i/4))
			m.oval(p,Vector3(0.201,0.156,0.177),COIR.darkened(0.06*(i%7)))
	var tones := [Color("f07836"),Color("218a91"),Color("ffe7ae"),Color("b73854"),Color("5c7ec2")]
	for z in [-7.84,-0.12,7.6]:
		m.rod(Vector3(-8.65,0,z),Vector3(-8.65,3.65,z),0.078,WOOD)
	for j in 12:
		var v := Vector3(-8.64,3.55,-7.84+j*1.286)
		m.rod(v,v+Vector3.BACK*1.286,0.017,WOOD)
		for k in 12:
			var a := v+Vector3(0.062*cos(k*1.54),0,k*0.088)
			var b := v+Vector3(0.062*cos((k+1)*1.54),0,(k+1)*0.088)
			var tint: Color = tones[j%tones.size()]
			m.quad(a,b,b-UP*1.14,a-UP*1.14,tint)
			m.quad(a-UP*1.14,b-UP*1.14,b-UP*1.21,a-UP*1.21,COIR)
			m.quad(a-UP*1.21,b-UP*1.21,b-UP*1.32,a-UP*1.32,tint)

static func _rain(yard) -> void:
	if Engine.is_editor_hint(): return
	var drops := CPUParticles3D.new()
	drops.amount = 2150
	drops.position = Vector3(-1,14.3,0)
	drops.lifetime = 1.22
	drops.preprocess = 1.25
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drops.emission_box_extents = Vector3(12.0,0.4,13.5)
	drops.direction = Vector3(0.13,-1,0.02)
	drops.spread = 1.5
	drops.gravity = Vector3(0,-1.1,0)
	drops.initial_velocity_min = 12.6
	drops.initial_velocity_max = 14.3
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.006,0.142,0.005)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.73,0.86,1.0,0.32)
	mesh.material = material
	drops.mesh = mesh
	yard.add_child(drops)

static func _umbrellas(m) -> void:
	for k in 4:
		var base := Vector3(8.51,0,-8.64+k*2.38)
		var top := base+UP*(2.6+0.165*(k%2))
		m.rod(base,top,0.038,WOOD)
		for i in 12:
			var a := Plants.radial(i*TAU/12)
			var b := Plants.radial((i+1)*TAU/12)
			var c := top-UP*0.51+a*1.16
			var d := top-UP*0.51+b*1.16
			var tint := Color("ffe588") if i%2 else (Color("e15740") if k%2 else Color("149880"))
			m.tri(top,c,d,tint)
			m.tri(c,d,c.lerp(d,0.5)-UP*0.17,tint)
			m.rod(top,c,0.014,WOOD)

static func _festival(m, yard) -> void:
	var lamps := MeshBuilder.new()
	var colours := [Color("ff8133"),Color("ffdf58"),Color("fff7ce"),Color("f24461")]
	var posts := [Vector3(-8.4,4.7,-9.4),Vector3(0,5.6,-9.4),Vector3(8.4,4.7,-9.4),
		Vector3(8.4,4.4,0),Vector3(8.4,4.7,8.5),Vector3(0,4.3,8.5),Vector3(-8.4,4.7,8.5),Vector3(-8.4,4.4,0)]
	for i in posts.size():
		var a: Vector3 = posts[i]
		var b: Vector3 = posts[(i+1)%posts.size()]
		m.rod(a*Vector3(1,0,1),a,0.064,WOOD)
		var prev := a
		for j in 25:
			var f := (j+1)/25.0
			var p := a.lerp(b,f)-UP*(1.23*sin(f*PI))
			m.rod(prev,p,0.013,WOOD)
			prev = p
			var length := 0.32 if j%5==2 else 0.075
			m.rod(p,p-UP*length,0.013,WOOD)
			var radius := Vector3(0.126,0.182,0.126) if j%5==2 else Vector3.ONE*0.053
			lamps.oval(p-UP*(length+radius.y),radius,colours[j%4])
		if i%2:
			var glow := OmniLight3D.new()
			glow.position = a-UP*0.76
			glow.light_color = Color("ff9a3c")
			glow.light_energy = 2.2
			glow.omni_range = 8.7
			yard.add_child(glow)
	# Round floral carpet built with alternating rows of petals.
	var centre := Vector3(0,0.008,3.73)
	for ring in 13:
		var steps := 12+8*ring
		for i in steps:
			var a := i*TAU/steps
			var r := 0.108*ring
			var c := ring if ring<4 or ring>10 else (2 if sin(8*a)>0.1*(ring-7) else 3)
			m.oval(centre+Plants.radial(a)*r,Vector3(0.076,0.026,0.079),colours[c%4],5,3)
	var gold := lamps.material()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamps.attach(yard,"Festoon lights",gold).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
