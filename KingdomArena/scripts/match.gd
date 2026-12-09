extends Node2D
## A match between two Soras (Kvon, October 29). The mode comes from the menu (stored on the scene tree's root as
## "mode") or `--mode=pvp|cpu|training`; started on its own, it is Training.
## - Player vs. Player: player 1 = WASD + U / I / O, player 2 = arrow keys + number pad 7 / 8 / 9.
## - Player vs. CPU: player 2 is a simple fighter AI.
## - Training: player 2 is a dummy you give simple commands, as in other fighting games' training modes (Street
##   Fighter 6's dummy Action / Guard / Counter settings, Guilty Gear Strive's enemy status + counter-attack):
##   T = its action (stand / crouch / jump / light / medium / heavy attack / grab over and over / CPU that fights back),
##   G = its guard (off / standing / crouching / auto), Y = its counter - what it does the moment it can act again
##   after guarding, being hit or getting up (off / light attack / grab / jump).
##   H = take a hit (hold A to guard it), J = knockdown, R = reset. Health refills.
## Fighters always face each other (they turn around when they cross, on the ground or in the air, once
## any move they are in has ended). "Back" (away from
## the opponent) guards. Best of 3 rounds in the two match modes, then back to the menu (Esc also returns).
## F1 shows hitboxes (red), hurtboxes (blue) and push boxes (yellow).
## Combat rules: one hit per attack; hit-freeze; hitstun with per-hit decay; launcher + juggles; pushback; the
## middle hurtboxes push the fighters apart; crouching attacks hit low, jumping attacks overhead.
## Automated checks (player 1, as in the old test scene): `--walk-demo-ticks=N`, `--back-demo-ticks=N`,
## `--crouch-demo-ticks=N` (from `--crouch-demo-from=M`), `--glide-demo-ticks=N`, `--jump-demo-at=N`
## (`--jump-hold-to=N`, `--jump2-demo-at=M`, `--dash-demo-at=M`), `--bdash-demo-at=N`, `--hit-demo-at=N`,
## `--knock-demo-at=N`, `--light/medium/heavy-demo-at=N[,N...]`, `--grab-demo-at=N[,N...]` (Medium + Heavy), `--qcf-demo-at=N[,N...]` (a quarter circle forward ending on N), `--r1-demo-at=N[,N...]` (dash button held on those frames); the same with a `p2-` prefix for player 2
## (e.g. `--p2-walk-demo-ticks=N`); `--dummy-guard=0-3`, `--dummy-action=0-7`, `--dummy-counter=0-3`, `--show-boxes`, `--trace`, `--capture=<png>`.

const BOXES := preload("res://scripts/sora_boxes.gd")
const FLOOR_Y := 600.0
## The stage is two screens wide (Kvon, November 17: the map moves side to side with the players; the width is my
## choice): the camera follows the fighters' midpoint between its ends, and the screen edges stay the walls.
const STAGE_WIDTH := 2560.0
const START_X := [1060.0, 1500.0]
const LOST_HP_DELAY := 30
## Combo counter (Kvon, December 9: "a simple combo hit counter that reveals if a combo is true or not"): a fighter's
## combo count continues only while the opponent is still reeling / airborne (Fighter.combo_hits resets when they recover),
## so "N HITS" + "TRUE COMBO" shows a true combo; a new hit landing within COMBO_GAP_SHOW game frames after the opponent
## recovered shows "NOT A TRUE COMBO" with how many frames they were free (they could have blocked).
const COMBO_GAP_SHOW := 40
const COMBO_SHOW_FRAMES := 90
const LOST_HP_DRAIN := 120.0
const SPARK_FRAMES := 10
const BARRIER_FRAMES := 16
## Grab landing (Kvon, November 11: a unique effect when a grab lands, the same for every character): drawn by the
## match at the catch, not part of any character's art. Game frames it lasts.
const GRAB_FX_FRAMES := 20
const GUARD_MODES := [&"none", &"stand", &"crouch", &"auto"]
const GUARD_NAMES := ["OFF", "STANDING", "CROUCHING", "AUTO"]
## Training dummy commands (Kvon, November 13). Action: what it does while free. Counter: the buttons it taps while it
## cannot act (guarding, reeling, down), so the input buffer brings the move out on its first free frame.
const DUMMY_ACTIONS := [&"stand", &"crouch", &"jump", &"light", &"medium", &"heavy", &"grab", &"cpu"]
const ACTION_NAMES := ["STAND", "CROUCH", "JUMP", "LIGHT ATTACK", "MEDIUM ATTACK", "HEAVY ATTACK", "GRAB", "CPU (FIGHTS BACK)"]
const ACTION_KEYS := {&"light": ["light"], &"medium": ["medium"], &"heavy": ["heavy"], &"grab": ["medium", "heavy"]}
const COUNTER_NAMES := ["OFF", "LIGHT ATTACK", "GRAB", "JUMP"]
const COUNTER_KEYS := [[], ["light"], ["medium", "heavy"], ["up"]]
## Game frames between the dummy's repeated attacks / grabs (longer than the slowest of them).
const DUMMY_ATTACK_EVERY := 60
const SCREEN_CENTER := Vector2(640, 360)
## The camera's resting height (Kvon, November 17: the floor lower on the screen to show more of the stage behind):
## 60 px above the screen's centre, so the fighters' floor (FLOOR_Y 600) shows 660 px down; the parallax layers move
## less, so more of the castle and sky shows above the floor's edge. It still rises for jumps as before.
const CAMERA_REST_Y := 300.0
const HEAD_ABOVE_FEET := 294.0
## The camera starts rising once a fighter's head is this close to the screen's top (Kvon, November 17: "there isn't
## enough opportunity for the stage to move in the upward direction" - was 40; with the higher jumps every jump now
## lifts the stage a little and a double jump a lot).
const CAMERA_MARGIN := 160.0
const CAMERA_EASE := 0.25
const SKY_COLOR := Color8(19, 28, 57)
## Rounds: game frames for "ROUND n" + "FIGHT!", the K.O. pause, and the winner screen.
const INTRO_FRAMES := 100
const KO_FRAMES := 150
const WIN_FRAMES := 210
const ROUNDS_TO_WIN := 2
## How far the left stick must be pushed (0-1) to count as a direction.
const PAD_STICK_DEADZONE := 0.5
## Ground grab: how high above the grabber's feet the held fighter's top is drawn during the toss (camera).
const GRAB_TOSS_TOP := 590.0
## Air grab: the overhead lift (drawings 19-23) draws the held fighter up to ~470 px above the grabber's feet; the
## camera starts rising two drawings early (it eases) and keeps the health bars clear (+70 px).
const AGRAB_LIFT_TOP := 540.0

