// Test-only. Add to the end of an isolated copy of the DME.
// Reserve the test space by omitting the directional helpers in a throwaway
// copy of hamlet_dungeon.dmm. Do not edit the production maps for the test.
// This creates two actual copies of each affected template in unused void.
SUBSYSTEM_DEF(hamlet_transition_test)
	name = "Hamlet transition test"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE

/datum/controller/subsystem/hamlet_transition_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients))
		CRASH("Expected an empty Hamlet server")
	var/z_start = SSmapping.station_start + 5
	var/checked = 0
	var/errors = 0
	for(var/obj/structure/ladder/L in world)
		if(L.z < SSmapping.station_start || L.z > z_start+1)
			continue
		checked++
		if((!L.up && !L.down) || (L.up && L.up.down != L) || (L.down && L.down.up != L))
			errors++
			log_world("LINK broken [L.type] [L.x],[L.y],[L.z]")
	log_world("LINK generated ladders=[checked] errors=[errors]")
	for(var/datum/map_template/dungeon/part as anything in list(new /datum/map_template/dungeon/rest/largehallway, new /datum/map_template/dungeon/hallway/right_left_floor_transition, new /datum/map_template/dungeon/hallway/lampternhallway))
		for(var/side in list(0,1))
			var/turf/site
			for(var/x = (side ? 132 : 2), x <= (side ? 184 : 113), x += 5)
				for(var/y = 2, y <= 184, y += 5)
					var/turf/candidate = locate(x,y,z_start)
					var/clear = TRUE
					for(var/turf/T as anything in block(candidate,locate(x+part.width-1,y+part.height-1,z_start+1)))
						if(!istype(T,/turf/closed/dungeon_void))
							clear = FALSE
							break
					if(clear)
						site = candidate
						break
				if(site)
					break
			if(!site)
				CRASH("No room for test template [part.id]")
			if(!part.load(site))
				CRASH("Failed to load [part.id]")
			if(istype(part,/datum/map_template/dungeon/hallway/lampternhallway))
				var/controls = 0
				var/remote = 0
				for(var/turf/tile as anything in part.get_affected_turfs(site))
					for(var/obj/structure/lever/L in GET_TURF_ABOVE(tile))
						controls++
						var/traps = 0
						for(var/obj/structure/floordoor/D in L.redstone_attached)
							traps++
							if(get_dist(L,D) > 10 || D.redstone_id != L.redstone_id || !(L in D.redstone_attached))
								remote++
						if(traps != 3)
							errors++
				if(controls != 2 || remote)
					errors++
				log_world("LINK [part.id] branch=[side] controls=[controls] remote=[remote]")
				continue
			var/flights = 0
			var/ascend = FALSE
			var/descend = FALSE
			for(var/turf/lower as anything in part.get_affected_turfs(site))
				if(istype(part,/datum/map_template/dungeon/rest/largehallway))
					var/obj/structure/ladder/unbreakable/A = locate() in lower
					if(!A)
						continue
					var/turf/upper = GET_TURF_ABOVE(lower)
					var/obj/structure/ladder/unbreakable/B = locate() in upper
					if(!B || A.up != B || B.down != A || A.icon_state != "ladder10" || B.icon_state != "ladder01")
						break
					var/mob/living/carbon/human/consistent/H = new(lower)
					H.physiology.do_after_speed = 0.1
					A.use(H)
					ascend = get_turf(H) == upper
					B.use(H)
					descend = get_turf(H) == lower
					qdel(H)
					break
				else
					var/obj/structure/stairs/stone/A = locate() in lower
					if(!A)
						continue
					var/turf/upper = A.get_target_loc(A.dir)
					var/obj/structure/stairs/stone/B = locate() in upper
					if(!B || B.get_target_loc(REVERSE_DIR(A.dir)) != lower)
						break
					var/mob/living/carbon/human/consistent/H = new(lower)
					A.user_walk_into_target_loc(H,A.dir)
					sleep(2)
					ascend = get_turf(H) == upper
					B.user_walk_into_target_loc(H,REVERSE_DIR(A.dir))
					sleep(2)
					descend = get_turf(H) == lower
					qdel(H)
					if(ascend && descend)
						flights++
					log_world("LINK flight [A.dir] ascend=[ascend] descend=[descend]")
			if(istype(part,/datum/map_template/dungeon/hallway/right_left_floor_transition) && flights != 2)
				errors++
			if(!ascend || !descend)
				errors++
			log_world("LINK [part.id] branch=[side] origin=[site.x],[site.y] ascend=[ascend] descend=[descend]")
	log_world("LINK complete errors=[errors]")
	return SS_INIT_SUCCESS
