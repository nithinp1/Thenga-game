## A self-contained snapshot of one shared yard. Unreliable snapshots replace
## older ones, so a late joiner or a dropped packet needs no event history.
extends RefCounted

enum W {PHASE, HEIGHT, ANGLE, YAW, PITCH, SPEED, TURN, GRIP, NEXT_HAND, ELAPSED,
	SWING, NUT, STEM, CONTACT_X, CONTACT_Y, CONTACT_Z, HOLD_TIME, CHARGE, CHARGING,
	FOLLOW, DROP, GROUND_X, GROUND_Z, PACE, CYCLE, STARTLE, FALLS, CAUGHT, PICKS,
	CATCHES, TRIMS, MANUAL, SAVES, DOWN, HELPER, WATER, WAKING, POURING,
	AIR_HEIGHT, AIR_SPEED, LANDING, TREE, SIZE}
const HEADER := 29
const FACE := 24
const NUT_SIZE := 8
const LEAF_SIZE := 8
const MAX_CREW := 4
const TREE_HEADER := 3 # sway around X and Z, then deliveries from this palm
var team
var job
var tree_stride := 0
var h
var targets := {}
var fruit_targets := {}
var current := PackedFloat32Array()
var serial := 0
var age := 0.0

func setup(owner) -> void:
	team = owner
	job = team.job
	tree_stride = TREE_HEADER+job.palm.nuts.size()*NUT_SIZE+job.palm.dry.size()*LEAF_SIZE
	h = team.h

func forget(slot: int) -> void:
	targets.erase(slot)

func _append_pose(buffer: PackedFloat32Array, code: float, part: Node3D) -> void:
	if not part:
		buffer.append_array(PackedFloat32Array([code,0,0,0,0,0,0,1]))
		return
	var p := part.global_position
	var q := part.global_basis.orthonormalized().get_rotation_quaternion()
	buffer.append_array(PackedFloat32Array([code,p.x,p.y,p.z,q.x,q.y,q.z,q.w]))

func pack() -> PackedFloat32Array:
	serial += 1
	var shoe: Vector3 = h.slipper.global_position if h.shoe_left>0 and is_instance_valid(h.slipper) else Vector3.ZERO
	var result := (2.0 if team.done else -1.0) if team.defeat else float(team.done)
	var data := PackedFloat32Array([
		serial,job.job_time,result,job.palm.time,job.yard.level_id,job.palms.size(),
		h.p.delivered,h.baskets,h.lost,h.bruised,h.mirrors_broken,h.dents,h.tiles,h.relays,
		float(job.yard.mirrors[0].visible),float(job.yard.mirrors[1].visible),
		job.yard.time,job.yard.hen_scare,h.warned,h.culprit,h.shoe_target,h.shoe_left,
		shoe.x,shoe.y,shoe.z,h.uncle.hits,float(h.uncle.preparing),float(h.uncle.angry),team.wait_for_bill])
	var u = h.uncle
	data.append_array(PackedFloat32Array([
		u.position.x,u.position.y,u.position.z,u.rotation.y,u.torso.position.y,
		u.torso.rotation.x,u.torso.rotation.z,u.head.rotation.x,u.head.rotation.z,
		u.mouth.scale.y,u.arms[0].rotation.x,u.arms[0].rotation.z,u.arms[1].rotation.x,
		u.arms[1].rotation.z,u.legs[0].position.y,u.legs[0].position.z,
		u.legs[1].position.y,u.legs[1].position.z,float(u.sandal.visible),u.paper.rotation.x,
		u.brows[0].rotation.z,u.brows[1].rotation.z,u.reaction,u.step_aside]))
	for slot in range(1,MAX_CREW+1):
		if not team.workers.has(slot):
			data.resize(data.size()+W.SIZE)
			continue
		var a = team.workers[slot]
		var stats: Dictionary = team.stats[slot]
		data.append_array(PackedFloat32Array([
			a.phase,a.height,a.angle,a.yaw,a.pitch,a.speed,a.turn_speed,float(a.braced),
			a.next_hand,a.elapsed,a.swing,a.swing_nut,a.swing_index,a.contact_point.x,
			a.contact_point.y,a.contact_point.z,a.hold_time,a.charge,float(a.charging),
			a.follow_through,float(a.dropping),a.ground.x,a.ground.z,a.pace,
			a.walking_cycle,a.startled,a.falls,a.caught,stats.cuts,stats.catches,stats.trims,float(a.manual),stats.saves,
			a.down.age if a.down else -1,a.down.helper if a.down else 0,
			a.down.poured if a.down else 0,a.down.waking if a.down else 0,a.pouring_for,
			a.air_height,a.air_speed,a.landing,a.palm.number]))
	for tree in job.palms: _pack_tree(data,tree)
	return data

