## Capture the five actual yards and an illustrated route card for the release.
## Pass -- --playtest so no preferences or saved crew names enter the images.
extends SceneTree

const Route = preload("res://scripts/route.gd")
const Game = preload("res://main.tscn")
const VIEWS := [
	[Vector3(5.62,4.71,7.65), Vector3(-1.41,2.61,-0.4)],
	[Vector3(3.44,4.88,6.45), Vector3(13.76,1.46,-0.43)],
	[Vector3(-2.22,2.57,7.4), Vector3(-7.8,1.91,2.29)],
	[Vector3(-0.46,4.12,7.55), Vector3(4.67,2.68,-3.4)],
	[Vector3(-4.57,4.93,7.28), Vector3(1.38,2.02,0.1)]
]
var dir := ProjectSettings.globalize_path("res://../playtests/route/")
var gallery: Array[Texture2D] = []
var cover: Texture2D

func _initialize() -> void:
	call_deferred("_capture")

func _write_icon() -> void:
	# Use the project's own vector coconut at each Windows icon size.
	var svg := FileAccess.get_file_as_string("res://art/coconut.svg")
	var sizes := [16,24,32,48,64,128,256]
	var output := FileAccess.open("res://../tools/windows/THENGA.ico",FileAccess.WRITE)
	output.store_16(0)
	output.store_16(1)
	output.store_16(sizes.size())
	var cursor := 6+16*sizes.size()
	var images: Array[PackedByteArray] = []
	for side in sizes:
		var image := Image.new()
		image.load_svg_from_string(svg,side/128.0)
		var bytes := image.save_png_to_buffer()
		images.append(bytes)
		output.store_8(side%256)
		output.store_8(side%256)
		output.store_16(0)
		output.store_16(1)
		output.store_16(32)
		output.store_32(bytes.size())
		output.store_32(cursor)
		cursor += bytes.size()
	for bytes in images: output.store_buffer(bytes)
	output.close()

func _photo(label: String) -> Texture2D:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var result := image.save_png(dir+label+".png")
	if result!=OK: push_error("Could not write "+label)
	var small := Image.create_from_data(image.get_width(),image.get_height(),false,image.get_format(),image.get_data())
	small.resize(720,405,Image.INTERPOLATE_LANCZOS)
	small.save_png(dir+label+"-small.png")
	return ImageTexture.create_from_image(image)

func _capture() -> void:
	if not OS.get_cmdline_user_args().has("--playtest"):
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(dir)
	_write_icon()
	for i in Route.STOPS.size():
		set_meta("guest",i)
		var scene = Game.instantiate()
		root.add_child(scene)
		var p = scene.player
		for tree in scene.palms: tree.update_wind(0.42,false)
		scene.harvest.uncle.tick(0.44,false,false)
		await _photo("title"+str(i))
		p.enter_yard()
		p.yaw = -0.32 if i==0 else 0.24
		p._pose(0.15)
		scene.hud.queue_redraw()
		await _photo("yard"+str(i))
		var camera := Camera3D.new()
		scene.add_child(camera)
		camera.fov = 57.0
		camera.current = true
		camera.position = VIEWS[i][0]
		camera.look_at(VIEWS[i][1])
		scene.get_node("Interface").visible = false
		p.visible = false
		gallery.append(await _photo("view"+str(i)))
		if i==0:
			p.visible = true
			p.body.dress(0,false)
			p.phase = p.Phase.CLIMB
			p.height = p.TOP
			p.angle = 0.62
			p.pitch = 0.38
			p.yaw = 0.17
			p._pose(0.33)
			camera.position = p.global_position+Vector3(2.83,0.57,-0.46)
			camera.look_at(p.global_position+Vector3(0,-0.18,-0.13))
			camera.fov = 54.0
			cover = await _photo("cover")
			scene.get_node("Interface").visible = true
			p.body.dress(0,true)
			p.eyes.make_current()
			p.pitch = 0.88
			p.yaw = 0
			p.angle = 0
			p._pose(0.18)
			scene.hud.queue_redraw()
			await _photo("crown")
			p._catch_fruit(1)
			p.hold_time = 1.4
			p.centre_view()
			p._pose(0.28)
			scene.hud.queue_redraw()
			await _photo("carried")
			# Place the model by the second palm to see how it reads on bark.
			scene.get_node("Interface").visible = false
			camera.make_current()
			await _drop(scene,camera)
			var visitor = scene.palms[1].squirrel
			var here: Vector3 = visitor.global_position
			camera.position = here+visitor.global_basis.z*1.15+Vector3.RIGHT*0.58
			camera.look_at(here-Vector3.UP*0.07)
			await _photo("squirrel")
		scene.queue_free()
		await process_frame
		await process_frame
	var layout := RouteCard.new()
	layout.scenes = gallery
	layout.hero = cover
	root.add_child(layout)
	await process_frame
	await RenderingServer.frame_post_draw
	var ok := root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../THENGA-Route.png"))
	print("THENGA   /   ",gallery.size()," properties, render status ",ok)
	quit(ok)

