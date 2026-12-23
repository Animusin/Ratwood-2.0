/// Settings and character changes must share the cached JSON file and persist together.
/datum/unit_test/preferences_cached_savefile/Run()
	var/datum/preferences/prefs = new
	allocated += prefs
	var/path = "data/unit_test_cached_prefs_[rand(1, 999999)].json"
	var/copy = "[path].copy"
	prefs.path = path
	prefs.default_slot = 1
	prefs.asaycolor = "#12ab34"
	prefs.buildmode_auto_open = TRUE
	prefs.donation_ooc_color_enabled = FALSE
	prefs.donation_ooc_font_size_enabled = FALSE
	prefs.real_name = "Cached Savefile Probe"

	var/datum/json_savefile/cached = prefs.get_savefile()
	TEST_ASSERT(prefs.save_preferences(), "Saving preferences through the JSON cache failed.")
	TEST_ASSERT(prefs.save_character(), "Saving a character through the JSON cache failed.")
	TEST_ASSERT_EQUAL(prefs.get_savefile(), cached, "Preference and character saves must share the cache.")

	fcopy(path, copy)
	var/datum/json_savefile/on_disk = new(copy)
	allocated += on_disk
	var/list/settings = on_disk.get_root()
	TEST_ASSERT_EQUAL(settings["asaycolor"], "#12ab34", "Preferences must persist on disk.")
	TEST_ASSERT_EQUAL(settings["buildmode_auto_open"], TRUE, "Build Mode preferences must persist on disk.")
	TEST_ASSERT_EQUAL(settings["donation_ooc_color_enabled"], FALSE, "OOC color preferences must persist on disk.")
	TEST_ASSERT_EQUAL(settings["donation_ooc_font_size_enabled"], FALSE, "OOC font preferences must persist on disk.")
	TEST_ASSERT_EQUAL(on_disk.get_character_name(1), "Cached Savefile Probe", "Character data must persist on disk.")

	prefs.real_name = "Changed In Memory"
	TEST_ASSERT(prefs.load_character(1), "Loading a character through the cache failed.")
	TEST_ASSERT_EQUAL(prefs.real_name, "Cached Savefile Probe", "Loading must restore the saved character.")

	fdel(copy)
	fdel("[path].bak")
	fdel(path)
