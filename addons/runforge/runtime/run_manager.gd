class_name RFRunManager
extends Node
## Autoload ("RunManager") that drives a run: start, XP, level-up drafts, picks, end, save.
##
## Typical use:
##   RunManager.start_run(pool, schema, xp_curve, -1, player)
##   RunManager.level_up.connect(_show_cards)   # then call RunManager.choose(upgrade)
##   RunManager.add_xp(5)
##   RunManager.end_run({"won": false})

enum State { IDLE, ACTIVE, DRAFTING }

signal state_changed(state: State)
signal run_started(run: RFRunState)
## Emitted once per level gained, one at a time. Call choose() to continue.
signal level_up(level: int, choices: Array[RFUpgradeDef])
signal choices_changed(choices: Array[RFUpgradeDef])
signal upgrade_applied(upgrade: RFUpgradeDef, stacks: int)
signal run_ended(result: Dictionary)

const SAVE_SECTION := &"run"

var state: State = State.IDLE
var run: RFRunState
var drafter := RFUpgradeDrafter.new()
var save_service := RFSaveService.new()
var current_choices: Array[RFUpgradeDef] = []
## Rerolls granted at the start of each run.
var rerolls_per_run: int = 1
## Save automatically when a run ends.
var autosave_on_run_end: bool = true

var _pending_drafts: int = 0
var _schema: RFStatSchema
var _xp_curve: RFXpCurve


func _ready() -> void:
	save_service.register_section(SAVE_SECTION, _save_run, _load_run)


## Starts a fresh run. seed < 0 picks a random seed. context is handed to upgrade effects.
func start_run(pool: RFUpgradePool, schema: RFStatSchema = null, xp_curve: RFXpCurve = null, p_seed: int = -1, context: Object = null) -> RFRunState:
	if run:
		run.dispose()
	var problems := pool.validate()
	for p in problems:
		push_warning("RunForge pool: " + p)
	_schema = schema
	_xp_curve = xp_curve
	run = RFRunState.new(pool, schema, xp_curve, p_seed)
	run.context = context
	run.rerolls_left = rerolls_per_run
	run.leveled_up.connect(_on_leveled_up)
	drafter.pool = pool
	current_choices.clear()
	_pending_drafts = 0
	_set_state(State.ACTIVE)
	run_started.emit(run)
	return run


func is_running() -> bool:
	return state != State.IDLE


func add_xp(amount: int) -> void:
	if run and state != State.IDLE:
		run.add_xp(amount)


## Takes one of the offered upgrades. Returns false if it was not on offer.
func choose(upgrade: RFUpgradeDef) -> bool:
	if state != State.DRAFTING or not current_choices.has(upgrade):
		return false
	run.drafts_taken += 1
	var n := run.apply_upgrade(upgrade)
	current_choices.clear()
	upgrade_applied.emit(upgrade, n)
	advance_draft()
	return true


## Closes the current offer without taking anything and opens the next queued one, if any.
## choose() calls this; add-ons use it for skip-style actions.
func advance_draft() -> void:
	if state != State.DRAFTING:
		return
	current_choices.clear()
	_pending_drafts -= 1
	if _pending_drafts > 0:
		_open_draft()
	else:
		_set_state(State.ACTIVE)


## Replaces the current offer with a fresh draft, without using a reroll.
func redraw_choices() -> void:
	if state != State.DRAFTING:
		return
	current_choices = drafter.draft(run)
	choices_changed.emit(current_choices)


## Grants an upgrade outside a draft (chests, shops, starting kits).
func grant(upgrade: RFUpgradeDef) -> int:
	var n := run.apply_upgrade(upgrade)
	upgrade_applied.emit(upgrade, n)
	return n


## Redraws the current offer. Uses one of run.rerolls_left. Returns false if none are left.
func reroll() -> bool:
	if state != State.DRAFTING or run.rerolls_left <= 0:
		return false
	run.rerolls_left -= 1
	redraw_choices()
	return true


func end_run(result: Dictionary = {}) -> void:
	if run == null:
		return
	var final := result.duplicate()
	final["level"] = run.level
	final["seed"] = run.run_seed
	final["upgrades"] = RFRunState._ids_to_strings(run.stacks)
	run.dispose()
	_set_state(State.IDLE)
	run_ended.emit(final)
	run = null
	current_choices.clear()
	_pending_drafts = 0
	if autosave_on_run_end:
		save_service.save()


## Saves the current run and puts it away without ending it (no run_ended, no rewards),
## for "save and quit". Continue it later with resume_run().
func suspend_run() -> Error:
	if run == null:
		return ERR_DOES_NOT_EXIST
	var err := save_service.save()
	_saved_run = _save_run()
	run.dispose()
	run = null
	current_choices.clear()
	_pending_drafts = 0
	_set_state(State.IDLE)
	return err


func _on_leveled_up(_new_level: int) -> void:
	_pending_drafts += 1
	if state != State.DRAFTING:
		_open_draft()


func _open_draft() -> void:
	current_choices = drafter.draft(run)
	_set_state(State.DRAFTING)
	level_up.emit(run.level - _pending_drafts + 1, current_choices)


func _set_state(s: State) -> void:
	if state == s:
		return
	state = s
	state_changed.emit(s)


func _save_run() -> Dictionary:
	if run == null:
		return {}
	var d := run.to_dict()
	d["pending_drafts"] = _pending_drafts
	d["choices"] = current_choices.map(func(u): return String(u.id))
	return d


func _load_run(data: Dictionary) -> void:
	# Loading never replaces a live run; call resume_run() to continue the saved one.
	_saved_run = data


var _saved_run: Dictionary = {}


func has_saved_run() -> bool:
	return not _saved_run.is_empty()


## Resumes a run from the last loaded save. Returns null if there is none.
func resume_run(pool: RFUpgradePool, schema: RFStatSchema = null, xp_curve: RFXpCurve = null, context: Object = null) -> RFRunState:
	if _saved_run.is_empty():
		return null
	var data := _saved_run
	_saved_run = {}
	_schema = schema
	_xp_curve = xp_curve
	drafter.pool = pool
	return _restore(pool, data, context)


func _restore(pool: RFUpgradePool, data: Dictionary, context: Object = null) -> RFRunState:
	if run:
		run.dispose()
	run = RFRunState.new(pool, _schema, _xp_curve, 0)
	run.context = context
	run.load_dict(data)
	run.leveled_up.connect(_on_leveled_up)
	_pending_drafts = int(data.get("pending_drafts", 0))
	current_choices.clear()
	for id in data.get("choices", []):
		var u := pool.find_by_id(StringName(id))
		if u:
			current_choices.append(u)
	_set_state(State.ACTIVE)
	run_started.emit(run)
	if _pending_drafts > 0:
		if current_choices.is_empty():
			_open_draft()
		else:
			_set_state(State.DRAFTING)
			level_up.emit(run.level - _pending_drafts + 1, current_choices)
	return run
