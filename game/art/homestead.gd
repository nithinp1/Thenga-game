@tool
## Kerala courtyard props. Local +Z faces the garden.
extends RefCounted
const UP = Vector3.UP
const RED = Color("ac482b")
const CLAY = Color("d05a30")
const WOOD = Color("592e20")
const TEAL = Color("146465")
const CREAM = Color("ffe5ad")
const SHADE = Color("202b2e")
const METAL = Color("abb4a4")

static func house(m, rng: RandomNumberGenerator, tint: Color, detailed: bool) -> void:
	m.box(Vector3(0,1.7,0),Vector3(8.2,3.1,5.3),tint)
	m.box(Vector3(0,0.22,0.67),Vector3(8.6,0.44,6.95),Color("934838"))
	m.box(Vector3(0,0.455,0.67),Vector3(8.68,0.08,7.05),Color("cf8e62"))
	for i in 3:
		m.box(Vector3(-0.35,0.075+i*0.125,4.76-i*0.19),Vector3(2.55,0.14,0.54),Color("b7664d"))
	for i in [-1,0,1]:
		var x: float = i*2.6
		var h := 2.4 if i==0 else 1.55
		var y := 1.69 if i==0 else 1.9
		m.box(Vector3(x,y,2.7),Vector3(1.52,h,0.12),WOOD)
		m.box(Vector3(x,y,2.78),Vector3(1.32,h-0.14,0.06),SHADE)
		for j in 2:
			var dx: float = (j-0.5)*0.64
			m.box(Vector3(x+dx,y,2.846),Vector3(0.62,h-0.22,0.1),TEAL if i else Color("823b20"))
			if i != 0:
				for k in 9:
					m.box(Vector3(x+dx,y-0.51+0.127*k,2.902),Vector3(0.5,0.067,0.056),Color("288582"))
			else:
				for k in 3:
					m.box(Vector3(x+dx,y-0.72+0.72*k,2.91),Vector3(0.48,0.56,0.05),Color("6c311e"))
				m.oval(Vector3(x+dx*0.41,y,2.98),Vector3.ONE*0.047,Color("f3ae47"))
		m.box(Vector3(x,y+h/2,2.82),Vector3(1.7,0.14,0.23),WOOD)
		if i:
			m.box(Vector3(x,y-h/2,2.82),Vector3(1.69,0.102,0.31),WOOD)
	for x in [-3.94,-1.46,1.46,3.94]:
		var p := Vector3(x,0,3.89)
		m.rod(p+UP*0.5,p+UP*3.16,0.12,WOOD,0.084)
		m.box(p+UP*0.81, Vector3(0.38,0.66,0.38),CREAM)
		for y in [0.55,1.14,2.95]:
			m.box(p+UP*y, Vector3(0.42,0.13,0.42),WOOD)
	m.box(Vector3(0,3.07,3.89),Vector3(9.08,0.22,0.26),WOOD)
	if detailed:
		for side in [-1,1]:
			m.box(Vector3(side*2.85,0.91,3.88),Vector3(2.11,0.78,0.26),tint)
			m.box(Vector3(side*2.85,1.32,3.88),Vector3(2.19,0.1,0.46),RED)
		for k in 18:
			m.rod(Vector3(k*0.5-4.25,3.35,2.5), Vector3(k*0.5-4.25,3.02,4.52),0.056,WOOD,-1.0,5)
	# Hipped roof with raised ridge caps and rows of terracotta pan tiles.
	var roof_frame: Transform3D = m.frame
	for side in [0.0, PI]:
		m.frame = roof_frame * Transform3D(Basis(UP,side),Vector3(0,0,0.55))
		var peak := Vector3(1.7,5.22,0)
		var edge := Vector3(4.75,3.08,4.0)
		for k in 14:
			var a := peak.lerp(edge,k/14.0)
			var b := peak.lerp(edge,(k+1)/14.0)
			var mirror := Vector3(-1,1,1)
			var back := Vector3(1,1,-1)
			var colour := CLAY.lerp(RED,rng.randf())
			m.quad(a*mirror,b*mirror,b,a,colour)
			m.quad(a,b,b*back,a*back,colour.darkened(0.13))
			m.rod(b*mirror,b,0.029,colour.darkened(0.18),-1,4,false)
		if detailed:
			for i in range(-32,33):
				var x := i * 0.145
				var a := peak.lerp(edge,maxf(0.0,(absf(x)-1.7)/3.05))
				a.x = x
				m.rod(a,Vector3(x,3.08,4.0),0.045,CLAY.lerp(Color("ed8747"),rng.randf()),-1,5)
		m.rod(peak,edge,0.125,Color("e47943"))
		m.rod(peak,edge*Vector3(1,1,-1),0.125,Color("e47943"))
		m.rod(edge*Vector3(-1,1,1),edge,0.098,WOOD)
	m.frame = roof_frame
	m.rod(Vector3(-1.78,5.24,0.55),Vector3(1.78,5.24,0.55),0.153,CLAY)

