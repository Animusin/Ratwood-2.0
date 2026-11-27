// Thievery Related Supplies. I sure hope this don't go wrong!!!
// Took lockpicks out so it don't get spammed. Get the expensive hairpins instead.

/datum/supply_pack/rogue/bath_rogue
	group = "Roguery"
	crate_name = "merchant guild's crate"
	crate_type = /obj/structure/closet/crate/chest/merchant

// Same as merchant
/datum/supply_pack/rogue/bath_rogue/chains
	name = "Chains"
	cost = 95
	contains = list(
		/obj/item/rope/chain,
		/obj/item/rope/chain,
		/obj/item/rope/chain,
	)

/datum/supply_pack/rogue/bath_rogue/goldpin
	name = "Golden Hairpin"
	cost = 98
	contains = list(/obj/item/lockpick/goldpin)

/datum/supply_pack/rogue/bath_rogue/silverpin
	name = "Silver Hairpin"
	cost = 196
	contains = list(/obj/item/lockpick/goldpin/silver)

/datum/supply_pack/rogue/bath_rogue/smokebomb
	name = "Smoke Bomb"
	cost = 35
	contains = list(
		/obj/item/bomb/smoke,
		/obj/item/bomb/smoke,
		/obj/item/bomb/smoke)

/datum/supply_pack/rogue/bath_rogue/mirrortransform
	name = "Scroll of Mirror Transform"
	cost = 70
	contains = list(/obj/item/book/granter/spell/blackstone/mirror_transform)

/datum/supply_pack/rogue/bath_rogue/waterarrows
	name = "Water Arrows"
	cost = 28
	contains = list (
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
	)

/datum/supply_pack/rogue/bath_rogue/waterbolts
	name = "Water Bolts"
	cost = 28
	contains = list (
		/obj/item/ammo_casing/caseless/rogue/bolt/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
		/obj/item/ammo_casing/caseless/rogue/arrow/water,
	)

/datum/supply_pack/rogue/bath_rogue/quiver
	name = "Empty Quiver"
	cost = 7
	contains = list(/obj/item/quiver)

/datum/supply_pack/rogue/bath_rogue/net
	name = "Net"
	cost = 28
	contains = list(/obj/item/net)

/datum/supply_pack/rogue/bath_rogue/grappler
	name = "Grappler"
	cost = 280
	contains = list(/obj/item/grapplinghook)

/datum/supply_pack/rogue/bath_rogue/climbing_gear
	name = "Climbing Gear"
	cost = 210
	contains = list(/obj/item/clothing/climbing_gear)

/datum/supply_pack/rogue/bath_rogue/whip
	name = "Whip"
	cost = 28
	contains = list(/obj/item/rogueweapon/whip)

/datum/supply_pack/rogue/bath_rogue/brandiron
	name = "Branding Iron"
	cost = 30
	contains = list(/obj/item/rogueweapon/surgery/cautery/branding)