var mode := "training"
var p: Array[Fighter] = []
var _hp_shown: Array[float] = [10000.0, 10000.0]
var _lost_wait := [0, 0]
# Combo counter per DEFENDER (the count is drawn on the attacker's side).
var _cmb_count := [0, 0]         # the count shown
var _cmb_gap := [-1, -1]         # frames they were free before this string's first hit (-1 = not shown)
var _cmb_show := [0, 0]          # frames left to show it
var _freeze := 0
var _frames := 0
var _fx: Array[Dictionary] = []
var _show_boxes := false
var _trace := false
var _guard_mode := 0
var _dummy_action := 0
var _dummy_counter := 0
var _demo: Array[Dictionary] = [{}, {}]
var _was_test := {}
var _phase := "fight"  # intro / fight / ko / win (match modes); training stays in fight
var _phase_t := 0
var _round := 1
var _wins := [0, 0]
var _winner := -1
var _camera: Camera2D
var _box_view: Node2D
var _fx_view: Node2D
var _hud: Control
## CPU: planned button holds [{"at": frame, "keys": [...], "len": frames}], next decision frame, the attack of the
## opponent it last decided about.
var _cpu_plan: Array[Dictionary] = []
var _cpu_next := 0
var _cpu_seen_attack := ""
var _rng := RandomNumberGenerator.new()
## CPU: the frame it will try to escape a grab on (-1 = undecided, -2 = it won't).
var _cpu_tech_at := -1
## The grab in progress (empty = none): grabber index, the held fighter's x before the grab, the grabber's frame it
## connected on, and whether the strike's damage has been dealt.
var _grab := {}
## `--start-hp=N`: rounds start with this much health (automated checks of the round flow).
var _start_hp := Fighter.MAX_HP


func _ready() -> void:
	mode = str(get_tree().root.get_meta("mode", "training"))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="):
			mode = arg.trim_prefix("--mode=")
	_rng.seed = 2610
	var sky := ColorRect.new()
	sky.color = SKY_COLOR
	sky.position = Vector2(0, -600)
	sky.size = Vector2(STAGE_WIDTH, 600)
	sky.z_index = -10
	add_child(sky)
	move_child(sky, 0)
	var frames := Fighter.load_frames()
	var smears := Fighter.load_smears()
	for i in 2:
		var f := Fighter.new()
		add_child(f)
		f.setup(frames, smears, START_X[i], 1.0 if i == 0 else -1.0)
		p.append(f)
	p[0].foe = p[1]
	p[1].foe = p[0]
	_camera = Camera2D.new()
	_camera.position = Vector2(SCREEN_CENTER.x, CAMERA_REST_Y)
	_camera.limit_left = 0
	_camera.limit_right = int(STAGE_WIDTH)
	_camera.limit_bottom = 720
	add_child(_camera)
	_camera.make_current()
	_follow_sideways(false)  # start centred on the fighters
	_box_view = Node2D.new()
	_box_view.z_index = 50
	_box_view.draw.connect(_draw_boxes)
	add_child(_box_view)
	_fx_view = Node2D.new()
	_fx_view.z_index = 60
	_fx_view.draw.connect(_draw_fx)
	add_child(_fx_view)
	_hud = Control.new()
	_hud.size = Vector2(1280, 720)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.draw.connect(_draw_hud)
	$HUD.add_child(_hud)
	for child in $HUD.get_children():
		if child is Label:
			child.visible = mode == "training"  # the old test scene's title / controls text
	for i in 2:
		_demo[i] = _parse_demo("" if i == 0 else "p2-")
	for arg in OS.get_cmdline_user_args():
		if arg == "--trace":
			_trace = true
			p[0].trace_tag = "TRACE"
			p[1].trace_tag = "TRACE2"
		elif arg.begins_with("--dummy-guard="):
			_set_guard_mode(int(arg.trim_prefix("--dummy-guard=")))
		elif arg.begins_with("--dummy-action="):
			_dummy_action = clampi(int(arg.trim_prefix("--dummy-action=")), 0, DUMMY_ACTIONS.size() - 1)
		elif arg.begins_with("--dummy-counter="):
			_dummy_counter = clampi(int(arg.trim_prefix("--dummy-counter=")), 0, COUNTER_KEYS.size() - 1)
		elif arg == "--show-boxes":
			_show_boxes = true
		elif arg.begins_with("--start-hp="):
			_start_hp = int(arg.trim_prefix("--start-hp="))
		elif arg.begins_with("--capture="):
			_capture(arg.trim_prefix("--capture="))
	if mode == "training":
		_set_dummy_action(_dummy_action)
	else:
		_start_round()


func _parse_demo(prefix: String) -> Dictionary:
	var d := {"fwd_from": -1, "fwd_to": -1, "walk": -1, "back": -1, "crouch": -1, "crouch_from": 1, "glide": -1, "jump": -1, "jump_hold": -1,
		"jump2": -1, "dash": -1, "bdash": -1, "hit": -1, "knock": -1, "light": [], "medium": [], "heavy": [], "r1": [],
		"grab": [], "qcf": [], "qcb": []}
	var names := {"forward-demo-from": "fwd_from", "forward-demo-to": "fwd_to", "walk-demo-ticks": "walk", "back-demo-ticks": "back", "crouch-demo-ticks": "crouch",
		"crouch-demo-from": "crouch_from", "glide-demo-ticks": "glide", "jump-demo-at": "jump",
		"jump-hold-to": "jump_hold", "jump2-demo-at": "jump2", "dash-demo-at": "dash", "bdash-demo-at": "bdash",
		"hit-demo-at": "hit", "knock-demo-at": "knock"}
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--" + prefix):
			continue
		var rest := arg.trim_prefix("--" + prefix)
		if prefix == "" and rest.begins_with("p2-"):
			continue
		for n: String in names:
			if rest.begins_with(n + "="):
				d[names[n]] = int(rest.trim_prefix(n + "="))
		for k in ["light", "medium", "heavy", "r1", "grab", "qcf", "qcb"]:
			if rest.begins_with(k + "-demo-at="):
				for v in rest.trim_prefix(k + "-demo-at=").split(","):
					d[k].append(int(v))
	return d