static func well(m) -> void:
	var stone := Color("b87653")
	for i in 18:
		var angle := i*TAU/18
		var p := Vector3(sin(angle),0,cos(angle))
		m.box(p*1.05+UP*0.43,Vector3(0.355,0.85,0.23),stone.darkened((i%4)*0.052),Basis(UP,angle))
		m.box(p*1.05+UP*0.9,Vector3(0.378,0.14,0.32),CREAM,Basis(UP,angle))
	m.rod(UP*0.31,UP*0.34,0.95,Color("195253"),-1,24)
	for x in [-1.05,1.05]:
		m.box(Vector3(x,1.7,0),Vector3(0.13,2.82,0.15),WOOD)
		m.box(Vector3(x*0.71,2.99,0),Vector3(1.74,0.12,1.63),RED,Basis(Vector3.BACK,-x*0.36))
		for k in 9:
			m.rod(Vector3(0,3.3,k*0.19-0.76),Vector3(x*1.48,2.7,k*0.19-0.76),0.052,CLAY)
	m.rod(Vector3(-1.25,2.59,0),Vector3(1.25,2.59,0),0.057,WOOD)
	m.rod(Vector3(-0.085,2.53,0),Vector3(0.085,2.53,0),0.206,Color("41332a"),-1,14)
	m.rod(Vector3(0,2.53,0.205),Vector3(0,1.41,0.205),0.018,Color("ca8d42"))
	m.rod(Vector3(0,1.11,0.205),Vector3(0,1.45,0.205),0.129,TEAL,0.185)
	m.rod(Vector3(0,1.44,0.205),Vector3(0,1.47,0.205),0.193,METAL)

static func scooter(m) -> void:
	var paint := Color("2ab4ae")
	for x in [-0.56,0.58]:
		for part in [[0.231,0.071,SHADE],[0.145,0.078,CREAM],[0.109,0.082,METAL],[0.054,0.097,SHADE]]:
			m.rod(Vector3(x,0.235,-part[1]),Vector3(x,0.235,part[1]),part[0],part[2],-1,18)
	m.box(Vector3(-0.08,0.34,0),Vector3(1.01,0.095,0.37),paint)
	m.box(Vector3(-0.08,0.385,0),Vector3(0.8,0.023,0.34),SHADE)
	m.oval(Vector3(-0.46,0.548,0),Vector3(0.438,0.284,0.283),paint,14,9)
	m.oval(Vector3(-0.4,0.8,0),Vector3(0.404,0.098,0.23),Color("4e2720"),14,6)
	m.oval(Vector3(0.565,0.433,0),Vector3(0.278,0.104,0.131),paint,12,6)
	m.box(Vector3(0.405,0.656,0),Vector3(0.083,0.705,0.436),paint,Basis(Vector3.BACK,0.16))
	m.rod(Vector3(0.545,0.238,0),Vector3(0.328,1.09,0),0.069,METAL)
	m.rod(Vector3(0.31,1.087,-0.336),Vector3(0.31,1.087,0.336),0.03,SHADE)
	m.rod(Vector3(0.28,1.083,0),Vector3(0.512,1.083,0),0.102,paint,0.126,16)
	m.rod(Vector3(0.511,1.083,0),Vector3(0.53,1.083,0),0.109,Color("fff4bd"),-1,16)
	for side in [-1.0,1.0]:
		m.oval(Vector3(-0.502,0.55,0.256*side),Vector3(0.24,0.101,0.04),CREAM)
	m.box(Vector3(-0.875,0.59,0),Vector3(0.05,0.104,0.168),Color("d53921"))

static func mirror(m, side: float) -> void:
	m.rod(Vector3(-0.03,-0.275,-side*0.16),Vector3.ZERO,0.016,METAL)
	var lean := Basis(Vector3.BACK,-0.64)
	m.oval(Vector3.ZERO,Vector3(0.046,0.109,0.142),SHADE,14,7,lean)
	m.oval(Vector3(0.016,0.033,0),Vector3(0.029,0.095,0.128),METAL,14,7,lean)
	m.oval(Vector3(0.024,0.049,0),Vector3(0.021,0.083,0.115),Color("b7efff"),14,7,lean)

static func basket(m) -> void:
	var dark := Color("994324")
	var fibre := Color("dc8739")
	m.rod(Vector3.ZERO,Vector3.UP*0.078,0.47,dark,0.47,22)
	for j in 30:
		var a := j*TAU/30
		var spoke := Vector3(sin(a),0,cos(a))
		var next := Vector3(sin(a+TAU/30),0,cos(a+TAU/30))
		var rim := Vector3.UP*0.395
		m.quad(spoke*0.469,next*0.469,next*0.64+rim,spoke*0.64+rim,fibre if j%2 else fibre.lightened(0.17))
		m.rod(spoke*0.47,spoke*0.64+rim,0.016,dark)
		for k in 6:
			var h := k*0.064+0.055
			var p := Vector3.UP*h
			m.rod(p+spoke*(0.48+h*0.43),p+next*(0.48+h*0.43),0.021,dark if k%2 else Color("ffbc62"),-1,5,false)
		m.rod(spoke*0.643+rim,next*0.643+rim,0.037,Color("ffd280"),-1,7)
	for j in 2:
		for k in 10:
			var a := k*PI/10
			var b := (k+1)*PI/10
			var root := Vector3(0,0.385,0.596 if j else -0.596)
			m.rod(root+Vector3(0.175*cos(a),0.138*sin(a),0),root+Vector3(0.175*cos(b),0.138*sin(b),0),0.026,dark,-1,6)
