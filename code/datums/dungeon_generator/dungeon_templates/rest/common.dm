/datum/map_template/dungeon/rest
	name = "Rest Tile"
	abstract_type = /datum/map_template/dungeon/rest
	type_weight = 1

/datum/map_template/dungeon/rest/snackplatter
	mappath = "_maps/dungeon_generator/rest/snackplatter.dmm"
	id = "snackplatter"
	width = 9
	height = 9

	north_offset = 4
	south_offset = 4
	east_offset = 4
	west_offset = 4

/datum/map_template/dungeon/rest/stingerpatch
	mappath = "_maps/dungeon_generator/rest/stingerpatch.dmm"
	id = "stingerpatch"
	width = 10
	height = 10

	north_offset = 4
	south_offset = 4
	east_offset = 5
	west_offset = 4

/datum/map_template/dungeon/rest/Malphpiece1
	mappath = "_maps/dungeon_generator/rest/Malphpiece1.dmm"
	id = "Malphpiece1"
	width = 8
	height = 8

	north_offset = 2
	south_offset = 3
	east_offset = 2
	west_offset = 5

/datum/map_template/dungeon/rest/largehallway
	mappath = "_maps/dungeon_generator/rest/largehallway.dmm"
	id = "largehallway"
	width = 15
	height = 15

	north_offset = 8
	south_offset = 7
	west_offset = 7

// A generated hallway can occur in either Hamlet branch, more than once.
// Its unlabelled ladders must only link within this particular instance.
/datum/map_template/dungeon/rest/largehallway/load(turf/T, centered = FALSE)
	. = ..()
	if(!. || !istype(SSmapping.map_adjustment, /datum/map_adjustment/template/rockhill/roguehamlet))
		return .
	for(var/turf/tile as anything in get_affected_turfs(T, centered))
		var/obj/structure/ladder/unbreakable/lower = locate() in tile
		if(!lower || lower.id || lower.up)
			continue
		var/obj/structure/ladder/unbreakable/upper = locate() in GET_TURF_ABOVE(tile)
		if(!upper || upper.id || upper.down)
			continue
		lower.up = upper
		upper.down = lower
		lower.update_icon()
		upper.update_icon()

/datum/map_template/dungeon/rest/farm
	mappath = "_maps/dungeon_generator/rest/farm.dmm"
	id = "farm"
	width = 15
	height = 15
	rarity = 200

	east_offset = 4
	south_offset = 7
	west_offset = 9