func _pack_tree(data: PackedFloat32Array, palm) -> void:
	data.append_array(PackedFloat32Array([palm.rotation.x,palm.rotation.z,palm.delivered]))
	for i in palm.nuts.size():
		var fruit: MeshInstance3D = palm.nuts[i]
		var code := -1 if palm.attached(i) else (0 if fruit.visible else -2)
		# -3 is on the ground, ready to be picked up. Slots 5..8 carry
		# fruit that was already paid for, so it can only earn a basket bonus.
		var loose: bool = fruit.get_meta("loose",false)
		if loose: code = -3
		for slot in team.workers:
			if team.workers[slot].held==fruit: code = slot+MAX_CREW if loose else slot
		_append_pose(data,code,fruit if code in [0,-3] else null)
	for i in palm.dry.size():
		var cut: bool = palm.cut[i]
		_append_pose(data,float(cut),palm.dry[i].get_parent() if cut else null)

func _pose(data: PackedFloat32Array, i: int) -> Transform3D:
	var q := Quaternion(data[i+4],data[i+5],data[i+6],data[i+7])
	if q.length_squared()<0.1: q = Quaternion.IDENTITY
	return Transform3D(Basis(q.normalized()),Vector3(data[i+1],data[i+2],data[i+3]))

func read(data: PackedFloat32Array) -> void:
	var expected: int = HEADER+FACE+MAX_CREW*W.SIZE+tree_stride*job.palms.size()
	if data.size()!=expected or data[0]<=serial: return
	if data[4]!=job.yard.level_id or data[5]!=job.palms.size(): return
	for number in data:
		if not is_finite(number) or absf(number)>20000000: return
	serial = int(data[0])
	age = 0.0
	current = data
	job.job_time = data[1]
	team.defeat = data[2]<0 or data[2]==2
	job.yard.time = data[16]
	job.yard.hen_scare = data[17]
	h.baskets = int(data[7])
	h.lost = int(data[8])
	h.bruised = int(data[9])
	h.mirrors_broken = int(data[10])
	h.dents = int(data[11])
	h.tiles = int(data[12])
	h.relays = int(data[13])
	job.yard.mirrors[0].visible = data[14]>0
	job.yard.mirrors[1].visible = data[15]>0
	h.warned = data[18]
	h.culprit = int(data[19])
	h.shoe_target = int(data[20])
	h.shoe_left = data[21]
	if h.shoe_left>0 and not is_instance_valid(h.slipper):
		h.make_shoe()
		h.slipper.global_position = Vector3(data[22],data[23],data[24])
		job.sound.play("swing")
	elif h.shoe_left<=0 and is_instance_valid(h.slipper):
		h.slipper.queue_free()
		h.slipper = null
	h.uncle.hits = int(data[25])
	h.uncle.preparing = data[26]>0
	h.uncle.angry = data[27]>0
	team.wait_for_bill = data[28]
	var offset := HEADER+FACE
	for slot in range(1,MAX_CREW+1):
		if team.workers.has(slot):
			_set_worker(slot,data.slice(offset,offset+W.SIZE))
		offset += W.SIZE
	for tree in job.palms:
		_read_tree(tree,data,offset)
		offset += tree_stride
	if not team.has_world: animate(0.0)
	team.has_world = true
	if data[2]>0 and not team.done: team.finish()

