## One detached coconut. The path is integrated after release only.
## Small substeps let fast throws hit the narrow mirrors between frames.
extends RefCounted

const RADIUS := 0.123
const GRAVITY := 9.81
# Retain part of the normal speed and bleed tangential speed to friction.
# Limit hard rebounds so a charged throw stays inside a playable yard.
const EARTH_RESTITUTION := 0.435
const GRASS_RESTITUTION := 0.36
const MAX_REBOUND := 5.15
const MIN_REBOUND := 0.76
const ROLL_DRAG := 3.85
const SIDE_RESTITUTION := 0.48
const STEP_RATE := 180.0
var fruit: MeshInstance3D
var velocity: Vector3
var path_position: Vector3
var hand_offset: Vector3
var reported := false
var landed_safe := false
var sender := 1
var stopped := false
var bark_hit := false
var airborne := 0.0
var bounces := 0
var rolling := false

func _init(nut: MeshInstance3D, origin: Vector3, speed: Vector3) -> void:
	fruit = nut
	path_position = origin
	hand_offset = fruit.global_position-origin
	velocity = speed

func advance(dt: float, harvest) -> void:
	# Follow the short sweep out of the hand without changing the launch aim.
	fruit.global_position = path_position
	var steps := maxi(1,ceili(dt*STEP_RATE))
	for i in steps:
		if stopped: break
		_step(dt/steps,harvest)
	path_position = fruit.global_position
	if airborne<0.115 and not reported and not bark_hit:
		fruit.global_position += hand_offset*(1.0-smoothstep(0.0,0.115,airborne))

func _step(dt: float, harvest) -> void:
	var yard = harvest.yard
	var host = harvest.uncle
	airborne += dt
	var at := fruit.global_position+velocity*dt
	if rolling:
		velocity = velocity.move_toward(Vector3.ZERO,ROLL_DRAG*dt)
		if velocity.length_squared()<0.0025:
			stopped = true
			return
		fruit.global_rotate(Vector3.UP.cross(velocity).normalized(),dt*velocity.length()/RADIUS)
	else:
		at.y -= 0.5*GRAVITY*dt*dt
		velocity.y -= GRAVITY*dt
		fruit.rotate_object_local(Vector3(0.82,0.3,0.41).normalized(),dt*minf(11.0,velocity.length()*1.4))
	fruit.global_position = at
	var plane := Vector3(at.x,0,at.z)
	var tree = harvest.closest(plane)
	# Collide with any trunk, including the flare at its base. Test the
	# nearest root first so distant palms cost no mesh or ray queries.
	if plane.distance_squared_to(tree.position)<2.56 and at.y<10.56:
		_bark(tree,harvest)
		at = fruit.global_position
		plane = Vector3(at.x,0,at.z)
	if not reported:
		if absf(at.x)>9.0 or at.z>9.0 or at.z< -11.0 or airborne>5.0:
			_impact("outside",harvest)
			stopped = true
			fruit.visible = false
			return
		var roof: Vector3 = (at-yard.roof_position).rotated(Vector3.UP,-yard.house_angle)
		var roof_height := 5.22-2.14*maxf(absf(roof.z)/4.0,(absf(roof.x)-1.7)/3.05)
		if absf(roof.x)<4.75 and absf(roof.z)<4.0 and at.y<roof_height+RADIUS:
			fruit.global_position.y = roof_height+RADIUS
			_impact("roof",harvest)
			stopped = true
			return
		if plane.distance_to(yard.well_position)<1.15 and at.y<=3.22 and absf(at.z-yard.well_position.z)<0.89:
			_impact("well",harvest)
			velocity = Vector3(1.1,0.44,0.54)
			return
		if harvest.crew and harvest.crew.intercept(self,at): return
		if at.y<2.5:
			# Body and head move with the customer. A throw can miss if he walks on.
			var head: Vector3 = host.head.global_position
			if at.distance_to(head)<0.354 or (plane.distance_to(host.position*Vector3(1,0,1))<0.405 and at.y>0.12 and at.y<head.y):
				_impact("uncle",harvest)
				velocity = (at-head).normalized()*2.1+Vector3(0.43,2.7,0.4)
				return
			for j in yard.mirrors.size():
				var mirror: MeshInstance3D = yard.mirrors[j]
				if mirror.visible and mirror.global_position.distance_to(at)<0.268:
					_impact("mirror",harvest,j)
					velocity = Vector3(-1.5,1.6,0.68)
					return
			var local_bike: Vector3 = (at-yard.scooter_position).rotated(Vector3.UP,-yard.scooter_angle)
			if absf(local_bike.x)<0.95 and absf(local_bike.z)<0.364 and at.y<1.02:
				_impact("scooter",harvest)
				velocity = Vector3(-1.4,1.46,-0.93)
				return
			if plane.distance_to(yard.basket_position)<0.62 and at.y<0.51:
				_impact("basket",harvest)
				harvest.in_basket(fruit)
				stopped = true
				return
			for hen in yard.hens:
				if at.distance_to(hen.global_position+Vector3.UP*0.164)<0.34:
					_impact("chickens",harvest)
					velocity = Vector3(0.54,1.78,-0.54)
					return
	if at.y<=RADIUS and not rolling:
		_ground(harvest,plane)
	if reported: _contain(yard)