func _physics_process(_delta: float) -> void:
	_frames += 1
	_follow_sideways()
	if _freeze > 0:
		_freeze -= 1  # hit-freeze: both fighters hold still (effects and bars keep going)
		if _phase == "fight":
			for i in 2:
				if i == 0 or mode == "pvp":
					p[i].buffer_input(_input_for(i))  # a cancel tapped during the freeze still comes out
	else:
		_phase_step()
		for i in 2:
			var inp := _input_for(i) if _phase == "fight" else {}
			p[i].step(inp)
		_training_tests()
		for i in 2:
			var dx := p[1 - i].position.x - p[i].position.x
			if absf(dx) > 1.0 and not p[i].passing_through():
				p[i].face_toward(signf(dx))
		_grabs()
		_pushback_step()
		if _grab.is_empty() and not p[0].passing_through() and not p[1].passing_through():
			_push_apart()  # the Quick Run passes through  # the held fighter is drawn on the grabber: no pushing during a grab
		_hits()
		_combo_counter_step()
	for e: Dictionary in _fx:
		e["age"] += 1
	_fx = _fx.filter(func(e: Dictionary) -> bool:
		return e["age"] < {&"spark": SPARK_FRAMES, &"grab": GRAB_FX_FRAMES}.get(e["kind"], BARRIER_FRAMES))
	for i in 2:
		if _lost_wait[i] > 0:
			_lost_wait[i] -= 1
		else:
			_hp_shown[i] = move_toward(_hp_shown[i], float(p[i].hp), LOST_HP_DRAIN)
	var top := minf(p[0].position.y, p[1].position.y) - HEAD_ABOVE_FEET
	if not _grab.is_empty():
		# The grab's toss draws the held fighter far above the feet point (up to ~580 px over drawings 10-14).
		var gk := p[_grab["a"]].grab_drawing()
		if gk >= 10 and not p[_grab["a"]].grab_air:
			top = minf(top, p[_grab["a"]].position.y - GRAB_TOSS_TOP)
		elif gk >= 17 and gk <= 23 and p[_grab["a"]].grab_air:
			top = minf(top, p[_grab["a"]].position.y - AGRAB_LIFT_TOP)
	_camera.position.y = lerpf(_camera.position.y, minf(CAMERA_REST_Y, top - CAMERA_MARGIN + SCREEN_CENTER.y),
		CAMERA_EASE)
	_box_view.queue_redraw()
	_fx_view.queue_redraw()
	_hud.queue_redraw()
	if _trace and _frames % 4 == 0:
		print("POS ", _frames, " cam=", snappedf(_camera.position.x, 0.1), ",", snappedf(_camera.position.y, 0.1),
			" sora=", snappedf(p[0].position.x, 0.1), " dummy=", snappedf(p[1].position.x, 0.1),
			",", snappedf(p[1].position.y, 0.1), " ", p[1].state, " freeze=", _freeze, " facing=", p[0].facing, ",",
			p[1].facing)


## The camera follows the fighters' midpoint sideways (stopping at the stage's ends), and the walls move with it:
## WALL_MARGIN px inside the screen's edges, so the fighters can be at most a screen (minus the margins) apart.
## Kvon (November 17): the background snapped sideways on grabs - the held fighter is placed on the grabber, so the
## midpoint jumped on the catch, release and escape, and the camera followed it instantly. Now, during a grab, the held
## fighter counts where it was caught, and the camera eases sideways like it does up and down.
func _follow_sideways(ease := true) -> void:
	var xs := [p[0].position.x, p[1].position.x]
	if not _grab.is_empty():
		xs[1 - int(_grab["a"])] = float(_grab["x"])
	var target := clampf((xs[0] + xs[1]) * 0.5, SCREEN_CENTER.x, STAGE_WIDTH - SCREEN_CENTER.x)
	_camera.position.x = lerpf(_camera.position.x, target, CAMERA_EASE) if ease else target
	Fighter.left_limit = _camera.position.x - SCREEN_CENTER.x + Fighter.WALL_MARGIN
	Fighter.right_limit = _camera.position.x + SCREEN_CENTER.x - Fighter.WALL_MARGIN


## This frame's buttons for fighter i, as forward / back (relative to where he faces), up, down, light, medium, heavy.
func _input_for(i: int) -> Dictionary:
	var f := p[i]
	var right := false
	var left := false
	var inp := {}
	if i == 0:
		# Player 1 = the input map's p1_* actions (Kvon, December 8: "make edits to the input map directly") - keyboard
		# W A S D / U I O and any controller (D-pad or left stick, Square / Triangle / Circle, R1), rebindable in
		# Godot's Project Settings > Input Map. Every action listens to all devices.
		right = Input.is_action_pressed(&"p1_right")
		left = Input.is_action_pressed(&"p1_left")
		inp = {"up": Input.is_action_pressed(&"p1_up"), "down": Input.is_action_pressed(&"p1_down"),
			"light": Input.is_action_pressed(&"p1_light"), "medium": Input.is_action_pressed(&"p1_medium"),
			"heavy": Input.is_action_pressed(&"p1_heavy"), "dash": Input.is_action_pressed(&"p1_dash")}
	elif mode == "pvp":
		right = Input.is_physical_key_pressed(KEY_RIGHT)
		left = Input.is_physical_key_pressed(KEY_LEFT)
		inp = {"up": Input.is_physical_key_pressed(KEY_UP), "down": Input.is_physical_key_pressed(KEY_DOWN),
			"light": Input.is_physical_key_pressed(KEY_KP_7), "medium": Input.is_physical_key_pressed(KEY_KP_8),
			"heavy": Input.is_physical_key_pressed(KEY_KP_9)}
	elif mode == "cpu":
		inp = _cpu_input(f, p[0])
	else:
		inp = _dummy_input(f)
	if right or left:
		inp["forward"] = (right and f.facing > 0.0) or (left and f.facing < 0.0)
		inp["back"] = (left and f.facing > 0.0) or (right and f.facing < 0.0)
	# Timed demo presses for automated checks (relative to his facing).
	var d: Dictionary = _demo[i]
	var t := f._tick + 1
	if (d["fwd_from"] > 0 and t >= d["fwd_from"] and t <= d["fwd_to"]) or t <= d["walk"] or (d["glide"] > 0 and (t <= 3 or (t >= 7 and t <= d["glide"]))) \
			or (d["dash"] > 0 and (t - d["dash"]) in [0, 1, 5, 6]):
		inp["forward"] = true
	if t <= d["back"] or (d["bdash"] > 0 and (t - d["bdash"]) in [0, 1, 5, 6]):
		inp["back"] = true
	if d["crouch_from"] <= t and t <= d["crouch"]:
		inp["down"] = true
	if t == d["jump"] or t == d["jump2"] or (d["jump"] > 0 and d["jump"] <= t and t <= d["jump_hold"]):
		inp["up"] = true
	for k in ["light", "medium", "heavy"]:
		if t in d[k]:
			inp[k] = true
	for q: int in d["qcf"]:  # a quarter circle forward ending on frame q (press the button with --light-demo-at=q etc.)
		if t >= q - 6 and t <= q - 3:
			inp["down"] = true
		if t >= q - 4 and t <= q:
			inp["forward"] = true
			inp["back"] = false
	for q: int in d["qcb"]:  # a quarter circle back ending on frame q
		if t >= q - 6 and t <= q - 3:
			inp["down"] = true
		if t >= q - 4 and t <= q:
			inp["back"] = true
			inp["forward"] = false
	if t in d["r1"]:
		inp["dash"] = true  # the dash button (R1)
	if t in d["grab"]:
		inp["medium"] = true
		inp["heavy"] = true
	return inp


