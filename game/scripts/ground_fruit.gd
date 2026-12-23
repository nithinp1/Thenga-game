## A coconut changes hands without being counted twice. Only settled fruit
## enters the pickup list. Solo and the crew host use these same rules.
extends RefCounted

const REACH := 1.90
const AIM_ALLOWANCE := 0.245
const GRAB_BUFFER := 0.80
const SWEEP_SECONDS := 9.0
var harvest

func setup(owner) -> void:
	harvest = owner

func nearest(worker=null) -> MeshInstance3D:
	var best: MeshInstance3D
	var best_score := INF
	for nut in harvest.all_nuts:
		if not nut.get_meta("loose",false) or nut.get_parent()!=harvest: continue
		if not worker: return nut
		var gap: Vector3 = nut.global_position-worker.ground
		var distance := Vector2(gap.x,gap.z).length()
		if distance>REACH: continue
		# A deliberate look at one fruit wins over a slightly closer one.
		# Looking straight ahead still lets you scoop up the nearest fruit.
		var ray: Vector3 = nut.global_position-worker.eyes.global_position
		var forward: Vector3 = -worker.eyes.global_basis.z
		var miss := ray.cross(forward).length()
		var score := distance
		if ray.dot(forward)>0 and miss<AIM_ALLOWANCE:
			score = miss-1.0
		if score<best_score:
			best = nut
			best_score = score
	return best

func just_landed(worker) -> bool:
	# Allow E during the last little bounce, before the fruit settles.
	for flight in harvest.flying:
		if not flight.landed_safe: continue
		var gap: Vector3 = flight.fruit.global_position-worker.ground
		if Vector2(gap.x,gap.z).length()<=REACH: return true
	return false

func take(worker) -> bool:
	if worker.held or worker.airborne() or worker.down: return false
	var nut := nearest(worker)
	if not nut: return false
	worker.receive_pass(nut)
	return true

func put_down(worker) -> void:
	if not worker.collected(): return
	var nut: MeshInstance3D = worker.held
	worker.held = null
	worker.dropping = true
	worker.follow_through = 0.36
	nut.reparent(harvest,true)
	var spot: Vector3 = worker._inside_yard(worker.ground-worker.basis.z*0.48)
	nut.global_position = spot+Vector3.UP*harvest.Flight.RADIUS
	worker.effect.emit("thud")

func deposit(worker) -> void:
	if not worker.held or not worker.at_basket() or worker.airborne(): return
	var nut: MeshInstance3D = worker.held
	worker.held = null
	worker.charging = false
	worker.charge = 0
	worker.follow_through = 0.36
	worker.dropping = true
	nut.reparent(harvest,true)
	if nut.get_meta("loose",false):
		# The first landing has already advanced the order and paid for this nut.
		nut.set_meta("loose",false)
		harvest.baskets += 1
		harvest.last_result = "Basket bonus   +₹%d"%harvest.BASKET_BONUS
		harvest.result_time = 1.58
		harvest.play_impact("basket")
		if harvest.crew: harvest.crew.scored(worker.slot,"basket",harvest.yard.basket_position)
	else:
		harvest.impact("basket",harvest.yard.basket_position,-1,worker.slot,nut)
	harvest.in_basket(nut)
