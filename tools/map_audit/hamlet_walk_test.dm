// Disposable empty Hamlet test world only. One real movement probe at a time.
// Fixtures provide the key types in the separate role inventory. This test
// covers traversal, not player eligibility, equipping or job performance.
SUBSYSTEM_DEF(hamlet_walk_test)
	name = "Hamlet work routes"
	init_stage = INITSTAGE_LAST
	ss_flags = SS_NO_FIRE
	var/mob/living/carbon/human/consistent/actor
	var/list/key_types = list()
	var/list/keys
	var/list/changed
	var/steps
	var/stairs
	var/ladders
	var/locks
	var/containers
	var/reason

/datum/controller/subsystem/hamlet_walk_test/Initialize()
	if(SSmapping.current_map.map_name != "Rogue Hamlet" || length(GLOB.clients) || !fexists("tmp/production/cases.json"))
		CRASH("Expected an empty Hamlet server and a route fixture")
	Master.sleep_offline_after_initializations = FALSE
	addtimer(CALLBACK(src, PROC_REF(run_checks)), 5 SECONDS)
	return SS_INIT_SUCCESS

/datum/controller/subsystem/hamlet_walk_test/proc/tile(list/p)
	return locate(p[1], p[2], SSmapping.station_start + p[3] - 1)

/datum/controller/subsystem/hamlet_walk_test/proc/position(turf/T)
	return T ? "[T.x],[T.y],[T.z - SSmapping.station_start + 1]" : "null"

/datum/controller/subsystem/hamlet_walk_test/proc/pass_door(obj/structure/mineral_door/door)
	if(door.door_opened)
		return TRUE
	if(!actor.Adjacent(door))
		return FALSE
	if(door.locked)
		var/obj/item/roguekey/key = keys[door.lockid]
		if(!key || key.loc != actor)
			reason = "missing-key-[door.lockid]"
			return FALSE
		door.trykeylock(key, actor)
		if(door.locked)
			reason = "locked-[door.lockid]"
			return FALSE
		locks++
		changed[door] = key
	else
		changed[door] = TRUE
	actor.myPath = list(get_turf(door))
	door.attack_hand(actor)
	sleep(5)
	return door.door_opened

/datum/controller/subsystem/hamlet_walk_test/proc/close_behind(obj/structure/mineral_door/door)
	if(!actor.Adjacent(door))
		return FALSE
	if(door.door_opened)
		door.Close(TRUE)
		sleep(5)
	if(door.door_opened)
		return FALSE
	if(changed[door] != TRUE && !door.locked)
		door.trykeylock(changed[door], actor)
		if(!door.locked)
			return FALSE
	changed -= door
	return TRUE

/datum/controller/subsystem/hamlet_walk_test/proc/follow_route(list/route)
	if(actor.loc != tile(route[1]))
		return FALSE
	for(var/i = 2; i <= length(route); i++)
		var/turf/here = get_turf(actor)
		var/turf/dest = tile(route[i])
		reason = "step-[position(here)]-to-[position(dest)]"
		var/obj/structure/mineral_door/behind = locate() in here
		if(here.x == dest.x && here.y == dest.y && here.z != dest.z)
			var/obj/structure/ladder/L = locate() in here
			var/upwards = dest.z > here.z
			var/obj/structure/ladder/other = upwards ? L?.up : L?.down
			if(!other || other.loc != dest)
				return FALSE
			L.travel(upwards, actor, FALSE, other)
			ladders++
		else
			var/direction = get_dir(here, locate(dest.x, dest.y, here.z))
			var/turf/next = get_step(here, direction)
			var/obj/structure/stairs/stair = locate() in here
			if(here.z != dest.z)
				if(!stair || stair.get_transit_destination(direction) != dest)
					return FALSE
				stairs++
			var/obj/structure/mineral_door/door = locate() in dest
			if(door && !pass_door(door))
				return FALSE
			actor.Move(next, direction)
			if(stair)
				sleep(3)
		if(actor.loc != dest)
			return FALSE
		steps++
		if(behind && changed[behind] && !close_behind(behind))
			reason = "relock-[position(here)]"
			return FALSE
		CHECK_TICK
	return TRUE

