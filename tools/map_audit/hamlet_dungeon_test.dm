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
	if(compact_rooms != (hamlet ? 3 : 0))
		errors++
	var/checked = 0
	for(var/obj/structure/dungeon_exit/ladder as anything in GLOB.dungeon_exits)
		if(hamlet && !(ladder.dungeon_id in list("hamlet", "forest")))
			continue
		var/list/here = gen.room_candidates(get_turf(ladder))
		var/list/away = gen.room_candidates(locate(ladder.x, ladder.y+26, ladder.z))
		for(var/datum/map_template/dungeon/piece as anything in original)
			if(original[piece] != gen.created_types[piece])
				errors++
			if(!hamlet || !istype(piece, /datum/map_template/dungeon/room))
				if(here[piece] != original[piece] || away[piece] != original[piece])
					errors++
				continue
			if(!away[piece] || (piece.width * piece.height >= 900 && here[piece]))
				errors++
			if(piece.type == /datum/map_template/dungeon/room/sewer || piece.type == /datum/map_template/dungeon/room/cavecamp)
				var/preferred = (ladder.dungeon_id == "hamlet") == (piece.type == /datum/map_template/dungeon/room/sewer)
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
			if(!(locate(/obj/effect/dungeon_directional_helper/south) in threshold))
				errors++
				log_world("BRANCH [D.dungeon_id] failed to attach a room")
		for(var/datum/map_template/dungeon/entry/unused in original)
			errors++
		var/list/secrets = list()
		for(var/obj/structure/secret_wall_controller/door in GLOB.redstone_objs)
			if(!findtext(door.redstone_id, "sacristy"))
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
		if(length(secrets) != expected)
			errors++
		log_world("OSSUARY circuits=[length(secrets)] expected=[expected]")
	for(var/path in gen.placed_types)
		log_world("ROOM [path] [gen.placed_types[path]]")
	log_world("BRANCH [SSmapping.current_map.map_name] checked=[checked] errors=[errors]")
	return SS_INIT_SUCCESS
