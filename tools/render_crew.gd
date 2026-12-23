## Render a shareable sheet of the eight in-game costumes, without a match.
## godot --path game --audio-driver Dummy --script ../tools/render_crew.gd
extends SceneTree

const Body = preload("res://scripts/body.gd")
const Skins = preload("res://art/crew_skins.gd")
const SIZE := Vector2i(1620,1020)

class Pose:
	enum Phase {YARD}
	const LAND_TIME := 0.18
	var eyes := Node3D.new()
	var phase := Phase.YARD
	var pitch := 0.0
	var yaw := 0.0
	var walking_cycle := 0.0
	var pace := 0.0
	var air_height := 0.0
	var ground := Vector3.RIGHT
	var landing := 0.0
	var calling := 0.0
	var time := 0.0
	var braced := false
	var pouring_for := 0
	var crew
	var held
	var follow_through := 0.0

class Sheet extends Control:
	const BOLD = preload("res://ui/BarlowCondensed-ExtraBold.ttf")
	const TYPE = preload("res://ui/Barlow-SemiBold.ttf")
	const Styles = preload("res://art/crew_skins.gd")
	const PAPER := Color("fff4dc")
	const GOLD := Color("ffd161")
	var portraits: Array[Texture2D] = []

	func block(rect: Rect2, ink: Color, radius:=22) -> void:
		var card := StyleBoxFlat.new()
		card.bg_color = ink
		card.set_corner_radius_all(radius)
		draw_style_box(card,rect)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("092c27"))
		draw_string(BOLD,Vector2(54,101),"THENGA",HORIZONTAL_ALIGNMENT_LEFT,-1,88,GOLD)
		draw_line(Vector2(328,44),Vector2(328,100),Color("799f86"),2,true)
		draw_string(TYPE,Vector2(359,86),"Meet the crew",HORIZONTAL_ALIGNMENT_LEFT,-1,36,PAPER)
		draw_string(TYPE,Vector2(1070,82),"Pick your skin in the lobby",HORIZONTAL_ALIGNMENT_RIGHT,492,26,Color("abd9be"))
		for index in portraits.size():
			var at := Vector2(55+(index%4)*383,142+floorf(index/4.0)*424)
			var tint: Color = Styles.TAGS[index]
			var matte := Color("f9ebcd").lerp(tint,0.30)
			block(Rect2(at,Vector2(361,401)),matte,19)
			draw_circle(at+Vector2(180.5,171),142,tint.darkened(0.09),true,-1,true)
			draw_string(TYPE,at+Vector2(20,40),"%02d"%(index+1),HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color("21463a"))
			draw_texture_rect(portraits[index],Rect2(at,Vector2(361,331)),false)
			block(Rect2(at+Vector2(0,331),Vector2(361,70)),Color("15433a"),18)
			draw_rect(Rect2(at+Vector2(0,331),Vector2(361,27)),Color("15433a"))
			draw_string(BOLD,at+Vector2(22,378),Styles.NAMES[index].to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,35,PAPER)
			draw_circle(at+Vector2(321,366),15,Styles.SHIRTS[index],true,-1,true)
			draw_arc(at+Vector2(321,366),16,0,TAU,40,Styles.ACCENTS[index],3,true)

func _initialize() -> void:
	_render.call_deferred()

func _render() -> void:
	var page := SubViewport.new()
	page.size = SIZE
	page.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(page)
	var sheet := Sheet.new()
	sheet.size = SIZE
	page.add_child(sheet)
	for i in Skins.NAMES.size():
		sheet.portraits.append(_portrait(page,i))
	sheet.queue_redraw()
	for frame in 4: await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://../THENGA-Crew.png")
	var error := page.get_texture().get_image().save_png(path)
	print("Crew art  ",path,"  ",error_string(error))
	if error:
		quit(error)
		return
	page.queue_free()
	await process_frame
	await _guide()