## The training dummy's buttons, from its Action and Counter commands.
func _dummy_input(f: Fighter) -> Dictionary:
	var action: StringName = DUMMY_ACTIONS[_dummy_action]
	if action == &"cpu":
		return _cpu_input(f, p[0])
	if f.state == &"held":
		return {}  # no buttons while grabbed: Medium + Heavy there would escape every grab
	var inp := {"down": action == &"crouch" or (action == &"stand" and GUARD_MODES[_guard_mode] == &"crouch")}
	if f.state != &"control":
		if f._tick % 4 < 2:  # a fresh tap every 4 frames: always one inside the 5-frame input buffer
			for k: String in COUNTER_KEYS[_dummy_counter]:
				inp[k] = true
	elif action == &"jump":
		inp["up"] = true
	elif ACTION_KEYS.has(action) and f._tick % DUMMY_ATTACK_EVERY < 2:
		for k: String in ACTION_KEYS[action]:
			inp[k] = true
	return inp


## Training tests for player 1: H = a medium hit from in front (guarded if A is held), J = a knockdown.
func _training_tests() -> void:
	if mode != "training":
		return
	var f := p[0]
	var t := f._tick
	var hit: bool = t == _demo[0]["hit"] or Input.is_physical_key_pressed(KEY_H)
	var knock: bool = t == _demo[0]["knock"] or Input.is_physical_key_pressed(KEY_J)
	if hit and not _was_test.get("hit", false) and f.state != &"down":
		var guarded := f.take_hit(&"medium", &"mid", false, -f.facing)
		_add_fx(&"barrier" if guarded else &"spark", f.position + Vector2(60 * f.facing, -150), -f.facing)
		_lost_wait[0] = LOST_HP_DELAY
	if knock and not _was_test.get("knock", false) and f.state != &"down":
		f.knockdown()
	_was_test["hit"] = hit
	_was_test["knock"] = knock
	for i in 2:
		if p[i].hp == 0:
			p[i].hp = Fighter.MAX_HP  # training: health refills
			p[i].ko = false


func _hits() -> void:
	# Both directions are found first so two attacks landing on the same frame trade.
	var found: Array[Dictionary] = []
	for i in 2:
		var h := _find_hit(p[i], p[1 - i])
		if not h.is_empty():
			found.append(h)
	for h: Dictionary in found:
		var a: Fighter = h["a"]
		var d: Fighter = h["d"]
		var attack := String(a.sprite.animation)
		var info := a.hit_info()  # strength, level (low / mid / overhead), launch, Quick Run overrides
		var strength: StringName = info["strength"]
		var level: StringName = info["level"]
		var away := 1.0 if d.position.x >= a.position.x else -1.0
		a.attack_hit = true
		# Fast fall (Kvon): a jumping attack makes him drop fast after touching an opponent on the ground; against a
		# juggled opponent only the Jumping Heavy does. Checked before the hit, which may launch him.
		a.fast_fall_hit = not d.is_airborne() or (d.state == &"hurt_air" and attack == "attack_jheavy")
		_freeze = maxi(_freeze, int(info.get("freeze", Fighter.HIT_FREEZE[strength])))
		var guarded := d.take_hit(strength, level, info["launch"], away, info)
		a.attack_guarded = guarded  # a guarded ground attack can still chain, but not jump cancel
		_add_fx(&"barrier" if guarded else &"spark", h["contact"], -away)
		if not guarded:
			_lost_wait[p.find(d)] = LOST_HP_DELAY
			_combo_counter_hit(d)
		if _trace:
			if guarded:
				print("GUARD ", a._tick, " ", attack, " ", level, " ", d.sprite.animation)
			else:
				print("HIT ", a._tick, " ", attack, " ", d.last_damage, " dummy_hp=", d.hp, " ",
					d.state, " combo=", d.combo_hits)
	if mode != "training" and _phase == "fight" and (p[0].hp == 0 or p[1].hp == 0):
		_phase = "ko"
		_phase_t = 0
		_winner = -1 if p[0].hp == 0 and p[1].hp == 0 else (0 if p[1].hp == 0 else 1)
		if _winner >= 0:
			_wins[_winner] += 1
		if _trace:
			print("KO winner=", _winner, " wins=", _wins)