func _ground(harvest, plane: Vector3) -> void:
	fruit.global_position.y = RADIUS
	var impact_speed := maxf(0.0,-velocity.y)
	if not reported:
		_impact("yard",harvest)
	elif impact_speed>1.4:
		harvest.rebound(fruit,impact_speed)
	var tree = harvest.closest(plane)
	var grass := plane.distance_to(tree.position)>3.6
	var restitution := GRASS_RESTITUTION if grass else EARTH_RESTITUTION
	var rise := minf(MAX_REBOUND,impact_speed*restitution)
	# The husk squashes and spins. Small hops turn into rolling contact.
	velocity.y = 0.0
	velocity *= 0.65 if grass else 0.74
	if rise<MIN_REBOUND:
		rolling = true
		return
	velocity.y = rise
	bounces += 1

func _deflect(normal: Vector3) -> void:
	var inward := velocity.dot(normal)
	if inward<0: velocity -= normal*(1.0+SIDE_RESTITUTION)*inward

func _bark(tree, harvest) -> void:
	var at := fruit.global_position
	var local: Vector3 = tree.to_local(at)
	var axis: Vector3 = tree.to_global(tree.core(maxf(RADIUS,local.y)))
	var offset := Vector3(at.x-axis.x,0,at.z-axis.z)
	var clearance: float = tree.radius(maxf(RADIUS,local.y))+RADIUS+0.017
	if offset.length_squared()>=clearance*clearance: return
	var outward := offset.normalized() if not offset.is_zero_approx() else Vector3.BACK
	fruit.global_position += outward*(clearance-offset.length())
	_deflect(outward)
	if not reported and not bark_hit and at.y>0.38:
		velocity += outward*1.18
		harvest.sound.play("knock")
		if harvest.crew: harvest.crew.tell(sender,"Off the trunk!",0.9)
		else: harvest.p.say("Off the trunk!",0.9)
		harvest.get_parent()._chips(fruit.global_position,Color("c49349"))
		bark_hit = true

# After the first impact, solid props still stop a rolling nut. Nothing
# here can charge for damage or turn a rebound into a second delivery.
func _contain(yard) -> void:
	var at := fruit.global_position
	var x := clampf(at.x,-8.63,8.63)
	var z := clampf(at.z,-10.58,8.63)
	if x!=at.x: _deflect(Vector3.RIGHT*signf(x-at.x))
	if z!=at.z: _deflect(Vector3.BACK*signf(z-at.z))
	fruit.global_position = Vector3(x,at.y,z)
	_box(yard.house_position,yard.house_angle,Vector2(4.47,3.55))
	if at.y<1.12:
		_box(yard.scooter_position,yard.scooter_angle,Vector2(1.02,0.48))
		_disc(yard.well_position,1.29)
	if at.y<0.58: _disc(yard.basket_position,0.7)

func _disc(centre: Vector3, radius: float) -> void:
	var v := fruit.global_position-centre
	v.y = 0
	if v.length_squared()>=radius*radius: return
	var normal := v.normalized() if not v.is_zero_approx() else Vector3.BACK
	fruit.global_position += normal*(radius-v.length())
	_deflect(normal)

func _box(centre: Vector3, heading: float, half: Vector2) -> void:
	var v := (fruit.global_position-centre).rotated(Vector3.UP,-heading)
	var dx := half.x-absf(v.x)
	var dz := half.y-absf(v.z)
	if minf(dx,dz)<=0: return
	var normal := Vector3.RIGHT*(1 if v.x>=0 else -1) if dx<dz else Vector3.BACK*(1 if v.z>=0 else -1)
	normal = normal.rotated(Vector3.UP,heading)
	fruit.global_position += normal*minf(dx,dz)
	_deflect(normal)

func _impact(kind: String, harvest, index:=-1) -> void:
	reported = true
	landed_safe = kind in ["yard","mirror","scooter"]
	harvest.impact(kind,fruit.global_position,index,sender,fruit)