func _studio(parent, resolution: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.size = resolution
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	parent.add_child(view)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffe2ca")
	env.ambient_light_energy = 0.62
	world.environment = env
	view.add_child(world)
	for spec in [[Vector3(-3,4,4),1.46,Color("fff6e8")],[Vector3(3,2,-2),1.34,Color("ffd598")],[Vector3(3,1,3),0.42,Color("bdedff")]]:
		var sun := DirectionalLight3D.new()
		view.add_child(sun)
		sun.light_energy = spec[1]
		sun.light_color = spec[2]
		sun.look_at_from_position(spec[0],Vector3.ZERO)
	return view

func _portrait(parent, index: int) -> Texture2D:
	var view := _studio(parent,Vector2i(722,662))
	var person := Node3D.new()
	view.add_child(person)
	var body := Body.new()
	person.add_child(body)
	body.position.z = -0.795
	body.dress(index,false)
	var pose := Pose.new()
	person.add_child(pose.eyes)
	pose.eyes.position.z = -0.135
	pose.pitch = -0.03+0.05*sin(1.7*index)
	pose.walking_cycle = index*2.1
	pose.pace = 0.23
	person.rotation.y = PI+0.36*cos(index*2.2)
	body.walk(pose)
	body.head.rotation.y -= 0.15*cos(index*2.2)
	body.head.rotation.z = 0.072*sin(2.7*index)
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.95
	cam.look_at_from_position(Vector3(0,-0.04,3),Vector3(0,-0.09,0))
	cam.current = true
	return view.get_texture()

class Guide extends Control:
	const BOLD = preload("res://ui/BarlowCondensed-ExtraBold.ttf")
	const TYPE = preload("res://ui/Barlow-SemiBold.ttf")
	const DARK := Color("092c27")
	const DARKER := Color("123d34")
	const INK := Color("133c33")
	const PAPER := Color("fff5de")
	const GOLD := Color("ffd263")
	const MINT := Color("89e6c5")
	var shots: Array[Texture2D] = []

	func panel(rect: Rect2, colour: Color, radius:=26) -> void:
		var box := StyleBoxFlat.new()
		box.bg_color = colour
		box.set_corner_radius_all(radius)
		draw_style_box(box,rect)

	func line(at: Vector2, words: String, px: int, colour: Color, font: Font=TYPE) -> void:
		draw_string(font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,colour)

	func action(at: Vector2, label: String, words: String) -> void:
		panel(Rect2(at-Vector2(0,31),Vector2(178,42)),INK,11)
		draw_string(TYPE,at+Vector2(0,-1),label,HORIZONTAL_ALIGNMENT_CENTER,178,23,PAPER)
		line(at+Vector2(197,0),words,25,INK)

	func card(n: int, top: int, background: Color, disc: Color, title: String, controls: Array) -> void:
		panel(Rect2(52,top,1176,315),background)
		draw_circle(Vector2(1043,top+157),132,disc,true,-1,true)
		draw_texture_rect(shots[n],Rect2(859,top+3,366,308),false)
		line(Vector2(86,top+57),"%02d    /    "%(n+1)+title,42,INK,BOLD)
		for i in controls.size():
			action(Vector2(86,top+111+i*53),controls[i][0],controls[i][1])

	func _draw() -> void:
		if shots.size()<3: return
		draw_rect(Rect2(Vector2.ZERO,size),DARK)
		line(Vector2(52,99),"THENGA",88,GOLD,BOLD)
		draw_line(Vector2(327,42),Vector2(327,99),Color("799f86"),2,true)
		line(Vector2(357,85),"How to play together",38,PAPER)
		draw_string(TYPE,Vector2(878,83),"WINDOWS    /    v"+str(ProjectSettings.get_setting("application/config/version")),HORIZONTAL_ALIGNMENT_RIGHT,350,23,MINT)
		panel(Rect2(52,137,1176,273),DARKER)
		line(Vector2(86,190),"PLAY FROM TWO HOMES",39,GOLD,BOLD)
		line(Vector2(86,234),"Install the same version on both PCs. Open THENGA, press M and choose Internet.",26,PAPER)
		line(Vector2(86,284),"HOST",24,MINT)
		line(Vector2(225,284),"Choose Host online, then Copy code. Send it privately to your friend.",26,PAPER)
		line(Vector2(86,327),"FRIEND",24,MINT)
		line(Vector2(225,327),"Copy the code, click Paste and choose Join room. Pick a skin.",26,PAPER)
		line(Vector2(86,375),"The host clicks Start job when both names appear. If the code fails, try Copy full code.",24,GOLD)
		card(0,434,Color("dcf3dd"),Color("93d9bc"),"CLIMB AND CUT",[
			["WASD  /  Shift","Walk or run right up to the palm. Press E to climb."],
			["W / S  ·  A / D","Climb or descend. Circle the trunk to avoid bees."],
			["Space","Brace for gusts or squirrels. Catch a slip."],
			["Left click","Cut and catch at the crown. Click again to throw."]])
		card(1,769,Color("ffedc3"),Color("f8c763"),"CATCH AND COLLECT",[
			["Hold right click","Raise empty hands to catch a pass."],
			["Space","Jump to meet a high throw."],
			["E","Pick up a loose coconut. Look up the trunk to climb."],
			["F  /  E","Face the basket. Walk over and press E to bank it."]])
		card(2,1104,Color("d8eaf0"),Color("86bed1"),"SAVE A TEAMMATE",[
			["Head hit","A direct hit knocks a player out."],
			["Right click","Put down anything in your hands."],
			["Hold E","Stand by their head and pour coconut water."],
			["R","Everyone down? The host can retry the job."]])
		line(Vector2(54,1490),"Meet the palm targets. Come down together. Host presses R to advance.",34,GOLD,BOLD)
		line(Vector2(54,1546),"T   Chat          Tab   Scores          1–4   Call out          Esc   Enable voice          Hold V   Talk",26,PAPER)

func _guide() -> void:
	var page := SubViewport.new()
	page.size = Vector2i(1280,1600)
	page.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(page)
	var art := Guide.new()
	art.size = page.size
	page.add_child(art)
	for i in 3: art.shots.append(_action_art(page,i))
	art.queue_redraw()
	for frame in 4: await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://../THENGA-Field-Guide.png")
	var error := page.get_texture().get_image().save_png(path)
	print("Field guide  ",path,"  ",error_string(error))
	quit(error)

func _fruit(parent, at: Vector3, tilt: float) -> void:
	var nut := MeshInstance3D.new()
	nut.mesh = preload("res://art/coconut.gd").make(0)
	nut.position = at
	nut.rotation = Vector3(0.18,0.25,tilt)
	parent.add_child(nut)

func _action_art(parent, index: int) -> Texture2D:
	var view := _studio(parent,Vector2i(732,616))
	var cam := Camera3D.new()
	view.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.current = true
	match index:
		0:
			var blade := MeshInstance3D.new()
			blade.mesh = preload("res://art/anatomy.gd").billhook()
			view.add_child(blade)
			blade.position = Vector3(0.03,-0.23,0)
			blade.rotation = Vector3(-0.065,0.26,-0.68)
			_fruit(view,Vector3(-0.113,-0.052,0.14),-0.38)
			cam.size = 0.81
			cam.look_at_from_position(Vector3(0,0.65,3),Vector3(0.033,0,0))
		1:
			var person := Node3D.new()
			view.add_child(person)
			var body := Body.new()
			person.add_child(body)
			body.position.z = -0.795
			body.dress(2,false)
			var pose := Pose.new()
			person.add_child(pose.eyes)
			pose.time = 1
			pose.eyes.position.z = -0.135
			pose.eyes.rotation.x = 0.61
			pose.pitch = 0.61
			pose.braced = true
			pose.air_height = 0.58
			person.rotation.y = PI-0.89
			body.catch_pose = 1.0
			body.walk(pose)
			_fruit(view,Vector3(-0.46,0.52,0.34),0.75)
			cam.size = 2.35
			cam.look_at_from_position(Vector3(0,0.25,5),Vector3(-0.108,-0.36,0))
		2:
			var patient := Node3D.new()
			view.add_child(patient)
			var head := preload("res://art/worker_head.gd").build(patient,4,Skins.SHIRTS[4])
			head.position = Vector3.ZERO
			patient.get_node("Collar").visible = false
			head.rotation = Vector3(-0.50,-0.1,-0.16)
			var water := preload("res://art/revive.gd").new()
			view.add_child(water)
			cam.size = 1.28
			cam.look_at_from_position(Vector3(0,1.03,3),Vector3(0.10,0.30,0))
			var pose := Pose.new()
			pose.eyes.free()
			water.show_water(Vector3.ZERO,1.31,0.61,pose,0.0)
			for i in 3:
				var star := water.stars[i]
				star.visible = true
				star.position = [Vector3(-0.29,0.24,0),Vector3(0.41,0.13,0),Vector3(-0.125,0.49,0)][i]
	return view.get_texture()