/datum/controller/subsystem/hamlet_walk_test/proc/wardrobe_key(list/row, returning)
	var/list/approach = row["wardrobe"]
	if(!follow_route(approach))
		return FALSE
	reason = "wardrobe"
	var/turf/site = tile(row["storage"])
	var/obj/structure/closet/crate/box = locate() in site
	if(!box || box.opened || box.locked || !actor.Adjacent(box) || !box.open(actor))
		return FALSE
	var/obj/item/roguekey/tower/key
	if(returning)
		key = keys["tower"]
		var/turf/here = get_turf(actor)
		if(key?.loc != actor || !actor.Move(site, get_dir(actor, site)) || actor.loc != site)
			return FALSE
		steps++
		actor.dropItemToGround(key)
		if(key.loc != site || !actor.Move(here, get_dir(actor, here)) || actor.loc != here)
			return FALSE
		steps++
		keys -= "tower"
	else
		key = locate() in site
		if(!key || keys["tower"])
			return FALSE
		key.attack_hand(actor)
		if(key.loc != actor)
			return FALSE
		keys["tower"] = key
	if(!box.close(actor) || box.opened || (returning && key.loc != box))
		return FALSE
	containers++
	return follow_route(row["from_wardrobe"])

/datum/controller/subsystem/hamlet_walk_test/proc/round_trip(list/row)
	var/list/route = row["outward"]
	var/turf/start = tile(route[1])
	actor = new(start)
	actor.job = row["title"]
	actor.cmode = FALSE
	keys = list()
	changed = list()
	steps = 0
	locks = 0
	containers = 0
	ladders = 0
	stairs = 0
	reason = "start"
	for(var/id in row["keys"])
		var/path = key_types[id]
		if(path)
			keys[id] = new path(actor)
	if(row["wardrobe"] && !wardrobe_key(row, FALSE))
		return FALSE
	if(!follow_route(route))
		return row["escorted"] && !steps && reason == "missing-key-dungeon"
	if(row["escorted"])
		reason = "unexpected-unescorted-access"
		return FALSE
	var/turf/goal = tile(row["target"])
	var/target_type = text2path(row["path"])
	var/atom/target = goal
	var/obj/structure/closet/box
	if(target_type)
		target = locate(target_type) in goal
		// Closed map closets take their supplies inside during initialization.
		if(!target && ispath(target_type, /obj/item))
			box = locate() in goal
			if(!box || !actor.Adjacent(box) || !(locate(target_type) in box) || !box.open(actor))
				reason = "container-[position(goal)]"
				return FALSE
			target = locate(target_type) in goal
	else if(row["path"] != "street")
		target = null
	if(!target || (target != actor.loc && !actor.Adjacent(target)))
		reason = "target-[position(goal)]"
		return FALSE
	if(box)
		if(!box.close(actor) || target.loc != box)
			reason = "restock-[position(goal)]"
			return FALSE
		containers++
	if(!follow_route(row["back"]) || actor.loc != start || length(changed))
		return FALSE
	if(row["wardrobe"] && (!locks || !wardrobe_key(row, TRUE) || actor.loc != start))
		return FALSE
	reason = "returned"
	return TRUE

/datum/controller/subsystem/hamlet_walk_test/proc/run_checks()
	var/list/rows = json_decode(file2text("tmp/production/cases.json"))
	for(var/obj/item/roguekey/K as anything in subtypesof(/obj/item/roguekey))
		var/id = initial(K.lockid)
		if(id && !key_types[id])
			key_types[id] = K
	var/errors = 0
	for(var/list/row as anything in rows)
		var/ok = round_trip(row)
		log_world("WALK [row["title"]] steps=[steps] locks=[locks] stairs=[stairs] ladders=[ladders] result=[reason] ok=[!!ok] containers=[containers]")
		if(!ok)
			errors++
		qdel(actor)
		sleep(1)
	log_world("WALK complete cases=[length(rows)] errors=[errors]")
