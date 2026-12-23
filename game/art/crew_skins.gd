## Cosmetic choices are independent of network seats. The same index dresses
## the lobby model, the player's sleeves and the full character in the yard.
extends RefCounted

const NAMES := ["Kayal","Mango","Neelam","Rose Milk","Chilli","Monsoon","Lime","Onam"]
const SHIRTS := [
	Color("087b74"),Color("e47b19"),Color("2b5bb4"),Color("bf3668"),
	Color("ba3323"),Color("253444"),Color("69a12d"),Color("e1ceaa")
]
const ACCENTS := [
	Color("71e2ce"),Color("ffe396"),Color("98d4ff"),Color("ffb2c6"),
	Color("ffc248"),Color("8adeef"),Color("e7fa90"),Color("cb8523")
]
# Light swatches keep player names legible against the dark HUD.
const TAGS := [
	Color("51dfbd"),Color("ffc357"),Color("83c8ff"),Color("fc91b2"),
	Color("ff8665"),Color("a0eaf5"),Color("b0ed65"),Color("ffe6a9")
]

static func valid(value) -> bool:
	return value is int and value>=0 and value<NAMES.size()

static func initial(preference: int, players: Dictionary) -> int:
	if valid(preference): return preference
	# New arrivals without a preference get different outfits automatically.
	for choice in NAMES.size():
		var worn := false
		for person in players.values():
			if person.get("skin",-1)==choice:
				worn = true
				break
		if not worn: return choice
	return 0
