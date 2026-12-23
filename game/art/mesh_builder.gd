@tool
## Batch many small hand-built shapes into a single draw call.
## Positions and dimensions are in metres. The winding order is clockwise.
extends RefCounted

var points := PackedVector3Array()
var normals := PackedVector3Array()
var colours := PackedColorArray()
var indices := PackedInt32Array()
var frame := Transform3D.IDENTITY

func tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var n := points.size()
	var normal := (frame.basis * (c - a).cross(b - a)).normalized()
	points.append(frame * a)
	points.append(frame * b)
	points.append(frame * c)
	for i in 3:
		normals.append(normal)
		colours.append(tint)
		indices.append(n + i)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	var n := points.size()
	var normal := (frame.basis * (d - b).cross(c - a)).normalized()
	points.append(frame * a)
	points.append(frame * b)
	points.append(frame * c)
	points.append(frame * d)
	for i in 4:
		normals.append(normal)
		colours.append(tint)
	indices.append(n)
	indices.append(n + 1)
	indices.append(n + 2)
	indices.append(n)
	indices.append(n + 2)
	indices.append(n + 3)

func box(center: Vector3, size: Vector3, tint: Color, basis := Basis.IDENTITY) -> void:
	var x := basis.x * size.x * 0.5
	var y := basis.y * size.y * 0.5
	var z := basis.z * size.z * 0.5
	for i in 3:
		var p := center + z
		var q := center - z
		quad(p-x-y, p-x+y, p+x+y, p+x-y, tint)
		quad(q+x-y, q+x+y, q-x+y, q-x-y, tint)
		var temp := x
		x = y
		y = z
		z = temp

# Curved surfaces share vertices and a continuous normal around each ring.
# Flat faces keep their own corner normals, e.g. a roof edge or blade bevel.
func _point(at: Vector3, normal: Vector3, tint: Color) -> void:
	points.append(frame*at)
	normals.append((frame.basis*normal).normalized())
	colours.append(tint)

func _triangle(a: int, b: int, c: int) -> void:
	indices.append(a)
	indices.append(b)
	indices.append(c)

func _connect(lower: int, upper: int, count: int) -> void:
	for j in count:
		var k := (j+1)%count
		_triangle(lower+j,upper+j,upper+k)
		_triangle(lower+j,upper+k,lower+k)

# A cap has its own rim. If it shared the side normals, the end of a
# sleeve would look inflated instead of ending at a crisp cuff.
func _cap(centre: Vector3, rim: PackedVector3Array, normal: Vector3, tint: Color, flip: bool) -> void:
	var first := points.size()
	_point(centre,normal,tint)
	for v in rim: _point(v,normal,tint)
	for j in rim.size():
		var a := first+1+j
		var b := first+1+(j+1)%rim.size()
		if flip: _triangle(first,b,a)
		else: _triangle(first,a,b)

func rod(a: Vector3, b: Vector3, radius: float, tint: Color, end := -1.0, sides := 8, caps := true) -> void:
	var length := a.distance_to(b)
	if length<0.000001: return
	var axis := (b-a)/length
	var right := axis.cross(Vector3.FORWARD if absf(axis.z)<0.9 else Vector3.UP).normalized()
	var forward := axis.cross(right)
	if end<0.0: end = radius
	# Keep distant palm stems cheap. Spend extra silhouette detail on
	# rounded limbs, clothing, handles and other close-up models.
	if sides>=8: sides = maxi(12,ceili(sides*1.35))
	var first := points.size()
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	var slope := (radius-end)/length
	var directions := PackedVector3Array()
	for j in sides:
		var angle := TAU*j/sides
		var direction := right*cos(angle)+forward*sin(angle)
		directions.append(direction+axis*slope)
		bottom.append(a+direction*radius)
		top.append(b+direction*end)
	for j in sides: _point(bottom[j],directions[j],tint)
	for j in sides: _point(top[j],directions[j],tint)
	_connect(first,first+sides,sides)
	if caps:
		if radius>0: _cap(a,bottom,-axis,tint,false)
		if end>0: _cap(b,top,axis,tint,true)

func oval(center: Vector3, radius: Vector3, tint: Color, sides := 8, rings := 5, basis := Basis.IDENTITY) -> void:
	sides = maxi(12,ceili(sides*1.4))
	rings = maxi(7,ceili(rings*1.35))
	# A stretched sphere needs the inverse scale on its normals. Otherwise
	# cheeks and hands have a hard ring of light along the widest edge.
	var inverse := Vector3.ONE/radius.max(Vector3.ONE*0.000001)
	var bottom := points.size()
	_point(center-basis.y*radius.y,-basis.y,tint)
	for k in range(1,rings):
		var latitude := PI*(float(k)/rings-0.5)
		var first := points.size()
		var width := cos(latitude)
		var y := sin(latitude)
		for j in sides:
			var t := TAU*j/sides
			var unit := Vector3(sin(t)*width,y,cos(t)*width)
			_point(center+basis*(unit*radius),basis*(unit*inverse),tint)
		if k==1:
			for j in sides: _triangle(bottom,first+j,first+(j+1)%sides)
		else: _connect(first-sides,first,sides)
	var top := points.size()
	_point(center+basis.y*radius.y,basis.y,tint)
	for j in sides:
		_triangle(top-sides+j,top,top-sides+(j+1)%sides)

# Stake out a series of horizontal rings for an organic shape. Estimate
# the normal at each point from its neighbours along and around the surface.
func skin_rings(rows: Array, shades: Array=[]) -> void:
	if rows.size()<2: return
	var width: int = rows[0].size()
	for i in rows.size():
		var row: PackedVector3Array = rows[i]
		var previous: PackedVector3Array = rows[maxi(i-1,0)]
		var following: PackedVector3Array = rows[mini(i+1,rows.size()-1)]
		var first := points.size()
		for j in width:
			var across := row[(j+1)%width]-row[(j+width-1)%width]
			var along := following[j]-previous[j]
			var tint: Color = Color.WHITE if shades.is_empty() else shades[i][j]
			_point(row[j],across.cross(along),tint)
		if i>0: _connect(first-width,first,width)

func material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.91
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m

func bake(custom_material: Material = null) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	result.surface_set_material(0, custom_material if custom_material else material())
	return result

func attach(parent: Node3D, label: String, custom_material: Material = null) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = bake(custom_material)
	parent.add_child(instance)
	return instance
