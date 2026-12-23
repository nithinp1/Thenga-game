## Pose the limbs in tree space. A planted hand stays put during the
## pull, then lifts and reaches up while the other hand takes the weight.
extends Node3D

const Model = preload("res://art/anatomy.gd")
const Skins = preload("res://art/crew_skins.gd")
const UP = Vector3.UP
var skin := -1
var limbs: Array[Dictionary] = []
var closed := Model.hand(1.0,true)
var cupped := Model.cupped_hand()
var blade: MeshInstance3D
var shirt: MeshInstance3D
var draw_blade := 0.0
var catch_pose := 0.0
var last_walk_time := 0.0
var first_person := true
var head: Node3D
var mouth: Node3D

func _part(mesh: ArrayMesh, label: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

func _ready() -> void:
	for side in [-1.0,1.0]:
		var hand := Model.hand(side,false)
		limbs.append({
			"arm": _part(Model.arm_piece(false,side),"Sleeve"),
			"forearm": _part(Model.arm_piece(true,side),"Forearm"),
			"hand": _part(hand,"Hand"), "open":hand,
			"thigh": _part(Model.leg_piece(false),"Mundu"),
			"shin": _part(Model.leg_piece(true),"Shin"),
			"foot": _part(Model.foot(side),"Foot")
		})
	shirt = _part(Model.torso(),"Shirt and waist")
	blade = _part(Model.billhook(),"Billhook")

func dress(choice: int, local: bool) -> void:
	if choice==skin and first_person==local: return
	if not Skins.valid(choice): choice = 0
	skin = choice
	first_person = local
	# The armature and its pose stay intact when the player changes clothes.
	# Remove the old head and collar before creating the new named children.
	if head:
		for old in [head,shirt.get_node("Collar")]:
			shirt.remove_child(old)
			old.queue_free()
	var colour: Color = Skins.SHIRTS[choice]
	var accent: Color = Skins.ACCENTS[choice]
	shirt.mesh = Model.torso(colour,accent,choice)
	for i in 2:
		var side := 2.0*i-1.0
		limbs[i].arm.mesh = Model.arm_piece(false,side,colour,accent)
		limbs[i].forearm.mesh = Model.arm_piece(true,side,colour,accent)
	if not local:
		for part in get_children():
			if part is MeshInstance3D: part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	head = preload("res://art/worker_head.gd").build(shirt,choice,colour)
	mouth = head.get_node("Voice")
	set_down(false)

func set_down(down: bool) -> void:
	if not head: return
	head.visible = not first_person or down
	shirt.get_node("Collar").visible = head.visible
	if down:
		visible = true
		draw_blade = 0.0
		blade.visible = false
		for l in limbs: l.hand.mesh = l.open

func look_at_work(p) -> void:
	if not head: return
	var turn := 0.0 if p.phase==p.Phase.YARD else clampf(wrapf(p.yaw,-PI,PI),-1.1,1.1)
	head.basis = Basis(UP,turn)*Basis(Vector3.RIGHT,clampf(p.pitch,-0.85,1.03))*Basis(UP,PI)
	if p.crew:
		var speaking: bool = p.calling>0 or p.crew.speaking(p.slot)
		mouth.scale.y = 1.2+0.71*sin(p.time*25) if speaking else 0.55

func walk(p) -> void:
	var cycle: float = p.walking_cycle
	var pace: float = p.pace
	# Bend both knees in the air, then compress on landing while keeping
	# the feet at ground level. Reaching for a pass still controls the hands.
	var tuck := smoothstep(0.0,0.56,p.air_height)
	var settle := sin(PI*p.landing/p.LAND_TIME)
	var bend: float = p.pickup_bend() if p.held else 0.0
	var delta := clampf(p.time-last_walk_time,0.0,0.1)
	last_walk_time = p.time
	catch_pose = move_toward(catch_pose,1.0 if p.braced and not p.held else 0.0,delta*9.0)
	var bob := 0.023*pace*absf(sin(cycle))-0.064*settle-0.226*bend
	var waist := Vector3(0,-0.68,0.74)
	var lean := Basis(Vector3.BACK,sin(cycle)*0.029*pace)*Basis(Vector3.RIGHT,-0.32*bend)
	shirt.transform = Transform3D(lean,waist-lean*waist+Vector3.UP*bob)
	look_at_work(p)
	draw_blade = 0.0
	blade.visible = false
	for i in 2:
		var l := limbs[i]
		var side := 2.0*i-1.0
		var stride := side*sin(cycle)*pace
		var lift := maxf(0.0,side*cos(cycle))*pace
		var shoulder := shirt.transform*Vector3(side*0.187,-0.262,0.793)
		var hip := Vector3(side*0.106,-0.68+bob,0.74)
		var knee := Vector3(side*0.137,-1.097+lift*0.126,0.644+stride*0.156)
		var ankle := Vector3(side*0.155,-1.504+lift*0.17,0.765+stride*0.325)
		knee += Vector3(0,(0.123+side*0.036)*tuck-0.032*settle,-(0.141+side*0.052)*tuck-0.071*settle)
		knee += Vector3(side*0.07,-0.084,-0.205)*bend
		ankle += Vector3(0,0.137*tuck,(0.146-side*0.074)*tuck)
		_bone(l.thigh,hip,knee)
		_bone(l.shin,knee,ankle)
		l.foot.transform = Transform3D(Basis(UP,side*-0.12)*Basis(Vector3.RIGHT,lift*-0.48+tuck*0.43),ankle)
		var wrist := Vector3(side*0.263,-0.836+bob+absf(stride)*0.12,0.705-stride*0.32)
		wrist += Vector3(side*0.209,0.26,-0.195-side*0.19)*tuck
		var rotation_hand := Basis(Vector3.RIGHT,PI)*Basis(UP,-side*1.38)
		var view: Basis = p.eyes.basis
		var eye: Vector3 = p.eyes.position-position
		l.hand.mesh = l.open
		if catch_pose>0 and not p.held:
			var hands := eye+view*Vector3(side*0.302,-0.196,-0.515)
			var raised := view*Basis(Vector3.RIGHT,-0.71)*Basis(Vector3.BACK,-side*0.32)
			wrist = wrist.lerp(hands,smoothstep(0,1,catch_pose))
			rotation_hand = rotation_hand.slerp(raised,catch_pose)
		elif i==0 and p.held:
			l.hand.mesh = cupped
			var centre: Vector3 = eye+view*Vector3(-0.306,-0.175+bob*0.77,-0.536+0.06*p.charge)
			var place := smoothstep(0.0,0.225,p.hold_time)
			if p.collected(): place = smoothstep(0.045,p.SCOOP_TIME,p.hold_time)
			p.held.position = p.grab_start.lerp(centre,place)+Vector3.UP*(0.076*sin(PI*place))
			rotation_hand = view*Basis(Vector3.FORWARD,0.20)
			p.held.basis = rotation_hand*Basis(Vector3.RIGHT,0.32)
			wrist = p.held.position+rotation_hand*Vector3(-0.039,-0.133,-0.039)
		elif i==0 and p.follow_through>0:
			var t: float = p.follow_through/0.36
			wrist = wrist.lerp(eye+view*Vector3(-0.116,-0.162,-0.64),smoothstep(0,0.65,t))
			rotation_hand = view
		elif i==1 and p.pouring_for!=0 and p.crew and p.crew.workers.has(p.pouring_for):
			var mate = p.crew.workers[p.pouring_for]
			if mate.down and is_instance_valid(mate.down.kit):
				var shell: Vector3 = to_local(mate.down.kit.half.global_position)
				wrist = shoulder+(shell-shoulder).limit_length(0.71)
				rotation_hand = Basis(Vector3.RIGHT,PI*0.63)
		elif i==1 and p.calling>0:
			wrist = shoulder+Vector3(0.23+0.13*sin(p.time*15),0.477,-0.234)
			rotation_hand = Basis(Vector3.BACK,sin(p.time*15)*0.42)
		# Long pickups pull the coconut in toward the hand. Neither forearm
		# can be stretched all the way to a distant starting position.
		if bend>0.0 or p.held or catch_pose>0:
			wrist = shoulder+(wrist-shoulder).limit_length(0.765)
		var elbow := _elbow(shoulder,wrist,Vector3(side*0.61,-1.0,0.6))
		_bone(l.arm,shoulder,elbow)
		_bone(l.forearm,elbow,wrist)
		l.hand.transform = Transform3D(rotation_hand,wrist)

func _bone(part: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var v := b-a
	part.transform = Transform3D(Basis(Quaternion(UP,v.normalized())).scaled_local(Vector3(1,v.length(),1)),a)

func _elbow(a: Vector3, b: Vector3, hint: Vector3) -> Vector3:
	var line := (b-a).normalized()
	var bend := (hint-line*hint.dot(line)).normalized()
	var depth := sqrt(maxf(0.007,0.335*0.335-0.25*b.distance_squared_to(a)))
	return (a+b)*0.5+bend*depth

func animate(p, dt: float) -> void:
	shirt.transform = Transform3D.IDENTITY
	var climbing: bool = p.phase == p.Phase.CLIMB
	var loose: bool = p.phase in [p.Phase.SLIP,p.Phase.FALL]
	var helping: bool = p.crew!=null and p.assist_time>0 and not p.held and p.swing<=0
	var draw: bool = p.at_crown() and not helping and (p.swing>0.0 or (not p.held and p.follow_through<=0 and (p.palm.remaining()>0 or p.nearest_nut()>=0)))
	draw_blade = move_toward(draw_blade,1.0 if draw else 0.0,dt*7.5)
	blade.visible = draw_blade > 0.4
	var radius: float = p.palm.radius(p.height+p.EYE_LEVEL)
	var stride: float = p.height/p.HAND_STEP
	var side_stride: float = p.angle*12.0/TAU
	var side_weight := clampf(absf(p.turn_speed)/p.TURN_SPEED,0.0,1.0)
	var breath: float = 0.008*sin(p.time*2.52)
	for i in 2:
		var l := limbs[i]
		var side := 2.0*i-1.0
		var phase := fposmod(stride+i,2.0)
		var lift := sin(PI*minf(phase,1.0)) if climbing else 0.0
		var plant := 2.0*smoothstep(0.0,1.0,phase)-phase-0.5
		var reach: float = plant*p.HAND_STEP*0.68
		if p.braced or not climbing:
			lift = 0.0
			reach *= 0.38
		var shoulder := Vector3(side*0.195,-0.26+breath,0.793)
		var ring_phase := fposmod(side_stride+i,2.0)
		var shuffle := side_weight*sin(PI*minf(ring_phase,1.0))
		var orbit := side_weight*(2.0*smoothstep(0,1,ring_phase)-ring_phase-0.5)*TAU/12.0
		lift = maxf(lift,0.74*shuffle)
		var contact_angle := side*0.81+orbit
		var rotation_hand := Basis(UP,contact_angle)*Basis(Vector3.RIGHT,-0.038)
		var wrist_level := -0.106+reach
		var y: float = p.height+p.EYE_LEVEL
		var curve: Vector3 = Basis(UP,-p.angle)*(p.palm.core(y+wrist_level)-p.palm.core(y))
		var wrist: Vector3 = curve+Basis(UP,contact_angle).z*(radius+0.038+lift*0.096)
		if loose:
			wrist += Vector3(side*0.167,0.1+side*0.132*sin(p.time*15.0),0.08)
			rotation_hand = Basis(Vector3.BACK,side*-0.31)
		if i==0:
			# The left hand closes under the fruit just as the blade cuts the stem.
			var catching: bool = p.swing_nut>=0 and p.swing>0.0 and not p.held
			l.hand.mesh = cupped if p.held or catching else l.open
			if p.held or catching or p.follow_through>0.0:
				var eye: Basis = p.eyes.basis
				var centre: Vector3 = p.eyes.position+eye*Vector3(-0.332-p.charge*0.046,-0.157+breath,-0.516+p.charge*0.055)
				var hand_basis := eye*Basis(Vector3.FORWARD,0.25)
				var mix_in := 1.0
				if catching:
					centre = to_local(p.palm.nuts[p.swing_nut].global_position)
					mix_in = smoothstep(0.0,p.CONTACT,p.swing)
				elif p.held:
					var catch_t := smoothstep(0.0,0.316,p.hold_time)
					centre = p.grab_start.lerp(centre,catch_t)
					p.held.position = centre
					p.held.basis = hand_basis*Basis(Vector3.RIGHT,0.31)
				else:
					var trail: float = 1.0-p.follow_through/0.36
					if p.dropping:
						centre -= eye.y*0.18*sin(PI*trail)
					else:
						var extend := smoothstep(0.0,0.33,trail)*(1.0-smoothstep(0.44,0.90,trail))
						centre = centre.lerp(p.eyes.position-eye.z*0.64,extend)
					mix_in = 1.0-smoothstep(0.34,1.0,trail)
				wrist = wrist.lerp(centre+hand_basis*Vector3(-0.039,-0.131,-0.039),mix_in)
				rotation_hand = rotation_hand.slerp(hand_basis,mix_in)
		if i==1:
			l.hand.mesh = closed if blade.visible else l.open
			var resting := Vector3(0.328,-0.036+breath,0.407)
			wrist = wrist.lerp(resting,draw_blade)
			rotation_hand = rotation_hand.slerp(Basis.from_euler(Vector3(-0.41,-0.36,0.12)),draw_blade)
			if p.swing>0.0:
				# Drive the edge through the selected stem at the contact frame.
				var strike := smoothstep(0.053,p.CONTACT,p.swing) * (1.0-smoothstep(p.CONTACT+0.051,p.SWING_TIME,p.swing))
				var pull := sin(PI*minf(1.0,p.swing/0.133))
				var target: Vector3 = p.contact_point
				var hit := Basis.from_euler(Vector3(-0.46,0.25,0.68))
				wrist = wrist.lerp(target-hit*Vector3(-0.054,0.39,-0.03),strike)
				wrist += Vector3(0.112,0.076,0.055)*pull
				rotation_hand = rotation_hand.slerp(hit,strike)*Basis(Vector3.BACK,-0.57*pull)
			blade.transform = Transform3D(rotation_hand,wrist)
		if helping and (p.assist_point.x>=0)==(i==1):
			var extension := sin(PI*clampf(p.assist_time/p.ASSIST_TIME,0,1))
			var support: Vector3 = shoulder+(p.assist_point-shoulder).limit_length(0.65)
			wrist = wrist.lerp(support,extension)
			rotation_hand = rotation_hand.slerp(Basis(Vector3.BACK,-side*0.85),extension)
		l.hand.transform = Transform3D(rotation_hand,wrist)
		var elbow := _elbow(shoulder,wrist,Vector3(side*0.85,-1.0,0.14))
		_bone(l.arm,shoulder,elbow)
		_bone(l.forearm,elbow,wrist)
		var hip := Vector3(side*0.109,-0.657,0.714)
		var knee := Vector3(side*0.285,-0.902-reach*0.56,0.42)
		var ankle := Vector3(side*(radius+0.012),-1.358-reach,0.247+0.036*shuffle)
		ankle = ankle.rotated(UP,-orbit*0.55)
		if loose:
			ankle += Vector3(side*0.17,-0.04,0.17*cos(p.time*11))
		_bone(l.thigh,hip,knee)
		_bone(l.shin,knee,ankle)
		l.foot.transform = Transform3D(Basis(UP,side*0.21)*Basis(Vector3.RIGHT,0.44),ankle)