## Ground grab (Kvon): on the grabber's frame 7 the opponent must be on the ground, close in front and free (not
## reeling, guarding, flying, lying or getting up, not already held); otherwise it's a miss. While it holds, the held
## fighter is drawn on the grabber (same feet point and facing, in front or behind per drawing). Medium + Heavy within
## GRAB_TECH_FRAMES of the catch escapes: both pushed apart, no damage. The strike deals the damage with a hit-freeze;
## when the strike drawing ends, the held fighter is knocked down from where he is drawn.
func _grabs() -> void:
	if _grab.is_empty() and p[0].grab_ready() and p[1].grab_ready() and p[0].grab_air == p[1].grab_air:
		# Grab clash (Kvon: a grab countered with a grab): both check on the same frame within reach of each other - a
		# tech: both let go and are pushed apart (GRAB_TECH_PUSH), like an escape.
		var cdx := p[1].position.x - p[0].position.x
		var reach: float = Fighter.AGRAB_RANGE if p[0].grab_air else Fighter.GRAB_RANGE
		if absf(cdx) <= reach and (not p[0].grab_air or absf(p[1].position.y - p[0].position.y) <= Fighter.AGRAB_RANGE_Y):
			var side := 1.0 if cdx >= 0.0 else -1.0
			for i in 2:
				var f := p[i]
				f.end_grab(f.position.x, f.grab_air, f.position.y)
				f.push_v = Fighter.GRAB_TECH_PUSH
				f.push_dir = -side if i == 0 else side
			_add_fx(&"barrier", (p[0].position + p[1].position) * 0.5 + Vector2(0, -150), side)
			if _trace:
				print("GRAB_CLASH ", p[0]._tick)
			return
	if _grab.is_empty():
		for i in 2:
			var a := p[i]
			var d := p[1 - i]
			if not a.grab_ready():
				continue
			var dx := d.position.x - a.position.x
			var dy := d.position.y - a.position.y
			# Ground grab: a grounded opponent in range; air grab: an airborne one (Kvon: neither works on the other).
			var in_reach: bool = (a.grab_air and d.is_airborne() and absf(dx) <= Fighter.AGRAB_RANGE
				and absf(dy) <= Fighter.AGRAB_RANGE_Y) or (not a.grab_air and not d.is_airborne()
				and absf(dx) <= Fighter.GRAB_RANGE)
			if d.state == &"control" and d.grab_t < 0 and in_reach and signf(dx) == a.facing:
				a.grab_connect()
				_grab = {"a": i, "x": d.position.x, "y": d.position.y, "t0": a.grab_t, "struck": false}
				# The catch point: between the two at chest height, a little toward the one grabbed.
				_add_fx(&"grab", Vector2(a.position.x + dx * 0.6, a.position.y - 170.0), a.facing)
				d.start_held(a.grab_air)
				if _trace:
					print("GRAB ", a._tick, " dist=", snappedf(absf(dx), 0.1))
				break
			a.grab_whiff()
			if _trace:
				print("GRAB_MISS ", a._tick, " dist=", snappedf(absf(dx), 0.1), " ", d.state)
	if _grab.is_empty():
		return
	var gi: int = _grab["a"]
	var g := p[gi]
	var h := p[1 - gi]
	var k := g.grab_drawing()
	var air: bool = g.grab_air
	if k < 0 or h.state != &"held":
		g.z_index = 0
		h.z_index = 0
		_grab = {}  # the grab ended some other way
		return
	if h.tech_request and g.grab_t - int(_grab["t0"]) <= Fighter.GRAB_TECH_FRAMES:
		# Escaped: both stand, pushed apart.
		var side := 1.0 if float(_grab["x"]) >= g.position.x else -1.0
		h.end_grab(float(_grab["x"]), air, float(_grab["y"]) if air else Fighter.FLOOR_Y)
		g.z_index = 0
		g.end_grab(g.position.x, air, g.position.y)
		h.push_v = Fighter.GRAB_TECH_PUSH
		h.push_dir = side
		g.push_v = Fighter.GRAB_TECH_PUSH
		g.push_dir = -side
		_add_fx(&"barrier", (g.position + h.position) * 0.5 + Vector2(0, -150), -side)
		if _trace:
			print("GRAB_TECH ", g._tick)
		_grab = {}
		return
	h.tech_request = false  # presses after the window don't count
	if k > (Fighter.AGRAB_LAST_HELD if air else Fighter.GRAB_STRIKE):
		# The last held drawing is over: the knockdown takes over from where he is drawn (air: thrown down).
		var rel: Vector2 = Fighter.AGRAB_RELEASE_AT if air else Fighter.GRAB_RELEASE_AT
		var at := g.position + Vector2(rel.x * g.facing, rel.y)
		at.x = clampf(at.x, Fighter.left_limit, Fighter.right_limit)
		at.y = minf(at.y, Fighter.FLOOR_Y)
		h.release_from_grab(at, g.facing, air)
		g.z_index = 0
		if _trace:
			print("GRAB_RELEASE ", g._tick, " at=", at)
		_grab = {}
		return
	h.position = g.position
	h.set_facing(g.facing)
	h.show_held(k, air)
	# Behind / in front of the grabber per drawing (never below 0: that would put him behind the arena too).
	g.z_index = 2 if (Fighter.AGRAB_BEHIND if air else Fighter.GRAB_BEHIND)[k] else 1
	h.z_index = 3 - g.z_index
	if k == (Fighter.AGRAB_THROW if air else Fighter.GRAB_STRIKE) and not _grab["struck"]:
		_grab["struck"] = true
		h.hp = maxi(h.hp - Fighter.GRAB_DAMAGE, 0)
		_freeze = maxi(_freeze, Fighter.GRAB_FREEZE)
		_lost_wait[1 - gi] = LOST_HP_DELAY
		if _trace:
			print("GRAB_HIT ", g._tick, " ", Fighter.GRAB_DAMAGE, " hp=", h.hp)
		if mode != "training" and _phase == "fight" and h.hp == 0:
			_phase = "ko"
			_phase_t = 0
			_winner = gi
			_wins[_winner] += 1


## Attacker a's hitbox overlapping defender d's hurtbox (a knocked-down fighter can't be hit).
func _find_hit(a: Fighter, d: Fighter) -> Dictionary:
	if a.attack_hit or a.state != &"control" or d.state == &"down" or d.passing_through():
		return {}
	for hb: Rect2 in a.boxes(BOXES.HIT):
		for b: Rect2 in d.boxes(BOXES.HURT):
			if hb.intersects(b):
				return {"a": a, "d": d, "contact": hb.intersection(b).get_center()}
	return {}


## Pushback after a hit or guard: the one hit slides away, slowing; pinned at a screen edge, the attacker slides
## back instead.
func _pushback_step() -> void:
	for i in 2:
		var d := p[i]
		if d.push_v < 0.2 or d.state == &"hurt_air":
			d.push_v = 0.0
			continue
		var to := clampf(d.position.x + d.push_dir * d.push_v, Fighter.left_limit, Fighter.right_limit)
		var left := d.push_v - absf(to - d.position.x)
		d.position.x = to
		if left > 0.0:
			var a := p[1 - i]
			a.position.x = clampf(a.position.x - d.push_dir * left, Fighter.left_limit, Fighter.right_limit)
		d.push_v *= Fighter.PUSH_SLOW


## When the two fighters' middle hurtboxes touch they push each other apart (Kvon): the overlap is split, so
## walking into the other shoves it along at half speed; one at a screen edge can't move, so the other takes it.
func _push_apart() -> void:
	var overlap := 0.0
	for a: Rect2 in p[0].middle_box(BOXES.HURT):
		for b: Rect2 in p[1].middle_box(BOXES.HURT):
			if a.intersects(b):
				overlap = maxf(overlap, minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x))
	if overlap <= 0.0:
		return
	var side := 1.0 if p[1].position.x >= p[0].position.x else -1.0
	var to := clampf(p[1].position.x + side * overlap * 0.5, Fighter.left_limit, Fighter.right_limit)
	var moved := absf(to - p[1].position.x)
	p[1].position.x = to
	p[0].position.x = clampf(p[0].position.x - side * (overlap - moved), Fighter.left_limit, Fighter.right_limit)


