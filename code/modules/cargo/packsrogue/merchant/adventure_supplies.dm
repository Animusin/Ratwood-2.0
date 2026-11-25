// Adventuring Supplies. General category for random stuffs useful for adventurers
// Like container, bedrolls etc.

/datum/supply_pack/rogue/adventure_supplies
	group = "Adventuring Supplies"
	crate_name = "merchant guild's crate"
	crate_type = /obj/structure/closet/crate/chest/merchant

/datum/supply_pack/rogue/adventure_supplies/bedroll
	name = "Bedroll"
	cost = 18
	contains = list(/obj/item/bedroll)

/datum/supply_pack/rogue/adventure_supplies/waterskin
	name = "Waterskin"
	cost = 18
	contains = list(/obj/item/reagent_containers/glass/bottle/waterskin)

/datum/supply_pack/rogue/adventure_supplies/saddle
	name = "Saddle"
	cost = 21
	contains = list(/obj/item/natural/saddle)

/datum/supply_pack/rogue/adventure_supplies/satchel
	name = "Satchel"
	cost = 18
	contains = list(/obj/item/storage/backpack/rogue/satchel)

/datum/supply_pack/rogue/adventure_supplies/satchelshort
	name = "Satchel, Short"
	cost = 18
	contains = list(/obj/item/storage/backpack/rogue/satchel/short)

/datum/supply_pack/rogue/adventure_supplies/backpack
	name = "Backpack"
	cost = 25
	contains = list(/obj/item/storage/backpack/rogue/backpack)

/datum/supply_pack/rogue/adventure_supplies/pouches
	name = "Pouch"
	cost = 11
	contains = list(
					/obj/item/storage/belt/rogue/pouch,
					/obj/item/storage/belt/rogue/pouch,
					/obj/item/storage/belt/rogue/pouch)

/datum/supply_pack/rogue/adventure_supplies/belts
	name = "Belt"
	cost = 20
	contains = list(
					/obj/item/storage/belt/rogue/leather,
					/obj/item/storage/belt/rogue/leather,
					/obj/item/storage/belt/rogue/leather,
				)

/datum/supply_pack/rogue/adventure_supplies/sheath
	name = "Sheath"
	cost = 17
	contains = list(
					/obj/item/rogueweapon/scabbard/sheath
				)

/datum/supply_pack/rogue/adventure_supplies/scabbard
	name = "Scabbard"
	cost = 21
	contains = list(
					/obj/item/rogueweapon/scabbard/sword
				)

/datum/supply_pack/rogue/adventure_supplies/gwstrap
	name = "Great Weapon Strap"
	cost = 35
	contains = list(
					/obj/item/rogueweapon/scabbard/gwstrap
				)

/datum/supply_pack/rogue/adventure_supplies/ropes
	name = "Ropes"
	cost = 14
	contains = list(
					/obj/item/rope,
					/obj/item/rope,
					/obj/item/rope,
				)

/datum/supply_pack/rogue/adventure_supplies/woodstaff
	name = "Six Foot Pole (Wooden Staff)"
	cost = 8
	contains = list(/obj/item/rogueweapon/woodstaff)

/datum/supply_pack/rogue/adventure_supplies/quarterstaff
	name = "Eight Foot Pole "
	cost = 17
	contains = list(/obj/item/rogueweapon/woodstaff/quarterstaff)

/datum/supply_pack/rogue/adventure_supplies/lamptern
	name = "Lamptern"
	cost = 21
	contains = list(/obj/item/flashlight/flare/torch/lantern)

/datum/supply_pack/rogue/adventure_supplies/folding_table
	name = "Folding Table"
	cost = 50
	contains = list(/obj/item/folding_table_stored)

/datum/supply_pack/rogue/adventure_supplies/folding_alchstation
	name = "Alchemical station kit"
	cost = 65
	contains = list(/obj/item/folding_table_stored/alchstation)

/datum/supply_pack/rogue/adventure_supplies/folding_alchcauldron
	name = "Folding cauldron"
	cost = 65
	contains = list(/obj/item/folding_table_stored/alchcauldron)


/datum/supply_pack/rogue/adventure_supplies/mess_kit
	name = "Mess Kit"
	cost = 85
	contains = list(/obj/item/storage/gadget/messkit)

/datum/supply_pack/rogue/adventure_supplies/needles
	name = "Needles"
	cost = 21
	contains = list(/obj/item/needle,
					/obj/item/needle,
					/obj/item/needle)

/datum/supply_pack/rogue/adventure_supplies/rationpaper
	name = "Ration Papers"
	cost = 28
	contains = list(
					/obj/item/ration,
					/obj/item/ration,
				)

/datum/supply_pack/rogue/adventure_supplies/rollofbandages
	name = "Roll of bandages"
	cost = 35
	contains = list(/obj/item/natural/bundle/cloth/bandage/full)

/datum/supply_pack/rogue/adventure_supplies/small_tent
	name = "Small Tent Kit"
	cost = 70
	contains = list(/obj/item/tent_kit)

/datum/supply_pack/rogue/adventure_supplies/ger
	name = "Ger Kit"
	cost = 140
	contains = list(/obj/item/tent_kit/ger)

/datum/supply_pack/rogue/adventure_supplies/yurt
	name = "Yurt Kit"
	cost = 280
	contains = list(/obj/item/tent_kit/yurt)

/datum/supply_pack/rogue/adventure_supplies/sewingkit
	name = "Sewing Kit"
	cost = 56
	contains = list(/obj/item/repair_kit)

/datum/supply_pack/rogue/adventure_supplies/metalkit
	name = "Armor Plate"
	cost = 100
	contains = list(/obj/item/repair_kit/metal)
