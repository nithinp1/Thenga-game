@tool
## A green tender coconut. One mesh travels from the crown to a hand to the yard.
extends RefCounted
const MeshBuilder = preload("res://art/mesh_builder.gd")

# Each pair is (radius, height) in metres. The extra rings between these
# measurements round off the profile without changing the stalk position.
const PROFILE := [
	Vector2(0.005,-0.151),Vector2(0.066,-0.128),Vector2(0.101,-0.088),
	Vector2(0.126,-0.020),Vector2(0.117,0.063),Vector2(0.079,0.124),
	Vector2(0.018,0.153)
]
const SIDES := 42
const SUBDIVISIONS := 4

static func make(index: int) -> ArrayMesh:
	var m := MeshBuilder.new()
	var green: Color = [Color("80ad29"),Color("a8ce30"),Color("82b934")][index%3]
	var rows: Array[PackedVector3Array] = []
	var colours: Array[PackedColorArray] = []
	var last := PROFILE.size()-1
	var count := last*SUBDIVISIONS
	for k in range(count+1):
		var progress := float(k)/SUBDIVISIONS
		var section := mini(last-1,floori(progress))
		var p: Vector2 = PROFILE[section].cubic_interpolate(
			PROFILE[section+1],PROFILE[maxi(0,section-1)],PROFILE[mini(last,section+2)],progress-section)
		var layer := PackedVector3Array()
		var shades := PackedColorArray()
		var v := float(k)/count
		var base := green.lerp(Color("ecdf5a"),0.39*v)
		for j in SIDES:
			var t := j*TAU/SIDES
			var ridge := cos(3*t+0.065*sin(PI*v))
			var vein := pow(maxf(0,cos(6*t+0.13*sin(PI*v))),10)
			var r := p.x*(1.0+0.055*ridge+0.006*vein)
			layer.append(Vector3(r*sin(t),p.y,r*cos(t)))
			var grain := 0.022*cos(15*t+0.32*progress+index)+0.017*sin(8*t+index)
			shades.append(base.lightened(0.04+grain).darkened(0.072*vein+0.025*(1-ridge)))
		rows.append(layer)
		colours.append(shades)
	m.skin_rings(rows,colours)
	# The blossom scar and overlapping bracts make the fruit readable from below.
	m.oval(Vector3(0,-0.15,0),Vector3(0.023,0.009,0.023),Color("73431d"))
	for k in 6:
		var basis := Basis(Vector3.UP,k*TAU/6)
		var colour := Color("69842a") if k%2 else Color("94a733")
		m.oval(basis.z*0.032+Vector3.UP*0.136,Vector3(0.025,0.013,0.056),colour,7,4,basis*Basis(Vector3.RIGHT,0.47))
	m.rod(Vector3.UP*0.132,Vector3.UP*0.183,0.024,Color("779231"),0.016,8)
	m.rod(Vector3.UP*0.183,Vector3.UP*0.187,0.016,Color("ffe399"))
	var shell := m.material()
	shell.roughness = 0.64
	shell.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	shell.metallic_specular = 0.21
	return m.bake(shell)
