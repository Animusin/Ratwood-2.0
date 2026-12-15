// Include in an isolated test project after the game DME.
SUBSYSTEM_DEF(hamlet_dungeon_test)
	name = "Hamlet dungeon test"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

/datum/controller/subsystem/hamlet_dungeon_test/Initialize()
	var/datum/controller/subsystem/dungeon_generator/gen = SSdungeon_generator
	var/list/original = gen.created_types.Copy()
	var/errors = 0
	var/hamlet = SSmapping.current_map.map_name == "Rogue Hamlet"
	var/compact_rooms = 0
	for(var/datum/map_template/dungeon/room/hamlet/room in original)
		compact_rooms++
	if(compact_rooms != (hamlet ? 5 : 0))
		errors++
	var/datum/map_template/dungeon/hallway/Malphpiece5/dining = locate() in original
	var/dining_map = hamlet ? "_maps/dungeon_generator/hallway/hamlet_supper.dmm" : "_maps/dungeon_generator/hallway/Malphpiece5.dmm"
	if(!dining || dining.mappath != dining_map || dining.width != 10 || dining.height != 4 || dining.east_offset != 1 || dining.west_offset != 2)
		errors++
	var/datum/map_template/dungeon/room/skeletonroom/hall = locate() in original
	var/expected_map = hamlet ? "_maps/dungeon_generator/room/hamlet_vigil.dmm" : "_maps/dungeon_generator/room/skeletonroom.dmm"
	var/side_offset = hamlet ? 7 : 8
	if(!hall || hall.mappath != expected_map || hall.east_offset != side_offset || hall.west_offset != side_offset)
		errors++
	var/checked = 0
	for(var/obj/structure/dungeon_exit/ladder as anything in GLOB.dungeon_exits)
		if(hamlet && !(ladder.dungeon_id in list("hamlet", "forest")))
			continue
		if(hamlet && gen.hamlet_ladders[ladder.dungeon_id] != ladder)
			errors++
		var/list/here = gen.room_candidates(get_turf(ladder))
		var/list/away = gen.room_candidates(locate(ladder.x, ladder.y+26, ladder.z))
		for(var/datum/map_template/dungeon/piece as anything in original)
			if(original[piece] != gen.created_types[piece])
				errors++
			if(!hamlet)
				if(here[piece] != original[piece] || away[piece] != original[piece])
					errors++
				continue
			if(!istype(piece, /datum/map_template/dungeon/room))
				if(away[piece] != original[piece] || (here[piece] && here[piece] != original[piece]))
					errors++
				if(piece.type == /datum/map_template/dungeon/hallway/longhall && here[piece])
					errors++
				continue
			if(piece.type == /datum/map_template/dungeon/room/sewers && here[piece])
				errors++
			if(istype(piece, /datum/map_template/dungeon/room/hamlet))
				var/list/visited = gen.hamlet_rooms[ladder.dungeon_id]
				var/forest = ladder.dungeon_id == "forest"
				var/shared = istype(piece, /datum/map_template/dungeon/room/hamlet/cistern)
				var/woodland = istype(piece, /datum/map_template/dungeon/room/hamlet/spinners) || istype(piece, /datum/map_template/dungeon/room/hamlet/spring)
				var/eligible = (shared || forest == woodland) && !(piece.type in visited)
				var/list/opening = gen.room_candidates(get_turf(ladder), TRUE)
				if(here[piece] || !!away[piece] != eligible || !!opening[piece] != (eligible && !shared))
					errors++
				continue
			if(!away[piece] || (piece.width * piece.height >= 900 && here[piece]))
				errors++
			if(piece.type == /datum/map_template/dungeon/room/small_lab || piece.type == /datum/map_template/dungeon/room/cavecamp)
				var/preferred = (ladder.dungeon_id == "hamlet") == (piece.type == /datum/map_template/dungeon/room/small_lab)
				if(!here[piece] || (preferred && here[piece] <= away[piece]) || (!preferred && here[piece] != away[piece]))
					errors++
		checked++
	if(!length(original) || !checked || (hamlet && checked != 2))
		errors++
	if(hamlet)
		// The two named portals already have a ladder in the map.
		if(length(GLOB.dungeon_exits) != 2 || length(GLOB.unlinked_dungeon_entries))
			errors++
		for(var/obj/structure/dungeon_exit/D as anything in GLOB.dungeon_exits)
			var/obj/structure/dungeon_entry/E = D.entry
			if(!E || E.dungeon_id != D.dungeon_id || length(E.dungeon_exits) != 1 || !(D in E.dungeon_exits))
				errors++
			var/turf/threshold = locate(D.dungeon_id == "forest" ? 160 : 99, D.dungeon_id == "forest" ? 48 : 115, D.z-1)
			var/turf/fork = locate(threshold.x,threshold.y+16,threshold.z)
			var/turf/second = locate(threshold.x,threshold.y+23,threshold.z)
			var/landmark = D.dungeon_id == "forest" ? /obj/structure/fluff/statue/abyssor/dolomite : /obj/structure/bell_common
			var/turf/site = get_step(fork,NORTH)
			if(D.dungeon_id == "forest")
				site = get_step(site,NORTH)
			if(!(locate(landmark) in site) || !(locate(/obj/effect/dungeon_directional_helper/south) in second))
				errors++
				log_world("BRANCH [D.dungeon_id] failed to attach a fork and second room")
			if(!(locate(/obj/effect/dungeon_directional_helper/south) in threshold))
				errors++
				log_world("BRANCH [D.dungeon_id] failed to attach a room")
		for(var/datum/map_template/dungeon/entry/unused in original)
			errors++
		for(var/datum/map_template/dungeon/room/hamlet/room in original)
			var/copies = (room.type in gen.hamlet_rooms["forest"]) + (room.type in gen.hamlet_rooms["hamlet"])
			if((gen.placed_types[room.type] || 0) != copies)
				errors++
		var/list/secrets = list()
		for(var/obj/structure/secret_wall_controller/door in GLOB.redstone_objs)
			if(!findtext(door.redstone_id, "_sacristy") && !findtext(door.redstone_id, "_folio"))
				continue
			if(!findtext(door.redstone_id, "hamlet_") || secrets[door.redstone_id] || !isclosedturf(get_turf(door)))
				errors++
			secrets[door.redstone_id] = TRUE
			var/controls = 0
			for(var/obj/structure/lever/lever in door.redstone_attached)
				controls++
				if(lever.redstone_id != door.redstone_id || !(door in lever.redstone_attached) || get_dist(lever, door) != 1)
					errors++
			if(controls != 2)
				errors++
				log_world("OSSUARY invalid id=[door.redstone_id] controls=[controls]")
		var/expected = gen.placed_types[/datum/map_template/dungeon/room/hamlet/ossuary] || 0
		expected += gen.placed_types[/datum/map_template/dungeon/room/hamlet/archive] || 0
		if(length(secrets) != expected)
			errors++
		log_world("CACHES circuits=[length(secrets)] expected=[expected]")
	for(var/path in gen.placed_types)
		log_world("ROOM [path] [gen.placed_types[path]]")
	log_world("BRANCH [SSmapping.current_map.map_name] checked=[checked] errors=[errors]")
	return SS_INIT_SUCCESS