func _drop(scene, camera: Camera3D) -> void:
	var p = scene.player
	var fruit: MeshInstance3D = p.held
	p.toss(true)
	var flight = scene.harvest.flying[0]
	var max_height := 0.0
	var previous := 0
	var shown := false
	# Frame the soil, leaving room above for the rebound.
	var base := fruit.global_position*Vector3(1,0,1)
	camera.position = base+Vector3(1.4,0.7,2.36)
	camera.look_at(base+Vector3.UP*0.87)
	camera.fov = 43.0
	for step in 390:
		scene.harvest.tick(1.0/90)
		if flight.bounces!=previous:
			previous = flight.bounces
			if previous==1: await _photo("impact")
		if flight.bounces==1:
			max_height = maxf(max_height,fruit.global_position.y)
			if flight.velocity.y<=0 and not shown:
				shown = true
				await _photo("rebound")
		if flight.stopped: break
	await _photo("rest")
	print("Drop   /   hops ",flight.bounces,"   first peak %.2f m"%max_height,
		"   delivered ",p.delivered,"   loose ",fruit.get_meta("loose",false))

class RouteCard extends Control:
	const BOLD = preload("res://ui/BarlowCondensed-ExtraBold.ttf")
	const FONT = preload("res://ui/Barlow-SemiBold.ttf")
	const INK := Color("082b27")
	const PAPER := Color("fff7de")
	const GOLD := Color("ffcc58")
	var scenes: Array[Texture2D]
	var hero: Texture2D

	func _line(x: float, y: float, words: String, px: int, colour: Color, face: Font) -> void:
		draw_string(face,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_LEFT,-1,px,colour)

	func _crop(image: Texture2D, area: Rect2) -> void:
		var s := image.get_size()
		var f := minf(s.x/area.size.x,s.y/area.size.y)
		draw_texture_rect_region(image,area,Rect2((s-area.size*f)*0.5,area.size*f))

	func _draw() -> void:
		draw_rect(Rect2(0,0,1440,810),INK)
		_crop(hero,Rect2(490,0,950,454))
		for i in 342:
			draw_rect(Rect2(490+i,0,1.2,454),Color(INK,1.0-smoothstep(0,330,i)))
		_line(57,77,"ALAPPUZHA    /    KERALA",21,GOLD,FONT)
		_line(49,236,"THENGA",171,PAPER,BOLD)
		_line(57,300,"Mind the scooter on the way down.",32,PAPER,FONT)
		_line(57,368,"SOLO     /     2–4 PLAYER CO-OP",24,GOLD,BOLD)
		_line(57,401,"Climb, cut, catch and pass the coconut.",21,Color("afcfba"),FONT)
		for i in scenes.size():
			var x := 16+i*285
			_crop(scenes[i],Rect2(x,469,269,219))
			var y := 727
			_line(x+9,y,"0%d"%[i+1],23,GOLD,BOLD)
			_line(x+44,y,Route.STOPS[i].name,26,PAPER,BOLD)
			_line(x+44,y+34,"%d PALMS"%Route.STOPS[i].roots.size(),17,Color("a4d7bd"),FONT)