func _read_tree(tree, data: PackedFloat32Array, offset: int) -> void:
	tree.time = data[3]
	tree.delivered = clampi(int(data[offset+2]),0,tree.nuts.size())
	offset += TREE_HEADER
	# A flat index also identifies airborne fruit while it changes hands.
	var start: int = tree.number*tree.nuts.size()
	for i in tree.nuts.size():
		_set_fruit(start+i,data,offset)
		offset += NUT_SIZE
	for i in tree.dry.size():
		if data[offset]>0:
			if not tree.cut[i]:
				var leaf: RigidBody3D = tree.sever(i,0)
				leaf.freeze = true
			tree.dry[i].get_parent().global_transform = _pose(data,offset)
		offset += LEAF_SIZE

func _set_worker(slot: int, data: PackedFloat32Array) -> void:
	var a = team.workers[slot]
	var palm = job.palms[clampi(int(data[W.TREE]),0,job.palms.size()-1)]
	var first: bool = not targets.has(slot) or a.palm!=palm
	a.palm = palm
	targets[slot] = data
	var phase := clampi(int(data[W.PHASE]),a.Phase.YARD,a.Phase.DONE)
	if phase==a.Phase.FALL and not a.fall:
		a.fall = a.Fall.new()
		a.fall.start(a)
	if phase not in [a.Phase.FALL,a.Phase.LAND]: a.fall = null
	var snap: bool = first or a.phase!=phase
	a.phase = phase
	a.delivered = int(current[6])
	a.speed = data[W.SPEED]
	a.turn_speed = data[W.TURN]
	a.braced = data[W.GRIP]>0
	a.next_hand = int(data[W.NEXT_HAND])
	a.elapsed = data[W.ELAPSED]
	a.swing = data[W.SWING]
	a.swing_nut = clampi(int(data[W.NUT]),-1,palm.nuts.size()-1)
	a.swing_index = clampi(int(data[W.STEM]),-1,palm.dry.size()-1)
	a.contact_point = Vector3(data[W.CONTACT_X],data[W.CONTACT_Y],data[W.CONTACT_Z])
	a.hold_time = data[W.HOLD_TIME]
	a.charge = data[W.CHARGE]
	a.charging = data[W.CHARGING]>0
	a.follow_through = data[W.FOLLOW]
	a.dropping = data[W.DROP]>0
	a.air_speed = data[W.AIR_SPEED]
	a.landing = data[W.LANDING]
	a.pace = data[W.PACE]
	a.walking_cycle = data[W.CYCLE]
	a.startled = data[W.STARTLE]
	a.falls = int(data[W.FALLS])
	a.caught = int(data[W.CAUGHT])
	if slot!=team.room.local_id: a.manual = data[W.MANUAL]>0
	team.stats[slot] = {"cuts":int(data[W.PICKS]),"catches":int(data[W.CATCHES]),"trims":int(data[W.TRIMS]),"saves":int(data[W.SAVES])}
	a.pouring_for = int(data[W.POURING])
	if data[W.DOWN]>=0:
		if not a.down:
			_move(a,data,1.0)
			a.start_ragdoll()
		# Send a starting pose and clock instead of ten animated joint transforms.
		if data[W.DOWN]>a.down.age: a.down.advance_time(data[W.DOWN]-a.down.age)
		a.down.helper = int(data[W.HELPER])
		a.down.poured = data[W.WATER]
		a.down.waking = data[W.WAKING]
		a._pose(0)
	elif a.down:
		a.down.clear(a)
		a.down = null
		snap = true
	if snap and not a.down:
		_move(a,data,1.0)
		a._pose(0)