## Rounds (match modes): "ROUND n" / "FIGHT!", fight, K.O. pause, then the next round or the winner, then the menu.
func _phase_step() -> void:
	if mode == "training":
		return
	_phase_t += 1
	if _phase == "intro" and _phase_t >= INTRO_FRAMES:
		_phase = "fight"
	elif _phase == "ko" and _phase_t >= KO_FRAMES:
		if _wins[0] >= ROUNDS_TO_WIN or _wins[1] >= ROUNDS_TO_WIN:
			_phase = "win"
			_phase_t = 0
		else:
			_round += 1
			_start_round()
	elif _phase == "win" and _phase_t >= WIN_FRAMES:
		_to_menu()


func _start_round() -> void:
	_phase = "intro"
	_phase_t = 0
	_cpu_plan.clear()
	_grab = {}
	for i in 2:
		p[i].reset(START_X[i], 1.0 if i == 0 else -1.0)
		p[i].hp = _start_hp
		_hp_shown[i] = float(_start_hp)
	if _trace:
		print("ROUND ", _round, " wins=", _wins)


func _to_menu() -> void:
	if _trace:
		print("TO MENU")
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


## The simple CPU (Kvon): walks in or backs off, attacks when in range (lows and jump-ins too), guards some
## attacks by holding back (crouching against lows), and after landing its launcher jumps in for a juggle.
## Every decision is a short plan of held buttons; a few frames pass between decisions.
func _cpu_input(me: Fighter, foe: Fighter) -> Dictionary:
	var now := _frames
	if me.state == &"held":
		# Grabbed: escapes about a third of the time, a few frames in (inside the window).
		if _cpu_tech_at == -1:
			_cpu_tech_at = now + _rng.randi_range(2, 7) if _rng.randf() < 0.35 else -2
		if now == _cpu_tech_at:
			return {"medium": true, "heavy": true}
		return {}
	_cpu_tech_at = -1
	if me.state != &"control":
		_cpu_plan.clear()
		_cpu_next = now + _rng.randi_range(4, 10)
	var foe_attack := String(foe.sprite.animation) if foe.is_attacking() else ""
	var dist := absf(foe.position.x - me.position.x)
	if foe_attack != "" and foe_attack != _cpu_seen_attack and me.state == &"control" and dist < 330.0:
		_cpu_seen_attack = foe_attack
		if _rng.randf() < 0.5:
			_cpu_plan = [{"at": now + _rng.randi_range(2, 6), "keys": ["back"] + (["down"] if
				foe_attack.begins_with("attack_c") else []), "len": 26}]
			_cpu_next = now + 30
	if foe_attack == "":
		_cpu_seen_attack = ""
	if foe.state == &"hurt_air" and me.state == &"control" and not me.is_airborne() and _cpu_plan.is_empty() \
			and _rng.randf() < 0.6:
		# Juggle: jump in after it and strike.
		_cpu_plan = [{"at": now, "keys": ["up", "forward"], "len": 24},
			{"at": now + 14, "keys": ["medium" if _rng.randf() < 0.5 else "light"], "len": 2}]
		_cpu_next = now + 50
	if now >= _cpu_next and _cpu_plan.is_empty() and me.state == &"control":
		var r := _rng.randf()
		if dist > 300.0:
			if r < 0.2:
				_cpu_plan = [{"at": now, "keys": ["up", "forward"], "len": 24},
					{"at": now + 20, "keys": ["heavy"], "len": 2}]
			else:
				_cpu_plan = [{"at": now, "keys": ["forward"], "len": _rng.randi_range(18, 34)}]
		elif dist > 190.0:
			if r < 0.35:
				_cpu_plan = [{"at": now, "keys": ["forward"], "len": _rng.randi_range(10, 18)}]
			elif r < 0.6:
				_cpu_plan = [{"at": now, "keys": ["medium"], "len": 2}]
			elif r < 0.75:
				_cpu_plan = [{"at": now, "keys": ["down", "medium"], "len": 3}]
			else:
				_cpu_plan = [{"at": now, "keys": ["back"], "len": _rng.randi_range(8, 14)}]
		else:
			if r < 0.25:
				_cpu_plan = [{"at": now, "keys": ["light"], "len": 2}]
			elif r < 0.45:
				_cpu_plan = [{"at": now, "keys": ["down", "light"], "len": 3}]
			elif r < 0.6:
				_cpu_plan = [{"at": now, "keys": ["down", "heavy"], "len": 3}]
			elif r < 0.7:
				_cpu_plan = [{"at": now, "keys": ["heavy"], "len": 2}]
			elif r < 0.8:
				_cpu_plan = [{"at": now, "keys": ["medium", "heavy"], "len": 2}]  # the grab
			else:
				_cpu_plan = [{"at": now, "keys": ["back"], "len": _rng.randi_range(10, 18)}]
		_cpu_next = now + _rng.randi_range(14, 30)
	var inp := {}
	var keep: Array[Dictionary] = []
	for step: Dictionary in _cpu_plan:
		if now >= step["at"] and now < step["at"] + step["len"]:
			for k: String in step["keys"]:
				inp[k] = true
		if now < step["at"] + step["len"]:
			keep.append(step)
	_cpu_plan = keep
	return inp


func _set_guard_mode(m: int) -> void:
	_guard_mode = m
	if mode == "training":
		# The CPU action guards the way the CPU does (by holding back), not by the dummy's guard setting.
		p[1].guard_mode = &"input" if DUMMY_ACTIONS[_dummy_action] == &"cpu" else GUARD_MODES[m]


func _set_dummy_action(a: int) -> void:
	_dummy_action = a
	_cpu_plan.clear()
	_set_guard_mode(_guard_mode)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.physical_keycode:
		KEY_F1:
			_show_boxes = not _show_boxes
		KEY_ESCAPE:
			_to_menu()
		KEY_G:
			if mode == "training":
				_set_guard_mode((_guard_mode + 1) % GUARD_MODES.size())
		KEY_R:
			if mode == "training":
				_reset_training()
		KEY_T:
			if mode == "training":
				_set_dummy_action((_dummy_action + 1) % DUMMY_ACTIONS.size())
		KEY_Y:
			if mode == "training":
				_dummy_counter = (_dummy_counter + 1) % COUNTER_KEYS.size()


