#define HOSTILE_ITEM_TEXT "<img src=x onerror='alert(1)'>"

/// Player text must reach examine output and the strip window as text, never as markup.
/datum/unit_test/player_item_text/Run()
	TEST_ASSERT_EQUAL(escape_player_text("<b>\"a\" & 'b'</b>"), "&lt;b&gt;&#34;a&#34; &amp; &#39;b&#39;&lt;/b&gt;", "Markup and quotes must be escaped.")
	TEST_ASSERT_EQUAL(escape_player_text("ab<", 4), "ab&lt;", "The length limit must not cut an entity in half.")
	TEST_ASSERT_EQUAL(escape_player_text(null), "", "A cancelled prompt must stay empty.")

	var/mob/living/carbon/human/wearer = allocate(/mob/living/carbon/human/consistent)
	var/mob/living/carbon/human/viewer = allocate(/mob/living/carbon/human/consistent)

	var/obj/item/clothing/ring/band/ring = allocate(/obj/item/clothing/ring/band)
	ring.engrave(wearer, HOSTILE_ITEM_TEXT, HOSTILE_ITEM_TEXT)
	TEST_ASSERT(ring.choicename && ring.choicedesc, "The ring must be engraved.")
	var/examine_text = jointext(ring.examine(viewer), "")
	TEST_ASSERT(findtext(examine_text, "&lt;img"), "The engraving must show on examine.")
	TEST_ASSERT(!findtext(examine_text, "<img src=x"), "The engraving must not be markup on examine.")
	ring.engrave(wearer, "Second name", "Second description")
	TEST_ASSERT(!findtext(ring.name, "Second"), "A ring can only be engraved once.")

	var/obj/item/clothing/neck/roguetown/ornateamulet/noble/amulet = allocate(/obj/item/clothing/neck/roguetown/ornateamulet/noble)
	amulet.engrave(wearer, "")
	TEST_ASSERT(!amulet.choicename, "An empty name must not use up the engraving.")
	amulet.engrave(wearer, HOSTILE_ITEM_TEXT)
	TEST_ASSERT(amulet.choicename, "The amulet must be renamed.")
	TEST_ASSERT(!findtext(amulet.name, "<"), "The amulet's name must be escaped.")

	// Set raw names, as any missed rename would, so this checks the window itself.
	ring.name = HOSTILE_ITEM_TEXT
	amulet.name = "&lt;b&gt;Ann&#39;s&lt;/b&gt;"
	wearer.equip_to_slot(ring, SLOT_RING)
	wearer.equip_to_slot(amulet, SLOT_NECK)
	TEST_ASSERT_EQUAL(wearer.wear_ring, ring, "The ring must be worn.")
	TEST_ASSERT_EQUAL(wearer.wear_neck, amulet, "The amulet must be worn.")
	var/strip_html = wearer.strip_menu_html()
	TEST_ASSERT(findtext(strip_html, "&lt;img"), "The ring must be listed in the strip window.")
	TEST_ASSERT(!findtext(strip_html, "<img"), "A raw item name must not be markup in the strip window.")
	TEST_ASSERT(findtext(strip_html, "&lt;b&gt;Ann&#39;s"), "An escaped name must not be escaped twice.")
	TEST_ASSERT(findtext(strip_html, "<font color=grey>Mask</font>"), "Empty slots must keep their label.")

/// The broadcast log and the faction command window print these as HTML.
/datum/unit_test/broadcast_and_mount_text/Run()
	TEST_ASSERT_EQUAL(scom_message_html("Hold & wait"), "Hold &amp; wait", "A broadcast must be escaped once.")
	TEST_ASSERT(!findtext(scom_message_html(HOSTILE_ITEM_TEXT), "<"), "A broadcast must not carry markup.")
	var/long_message = scom_message_html("[HOSTILE_ITEM_TEXT][repeat_string(100, "a")]")
	TEST_ASSERT_EQUAL(copytext(long_message, 1, 12), "<small>&lt;", "A long broadcast must be small and still escaped.")

	TEST_ASSERT_EQUAL(saddleborn_mount_name("Ann's mare"), "Ann’s mare", "An ordinary name must stay readable.")
	TEST_ASSERT(!findtext(saddleborn_mount_name(HOSTILE_ITEM_TEXT), "<"), "A mount's name must not carry markup.")
	TEST_ASSERT(length_char(saddleborn_mount_name(repeat_string(500, "a"))) <= MAX_NAME_LEN, "A mount's name must be limited.")
	TEST_ASSERT_EQUAL(saddleborn_mount_name(null), "", "A cancelled prompt must keep the default name.")

#undef HOSTILE_ITEM_TEXT
