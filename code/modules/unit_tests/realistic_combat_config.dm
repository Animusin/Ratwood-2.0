/// Verifies realistic_combat config flag defaults, macro linkage, and restoration.
/datum/unit_test/realistic_combat_config
	var/saved_realistic_combat
	var/has_saved = FALSE

/datum/unit_test/realistic_combat_config/Destroy()
	if(has_saved && !isnull(saved_realistic_combat))
		CONFIG_SET(flag/realistic_combat, saved_realistic_combat)
	return ..()

/datum/unit_test/realistic_combat_config/Run()
	saved_realistic_combat = CONFIG_GET(flag/realistic_combat)
	has_saved = TRUE

	TEST_ASSERT_EQUAL(saved_realistic_combat, FALSE, "realistic_combat must default to FALSE.")
	TEST_ASSERT_EQUAL(REALISTIC_COMBAT_ENABLED, FALSE, "REALISTIC_COMBAT_ENABLED must default to FALSE.")

	TEST_ASSERT(CONFIG_SET(flag/realistic_combat, TRUE), "CONFIG_SET(flag/realistic_combat, TRUE) must succeed.")
	TEST_ASSERT_EQUAL(CONFIG_GET(flag/realistic_combat), TRUE, "CONFIG_GET(flag/realistic_combat) must return TRUE after enabling.")
	TEST_ASSERT_EQUAL(REALISTIC_COMBAT_ENABLED, TRUE, "REALISTIC_COMBAT_ENABLED must return TRUE after enabling.")

	TEST_ASSERT(CONFIG_SET(flag/realistic_combat, FALSE), "CONFIG_SET(flag/realistic_combat, FALSE) must succeed.")
	TEST_ASSERT_EQUAL(CONFIG_GET(flag/realistic_combat), FALSE, "CONFIG_GET(flag/realistic_combat) must return FALSE after disabling.")
	TEST_ASSERT_EQUAL(REALISTIC_COMBAT_ENABLED, FALSE, "REALISTIC_COMBAT_ENABLED must return FALSE after disabling.")

	// Leave modified prior to Destroy() so teardown restoration is exercised cleanly.
	TEST_ASSERT(CONFIG_SET(flag/realistic_combat, TRUE), "CONFIG_SET(flag/realistic_combat, TRUE) prior to Destroy() must succeed.")
	return TRUE
