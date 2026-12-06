/mob/living/carbon/human/consistent/paper_security_writer/is_literate()
	return TRUE

/datum/unit_test/paper_writer_html/Run()
	var/mob/living/carbon/human/consistent/paper_security_writer/writer = allocate(/mob/living/carbon/human/consistent/paper_security_writer)
	var/obj/item/paper/letter = allocate(/obj/item/paper)
	var/obj/item/natural/feather/pen = allocate(/obj/item/natural/feather)
	TEST_ASSERT(writer.put_in_active_hand(pen), "The writer must be able to hold a quill.")
	letter.writer_draft = "<b>literal</b> *formatted*\n%f"
	var/preview = letter.build_writer_preview(writer)
	TEST_ASSERT(findtext(preview, "&lt;b&gt;literal&lt;/b&gt;"), "The preview must display typed HTML as text.")
	TEST_ASSERT(findtext(preview, "<i>formatted</i><br>"), "The preview must retain supported formatting and line breaks.")
	TEST_ASSERT(letter.append_writer_chunk(writer, TRUE), "The signed draft must be committed to paper.")
	TEST_ASSERT(findtext(letter.info, "&lt;b&gt;literal&lt;/b&gt;"), "The saved draft must store typed HTML as text.")
	TEST_ASSERT(findtext(letter.build_read_info(FALSE), "<i>formatted</i><br>"), "Supported formatting must survive reopening.")
	TEST_ASSERT(findtext(letter.build_read_info(TRUE), ";write=1"), "A physical letter must still offer its write-in field.")
	TEST_ASSERT(!findtext(GLOB.fax_panel.kingsfield_mail_copy(letter), "href="), "The archived copy must show the field without an editing link.")

/datum/unit_test/paper_legacy_html/Run()
	var/obj/item/paper/letter = allocate(/obj/item/paper)
	letter.info = {"<b>Old letter</b><br><span style="color: red">Still here</span><a href="https://example.invalid">Reference</a>"}
	var/html = GLOB.fax_panel.kingsfield_mail_copy(letter)
	TEST_ASSERT(findtext(html, "<b>Old letter</b><br>"), "Preserve basic formatting from earlier letters.")
	TEST_ASSERT(findtext(html, "Still here") && findtext(html, "Reference"), "The legacy letter's text must remain readable.")
	TEST_ASSERT(!findtext(html, "style=") && !findtext(html, "href="), "The archive must strip CSS and links from legacy letters.")
	TEST_ASSERT_EQUAL(letter.build_writer_preview(null), html, "The editor must also sanitize already saved text.")
	TEST_ASSERT_EQUAL(sanitize_paper_html(html), html, "The final display must safely accept an already sanitized copy.")

// Uses the real holder constructor and removes its clientless fixture from the deadmin registry.
/datum/unit_test/paper_admin_href/Run()
	var/fixture_ckey = "papersecuritytest"
	var/datum/admin_rank/rank = new("Paper Security Fixture", R_ADMIN)
	allocated += rank
	var/datum/admins/holder = new(rank, fixture_ckey)
	allocated += holder
	GLOB.deadmins -= fixture_ckey
	TEST_ASSERT(holder.CheckAdminHref("", list("admin_token" = holder.href_token)), "The holder's token must still authorize standard admin links.")
	TEST_ASSERT(holder.CheckAdminHref("", list("admin_token" = RawHrefToken(TRUE))), "Shared server-generated admin links must still authorize.")
	TEST_ASSERT(!holder.CheckAdminHref("", list("admin_token" = "invalid")), "Reject an invalid token.")
	TEST_ASSERT(!holder.CheckAdminHref("", list()), "Reject a missing token.")