func _set_fruit(i: int, data: PackedFloat32Array, offset: int) -> void:
	var fruit: MeshInstance3D = h.all_nuts[i]
	var owner := int(data[offset])
	if owner==-1: return
	fruit.set_meta("loose",owner==-3 or owner>MAX_CREW)
	if owner>MAX_CREW: owner -= MAX_CREW
	var actor = team.workers.get(owner)
	for worker in team.workers.values():
		if worker.held==fruit and worker!=actor: worker.held = null
	fruit.visible = owner!=-2
	if actor:
		fruit_targets.erase(i)
		if actor.held!=fruit:
			fruit.reparent(actor.body,true)
			actor.held = fruit
			actor.grab_start = fruit.position
	elif owner<=0:
		var target := _pose(data,offset)
		if fruit.get_parent()!=h:
			fruit.reparent(h,true)
			if not team.has_world or fruit.global_position.distance_to(target.origin)>1.7:
				fruit.global_transform = target
		if owner in [0,-3]: fruit_targets[i] = target
		else: fruit_targets.erase(i)

func _move(a, data: PackedFloat32Array, amount: float) -> void:
	a.ground = a.ground.lerp(Vector3(data[W.GROUND_X],0,data[W.GROUND_Z]),amount)
	a.angle = wrapf(lerp_angle(a.angle,data[W.ANGLE],amount),-PI,PI)
	a.height = lerpf(a.height,data[W.HEIGHT],amount)
	a.air_height = lerpf(a.air_height,data[W.AIR_HEIGHT],amount)
	if data[W.AIR_HEIGHT]<=0 and a.air_height<0.015: a.air_height = 0.0
	if a!=team.me or team.look_lock<=0 or amount==1.0:
		a.yaw = wrapf(lerp_angle(a.yaw,data[W.YAW],amount),-PI,PI)
		a.pitch = lerpf(a.pitch,data[W.PITCH],amount)

func _face(amount: float) -> void:
	var u = h.uncle
	var d := current.slice(HEADER,HEADER+FACE)
	u.position = u.position.lerp(Vector3(d[0],d[1],d[2]),amount)
	u.rotation.y = lerp_angle(u.rotation.y,d[3],amount)
	u.torso.position.y = d[4]
	u.torso.rotation.x = d[5]
	u.torso.rotation.z = d[6]
	u.head.rotation.x = d[7]
	u.head.rotation.z = d[8]
	u.mouth.scale.y = d[9]
	for i in 2:
		u.arms[i].rotation.x = d[10+i*2]
		u.arms[i].rotation.z = d[11+i*2]
		u.legs[i].position.y = d[14+i*2]
		u.legs[i].position.z = d[15+i*2]
		u.brows[i].rotation.z = d[20+i]
	u.sandal.visible = d[18]>0
	u.legs[0].get_child(0).visible = not u.sandal.visible
	u.paper.rotation.x = d[19]
	u.reaction = d[22]
	u.step_aside = d[23]

func animate(dt: float) -> void:
	if current.is_empty(): return
	age += dt
	var amount := 1.0 if dt==0 else 1.0-exp(-dt*29)
	var offset := HEADER+FACE+MAX_CREW*W.SIZE
	for tree in job.palms:
		tree.rotation.x = lerpf(tree.rotation.x,current[offset],amount)
		tree.rotation.z = lerpf(tree.rotation.z,current[offset+1],amount)
		tree.time = current[3]+minf(age,0.10)
		tree.animate_visitors()
		offset += tree_stride
	job.yard._process(dt)
	_face(amount)
	if h.shoe_left>0 and is_instance_valid(h.slipper):
		h.slipper.global_position = h.slipper.global_position.lerp(Vector3(current[22],current[23],current[24]),amount)
		h.slipper.rotate_object_local(Vector3.RIGHT,dt*16)
	for i in fruit_targets:
		var part: MeshInstance3D = h.all_nuts[i]
		part.global_transform = part.global_transform.interpolate_with(fruit_targets[i],amount)
	for slot in targets:
		if not team.workers.has(slot): continue
		var a = team.workers[slot]
		_move(a,targets[slot],amount)
		a.time += dt
		a.message_time = maxf(0,a.message_time-dt)
		a.calling = maxf(0,a.calling-dt)
		a.assist_time = maxf(0,a.assist_time-dt)
		if a.fall: a.fall.simulate(dt)
		if a.down: a.down.advance_time(dt)
		a._pose(dt)
	h.present(dt)