## Controller buttons in Training: Create = dummy guard mode (G), Options = dummy action (T), R3 = dummy counter (Y),
## touchpad press or L3 = reset (R), L1 = boxes (F1). L3 because browsers don't report the touchpad press (it isn't part
## of the standard web gamepad layout) - the GitHub Pages build needs another reset button.
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventJoypadButton and event.pressed) or mode != "training":
		return
	# (any connected controller; it used to accept only the first device in the list)
	match event.button_index:
		JOY_BUTTON_BACK:
			_set_guard_mode((_guard_mode + 1) % GUARD_MODES.size())
		JOY_BUTTON_START:
			_set_dummy_action((_dummy_action + 1) % DUMMY_ACTIONS.size())
		JOY_BUTTON_RIGHT_STICK:
			_dummy_counter = (_dummy_counter + 1) % COUNTER_KEYS.size()
		JOY_BUTTON_TOUCHPAD, JOY_BUTTON_LEFT_STICK:
			_reset_training()
		JOY_BUTTON_LEFT_SHOULDER:
			_show_boxes = not _show_boxes


func _reset_training() -> void:
	_grab = {}
	for i in 2:
		p[i].reset(START_X[i], 1.0 if i == 0 else -1.0)
		_hp_shown[i] = float(Fighter.MAX_HP)


func _add_fx(kind: StringName, pos: Vector2, dir: float) -> void:
	_fx.append({"kind": kind, "pos": pos, "dir": dir, "age": 0})


func _draw_boxes() -> void:
	if not _show_boxes:
		return
	for f: Fighter in p:
		for r: Rect2 in f.boxes(BOXES.HURT):
			_box_view.draw_rect(r, Color(0.2, 0.5, 1.0, 0.22))
			_box_view.draw_rect(r, Color(0.3, 0.6, 1.0, 0.9), false, 2.0)
		for r: Rect2 in f.middle_box(BOXES.HURT):
			_box_view.draw_rect(r, Color(1.0, 0.9, 0.2, 0.9), false, 2.0)
		for r: Rect2 in f.boxes(BOXES.HIT):
			_box_view.draw_rect(r, Color(1.0, 0.15, 0.15, 0.28))
			_box_view.draw_rect(r, Color(1.0, 0.2, 0.2, 0.95), false, 2.0)


## Hit spark: a white flash with gold rays. Guard barrier (Kingdom Hearts style): a pale blue hexagon shield.
func _draw_fx() -> void:
	for e: Dictionary in _fx:
		var pos: Vector2 = e["pos"]
		if e["kind"] == &"grab":
			_draw_grab_fx(pos, float(e["age"]) / GRAB_FX_FRAMES)
			continue
		if e["kind"] == &"spark":
			var t := float(e["age"]) / SPARK_FRAMES
			for k in 8:
				var d := Vector2.from_angle(TAU * k / 8.0 + 0.3)
				var inner := 8.0 + 18.0 * t
				var outer := inner + (46.0 if k % 2 == 0 else 26.0) * (1.0 - 0.4 * t)
				_fx_view.draw_line(pos + d * inner, pos + d * outer, Color(1.0, 0.9, 0.45, 1.0 - t), 5.0)
			_fx_view.draw_circle(pos, 16.0 * (1.0 - t), Color(1, 1, 1, 1.0 - t))
		else:
			var t := float(e["age"]) / BARRIER_FRAMES
			var center := pos + Vector2(e["dir"] * 8.0, 0)
			for ring in 2:
				var r := (78.0 + 22.0 * t) * (1.0 if ring == 0 else 0.7)
				var pts := PackedVector2Array()
				for k in 7:
					var ang := TAU * k / 6.0 + PI / 6.0
					pts.append(center + Vector2(cos(ang) * r * 0.6, sin(ang) * r))
				if ring == 0:
					_fx_view.draw_colored_polygon(pts.slice(0, 6), Color(0.55, 0.85, 1.0, 0.45 * (1.0 - t)))
				_fx_view.draw_polyline(pts, Color(0.9, 0.98, 1.0, 1.0 - t), 4.0 if ring == 0 else 2.5)


## Grab landing (universal): a white flash, four violet chevrons snapping in onto the catch point like a clamp
## closing (fast, then held), and a ring expanding out from it - unlike the hit spark (gold rays out) and the guard
## barrier (blue hexagon). t = 0 -> 1 over GRAB_FX_FRAMES.
func _draw_grab_fx(pos: Vector2, t: float) -> void:
	var fade := 1.0 - t
	var violet := Color(0.82, 0.42, 1.0, fade)
	var pale := Color(1.0, 0.92, 1.0, fade)
	if t < 0.25:
		_fx_view.draw_circle(pos, 34.0 * (1.0 - t * 4.0) + 6.0, Color(1, 1, 1, 1.0 - t * 4.0))
	var close := minf(1.0, t / 0.3)
	close = 1.0 - (1.0 - close) * (1.0 - close)  # ease out: snaps in, then holds
	var r := lerpf(96.0, 26.0, close)
	for k in 4:
		var d := Vector2.from_angle(TAU * k / 4.0 + PI / 4.0)
		var n := d.orthogonal()
		var tip := pos + d * r
		var arm := 22.0
		var pts := PackedVector2Array([tip + d * arm + n * arm, tip, tip + d * arm - n * arm])
		_fx_view.draw_polyline(pts, violet, 9.0)
		_fx_view.draw_polyline(pts, pale, 3.5)
	var ring := 20.0 + 70.0 * t
	_fx_view.draw_arc(pos, ring, 0.0, TAU, 40, Color(0.82, 0.42, 1.0, 0.8 * fade), 5.0 * fade + 1.0)


## Kingdom Hearts style health bars (dark frame + light rim, green bar with a bright top stripe and darker bottom,
## red for health just lost), names, round-win markers, the announcer text and the training guard mode.
## Combo counter: a hit landed on defender d (not guarded). Its first hit (combo_hits 1) after he recovered out of a
## combo within COMBO_GAP_SHOW frames is flagged: he was free for that many frames - it wasn't a true combo.
func _combo_counter_hit(d: Fighter) -> void:
	var j := p.find(d)
	if d.combo_hits == 1:
		var free: int = d._tick - d.combo_recovered_tick + 1  # he could act from the frame he recovered
		_cmb_gap[j] = free if free <= COMBO_GAP_SHOW else -1
	_cmb_count[j] = d.combo_hits
	_cmb_show[j] = COMBO_SHOW_FRAMES
	if _trace and (d.combo_hits >= 2 or _cmb_gap[j] >= 0):
		print("COMBO ", j, " hits=", d.combo_hits, " gap=", _cmb_gap[j])


## Once per game frame: the counter fades once the combo is over.
func _combo_counter_step() -> void:
	for j in 2:
		if _cmb_show[j] > 0 and p[j].combo_hits == 0:
			_cmb_show[j] -= 1


