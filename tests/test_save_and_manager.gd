extends GutTest

const H = preload("res://tests/helpers.gd")
const PATH := "user://runforge_test_save.json"

var svc: RFSaveService


func before_each() -> void:
	svc = RFSaveService.new()
	svc.path = PATH
	svc.delete_save()


func after_each() -> void:
	svc.delete_save()


func test_round_trip_sections() -> void:
	var store := {"value": 0}
	svc.register_section(&"game", func(): return {"gold": 42}, func(d): store["value"] = int(d["gold"]))
	assert_eq(svc.save(), OK)
	assert_true(svc.has_save())
	assert_false(FileAccess.file_exists(PATH + ".tmp"))
	assert_eq(svc.load(), OK)
	assert_eq(store["value"], 42)


func test_late_registration_and_unknown_sections_survive() -> void:
	svc.register_section(&"meta", func(): return {"souls": 7}, func(_d): pass)
	svc.save()
	var svc2 := RFSaveService.new()
	svc2.path = PATH
	assert_eq(svc2.load(), OK)
	# Nobody owns "meta" yet in svc2; a resave must keep it.
	svc2.save()
	var got := {"souls": -1}
	var svc3 := RFSaveService.new()
	svc3.path = PATH
	svc3.load()
	svc3.register_section(&"meta", func(): return {}, func(d): got["souls"] = int(d["souls"]))
	assert_eq(got["souls"], 7)


func test_rejects_newer_version_and_bad_json() -> void:
	svc.version = 5
	svc.save()
	var old := RFSaveService.new()
	old.path = PATH
	old.version = 1
	assert_eq(old.load(), ERR_FILE_UNRECOGNIZED)
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	assert_eq(svc.load(), ERR_PARSE_ERROR)


class MigratingSave extends RFSaveService:
	func migrate(data: Dictionary, from_version: int) -> Dictionary:
		if from_version < 2:
			var g: Dictionary = data["sections"]["game"]
			g["coins"] = g["gold"]
			g.erase("gold")
		return data


func test_migration_hook() -> void:
	svc.register_section(&"game", func(): return {"gold": 9}, func(_d): pass)
	svc.save()
	var v2 := MigratingSave.new()
	v2.path = PATH
	v2.version = 2
	var got := {}
	v2.register_section(&"game", func(): return {}, func(d): got.merge(d))
	assert_eq(v2.load(), OK)
	assert_eq(int(got["coins"]), 9)


func _make_manager() -> RFRunManager:
	var rm := RFRunManager.new()
	rm.autosave_on_run_end = false
	add_child_autofree(rm)
	rm.save_service.path = PATH
	return rm


func test_manager_level_up_flow() -> void:
	var ups := []
	for i in 5:
		ups.append(H.upgrade(StringName("u%d" % i), null, 1.0, 5))
	var pool := H.pool(ups)
	var rm := _make_manager()
	watch_signals(rm)
	rm.start_run(pool, null, null, 3)
	assert_eq(rm.state, RFRunManager.State.ACTIVE)
	rm.add_xp(100 + 246)  # two levels at once
	assert_eq(rm.state, RFRunManager.State.DRAFTING)
	assert_signal_emit_count(rm, "level_up", 1)
	assert_eq(rm.current_choices.size(), 3)
	assert_false(rm.choose(H.upgrade(&"not_offered")))
	assert_true(rm.choose(rm.current_choices[0]))
	assert_eq(rm.state, RFRunManager.State.DRAFTING, "second queued draft opens")
	assert_signal_emit_count(rm, "level_up", 2)
	assert_true(rm.choose(rm.current_choices[0]))
	assert_eq(rm.state, RFRunManager.State.ACTIVE)
	assert_eq(rm.run.drafts_taken, 2)


func test_manager_reroll_limit() -> void:
	var ups := []
	for i in 6:
		ups.append(H.upgrade(StringName("u%d" % i)))
	var rm := _make_manager()
	rm.rerolls_per_run = 1
	rm.start_run(H.pool(ups), null, null, 4)
	rm.add_xp(100)
	assert_true(rm.reroll())
	assert_false(rm.reroll())


func test_manager_save_and_resume_mid_draft() -> void:
	var ups := []
	for i in 6:
		ups.append(H.upgrade(StringName("u%d" % i), null, 1.0, 3))
	var pool := H.pool(ups)
	var rm := _make_manager()
	rm.start_run(pool, null, null, 11)
	rm.add_xp(100)
	rm.choose(rm.current_choices[1])
	rm.add_xp(246)
	var offered := rm.current_choices.duplicate()
	assert_eq(rm.save_service.save(), OK)

	var rm2 := _make_manager()
	assert_eq(rm2.save_service.load(), OK)
	assert_true(rm2.has_saved_run())
	var run := rm2.resume_run(pool)
	assert_eq(run.level, 3)
	assert_eq(rm2.state, RFRunManager.State.DRAFTING)
	assert_eq(rm2.current_choices, offered)


func test_end_run_result() -> void:
	var rm := _make_manager()
	rm.start_run(H.pool([H.upgrade(&"a")]), null, null, 1)
	watch_signals(rm)
	rm.end_run({"won": true})
	assert_eq(rm.state, RFRunManager.State.IDLE)
	var params: Array = get_signal_parameters(rm, "run_ended")
	assert_true(params[0]["won"])
	assert_eq(params[0]["level"], 1)
	assert_null(rm.run)


func test_advance_draft_skips_without_taking() -> void:
	var ups := []
	for i in 5:
		ups.append(H.upgrade(StringName("u%d" % i)))
	var rm := _make_manager()
	rm.start_run(H.pool(ups), null, null, 5)
	rm.add_xp(100)
	rm.advance_draft()
	assert_eq(rm.state, RFRunManager.State.ACTIVE)
	assert_true(rm.run.stacks.is_empty())


func test_suspend_and_resume() -> void:
	var ups := []
	for i in 4:
		ups.append(H.upgrade(StringName("u%d" % i), null, 1.0, 3))
	var pool := H.pool(ups)
	var rm := _make_manager()
	watch_signals(rm)
	rm.start_run(pool, null, null, 8)
	rm.grant(ups[0])
	assert_eq(rm.suspend_run(), OK)
	assert_signal_not_emitted(rm, "run_ended")
	assert_eq(rm.state, RFRunManager.State.IDLE)
	assert_true(rm.has_saved_run())
	var run := rm.resume_run(pool)
	assert_eq(run.get_stacks(ups[0]), 1)
