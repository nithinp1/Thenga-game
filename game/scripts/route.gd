## The level number travels in the room's reliable start message. No random
## layout generation on a guest. All positions are in metres on the XZ plane.
@tool
extends RefCounted

enum Stop { MANGO, FERRY, COIR, MONSOON, FESTIVAL }
enum Threat { HIVE, SQUIRREL, WIND }
const LETTERS := ["A","B","C","D"]
const COLOURS := [Color("ffcb54"),Color("66e5df"),Color("ff8b65"),Color("dbadff")]
const THREATS := ["Hive","Squirrel","Gusts"]

# At the first home any palm can fill the order. Later each palm has a
# minimum. Extra fruit always earns its normal pay.
const STOPS := [
	{
		"name":"Mango Court", "solo":3, "crew":6, "each":false,
		"roots":[Vector3.ZERO,Vector3(5.85,0,1.8)],
		"threats":[Threat.HIVE,Threat.SQUIRREL],
		"house":-5.6, "paint":Color("ffe8ac"), "well":Vector3(4.75,0,-2.67),
		"basket":Vector3(-1.84,0,2.76), "bike":Vector3(-3.22,0,0.42), "tilt":-0.51
	},
	{
		"name":"Ferry Landing", "solo":2, "crew":4, "each":true,
		"roots":[Vector3.ZERO,Vector3(-5.85,0,1.94)],
		"threats":[Threat.SQUIRREL,Threat.HIVE],
		"house":-5.4, "paint":Color("9adebf"), "well":Vector3(5.08,0,-4.12),
		"basket":Vector3(-2.94,0,3.45), "bike":Vector3(3.91,0,3.01), "tilt":0.32
	},
	{
		"name":"Coir Lane", "solo":2, "crew":3, "each":true,
		"roots":[Vector3.ZERO,Vector3(-3.4,0,-6.05),Vector3(5.85,0,3.3)],
		"threats":[Threat.WIND,Threat.SQUIRREL,Threat.HIVE],
		"house":5.25, "paint":Color("ffd49f"), "well":Vector3(-5.6,0,0.32),
		"basket":Vector3(2.27,0,-1.48), "bike":Vector3(-4.24,0,4.31), "tilt":0.7
	},
	{
		"name":"Monsoon Garden", "solo":3, "crew":4, "each":true,
		"roots":[Vector3.ZERO,Vector3(2.39,0,-6.1),Vector3(-5.75,0,3.27)],
		"threats":[Threat.SQUIRREL,Threat.WIND,Threat.HIVE],
		"house":-5.45, "paint":Color("f79071"), "well":Vector3(5.99,0,-0.6),
		"basket":Vector3(-2.46,0,-1.35), "bike":Vector3(3.76,0,4.36), "tilt":-0.83
	},
	{
		"name":"Festival Grove", "solo":3, "crew":4, "each":true,
		"roots":[Vector3.ZERO,Vector3(-3.45,0,-6.36),Vector3(5.77,0,2.46),Vector3(-5.85,0,3.86)],
		"threats":[Threat.HIVE,Threat.SQUIRREL,Threat.WIND,Threat.SQUIRREL],
		"house":5.14, "paint":Color("fff0ac"), "well":Vector3(-6.14,0,-1.49),
		"basket":Vector3(-2.0,0,-1.78), "bike":Vector3(4.2,0,-1.37), "tilt":-0.26
	}
]

static func index(number: int) -> int:
	return posmod(number,STOPS.size())

static func title(id: int) -> String:
	return "%02d   /   %s"%[index(id)+1,STOPS[index(id)].name]

static func goal(level: Dictionary, multiplayer: bool) -> int:
	var count: int = level.crew if multiplayer else level.solo
	return count*level.roots.size() if level.each else count

static func brief(level: Dictionary, multiplayer: bool) -> String:
	var count: int = level.crew if multiplayer else level.solo
	if level.each:
		return "%d from each of %d palms"%[count,level.roots.size()]
	return "%d total from either palm"%count