func _draw_combo_counter(font: Font, ink: Color) -> void:
	for j in 2:
		if _cmb_show[j] <= 0:
			continue
		var a := 1 - j  # drawn under the attacker's bar
		var count: int = _cmb_count[j]
		var fade: float = clampf(_cmb_show[j] / 20.0, 0.0, 1.0)
		var x := 40.0 if a == 0 else 720.0
		var align := HORIZONTAL_ALIGNMENT_LEFT if a == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		var y := 150.0
		if count >= 2:
			var big := "%d HITS" % count
			_hud.draw_string_outline(font, Vector2(x, y), big, align, 520.0, 40, 8, Color(ink, fade))
			_hud.draw_string(font, Vector2(x, y), big, align, 520.0, 40, Color(Color8(255, 226, 120), fade))
			y += 26.0
			if _cmb_gap[j] < 0:
				_hud.draw_string_outline(font, Vector2(x, y), "TRUE COMBO", align, 520.0, 18, 5, Color(ink, fade))
				_hud.draw_string(font, Vector2(x, y), "TRUE COMBO", align, 520.0, 18, Color(Color8(120, 235, 140), fade))
				y += 24.0
		if _cmb_gap[j] >= 0:
			var note := "NOT A TRUE COMBO - free for %d frame%s" % [_cmb_gap[j], "" if _cmb_gap[j] == 1 else "s"]
			_hud.draw_string_outline(font, Vector2(x, y), note, align, 520.0, 18, 5, Color(ink, fade))
			_hud.draw_string(font, Vector2(x, y), note, align, 520.0, 18, Color(Color8(255, 110, 110), fade))


func _draw_hud() -> void:
	var font := ThemeDB.fallback_font
	var ink := Color8(10, 16, 40)
	var names := ["SORA", "SORA" if mode == "pvp" else ("SORA (CPU)" if mode == "cpu" else "TRAINING DUMMY")]
	_draw_combo_counter(font, ink)
	for i in 2:
		var bar := Rect2(40.0 if i == 0 else 720.0, 34.0, 520.0, 20.0)
		_hud.draw_rect(bar.grow(4.0), ink)
		_hud.draw_rect(bar.grow(4.0), Color8(185, 200, 232), false, 2.0)
		_hud.draw_rect(bar, Color8(28, 34, 58))
		for part in 2:
			var share: float = (_hp_shown[i] if part == 0 else float(p[i].hp)) / Fighter.MAX_HP
			var w := bar.size.x * share
			var fill := Rect2(bar.position.x if i == 0 else bar.end.x - w, bar.position.y, w, bar.size.y)
			if part == 0:
				_hud.draw_rect(fill, Color8(214, 40, 40))
			else:
				_hud.draw_rect(fill, Color8(46, 196, 64))
				_hud.draw_rect(Rect2(fill.position, Vector2(w, 5)), Color8(150, 245, 150))
				_hud.draw_rect(Rect2(fill.position + Vector2(0, 15), Vector2(w, 5)), Color8(24, 128, 44))
		var side := HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		var other := HORIZONTAL_ALIGNMENT_RIGHT if i == 0 else HORIZONTAL_ALIGNMENT_LEFT
		var at := Vector2(bar.position.x, 26)
		_hud.draw_string_outline(font, at, names[i], side, bar.size.x, 18, 4, ink)
		_hud.draw_string(font, at, names[i], side, bar.size.x, 18, Color8(235, 240, 255))
		_hud.draw_string_outline(font, at, str(p[i].hp), other, bar.size.x, 16, 4, ink)
		_hud.draw_string(font, at, str(p[i].hp), other, bar.size.x, 16, Color8(170, 255, 170))
		if mode != "training":
			for k in ROUNDS_TO_WIN:
				var c := Vector2((bar.position.x + 12 + 26 * k) if i == 0 else (bar.end.x - 12 - 26 * k), 72)
				_hud.draw_circle(c, 9.0, ink)
				_hud.draw_circle(c, 7.0, Color8(255, 210, 70) if _wins[i] > k else Color8(48, 56, 86))
	if mode == "training":
		var lines := ["ACTION: %s  (T)" % ACTION_NAMES[_dummy_action], "GUARD: %s  (G)" % GUARD_NAMES[_guard_mode],
			"COUNTER: %s  (Y)" % COUNTER_NAMES[_dummy_counter]]
		if DUMMY_ACTIONS[_dummy_action] == &"cpu":
			lines = [lines[0]]  # the CPU guards and counters by itself
		for k in lines.size():
			var at := Vector2(720, 76 + 20 * k)
			_hud.draw_string_outline(font, at, lines[k], HORIZONTAL_ALIGNMENT_RIGHT, 520.0, 15, 4, ink)
			_hud.draw_string(font, at, lines[k], HORIZONTAL_ALIGNMENT_RIGHT, 520.0, 15, Color8(190, 225, 255))
		var tips := "Dummy: T action  G guard  Y counter     R: reset   H: hit me   J: knock me down   F1: boxes   Esc: menu"
		_hud.draw_string_outline(font, Vector2(0, 708), tips, HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 15, 4, ink)
		_hud.draw_string(font, Vector2(0, 708), tips, HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 15, Color8(200, 215, 240))
		return
	var text := ""
	if _phase == "intro":
		text = ("ROUND %d" % _round) if _phase_t < 60 else "FIGHT!"
	elif _phase == "ko":
		text = "K.O." if _phase_t < 80 or _winner < 0 else ("DRAW" if _winner < 0 else "")
		if _phase_t >= 80 and _winner >= 0:
			text = "%s WINS THE ROUND" % ("PLAYER 1" if _winner == 0 else ("CPU" if mode == "cpu" else "PLAYER 2"))
	elif _phase == "win":
		text = "%s WINS!" % ("PLAYER 1" if _wins[0] > _wins[1] else ("CPU" if mode == "cpu" else "PLAYER 2"))
	if text != "":
		_hud.draw_string_outline(font, Vector2(0, 300), text, HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 64, 10, ink)
		_hud.draw_string(font, Vector2(0, 300), text, HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 64, Color8(255, 226, 120))
	var help := "P1: WASD move  U/I/O attack  I+O grab     " + ("P2: arrows move  numpad 7/8/9 attack  8+9 grab     " if mode == "pvp"
		else "") + "Esc: menu   F1: boxes"
	_hud.draw_string_outline(font, Vector2(0, 708), help, HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 15, 4, ink)
	_hud.draw_string(font, Vector2(0, 708), help, HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 15, Color8(200, 215, 240))


func _capture(path: String) -> void:
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	var error := get_viewport().get_texture().get_image().save_png(path)
	print("CAPTURE ", path, " error=", error)
	get_tree().quit()
