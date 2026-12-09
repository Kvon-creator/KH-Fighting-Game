class_name Fighter
extends Node2D
## One Sora on the stage - player 1, player 2, the CPU or the training dummy. match.gd creates two, feeds each
## one its buttons every game frame (step) and handles everything between them (hits, pushing, health bars).
## His movement and attacks are the approved Sora move set (moved here from the old one-Sora test script);
## he faces right (facing 1) or left (-1), and "forward" / "back" in his input are relative to that.
## Animation is stepped once per physics tick (60 per second, the project default), like a fighting game: each
## drawing is held an exact number of game frames.

## Floor surface of arena.tscn.
const FLOOR_Y := 600.0
## Pixel in each 384 x 384 frame that sits on the floor (shared by every Sora animation).
const FEET := Vector2(192, 354)
## Animations drawn on taller 384 x 576 frames (the Crouching Heavy's overhead thrust): the extra 192 px are
## added above him, so his feet sit 192 px lower in the frame.
const TALL_FEET := {&"attack_cheavy": Vector2(192, 354 + 192),
	&"attack_qr_h2": Vector2(192, 354 + 192), &"attack_qr_h3": Vector2(384, 736.5),  # h3: 768 x 768 frames
	&"attack_as": Vector2(384, 736.5), &"attack_af": Vector2(384, 736.5), &"attack_af_m": Vector2(384, 736.5),
	&"attack_af_h": Vector2(384, 736.5),
	# Ground grab (Kvon, November 11): Sora and the grabbed opponent share one 768 x 768 frame (the 1024 render canvas
	# at the usual x 0.75), his feet in the middle of the bottom.
	&"grab": Vector2(384, 738), &"grab_held": Vector2(384, 738),
	# Air grab: the same 768 frame, Sora's feet point on canvas row 680 (x .75 + 1.5) so the throw fits below him.
	&"agrab": Vector2(384, 511.5), &"agrab_held": Vector2(384, 511.5), &"agrab_whiff": Vector2(384, 511.5)}
## How far he may walk toward either screen edge (the invisible walls, WALL_MARGIN px inside the screen). The camera
## follows the fighters sideways across a stage wider than the screen (Kvon, November 17: "the map to move side to
## side as the players move"), so match.gd moves these walls with the camera every frame - the screen edges stay the
## walls, and the stage's two ends stop the camera (corners).
const WALL_MARGIN := 120.0
static var left_limit := WALL_MARGIN
static var right_limit := 1280.0 - WALL_MARGIN
## The second forward press must come within this many game frames of the first to start a glide.
const DOUBLE_TAP_FRAMES := 15
## The glide push-off ends on the loop's first pose, so it hands over to this glide_loop drawing.
const GLIDE_ENTRY_DRAWING := 1
## Jump: peak height in px and game frames from leaving the floor to the peak; gravity and launch
## speed follow from these. Was 26 frames each way so a Jumping Heavy (24 game frames) pressed at the very top
## could finish; Kvon (November 6) found that too floaty: 22 each way (about 15% less air time) - a Jumping Heavy
## pressed at the very top is now cut short by the landing.
## Kvon (November 17): higher jumps so the stage moves upward more - 200 -> 270 px, same 22-frame rise (same air time,
## a faster jump), so the second jump (x 0.8 speed) rises higher too. Launches / knockdowns keep their own gravity.
const JUMP_HEIGHT := 270.0
const JUMP_RISE_FRAMES := 22.0
const JUMP_GRAVITY := 2.0 * JUMP_HEIGHT / (JUMP_RISE_FRAMES * JUMP_RISE_FRAMES)
const JUMP_SPEED := JUMP_GRAVITY * JUMP_RISE_FRAMES
## Short and long jumps (Kvon, November 6): letting go of jump while rising multiplies gravity by this for the rest
## of the rise - a tap gives about half the height (also for the second jump).
const JUMP_RELEASE_GRAVITY := 2.0
## Fast fall (Kvon, November 6): once a jumping attack has hit or been guarded by an opponent on the ground, gravity
## is multiplied by this for the rest of the jump, so he lands while the opponent is still in hitstun / blockstun.
## Air-to-air hits keep the normal fall, except the Jumping Heavy on a juggled opponent (Kvon, November 6).
const FAST_FALL_GRAVITY := 2.5
## Gravity of launches and juggles (the old, slower jump gravity: 200 px over 26 frames), so they are unchanged.
const LAUNCH_GRAVITY := 2.0 * 200.0 / (26.0 * 26.0)
## Second jump: launch speed as a share of the first jump's (about two-thirds of its height; Kvon asked
## for a little higher than 0.7). Used at the very top of the first jump, his hair can pass the top of
## this fixed test screen by ~25 px.
const JUMP2_SPEED := JUMP_SPEED * 0.8
## Second jump sideways push (Kvon: travel a little further): px per game frame in the held direction.
const JUMP2_VX := 7.0
## Game frames into the second jump at which the post-spin swing-up drawing ends (22 spin + 3).
const SPIN_SWING_END := 25
## Forward air-dash: game frames for the tuck, burst, dash 1, dash 2 and brake, and px moved forward per
## game frame in each (about 190 px in all).
## (Kvon: the air dashes linger slightly longer and carry momentum.) About 255 px in all.
const AIR_DASH_HOLDS := [3, 3, 6, 6, 4]
const AIR_DASH_SPEED := [4.0, 10.0, 16.0, 16.0, 6.0]
## Back-dash (double-tap back): push, hop, hop 2, touch down, settle - game frames and px per game frame
## (negative = backward). On the ground he hops low along BACK_DASH_HEIGHT; in the air only the push and
## hops play, then he falls. Kvon: the hop lingers slightly longer and carries further (~245 px).
const BACK_DASH_HOLDS := [2, 7, 7, 3, 4]
const BACK_DASH_SPEED := [-6.0, -17.0, -14.0, -5.0, 0.0]
const BACK_DASH_HEIGHT := 32.0
## Sideways speed (px per game frame) an air dash leaves him with; it fades by AIR_DRAG each frame.
const AIR_DASH_CARRY := 7.0
const AIR_DRAG := 0.9
## Air steering (Kvon: move left and right in the air without dashing): holding D/Right or A/Left eases
## his sideways speed toward this many px per game frame (240 px/s).
const AIR_STEER_SPEED := 6.0
const AIR_STEER_ACCEL := 0.6
## Jump carry (Kvon: a decent distance and angle out of a walk, magnified out of a ground dash): the
## sideways speed a jump keeps, px per game frame. Holding the same way keeps it; letting go slows it a
## little (AIR_COAST); holding the other way turns him around.
const WALK_JUMP_VX := 5.0
const GLIDE_JUMP_VX := 12.0
const BACK_DASH_JUMP_VX := 9.0
const AIR_COAST := 0.98
## Simple camera: the arena view's centre, the highest pixel row of Sora's hair in his 384 px frames,
## how far below the top of the screen his head is kept, how quickly the camera eases (per game frame),
## and the sky colour painted above the background.
const SCREEN_CENTER := Vector2(640, 360)
const HEAD_TOP_ROW := 60.0
const CAMERA_MARGIN := 40.0
const CAMERA_EASE := 0.25
const SKY_COLOR := Color8(19, 28, 57)
## Knockdown: launch speed (px per game frame, about 145 px high and half a second in the air), backward
## push, game frames for air hit 1, air hit 2 and the first three falling drawings (the last falling
## drawing is held until he lands), and how long he lies on the floor before standing. (Kvon: faster from
## the first air pose to the last - 12 game frames instead of 23.)
## The knockdown keeps the original (18-frame jump) gravity, so it is unchanged by the slower jump.
const HURT_GRAVITY := 2.0 * JUMP_HEIGHT / (18.0 * 18.0)
const KNOCK_SPEED := HURT_GRAVITY * 18.0 * 0.85
const KNOCK_VX := 5.0
const HURT_AIR_HOLDS := [2, 4, 2, 2, 2]
const LIE_FRAMES := 30  # Kvon: less time on the floor (was 60)
## Ground moves any of which a jump, back-dash or glide may cancel at once.
const GROUND_CANCEL := [&"idle", &"shuffle_forward", &"shuffle_back", &"crouch_down", &"crouch_hold",
	&"crouch_up", &"glide_start", &"glide_loop", &"glide_stop", &"jump_land"]
const GLIDE_ANIMS := [&"glide_start", &"glide_loop", &"glide_stop"]
## name -> [folder, file prefix, game frames per drawing, root motion in px per drawing,
## optional file numbers in play order (crouch_up is crouch_down backwards)]
## Root motion is how far his body moves as each drawing starts, taken from the render (metres x
## 180.5 px per metre), so planted feet stay exactly in place: 64.5 px per 20-frame cycle, ~193 px/s.
const ANIMATIONS := {
	&"idle": ["res://assets/sora/idle_battle_384/", "sora_idle_",
		[6, 5, 5, 6, 7, 6, 5, 5, 6, 7], []],
	&"shuffle_forward": ["res://assets/sora/shuffle_fwd_384/", "sora_shuffle_fwd_",
		[3, 3, 2, 4, 2, 3, 3], [1.61, 8.07, 14.51, 9.67, 9.67, 14.51, 6.44]],
	&"shuffle_back": ["res://assets/sora/shuffle_back_384/", "sora_shuffle_back_",
		[3, 3, 2, 4, 2, 3, 3], [-1.61, -8.07, -14.51, -9.67, -9.67, -14.51, -6.44]],
	&"crouch_down": ["res://assets/sora/crouch_down_384/", "sora_crouch_down_",
		[2, 1, 1, 1, 2, 2, 3], []],
	&"crouch_hold": ["res://assets/sora/crouch_hold_384/", "sora_crouch_hold_",
		[6, 5, 5, 7, 6, 5, 5, 7], []],
	&"crouch_up": ["res://assets/sora/crouch_down_384/", "sora_crouch_down_",
		[3, 2, 2, 1, 1, 1, 2], [], [6, 5, 4, 3, 2, 1, 0]],
	# Low ground glide (replaces the run; from Gemini's concept art): push-off, a hovering loop at
	# 900 px/s (Kvon: faster; no planted feet, so it can stop after any drawing), skid landing into the idle.
	&"glide_start": ["res://assets/sora/glide_start_384/", "sora_glide_start_",
		[2, 2, 3, 3], [5.42, 21.66, 27.07, 43.32]],
	&"glide_loop": ["res://assets/sora/glide_loop_384/", "sora_glide_loop_",
		[3, 3, 3, 3, 3, 3], [45.0, 45.0, 45.0, 45.0, 45.0, 45.0]],
	&"glide_stop": ["res://assets/sora/glide_stop_384/", "sora_glide_stop_",
		[2, 3, 3, 3, 3], [45.0, 27.07, 13.54, 5.42, 0.0]],
	# Jump: takeoff on the ground, then one "air" animation whose drawing is picked from his vertical
	# speed each game frame (rising 1, rising 2, apex, swing up, falling 1, falling 2), then the landing.
	# Takeoff (Kvon: instant cancels): 3 game frames from standing, 2 when already moving.
	&"jump_start": ["res://assets/sora/jump_start_384/", "sora_jump_start_", [1, 1, 1], []],
	&"jump_air": ["res://assets/sora/jump_rise_384/", "sora_jump_rise_", [1, 1, 1, 1, 1, 1], [],
		[0, 1, 0, 0, 1, 2], ["sora_jump_rise_", "sora_jump_rise_", "sora_jump_apex_", "sora_jump_fall_",
		"sora_jump_fall_", "sora_jump_fall_"], ["res://assets/sora/jump_rise_384/",
		"res://assets/sora/jump_rise_384/", "res://assets/sora/jump_apex_384/", "res://assets/sora/jump_fall_384/",
		"res://assets/sora/jump_fall_384/", "res://assets/sora/jump_fall_384/"]],
	&"jump_land": ["res://assets/sora/jump_land_384/", "sora_jump_land_", [3, 3, 4], []],
	# Second jump: the apex pose spinning on his vertical axis in 30-degree steps (2 game frames each).
	&"jump_spin": ["res://assets/sora/jump_spin_384/", "sora_jump_spin_", [2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2], []],
	# Forward air-dash: burst, dash 1, dash 2, brake (timed by AIR_DASH_HOLDS in _air_step).
	&"jump_dash": ["res://assets/sora/jump_dash_384/", "sora_jump_dash_", [3, 4, 4, 3], []],
	# Back-dash: push, hop, hop 2, touch down, settle (timed by BACK_DASH_HOLDS).
	&"back_dash": ["res://assets/sora/back_dash_384/", "sora_back_dash_", [2, 7, 7, 3, 4], []],
	# Hurt (Kvon's approved set): ground hit with a short knockback; air hit, head-first fall and the
	# knockdown on his back are timed by HURT_AIR_HOLDS and _down_step.
	&"hurt_ground": ["res://assets/sora/hurt_ground_384/", "sora_hurt_ground_", [2, 6, 5, 4],
		[-10.0, -14.0, -4.0, 0.0]],
	&"hurt_air": ["res://assets/sora/hurt_air_384/", "sora_hurt_air_", [4, 8], []],
	&"hurt_fall": ["res://assets/sora/hurt_fall_384/", "sora_hurt_fall_", [3, 4, 4, 4], []],
	&"hurt_down": ["res://assets/sora/hurt_down_384/", "sora_hurt_down_", [3, 4, 6], []],
	# Get-up after lying down (Kvon approved): sit up, tuck, crouch, rise, settle. The lying drawing is centred
	# in its frame but the get-up stands on the usual feet spot, so the first drawing shifts him to keep his
	# hips in place.
	&"hurt_getup": ["res://assets/sora/hurt_getup_384/", "sora_hurt_getup_", [4, 4, 4, 3, 3],
		[8.0, 0.0, 0.0, 0.0, 0.0]],
	# Standing Light (U; Kvon approved): a bunt-style guard bash - set, bash, recoil, return to the idle.
	&"attack_light": ["res://assets/sora/attack_light_384/", "sora_attack_light_", [6, 3, 6, 7], []],  # Kvon: startup 6, active 3, recovery 13
	# Standing Medium (I; Kvon: fine for now): batter-style horizontal slash. Startup 9 (rise x2, raised, wind-up,
	# slash start), active 3 (impact), recovery 17 (wrap, follow-through, recover, return) - between the Light and
	# Ekko's heavy (13/3/21), since Ekko's reference move is a heavy.
	&"attack_medium": ["res://assets/sora/attack_medium_384/", "sora_attack_medium_", [1, 1, 2, 3, 2, 3, 3, 5, 5, 4],
		[]],
	# Standing Heavy (O): an advancing downward slash (Kvon; Sol's 6H as reference) - lift, overhead, back foot steps
	# up, front foot strides as the Key comes down, impact lunge, follow-through, recover, back foot steps up, idle.
	# Startup 13, active 3, recovery 21 (Ekko's heavy). Root motion from the render (~101 px forward in all).
	&"attack_heavy": ["res://assets/sora/attack_heavy_384/", "sora_attack_heavy_", [2, 4, 3, 4, 3, 5, 6, 5, 5],
		[0.0, -3.61, 21.65, 21.65, 94.61, 3.61, -18.04, -2.2, -16.64]],
	# Crouching Light (U while crouching; Kvon approved v30): a low jab from the kneel - chamber, drive, hit, hold,
	# return, back in the crouch guard. Startup 5, active 3, recovery 12.
	&"attack_clight": ["res://assets/sora/attack_clight_384/", "sora_attack_clight_", [2, 3, 3, 4, 4, 4], []],
	# Crouching Medium (I while crouching; Kvon approved v23, after Ky's 2S): from the kneel the forearm tucks under
	# the chin, he lunges out, the Key circles level over his head, comes round flat at waist height and sweeps low
	# behind him, then he draws back into the crouch guard. Kvon: too fast to see the details - startup 13,
	# active 4, recovery 18 (was 9 / 3 / 17).
	&"attack_cmedium": ["res://assets/sora/attack_cmedium_384/", "sora_attack_cmedium_", [3, 4, 3, 3, 4, 6, 12], []],
	# Crouching Heavy (O while crouching; Kvon liked v8, after Sora's SSBU up smash): a grounded upward launcher -
	# gather low with the Key upright, rise while turning away, thrust it straight up overhead one-handed with his
	# chest to the background (the hit), hold with the knee up, tip it back and settle into the crouch guard.
	# Startup 11, active 4, recovery 22. Drawn on taller 384 x 576 frames (see TALL_FEET).
	&"attack_cheavy": ["res://assets/sora/attack_cheavy_384/", "sora_attack_cheavy_", [6, 5, 4, 8, 5, 4, 5], []],
	# Jumping Light (U in the air; Kvon approved v7, after Ky's GGST j.S): from the jump tuck the Key draws back over
	# his shoulder, a quick level slash at chest height with the front knee up, follow-through, back to the tuck.
	# Startup 5, active 3, recovery 9; the jump keeps moving him meanwhile (timed in _air_step).
	&"attack_jlight": ["res://assets/sora/attack_jlight_384/", "sora_attack_jlight_", [2, 3, 3, 4, 5], []],
	# Jumping Medium (I in the air; Kvon: v7 "looks good for now", after Simon's SSBU back air): a clockwise 3/4 spin
	# with the Key overhead into a diagonal strike with his back to the camera, reach, arm level, back to the tuck.
	# Startup 8, active 3, recovery 12.
	&"attack_jmedium": ["res://assets/sora/attack_jmedium_384/", "sora_attack_jmedium_", [2, 3, 3, 3, 3, 4, 5], []],
	# Jumping Heavy (O in the air; Kvon: v2 "That's good", after Trunks' DBFZ j.H): a two-handed overhead slash -
	# lift, wind-up behind the head, over the top, chop down in front, low, rise, back to the tuck. Kvon: must
	# finish when pressed at the very top of a jump but stay slower than the Medium - startup 10, active 3,
	# recovery 11 (24 frames vs the Medium's 23; was 11 / 4 / 18).
	&"attack_jheavy": ["res://assets/sora/attack_jheavy_384/", "sora_attack_jheavy_", [2, 4, 4, 3, 5, 3, 3], []],
	# Guard (Kvon): the Keyblade held across in front, both hands - one drawing each for standing, crouching and in
	# the air (held for the blockstun by the code).
	&"guard_stand": ["res://assets/sora/guard_384/", "sora_guard_", [1], [], [0]],
	&"guard_crouch": ["res://assets/sora/guard_384/", "sora_guard_", [1], [], [1]],
	&"guard_air": ["res://assets/sora/guard_384/", "sora_guard_", [1], [], [2]],
	# Ground grab (Medium + Heavy; Kvon approved v7, November 11): reach, grab (checks on frame 7), a hammer-throw spin
	# speeding up, heave, release overhead, batting-stance load, strike (1200), follow-through, recovery x2.
	# Timed by _grab_step. grab_held = the opponent's matching held drawings (0-14), shown on the grabber's timing.
	# Kvon (November 11): "a little too fast in-game" - everything after the catch about a third slower (57 -> 76
	# frames; the startup stays 7).
	&"grab": ["res://assets/sora/grab_768/", "sora_grab_", [3, 4, 3, 3, 3, 3, 3, 3, 3, 3, 4, 4, 5, 6, 4, 7, 7, 8], []],
	&"grab_held": ["res://assets/sora/grab_held_768/", "sora_grab_held_",
		[3, 4, 3, 3, 3, 3, 3, 3, 3, 3, 4, 4, 5, 6, 4], []],
	# Air grab (Medium + Heavy in the air; Kvon approved v12, November 17, after Magik's Tokon air throw): reach,
	# in-between, catch (checks on frame 6), two spins with in-betweens (3-18), the momentum lift (19-20) into the
	# overhead hold (21), throw down (22-23, 1200 on 23), release (24), the opponent's dive (25), follow-through and
	# the jump tuck (26-28). 72 frames. Timed by _air_step. agrab_held = the opponent's drawings (0-25).
	&"agrab": ["res://assets/sora/agrab_768/", "sora_agrab_", [2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 5, 2, 2, 3, 4, 4, 4, 5], []],
	# Air grab miss (Kvon, November 17: a pose "that doesn't have his body stretched out as much" as the reach): the
	# jump tuck with only the grabbing arm half out, held for the miss's recovery.
	&"agrab_whiff": ["res://assets/sora/agrab_whiff_768/", "sora_agrab_whiff_", [1], []],
	&"agrab_held": ["res://assets/sora/agrab_held_768/", "sora_agrab_held_",
		[2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 5, 2, 2, 3, 4], []],
	# Quick Run (Kvon, November 18; quarter circle forward + L / M / H; after his KH2 reference design/references/Quick
	# Run.gif): crouch, load, lunge, launch (startup 8) / a compact frozen running stride gliding just off the floor,
	# Keyblade back (loop, no root motion: _qr_step moves him) / the miss spin (QR_SPIN_SLIDE) / the turn-around
	# skid facing the opponent, rising into the idle (Light's end).
	# The follow-ups are still STAND-INS (existing attacks; their hitboxes come with their drawings) - STAND_IN maps
	# them to the source for shifts / smears.
	&"qrun_start": ["res://assets/sora/qrun_start_384/", "sora_qrun_start_", [2, 2, 2, 2], []],
	&"qrun": ["res://assets/sora/qrun_384/", "sora_qrun_", [2, 2, 2, 2], []],
	&"qrun_stop": ["res://assets/sora/qrun_stop_384/", "sora_qrun_stop_", [2, 2, 2, 3, 3], []],
	# Miss spin (Kvon: "a different pose for spinning. You can reuse the one for his double jump"): the double jump's
	# drawings (the apex tuck turning a full circle in 30 deg steps), 2 frames each.
	&"qrun_spin": ["res://assets/sora/jump_spin_384/", "sora_jump_spin_", [2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2], []],
	# Quick Run Medium follow-up (Kvon, November 19: "Spinning backhand"): out of the run he carries the turn into one flat
	# spinning slash - wind-up (Key pointing away), the coil (Kvon: "a bigger wind-up" - turned further away, low, Key
	# raised behind him, held 5), two smeared sweep drawings, the hit (Key pointing at the opponent, his back to the
	# camera), follow-through, the spin finishing round to the front with the Key trailing, Key down, idle.
	# Startup 11 (the hit drawing from frame 12), active 3, recovery 18.
	&"attack_qr_m": ["res://assets/sora/attack_qr_m_384/", "sora_attack_qr_m_", [3, 5, 2, 1, 3, 3, 3, 3, 4, 5], []],
	# Quick Run Heavy (Kvon, November 19: "Copy the medium version for the first hit, then lead into a rising upward
	# slash that carries both players off the ground, leading into a frontflip overhead slash"):
	# hit 1 = the Medium's spinning backhand up to its follow-through (its drawings 0-5, same holds);
	# hit 2 = gather, rise, the rising slash (he leaves the floor on it, QR_RISE_*), an airborne tuck;
	# hit 3 (Kvon: "a good reference is the lion's claw ability from Elden Ring") = a forward somersault with the Key held
	# out at arm's length, wheeling round with him (rolled 90 / 180 / 270 deg), the wind-up (upright, both hands, Key
	# pointing straight back - held while he drops, QR_H3_CHOP), two in-betweens (Key straight up, then forward and high;
	# the second held until he lands, QR_H3_LOW), the two-handed slam in a deep squat as he lands (the hit, Key tip a
	# little up: slams them into the ground bounce), rise, idle. Hit 2 on 384 x 576 frames, hit 3 on 768 x 768 (TALL_FEET) so the wheeling Key fits.
	&"attack_qr_h1": ["res://assets/sora/attack_qr_m_384/", "sora_attack_qr_m_", [3, 5, 2, 1, 3, 3], [],
		[0, 1, 2, 3, 4, 5]],
	# Root motion: he travels forward through the rise and the flip so he finishes close enough to follow up the bounce.
	&"attack_qr_h2": ["res://assets/sora/attack_qr_h2_384/", "sora_attack_qr_h2_", [3, 2, 3, 4], [0.0, 30.0, 30.0, 20.0]],
	# Root motion: forward through the flips, and (Kvon: "move forward a little bit when pulling off the overhead slash")
	# on through the wind-up, the swing and the slam.
	# Aerial Spiral / Aerial Finish (Kvon, December 3) - STAND-IN drawings until their own are made: the double jump's
	# spin for the buzzsaw, the Quick Run Medium's sweep / hit / follow-through for the circular slashes, the Jumping
	# Medium and Heavy for the side slash and the diagonal finisher. (All replaced by their own drawings since December 9.)
	# Aerial Spiral (its own drawings, December 9; after design/references/Air_Spiral.mp4): curled into a ball, somersaulting
	# forward with the Key held out at arm's length - 8 drawings, one full turn in 45 deg steps, looped while he rolls; the
	# smears make the Key's wheel. 768 x 768 frames (TALL_FEET), drawn 220 px (1024 canvas) higher (DRAW_SHIFT_Y).
	&"attack_as": ["res://assets/sora/attack_as_384/", "sora_attack_as_", [1, 1, 1, 1, 1, 1, 1, 1], []],
	# Aerial Finish circular slashes (their own drawings, December 9; after design/references/Aerial_FInish.gif): Sora
	# curled up, spinning with the Key held out at arm's length; v2 (Kvon: "Look again at the reference gifs ... to better
	# animate the aerial finish") tilts each ring like the GIF's - a steep, nearly cartwheel ring (files 1-6) and a flatter
	# tilted one (files 8-13), alternating per slash (frames 0-5 / 6-11 here). One full turn in 60 deg steps per slash, one
	# drawing per frame; the Key points at the opponent, level, on files 2 / 9 (the middle of each hit window). Files 0 / 7
	# are only smear sources. 768 x 768 frames (TALL_FEET).
	&"attack_af": ["res://assets/sora/attack_af_384/", "sora_attack_af_", [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], [],
		[1, 2, 3, 4, 5, 6, 8, 9, 10, 11, 12, 13]],
	# Enders (December 9, after the GIF): M = the big over-the-top sweep (frames 70-72): Key raised behind, up overhead,
	# a long level strike in front (the hit), follow-through, settle, fall. H = the diagonal stroke (74-76) from high
	# behind his head down through them (the hit), the follow-through flung out behind (78-80), settle, then the drop with
	# the Key swept up overhead (84-94). Both: wind-up 3, 2, strike 3 (AF_ENDER_OPEN 5-8), 3, 5, 8.
	&"attack_af_m": ["res://assets/sora/attack_af_m_384/", "sora_attack_af_m_", [3, 2, 3, 3, 5, 8], []],
	&"attack_af_h": ["res://assets/sora/attack_af_h_384/", "sora_attack_af_h_", [3, 2, 3, 3, 5, 8], []],
	&"attack_qr_h3": ["res://assets/sora/attack_qr_h3_384/", "sora_attack_qr_h3_", [2, 2, 2, 3, 2, 2, 4, 5, 6],
		[20.0, 20.0, 20.0, 12.0, 12.0, 12.0, 12.0, 0.0, 0.0]],
}

## Animations that borrow another's drawings -> that animation (for DRAW_SHIFT, TALL_FEET and the smears).
## (The aerial specials' stand-ins are listed in AIR_SPECIAL_ANIMS instead: their drawings carry no hitboxes.)
const STAND_IN := {&"attack_qr_h1": &"attack_qr_m"}

## Drawings drawn shifted LEFT inside their frame so a long reach fits (the Standing Medium's full extension);
## the sprite is shifted back right by this many px so he stays in place.
const DRAW_SHIFT := {&"attack_medium": [0, 0, 0, 0, 0, 90, 30, 0, 0, 0],
	&"attack_qr_m": [0, 0, 0, 0, 90, 60, 0, 0, 0, 0],  # hit / follow-through drawn 120 / 80 px (512 scale) left
	&"attack_qr_h2": [45, 0, 60, 0],  # gather / two-handed level strike drawn 60 / 80 px (512) left
	&"attack_heavy": [0, 0, 0, 0, 72, 30, 0, 0, 0],
	&"attack_clight": [0, 45, 82.5, 75, 0, 0],
	&"attack_cmedium": [0, -22.5, -30, 82.5, -60, 0, 0],
	&"attack_cheavy": [45, 60, 52.5, 0, 0, 0, 0],  # Upper Slash v17 (final): wind-up / rise / hit drawn 60 / 80 / 70 px left
	&"attack_jlight": [0, 0, 45, 0, 0],
	&"attack_jmedium": [0, 0, 0, 90, 52.5, 82.5, 0],
	&"attack_jheavy": [0, 0, 0, 52.5, 0, 0, 0]}
## Drawings drawn shifted UP inside their frame (the Jumping Heavy's low chop): shifted back down by this many px.
const DRAW_SHIFT_Y := {&"attack_jheavy": [0, 0, 0, 15, 15, 0, 0],
	&"attack_qr_h3": [225, 225, 225, 60, 60, 0, 0, 0, 0],  # flips / wind-up + first in-between drawn 300 / 80 px higher
	&"attack_as": [165, 165, 165, 165, 165, 165, 165, 165]}  # the Spiral's roll drawn 220 px higher
## Keyblade smear layers (separate from the body art, drawn on top of it), one texture per drawing.
const SMEARS := {&"attack_medium": ["res://assets/sora/attack_medium_smear_384/", "sora_attack_medium_smear_"],
	&"attack_light": ["res://assets/sora/attack_light_smear_384/", "sora_attack_light_smear_"],
	&"attack_heavy": ["res://assets/sora/attack_heavy_smear_384/", "sora_attack_heavy_smear_"],  # Kvon: a small streak on the bash
	&"attack_clight": ["res://assets/sora/attack_clight_smear_384/", "sora_attack_clight_smear_"],
	&"attack_cmedium": ["res://assets/sora/attack_cmedium_smear_384/", "sora_attack_cmedium_smear_"],
	&"attack_cheavy": ["res://assets/sora/attack_cheavy_smear_384/", "sora_attack_cheavy_smear_"],
	&"attack_jlight": ["res://assets/sora/attack_jlight_smear_384/", "sora_attack_jlight_smear_"],
	&"attack_jmedium": ["res://assets/sora/attack_jmedium_smear_384/", "sora_attack_jmedium_smear_"],
	&"attack_jheavy": ["res://assets/sora/attack_jheavy_smear_384/", "sora_attack_jheavy_smear_"],
	&"attack_qr_m": ["res://assets/sora/attack_qr_m_smear_384/", "sora_attack_qr_m_smear_"],
	&"attack_qr_h2": ["res://assets/sora/attack_qr_h2_smear_384/", "sora_attack_qr_h2_smear_"],
	&"attack_qr_h3": ["res://assets/sora/attack_qr_h3_smear_384/", "sora_attack_qr_h3_smear_"],
	&"attack_as": ["res://assets/sora/attack_as_smear_384/", "sora_attack_as_smear_"],
	&"attack_af": ["res://assets/sora/attack_af_smear_384/", "sora_attack_af_smear_"],
	&"attack_af_m": ["res://assets/sora/attack_af_m_smear_384/", "sora_attack_af_m_smear_"],
	&"attack_af_h": ["res://assets/sora/attack_af_h_smear_384/", "sora_attack_af_h_smear_"],
	&"grab": ["res://assets/sora/grab_fx_768/", "sora_grab_fx_"]}  # the strike's smear + impact burst

## Floor shadow (Kvon, November 17: "shadowing by provide an invisible light source in the background"; chose shadows of
## the fighters on the floor): an invisible light behind the stage's middle (SHADOW_LIGHT_X, like the sun behind the
## pillars), so each fighter's shadow falls toward the camera - their current drawing flipped below the feet, flattened
## (SHADOW_SQUASH), leaning away from the light (up to SHADOW_LEAN radians at a screen's distance), dark and see-through.
## It stays on the floor in the air, shrinking and fading out by SHADOW_FADE_HEIGHT px up. None while held in a grab.
const SHADOW_LIGHT_X := 1280.0
const SHADOW_SQUASH := 0.17
const SHADOW_LEAN := 1.1
const SHADOW_COLOR := Color(0.05, 0.02, 0.12, 0.6)
const SHADOW_FADE_HEIGHT := 420.0

## Squash and stretch on the fastest dash drawings (Kvon, November 18, from the smear guide): stretched along the motion
## and thinner, anchored at the feet - the air dash's burst (jump_dash drawing 0) and the back-dash's hop (back_dash
## drawing 1, 17 px a frame - its first drawing, the push, is slow).
const DASH_STRETCH := {&"jump_dash": [0, Vector2(1.22, 0.88)], &"back_dash": [1, Vector2(1.18, 0.9)]}

## Combat numbers (Kvon, October 29): 10000 health, damage / hit-freeze / hitstun / blockstun / pushback per strength.
const MAX_HP := 10000
const DAMAGE := {&"light": 300, &"medium": 500, &"heavy": 800}
const HIT_FREEZE := {&"light": 11, &"medium": 13, &"heavy": 16}
const HITSTUN := {&"light": 15, &"medium": 19, &"heavy": 23}
const BLOCKSTUN := {&"light": 11, &"medium": 15, &"heavy": 19}
const PUSHBACK := {&"light": 4.0, &"medium": 5.0, &"heavy": 6.0}
const PUSH_SLOW := 0.82
## Launcher (the Crouching Heavy; Kvon: launch + air juggle): the one launched flies up about 250 px under a light
## gravity (Sora's jump gravity, so the attacker can jump after it); every hit while it is airborne pops it up a
## little; it drifts away from the attacker, then lands into the knockdown (lie down, get up), untouchable until it
## stands. A fighter hit out of a jump is knocked down the same way.
const LAUNCH_SPEED := 17.2
## The Down Heavy (crouching Heavy) launch (Kvon, December 3: "increase the hitstun for down heavy to account for the
## increased minimum frame count for jump attacks" - AIR_ACT_MIN 1 -> 6): same height (~250 px) but 6 frames longer in
## the air (~64 frames, was ~58): a slower launch under lighter gravity. Juggles / bounces keep LAUNCH_GRAVITY.
const DH_AIRTIME_ADD := 6.0
const DH_LAUNCH_TIME := 2.0 * LAUNCH_SPEED / LAUNCH_GRAVITY + DH_AIRTIME_ADD
const DH_LAUNCH_HEIGHT := LAUNCH_SPEED * LAUNCH_SPEED / (2.0 * LAUNCH_GRAVITY)
const DH_LAUNCH_SPEED := 4.0 * DH_LAUNCH_HEIGHT / DH_LAUNCH_TIME
const DH_LAUNCH_GRAVITY := 2.0 * DH_LAUNCH_SPEED / DH_LAUNCH_TIME
const JUGGLE_SPEED := 7.0
const LAUNCH_VX := 1.5
## Ground grab (Kvon, November 10-11): Medium + Heavy on the ground. Game frames per drawing; the drawing whose last
## frame checks for the opponent (frame 7); the strike drawing (damage, hit-freeze, then the knockdown takes over);
## how close the opponent must be (px, in front); the escape window after the grab connects (the opponent presses
## Medium + Heavy: both are pushed apart, no damage); damage; strike hit-freeze; a miss's recovery (frames after the
## check); and per drawing whether the grabbed opponent is drawn behind Sora. Holds per drawing: ANIMATIONS[&"grab"].
const GRAB_CHECK_FRAME := 7
const GRAB_STRIKE := 14
const GRAB_RANGE := 210.0
const GRAB_TECH_FRAMES := 10
## Grab tech (Kvon, November 19: "Every time a grab is countered with a grab, both players should be pushed back some"):
## an escape, or both grabbing on the same frame (a clash), pushes each fighter back with this starting speed
## (~90 px each with PUSH_SLOW; was the heavy pushback, 6 = ~33 px).
const GRAB_TECH_PUSH := 16.0
const GRAB_DAMAGE := 1200
const GRAB_FREEZE := 10
const GRAB_WHIFF_RECOVERY := 25
const GRAB_BEHIND := [1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 1, 1, 0, 0, 0]
## Where the opponent's body is drawn on the strike drawing, as the feet point of their knockdown (px from Sora's feet,
## forward / up; measured by export_grab_assets.py: strike body centre minus the hurt_air drawing's body centre).
const GRAB_RELEASE_AT := Vector2(179.5, -223.0)
## Air grab (Kvon, November 17, approving my proposed values): catches only an opponent who is also in the air and free,
## on frame 6 (as drawn), within AGRAB_RANGE px in front and AGRAB_RANGE_Y px above or below (my choice - no value
## was set). While it holds, Sora hangs in place; the throw-down drawing (23) deals GRAB_DAMAGE with GRAB_FREEZE; after
## the last held drawing (25) the opponent drops head-first from where it showed them (AGRAB_RELEASE_AT: their body there
## minus the hurt_fall drawing's body centre, from export_grab_assets.py air), moving AGRAB_RELEASE_V (forward, down)
## px per frame. Sora then falls through the follow-through. A miss keeps the open hand out while he falls.
const AGRAB_CHECK_FRAME := 6
const AGRAB_THROW := 23
const AGRAB_LAST_HELD := 25
const AGRAB_RANGE := 180.0
const AGRAB_RANGE_Y := 150.0
const AGRAB_WHIFF_RECOVERY := 20
const AGRAB_BEHIND := [1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 1, 0, 1, 1, 1]
const AGRAB_RELEASE_AT := Vector2(182.1, 291.1)
const AGRAB_RELEASE_V := Vector2(4.0, 6.0)
## While holding, Sora rises (AGRAB_LIFT px per frame) until he is at least this high above the floor, so the approved
## throw - the opponent drawn ~290 px below his feet on the last held drawing - stays above the floor (his jump peaks
## at 200 px). My choice, not Kvon's.
const AGRAB_HANG_HEIGHT := 300.0
const AGRAB_LIFT := 12.0
## Input buffer (Kvon, November 11): a press of these buttons stays usable for this many game frames.
## Quick Run (Kvon, November 18: Wisdom Form's Quick Run from KH2 - he runs past the opponent and appears behind
## them). Input: quarter circle forward (down, down-forward, forward) + L / M / H, from any ground move he could
## attack from. Startup (qrun_start), then the run: strikes pass through him (grabs still catch him) and the two don't
## push each other; he stops QR_BEHIND px behind an opponent within QR_RANGE in front (following them if they move),
## otherwise after QR_DIST px. Light: a short skid, nothing else. Medium / Heavy: he turns and the follow-up plays.
const QCF_WINDOW := 15     # down -> down-forward -> forward within this many frames
const QCF_PRESS := 8       # ... and the button within this many frames of reaching forward
const QR_SPEED := 34.0     # px per frame while running
const QR_BEHIND := 140.0
const QR_RANGE := 860.0
const QR_DIST := 520.0
const QR_MAX_RUN := 40     # frames (a safety stop)
## Kvon (November 18): "Slow down the spin and make it only play if the ability doesn't make contact with the
## opponent". Contact = he reached them during the run (within QR_CONTACT px). A run that never does (out of range, or
## stopped by a wall first) ends in qrun_spin: one full turn (the double jump's spin drawings, 11 x 2 frames = 22),
## ending facing the way he ran; then the skid or the follow-up. Kvon: "The spin should start earlier as he's moving
## forward" - on a run out of range it starts early (see QR_SPIN_KEEP below), so he stops about where the run would
## have ended (a wall stop spins in place). The spin is
## not strike-invulnerable (a missed Quick Run can be punished).
const QR_CONTACT := 60.0
## Kvon (November 19): "The spin needs to start earlier in the animation so that he keeps his momentum while spinning"
## - the spin keeps full run speed for its first QR_SPIN_KEEP frames, then slows by QR_SPIN_SLOW each frame; it starts
## qr_spin_distance() px before the run's end (= what it covers), i.e. ~4 frames into a missed run.
const QR_SPIN_SLOW := 0.8
const QR_SPIN_KEEP := 8
const QR_FOLLOW := {&"light": [], &"medium": [&"attack_qr_m"],
	&"heavy": [&"attack_qr_h1", &"attack_qr_h2", &"attack_qr_h3"]}
## The follow-up hits (Kvon picked): Medium 900 with a big knockback, no knockdown; Heavy 300 / 300 / 600, the third
## slams them into a ground bounce (high enough to juggle). All mid, all blockable. strength = hit-freeze / stun table;
## "stun" / "push" override it (the Heavy's first two hits stun longer and barely push, so the three always combo and
## the bounce stays close enough to follow up).
const QR_HITS := {&"attack_qr_m": {"strength": &"heavy", "damage": 900, "push": 22.0},
	&"attack_qr_h1": {"strength": &"light", "damage": 300, "stun": 30, "push": 1.5, "starter": &"quick_run_heavy"},
	&"attack_qr_h2": {"strength": &"medium", "damage": 300, "lift": true, "starter": &"quick_run_heavy"},
	&"attack_qr_h3": {"strength": &"heavy", "damage": 600, "bounce": true, "starter": &"quick_run_heavy"}}
## Hit 2 carries both off the ground: Sora leaves the floor as its rising drawing (QR_H2_TAKEOFF) starts, rising at
## QR_RISE_V px/frame under QR_RISE_G gravity; a hit opponent is launched with the same speed and gravity, so they rise
## together. From hit 3's wind-up (QR_H3_CHOP) he falls faster (QR_FALL_G), holding it until he is QR_H3_SWING_H px
## above the floor; the in-betweens follow and the last (QR_H3_LOW) holds until he lands; the slam drawing comes on
## touching down - its hit catches the opponent (falling slower) just above the floor and slams them down (QR_SLAM_V
## px/frame) into the ground bounce.
const QR_H2_TAKEOFF := 2
## Kvon: "elevate Sora a little less" (15 -> 11.5), then "let the second hit linger for slightly longer by lifting up both
## players higher off the ground. Lift the opponent even higher than Sora on hit": Sora 14 (~165 px), the opponent
## launched at QR_LIFT_V 16.5 (~225 px, above him), same gravity.
const QR_RISE_V := 14.0
const QR_LIFT_V := 16.5
const QR_RISE_G := 0.6
const QR_FALL_G := 1.4
const QR_SLAM_V := 22.0
const QR_H3_CHOP := 3
const QR_H3_SWING_H := 60.0
const QR_H3_LOW := 5
## Quick Run blur (Kvon, November 19: "a subtle blur effect on Sora when he's dashing forward, similar to in KH2"):
## while he runs (and through the miss spin, fading as he slows), a copy of his current drawing blurred backward along
## the motion (BLUR_SHADER: 20 samples over BLUR_LENGTH px, nearer ones weighted more, fading out toward the frame's
## trailing edge so the frame never shows as a line) is drawn behind him
## at BLUR_ALPHA - KH2's smeared ghosting, kept subtle.
const BLUR_LENGTH := 90.0
const BLUR_ALPHA := 0.65
const BLUR_SHADER := """shader_type canvas_item;
uniform float length_px = 70.0;
uniform float strength = 0.45;
void fragment() {
	vec4 acc = vec4(0.0);
	float wsum = 0.0;
	for (int i = 1; i <= 20; i++) {
		float t = float(i) / 20.0;
		float w = 1.0 - 0.75 * t;
		// sample ahead (+x in the drawing, which faces right) so the picture smears out behind him
		acc += texture(TEXTURE, UV + vec2(t * length_px * TEXTURE_PIXEL_SIZE.x, 0.0)) * w;
		wsum += w;
	}
	vec4 c = acc / wsum;
	// fade out toward the frame's trailing (left) edge: the smear can't draw past the frame, so no hard cut-off line
	float edge = smoothstep(0.0, 0.22, UV.x);
	COLOR = vec4(c.rgb, c.a * strength * edge);
}
"""

## Aerial Spiral (Kvon, December 3; KH2's Aerial Spiral - design/references/Air_Spiral.mp4): quarter circle back +
## L / M / H in the air, from neutral or as a cancel from a jumping attack that hit. A forward-rolling buzzsaw: no
## gravity while it rolls, AS_FRAMES frames at AS_VEL (px / frame, x forward, y down) - L short and flat, M longer
## and angled up, H homing on an airborne opponent at AS_HOME_SPEED. A hit window opens every AS_HIT_EVERY frames
## (up to AS_HITS hits); each hit pops the opponent up a little and carries them along (AS_CARRY of Sora's speed). At
## the end its momentum carries him on forward while he drops (AS_END_*); after a hit only its chains are open until he
## lands (_sp_post); a miss: no actions at all until he lands.
## Chains (Kvon: "the L and M versions of spiral [are] chainable into other aerial specials and the H version can chain
## into normal aerials and special aerial attacks"): once it has hit, L / M cancel only into Aerial Finish; H also
## into a jumping attack. Once per jump.
## Kvon (December 3): "none of the spiral versions travel far enough" (was 14 / 18 / 20 frames at 13 / 12.6 / 12 px:
## ~180-280 px; now ~330 / ~390 / ~420), "Heavy spiral doesn't track the opponent as intended" (it only leaned a fixed
## direction a little toward them each frame; now its direction turns toward the opponent's body every frame, AS_HOME_TURN
## of the way, until he passes them), "the momentum of the spiral [should] carry him forward before sending towards the
## ground at the end" (AS_END_CARRY forward, AS_END_DROP down + fast fall; no hang).
## Kvon (December 9): "heavy spiral [should] track the opponent and travel further" - H rolls 36 frames at 17 px/f
## (~610 px, was 28 at 15 = ~420), turns AS_HOME_TURN .5 of the way toward the opponent each frame (was .3), aiming
## AS_HOME_BEHIND px short of them so the Key's wheel stays on them, and carries them at AS_CARRY_H of his speed (was .85
## for all: it carried them ahead of him, so from far away only the first hit landed).
const AS_FRAMES := {&"light": 22, &"medium": 26, &"heavy": 36}
const AS_VEL := {&"light": Vector2(15.0, 0.0), &"medium": Vector2(14.5, -3.5), &"heavy": Vector2(17.0, -1.5)}
const AS_HOME_SPEED := 17.0
const AS_HOME_TURN := 0.5
const AS_HOME_BEHIND := 60.0
const AS_CARRY_H := 0.6
## Kvon (December 9): "all versions of spiral [should] have enough hitstun on grounded opponents to continue a combo
## once the player lands": a Spiral hit on a grounded opponent stuns them for the rest of the roll + his drop to the
## floor + AS_GROUND_LINK frames (a 5L / 2L / 5M after landing), not reduced by combo decay (was ~11 frames: he landed
## 5-16 frames after the last hit and they were free 14-17 frames before a 5L could connect).
## Kvon (December 9, again): "make it possible to continue a combo from aerial spiral when hitting a grounded opponent
## after landing" - at 14 the button had to come within ~4-7 frames of landing (5M: ~4), too tight by hand. 24 = a 5L
## up to ~17 frames after landing, a 5M / 2M up to ~14.
const AS_GROUND_LINK := 24
## Kvon (December 9): "make a fix so that the move doesn't send sora to the other side of the opponent when hitting them
## in their grounded state" - once it has hit a grounded opponent he stays at least AS_GROUND_GAP px on his own side of
## them (the roll and its end carry stop there).
const AS_GROUND_GAP := 90.0
const AS_HIT_EVERY := 5
const AS_HITS := 4
const AS_POP := 4.0
const AS_END_CARRY := 9.0
const AS_END_DROP := 4.0
const AS_CARRY := 0.85     # the opponent is carried at this share of his speed (all of it left them drifting out of reach)
const AF_DRIFT := 4.0      # px / frame he drifts toward them during the Finish's circular slashes
## Since the slashes' own drawings (December 9) their hitbox is the Key itself (~280 px reach from his feet point), and a
## Spiral often leaves them ~300 px ahead: while they are more than AF_CLOSE px ahead he closes in at AF_DRIFT_FAR.
const AF_CLOSE := 200.0
const AF_DRIFT_FAR := 10.0
## ... and the level Key sweeps ~220 px above his feet: a Finish started low (just off the floor) passed under a floating
## opponent. During the slashes he also drifts up / down AF_RISE px / frame toward AF_LEVEL px below their feet (the Key
## then crosses their body), never below the floor.
const AF_RISE := 6.0
const AF_LEVEL := 70.0
## Aerial Finish (Kvon, December 3; KH2's Aerial Finish - design/references/Aerial_FInish.gif): quarter circle forward
## (down, down-forward, forward) + L / M / H in the air, from neutral or as a cancel from a jumping attack / Aerial Spiral that
## hit. He hangs in the air (drifting AF_DRIFT toward them) for circular slashes (AF_SLASHES, each AF_SLASH_OPEN frames)
## that keep the opponent floating; Kvon picked "button picks the ending": L ends there (then he falls under control -
## they are still in the air to keep comboing), M adds a side slash knocking them toward the wall, H the diagonal
## finisher (hard knockdown, down and away). Once per jump.
## Kvon (December 3): "I would like H Aerial Finish to be five hits" - four circular slashes + the finisher for H.
const AF_SLASHES := {&"light": [4, 10, 16], &"medium": [4, 10, 16], &"heavy": [4, 10, 16, 22]}
const AF_SLASH_OPEN := 3
const AF_ENDER_OPEN := [5, 8]   # frames into the ender drawing sequence its hit window spans
const AF_FLOAT_V := 3.0
const AF_FLOAT_G := 0.22        # the floating opponent's gravity between the slashes
const HARD_LIE := 25            # extra frames on the floor after the H finisher's hard knockdown
const AIR_SPECIAL_ANIMS := [&"attack_as", &"attack_af", &"attack_af_m", &"attack_af_h"]
## Every air special has its own drawings now: their hitboxes are drawn (make_boxes.py, along the Key) and live only
## while the move's hit window is open (_sp_open).
## Level mid (Kvon, December 3: "Neither move should hit overhead") - blocked standing or crouching.
const AIR_HITS := {&"attack_as": {"strength": &"light", "damage": 150, "freeze": 4, "level": &"mid"},
	&"attack_af": {"strength": &"light", "damage": 200, "freeze": 5, "float": true, "level": &"mid"},
	&"attack_af_m": {"strength": &"heavy", "damage": 500, "side": true, "level": &"mid"},
	&"attack_af_h": {"strength": &"heavy", "damage": 700, "spike": true, "level": &"mid"}}

const BOXES_HIT_TABLE := preload("res://scripts/sora_boxes.gd").HIT

const BOUNCE_FRAMES := 5   # slammed on the floor this long before bouncing up
const BOUNCE_SPEED := 14.0  # upward speed of the bounce (LAUNCH_GRAVITY: ~165 px high)
const BOUNCE_VX := 1.0

## Game rule (Kvon, December 3): "the minimum amount of frames required to cancel a jump into another ability or move
## should be higher" - after leaving the ground he must be airborne AIR_ACT_MIN frames before any air move (jumping
## attacks, aerial specials, air grab, air dash, double jump; Kvon: everything). Was 1. Presses during the wait stay
## in the input buffer and come out when it ends.
const AIR_ACT_MIN := 6

const INPUT_BUFFER := 5
## Attack buttons (Light / Medium / Heavy) keep a press longer (Kvon, November 17: "I was struggling to cancel S.H into
## C.H. Increase the input buffering window"): a cancel pressed during the swing, before it connects, still comes out.
## Jump and dash stay at INPUT_BUFFER.
const ATTACK_BUFFER := 8
const BUFFERED_KEYS := ["up", "light", "medium", "heavy", "dash"]
## The grab (Medium + Heavy) gets a longer buffer (Kvon, November 11: "a bit longer"): both pressed up to this many
## frames before he can act.
const GRAB_BUFFER := 8
## Hitstun decay (Kvon: per hit): each hit in the same combo gives 10% less hitstun and air pop, never below 40%.
const DECAY_PER_HIT := 0.1
const DECAY_FLOOR := 0.4
## Damage scaling by combo starter (Kvon, November 16): a combo's first hit deals full damage; each later hit loses this
## share per hit already landed, set by the strength of the combo's FIRST hit (light starters scale the most), never
## below DAMAGE_FLOOR. E.g. sL > sM > cH = 300 + 500 x .8 + 800 x .6 = 1180. The grab's 1200 is not scaled.
## Kvon (November 20): "Heavy Quick Run will have damage scaling, but less than a heavy starter" - its own starter
## (QR_HITS "starter"), 5% per hit (a Heavy starter's is 10%).
const STARTER_SCALING := {&"light": 0.2, &"medium": 0.15, &"heavy": 0.1, &"quick_run_heavy": 0.05}
const DAMAGE_FLOOR := 0.3

## Which way he faces: 1 = right, -1 = left. "Forward" / "back" in his input are relative to it.
var facing := 1.0
var hp := MAX_HP
## &"input": guards by holding back (players, the CPU). Training dummy modes: &"none", &"stand", &"crouch", &"auto".
var guard_mode := &"input"
## Prefix for --trace lines ("" = no trace). Player 1 prints "TRACE ..." like the old test scene.
var trace_tag := ""
var sprite: AnimatedSprite2D
## The current attack has already touched the opponent - hit or guarded (one hit per attack). Contact opens the
## cancels (Kvon): a chain into a stronger attack, and a jump (ground attacks only on a hit, air attacks either).
var attack_hit := false
## That contact was guarded (set by the match with attack_hit).
var attack_guarded := false
## Same-strength cancels in the current ground string (Kvon, November 16): strengths already switched between standing
## and crouching (once each), and whether the Crouching Light has already cancelled into itself (once).
var _switched := {}
var _clight_again := false
## Whether the current attack's contact starts the fast fall: opponent on the ground, or juggled and hit by the
## Jumping Heavy (set by match.gd).
var fast_fall_hit := false
## Hits in the combo he is taking (hitstun decay), his pushback speed and direction (world), knocked out.
var combo_hits := 0
## Strength of the hit that started the combo he is taking, and the damage the last hit dealt (after scaling).
var combo_starter := &"light"
var combo_recovered_tick := -100000  # the tick he last recovered out of a combo (hitstun / juggle)
var last_damage := 0
var push_v := 0.0
var push_dir := 1.0
var ko := false
## &"control" (moving / attacking by input), &"stun" (reeling), &"guard" (blocking), &"hurt_air" (launched,
## juggled or knocked down through the air), &"down" (lying, then getting up).
var state := &"control"
## Ground grab: game frames since it started (-1 = not grabbing) and its part: &"reach", &"throw" or &"whiff".
var grab_t := -1
var grab_part := &""
## While held: Medium + Heavy was pressed (the match decides whether it was inside the escape window).
var tech_request := false
## The current grab is the air grab.
var grab_air := false

var _smear: Sprite2D
var _blur: Sprite2D  # the Quick Run's motion blur (behind him)
var _blur_mat: ShaderMaterial
var _shadow: Sprite2D
var _smear_frames := {}
var _tick := 0
var _hold := 0
var _air := false
var _vy := 0.0
var _vx := 0.0  # sideways speed in the air, relative to facing (+ = forward)
var _air_input := 0.0
var _takeoff_vx := 0.0
var _air_t := 99  # game frames airborne since leaving the ground (AIR_ACT_MIN)
var _jump_tick := -1000  # the tick the last jump started (pre-jump presses are kept, _buffered_press)
var _press_down := {}    # attack button -> down was held when it was pressed
var _jump2_used := false
var _spin_tick := -1
var _air_atk_tick := -1
var _air_atk_anim := &"attack_jlight"
var _dash_used := false
var _dash_tick := -1
var _after_dash := false
var _dash_back := false
var _bd_tick := -1
var _glide := false
## Jump button held this frame (short / long jumps), and the fast fall after a jumping attack connects.
var _jump_held := false
var _fast_fall := false
## An air dash cancelled into an air attack keeps its speed until the attack ends (Kvon, November 6).
var _hold_vx := false
var _was := {}
## Input buffer: game frame each attack / jump / dash button was last newly pressed (see _record_presses).
var _press_at := {}
## Cancel presses held for the current attack (Kvon, November 17, option 2): an attack button pressed while an attack
## is out is remembered until that attack makes contact, then cancels as if pressed at that moment (the usual cancel
## rules decide whether it can). Forgotten when the attack ends without contact, or is cut short.
var _pending := {}
var _last_forward_press := -1000
var _last_back_press := -1000
var _back_held := false
var _down_held := false
## Hurt states: frames left, length (for stretching the hurt animation), air speeds (world), gravity, timers.
var _stun := 0
var foe: Fighter  # the other fighter (set by the match; the Quick Run runs to them)
var _dir_hist: Array = []  # [tick, 2 / 3 / 6 / 0] = down / down-forward / forward / other, for the quarter circle
var _qr_tick := -1
var _qr_phase := &""  # start / run / stop / follow
var _qr_strength := &""
var _qr_dir := 1.0
var _qr_target := 0.0
var _qr_homing := false
var _qr_follow := 0
var _qr_contact := false
var _qr_slide := 0.0
var _qr_spin_t := 0
var _glide_step := 0.0  # the ground dash's root motion per game frame for the current drawing
var _glide_left := 0     # game frames of it still to move
var _sp_kind := &""       # air special now: &"spiral" / &"finish" / &""
var _sp_strength := &""
var _sp_t := 0
var _sp_open := false     # its hit window is open (its drawn hitboxes are live)
var _sp_hit := false      # it has hit at least once (cancels open up)
var _sp_hits := 0
var _sp_next := 0         # the Spiral frame its hitbox is live again from (AS_HIT_EVERY after a hit)
var _sp_vel := Vector2.ZERO  # the spiral's world velocity this frame
var _as_used := false
var _af_used := false
var _air_lock := false    # a missed Aerial Spiral: no actions until he lands
var _sp_post := &""       # falling after a Spiral that hit (its strength): only its chains until he lands
var _hard_down := false
var _qr_air := false  # risen off the floor by the Heavy's hit 2
var _qr_vy := 0.0
var _bounce_vx := 0.0
var _stun_len := 1
var _hvx := 0.0
var _hvy := 0.0
var _hgrav := HURT_GRAVITY
var _htick := 0
var _hfall := 0


## Builds his sprite (sharing one SpriteFrames between fighters) and smear layer.
func setup(frames: SpriteFrames, smear_frames: Dictionary, start_x: float, face: float) -> void:
	_shadow = Sprite2D.new()  # added first: drawn under him
	_shadow.centered = false
	add_child(_shadow)

	sprite = AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.centered = false
	sprite.offset = -FEET
	add_child(sprite)
	_smear = Sprite2D.new()
	_smear.centered = false
	_smear.visible = false
	sprite.add_child(_smear)
	_smear_frames = smear_frames
	_blur = Sprite2D.new()
	_blur.centered = false
	_blur.visible = false
	_blur.show_behind_parent = true  # drawn behind his own drawing
	var shader := Shader.new()
	shader.code = BLUR_SHADER
	_blur_mat = ShaderMaterial.new()
	_blur_mat.shader = shader
	_blur.material = _blur_mat
	sprite.add_child(_blur)
	reset(start_x, face)


## The floor shadow follows his current drawing every frame (see SHADOW_*); dash squash and stretch (DASH_STRETCH);
## the Quick Run's motion blur (BLUR_*).
func _process(_delta: float) -> void:
	if _shadow == null:
		return
	_update_stretch()
	_update_blur()
	var h := FLOOR_Y - position.y
	_shadow.visible = state != &"held" and h < SHADOW_FADE_HEIGHT
	if not _shadow.visible:
		return
	_shadow.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	_shadow.offset = sprite.offset
	_shadow.position = Vector2(0, h)  # on the floor under him
	var k := 1.0 - h / SHADOW_FADE_HEIGHT
	var size := 0.6 + 0.4 * k
	# Kvon (November 17): the angle follows where he stands - straight toward the camera under the light (the stage's
	# middle), leaning further out the further he is from it (up to SHADOW_LEAN at the stage's ends), a little longer.
	var side := clampf((position.x - SHADOW_LIGHT_X) / (SHADOW_LIGHT_X - WALL_MARGIN), -1.0, 1.0)
	_shadow.scale = Vector2(facing * size, -(SHADOW_SQUASH + 0.07 * absf(side)) * size)
	_shadow.skew = -side * SHADOW_LEAN  # the shadow is flipped (negative y scale): a negative skew leans its far end right
	_shadow.modulate = Color(SHADOW_COLOR, SHADOW_COLOR.a * k)


## Afterimages on a grabbed fighter and on Sora's air-grab spins were tried and removed (Kvon, November 18: "the
## afterimages aren't necessary").
func _update_blur() -> void:
	var amount := 0.0
	if _qr_phase == &"run":
		amount = 1.0
	elif _qr_phase == &"spin":
		amount = clampf(_qr_slide / QR_SPEED, 0.0, 1.0)  # fades out as the spin slows him down
	_blur.visible = amount > 0.05
	if not _blur.visible:
		return
	_blur.texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	_blur.offset = sprite.offset
	_blur_mat.set_shader_parameter(&"length_px", BLUR_LENGTH * amount)
	_blur_mat.set_shader_parameter(&"strength", BLUR_ALPHA * amount)


func _update_stretch() -> void:
	var stretch := Vector2.ONE
	if DASH_STRETCH.has(sprite.animation) and sprite.frame == DASH_STRETCH[sprite.animation][0]:
		stretch = DASH_STRETCH[sprite.animation][1]
	sprite.scale = Vector2(facing * stretch.x, stretch.y)


## Back to standing at x, full health, facing face (round start / reset).
func reset(start_x: float, face: float) -> void:
	position = Vector2(start_x, FLOOR_Y)
	hp = MAX_HP
	ko = false
	state = &"control"
	combo_hits = 0
	push_v = 0.0
	_air = false
	_vx = 0.0
	_vy = 0.0
	_sp_kind = &""
	_sp_open = false
	_air_lock = false
	_sp_post = &""
	_hard_down = false
	_dash_tick = -1
	_spin_tick = -1
	_air_atk_tick = -1
	_bd_tick = -1
	_qr_tick = -1
	_qr_phase = &""
	_dir_hist.clear()
	_press_at.clear()
	_pending.clear()
	_glide = false
	grab_t = -1
	grab_part = &""
	grab_air = false
	tech_request = false
	z_index = 0
	set_facing(face)
	show_anim(&"idle")


static func load_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	for anim: StringName in ANIMATIONS:
		frames.add_animation(anim)
		var folder: String = ANIMATIONS[anim][0]
		var prefix: String = ANIMATIONS[anim][1]
		var order: Array = ANIMATIONS[anim][4] if ANIMATIONS[anim].size() > 4 \
			else range(ANIMATIONS[anim][2].size())
		for k in order.size():
			# Optional per-drawing prefix/folder lists (the jump's air drawings come from several folders).
			var pre: String = ANIMATIONS[anim][5][k] if ANIMATIONS[anim].size() > 5 else prefix
			var dir: String = ANIMATIONS[anim][6][k] if ANIMATIONS[anim].size() > 6 else folder
			frames.add_frame(anim, load(dir + pre + "%02d.png" % order[k]) as Texture2D)
	return frames


static func load_smears() -> Dictionary:
	var out := {}
	for anim: StringName in SMEARS:
		var list: Array[Texture2D] = []
		# The smear files are numbered like the drawings, so they follow the same pick list (ANIMATIONS' 5th field).
		var order: Array = ANIMATIONS[anim][4] if ANIMATIONS[anim].size() > 4 			else range(ANIMATIONS[anim][2].size())
		for k in order.size():
			list.append(load(SMEARS[anim][0] + SMEARS[anim][1] + "%02d.png" % order[k]) as Texture2D)
		out[anim] = list
	return out


func set_facing(face: float) -> void:
	facing = face
	sprite.scale.x = face


## Turns him to face dir if he can turn now: in control and not in the middle of a move - an attack, air dash,
## back-dash, glide or jump start (Kvon, November 6: also in the air; mid-move he turns once it ends).
func face_toward(dir: float) -> void:
	if dir == facing or state != &"control" or _bd_tick >= 0 or _dash_tick >= 0 or _air_atk_tick >= 0 or grab_t >= 0 \
			or _qr_tick >= 0 or _sp_kind != &"":
		return
	var anim := String(sprite.animation)
	if anim.begins_with("attack_") or sprite.animation in GLIDE_ANIMS or sprite.animation == &"jump_start":
		return
	_turn(dir)


func _turn(dir: float) -> void:
	set_facing(dir)
	if _air:
		_vx = -_vx  # _vx is relative to facing: keep moving the same way across the screen
	# Forward and back swap meaning: a held direction isn't a new press, and double taps keep their screen side.
	var held_forward: bool = _was.get("forward", false)
	_was["forward"] = _was.get("back", false)
	_was["back"] = held_forward
	var last_forward := _last_forward_press
	_last_forward_press = _last_back_press
	_last_back_press = last_forward


func is_attacking() -> bool:
	return String(sprite.animation).begins_with("attack_")


func is_airborne() -> bool:
	return _air or state == &"hurt_air" or state == &"bounce" or state == &"slam"


## During a hit-freeze (no game frame for him): remembers new jump / attack / dash presses (input buffer).
func buffer_input(inp: Dictionary) -> void:
	_record_presses(inp)
	_record_dirs(inp)  # (Kvon: couldn't cancel into the aerial specials - motions typed during the pause were lost)


## The direction history for the motion inputs (numpad: 2 down, 3 down-forward, 6 forward, 1 down-back, 4 back, 0 other).
## Also during a hit-pause (buffer_input), where players type the motion of the special they cancel into.
func _record_dirs(inp: Dictionary) -> void:
	var fw: bool = inp.get("forward", false) and not inp.get("back", false)
	var bk: bool = inp.get("back", false) and not inp.get("forward", false)
	var dn: bool = inp.get("down", false)
	var code := (3 if fw else (1 if bk else 2)) if dn else (6 if fw else (4 if bk else 0))
	if not _dir_hist.is_empty() and _dir_hist[-1][0] == _tick and _dir_hist[-1][1] == code:
		return  # (the pause repeats the same tick: keep one entry per change)
	_dir_hist.append([_tick, code])
	if _dir_hist.size() > QCF_WINDOW + QCF_PRESS + 12:
		_dir_hist.pop_front()


## Input buffer (Kvon, November 11: 5 frames, everywhere): a new press of an attack, jump or dash button is
## remembered for INPUT_BUFFER game frames, so one pressed slightly early - in an attack's recovery, before landing,
## in blockstun / hitstun, while getting up, during a hit-freeze - comes out on the first frame he can act. Once a
## move uses a press it is cleared (_use). Directions aren't buffered (double taps start glides / back-dashes).
func _record_presses(inp: Dictionary) -> void:
	for k: String in BUFFERED_KEYS:
		if inp.get(k, false) and not _was.get(k, false):
			_press_at[k] = _tick
			_press_down[k] = inp.get("down", false)  # the stance asked for at the press (see step's target)
			if k in ["light", "medium", "heavy"] and is_attacking():
				_pending[k] = true
		_was[k] = inp.get(k, false)


func _buffered_press(k: String) -> bool:
	var window := ATTACK_BUFFER if k in ["light", "medium", "heavy"] else INPUT_BUFFER
	var at := int(_press_at.get(k, -1000))
	if _air and k in ["light", "medium", "heavy"] and _air_t <= AIR_ACT_MIN + 2 and at >= _jump_tick - window:
		# (Kvon, December 9: "difficult to chain a 2H into any jumping normal") An attack pressed with the jump, or just
		# before it, waits through the takeoff and the airborne minimum (9 frames, more than the buffer) and comes out
		# on the first frame he can act - as Arc System Works games keep pre-jump presses.
		return true
	return _tick - at <= window  # pressed up to 8 (attacks) / 5 frames before he can act


## The move just started used these presses: they don't come out again.
func _use(keys: Array) -> void:
	for k: String in keys:
		_press_at.erase(k)
		_pending.erase(k)


## Attack strength as a rank: Light 0, Medium 1, Heavy 2 (chains only go to a higher rank).
static func strength_rank(anim: StringName) -> int:
	var s := String(anim)
	return 2 if s.ends_with("heavy") else (1 if s.ends_with("medium") else 0)


## One game frame. inp holds this frame's held buttons: forward, back, up, down, light, medium, heavy, dash.
func step(inp: Dictionary) -> void:
	_tick += 1
	if not is_attacking():
		_pending.clear()  # the attack ended (or never was): its held cancel presses go
	_back_held = inp.get("back", false)
	_down_held = inp.get("down", false)
	_jump_held = inp.get("up", false)
	_record_dirs(inp)
	if state == &"held":
		# Escape (Kvon: by grabbing back): Medium + Heavy, the second of them pressed while the first is held.
		var m_new: bool = inp.get("medium", false) and not _was.get("medium", false)
		var h_new: bool = inp.get("heavy", false) and not _was.get("heavy", false)
		if (m_new or h_new) and inp.get("medium", false) and inp.get("heavy", false):
			tech_request = true
	if state != &"control":
		_hurt_step()
		# Reeling, guarding, flying, lying, getting up: presses are buffered (they come out if he can act within
		# INPUT_BUFFER frames of them); directions are just tracked.
		_record_presses(inp)
		for k: String in ["forward", "back"]:
			_was[k] = inp.get(k, false)
		return
	var forward: bool = inp.get("forward", false)
	var back: bool = inp.get("back", false)
	var crouch: bool = inp.get("down", false)
	var pressed := {}
	for k: String in ["forward", "back"]:
		pressed[k] = inp.get(k, false) and not _was.get(k, false)
		_was[k] = inp.get(k, false)
	_record_presses(inp)
	for k: String in BUFFERED_KEYS:
		pressed[k] = _buffered_press(k) or (attack_hit and _pending.get(k, false))
	if grab_t >= 0 and not grab_air:
		_grab_step()
		return
	if _qr_tick >= 0:
		_qr_step()
		return
	# A new back press soon after the previous one is a back-dash (on the ground or in the air).
	var back_tap := false
	if pressed["back"]:
		back_tap = _tick - _last_back_press <= DOUBLE_TAP_FRAMES
		_last_back_press = _tick
	# A new forward press soon after the previous one is a double tap: glide while it stays held (on the
	# ground) or air-dash (in the air).
	var double_tap := false
	if pressed["forward"]:
		_glide = _tick - _last_forward_press <= DOUBLE_TAP_FRAMES
		double_tap = _glide
		_last_forward_press = _tick
	# Dash button (Kvon, November 6: R1): with back held = back-dash; otherwise (forward or no direction) = forward
	# dash - the glide on the ground (it glides on while R1 or forward stays held), the air dash in the air.
	var dash_held: bool = inp.get("dash", false)
	var dash_back: bool = pressed["dash"] and back and not forward
	var dash_forward: bool = pressed["dash"] and not dash_back
	if dash_forward and not _air:
		_glide = true
	if not forward and not dash_held:
		_glide = false
	var wanted: StringName = &"crouch_down" if crouch else (
		&"shuffle_forward" if forward and not back else (
		&"shuffle_back" if back and not forward else &"idle"))
	var glide_wanted := _glide and (wanted == &"shuffle_forward" or (dash_held and wanted == &"idle"))
	var anim := sprite.animation
	var jump: bool = inp.get("up", false)
	var jump_pressed: bool = pressed["up"]
	var light_pressed: bool = pressed["light"]
	var medium_pressed: bool = pressed["medium"]
	var heavy_pressed: bool = pressed["heavy"]
	# The strongest attack button pressed this frame (&"" = none).
	var pressed_strength := &"heavy" if heavy_pressed else (&"medium" if medium_pressed else (
		&"light" if light_pressed else &""))
	if _air:
		_air_input = (1.0 if forward and not back else 0.0) - (1.0 if back and not forward else 0.0)
		var air_attacking := _air_atk_tick >= 0
		# Air chain (Kvon): once a jumping attack has touched the opponent (hit or guard), a stronger one cancels
		# the rest of it - jL -> jM / jH, jM -> jH.
		var air_chain := air_attacking and attack_hit and pressed_strength != &"" \
			and strength_rank(pressed_strength) > strength_rank(_air_atk_anim)
		if grab_t >= 0:
			_air_step()  # the air grab plays out (no other moves during it)
			return
		_air_t += 1
		if _air_t < AIR_ACT_MIN:
			_air_step()  # just off the ground: no air moves yet (their presses wait in the buffer)
			return
		if _air_lock:
			_air_step()  # a missed Aerial Spiral: he just falls until he lands
			return
		if _sp_kind != &"":
			_sp_step(pressed_strength)
			return
		if _sp_post != &"":
			# Falling after a Spiral that hit: L / M -> only Aerial Finish; H -> Aerial Finish or a jumping attack.
			if pressed_strength != &"" and not _af_used and _motion_done(2, 3, 6):
				_sp_post = &""
				_start_air_special(&"finish", pressed_strength)
				return
			if _sp_post == &"heavy" and pressed_strength != &"" and not air_attacking:
				_sp_post = &""
				_start_air_attack(pressed_strength)
			_air_step()
			return
		# Aerial Spiral (quarter circle back) / Aerial Finish (quarter circle forward) + a button (Kvon, December 3:
		# "Switch the inputs for the abilities" - they were the other way round): from neutral in the air or cancelling a
		# jumping attack that hit; once per jump each.
		if pressed_strength != &"" and _dash_tick < 0 and (not air_attacking or attack_hit):
			if not _af_used and _motion_done(2, 3, 6):
				_start_air_special(&"finish", pressed_strength)
				return
			if not _as_used and _motion_done(2, 1, 4):
				_start_air_special(&"spiral", pressed_strength)
				return
		# Air grab (Kvon): Medium + Heavy in the air, the same input and buffer as the ground grab; a Jumping Medium /
		# Heavy that the first press started a frame ago is turned into the grab.
		var a_buf: bool = _tick - int(_press_at.get("medium", -1000)) <= GRAB_BUFFER \
			and _tick - int(_press_at.get("heavy", -1000)) <= GRAB_BUFFER
		var a_grab: bool = ((medium_pressed or heavy_pressed) and inp.get("medium", false) and inp.get("heavy", false)) \
			or a_buf
		var a_just: bool = air_attacking and _air_atk_tick <= 2 and not attack_hit \
			and _air_atk_anim in [&"attack_jmedium", &"attack_jheavy"]
		if a_grab and _dash_tick < 0 and (not air_attacking or a_just):
			_air_atk_tick = -1
			_spin_tick = -1
			grab_t = 0
			grab_part = &"reach"
			grab_air = true
			_use(["light", "medium", "heavy"])
			show_anim(&"agrab")
		elif (double_tap or back_tap or dash_forward or dash_back) and not _dash_used and _dash_tick < 0 \
				and _spin_tick < 0 and not air_attacking:
			_dash_used = true  # air dash (forward or back): a straight horizontal burst, once per jump
			_use(["dash"])
			_dash_back = dash_back if pressed["dash"] else (back_tap and not double_tap)
			_dash_tick = 0
			_after_dash = false
		elif pressed_strength != &"" and (_dash_tick < 0 or _dash_cancellable()) \
				and (not air_attacking or air_chain):
			# Jumping Light / Medium / Heavy: plays over the jump (no air-dash during it). Kvon: it cancels an air
			# dash from the burst (forward) or first hop (back) on, keeping the dash's end momentum.
			if _dash_tick >= 0:
				_end_air_dash(true)
			_air_atk_anim = StringName("attack_j" + pressed_strength)
			_air_atk_tick = 0
			_use(["light", "medium", "heavy"])
			# A new attack: clear the last one's contact now (show_anim does it only after this frame's fall, which
			# would otherwise start a fast fall from an earlier ground hit, e.g. the launcher before a juggle).
			attack_hit = false
			attack_guarded = false
			fast_fall_hit = false
			_spin_tick = -1
		# Second jump; during a jumping attack only once it has touched the opponent (Kvon: air attacks jump
		# cancel on hit or guard).
		elif jump_pressed and not _jump2_used and _dash_tick < 0 and (not air_attacking or attack_hit):
			_jump2_used = true  # second jump: a new upward burst and the spin
			_use(["up"])
			_air_atk_tick = -1
			_vy = -JUMP2_SPEED
			if _air_input != 0.0 and absf(_vx) < JUMP2_VX:
				_vx = _air_input * JUMP2_VX
			_spin_tick = 0
			_after_dash = false
			_fast_fall = false
		_air_step()
		return
	# Instant cancels (Kvon): any ground move - standing, walking, crouching, gliding, back-dashing or
	# landing - can be cancelled straight into a jump, a back-dash or a glide. A jump keeps the ground
	# speed he had: a decent arc from a walk, a much longer one out of a glide or back-dash.
	var back_dashing := _bd_tick >= 0
	# Held jump (Kvon): keep jumping as soon as he is upright on the ground again - the landing's last
	# (nearly standing) drawing, standing or walking; not during the crouched landing drawings.
	var upright := anim in [&"idle", &"shuffle_forward", &"shuffle_back"] or (anim == &"jump_land"
		and sprite.frame == ANIMATIONS[&"jump_land"][2].size() - 1)
	# Jump cancel (Kvon): a ground attack that hit (not one that was guarded) can be cut short by a jump.
	var jump_cancel := is_attacking() and attack_hit and not attack_guarded
	if (jump_pressed and (back_dashing or anim in GROUND_CANCEL or jump_cancel)) \
			or (jump and upright and not back_dashing):
		_takeoff_vx = _ground_speed(anim, forward, back)
		var moving := absf(_takeoff_vx) > 0.0
		_bd_tick = -1
		position.y = FLOOR_Y
		_use(["up"])
		_jump_tick = _tick
		show_anim(&"jump_start", 1 if moving else 0)  # already moving: skip the crouch drawing
		return
	# Ground grab (Kvon): Medium + Heavy together - the second pressed while the first is held, so pressing them a
	# frame apart still counts (an attack the first press started this frame or the last is turned into the grab).
	# Buffered: both pressed within the grab's own, longer buffer (GRAB_BUFFER, e.g. during recovery) also counts.
	var grab_buffered: bool = _tick - int(_press_at.get("medium", -1000)) <= GRAB_BUFFER \
		and _tick - int(_press_at.get("heavy", -1000)) <= GRAB_BUFFER
	var grab_pressed: bool = ((medium_pressed or heavy_pressed) and inp.get("medium", false) and inp.get("heavy", false)) \
		or grab_buffered
	var just_started: bool = anim in [&"attack_medium", &"attack_heavy", &"attack_cmedium", &"attack_cheavy"] \
		and sprite.frame == 0 and _hold <= 1 and not attack_hit
	if grab_pressed and not back_dashing and (anim in GROUND_CANCEL or just_started):
		position.y = FLOOR_Y
		_glide = false
		grab_t = 0
		grab_part = &"reach"
		_use(["light", "medium", "heavy"])
		show_anim(&"grab")
		return
	# Quick Run: quarter circle forward + an attack button (before the normal attack the button would start). From
	# neutral, or (Kvon, December 9: "I would also like quick run to be a move you can cancel into") cancelling a ground
	# normal once it has touched the opponent - hit or guard, like the chains.
	var qr_cancel := is_attacking() and attack_hit and not String(anim).begins_with("attack_qr")
	if pressed_strength != &"" and not back_dashing and (anim in GROUND_CANCEL or qr_cancel) and _qcf_done():
		_start_quick_run(pressed_strength)
		return
	# Ground attacks: from any ground move (not mid back-dash); they play to the end (only a hit interrupts),
	# then he returns to whatever is held. Holding down gives the crouching version.
	# Chain (Kvon): once a ground attack has touched the opponent (hit or guard), any stronger one - standing or
	# crouching, skipping allowed - cancels the rest of it: L -> M / H, M -> H (e.g. L -> crouching Heavy launcher).
	var chain := is_attacking() and attack_hit and pressed_strength != &"" \
		and strength_rank(pressed_strength) > strength_rank(anim)
	# Same strength (Kvon, November 16), also after contact (hit or guard): standing <-> crouching once per strength
	# in a string (sL -> cL, cM -> sM; not back again), and the Crouching Light into itself once (cL -> cL).
	# Stance (Kvon, December 9: "difficult to chain a 5H into a 2H"): crouching if down is held now OR was held when the
	# button was pressed - a 2H typed during the hit-freeze stays a 2H even if down is let go before the freeze ends (it
	# used to read only the direction when the attack came out, so it turned into a 5H that can't cancel 5H).
	var target := StringName("attack_" + ("c" if crouch or _press_down.get(String(pressed_strength), false) else "")
		+ pressed_strength)
	var same := is_attacking() and attack_hit and pressed_strength != &"" \
		and strength_rank(pressed_strength) == strength_rank(anim)
	var switch: bool = same and target != anim and not _switched.get(pressed_strength, false)
	var again: bool = same and target == &"attack_clight" and anim == &"attack_clight" and not _clight_again
	if pressed_strength != &"" and not back_dashing and (anim in GROUND_CANCEL or chain or switch or again):
		if anim in GROUND_CANCEL:
			_switched.clear()  # a new string
			_clight_again = false
		elif switch:
			_switched[pressed_strength] = true
		elif again:
			_clight_again = true
		position.y = FLOOR_Y
		_use(["light", "medium", "heavy"])
		show_anim(target)
		return
	if (back_tap or dash_back) and not back_dashing and anim in GROUND_CANCEL:
		_bd_tick = 0
		_use(["dash"])
		_back_dash_step()
		return
	if glide_wanted and (back_dashing or (anim in GROUND_CANCEL and not (anim in GLIDE_ANIMS))):
		_bd_tick = -1
		position.y = FLOOR_Y
		_use(["dash"])
		show_anim(&"glide_start")
		return
	if back_dashing:
		_back_dash_step()
		return
	if crouch and anim in [&"shuffle_forward", &"shuffle_back", &"jump_land", &"glide_stop"]:
		show_anim(&"crouch_down")  # crouch at once instead of finishing the step or landing
		return
	if anim == &"jump_land" and wanted != &"idle":
		show_anim(wanted)  # walk out of a landing at once
		return
	if anim == &"idle" and wanted != &"idle":
		show_anim(wanted)  # drawing 1 of the shuffle is the idle stance; the crouch starts from it too
		return
	# Changing your mind halfway: crouch_up drawing k is crouch_down drawing 6 - k, so turn around
	# from the matching drawing instead of starting over.
	var last: int = ANIMATIONS[&"crouch_down"][2].size() - 1
	if anim == &"crouch_down" and not crouch:
		show_anim(&"crouch_up", last - sprite.frame)
		return
	if anim == &"crouch_up" and crouch:
		show_anim(&"crouch_down", last - sprite.frame)
		return
	if anim == &"crouch_hold" and not crouch:
		show_anim(&"crouch_up")
		return
	if _glide_left > 0 and anim in GLIDE_ANIMS:
		_glide_left -= 1  # the dash's root motion, one slice per game frame (see show_anim)
		position.x = clampf(position.x + _glide_step * facing, left_limit, right_limit)
	# Advance one game frame; move to the next drawing when this one's hold is used up.
	_hold += 1
	var holds: Array = ANIMATIONS[anim][2]
	if _hold >= holds[sprite.frame]:
		var at_end := sprite.frame + 1 == holds.size()
		if anim == &"jump_start" and at_end:
			if absf(_takeoff_vx) <= WALK_JUMP_VX:
				# (Kvon, December 9: jump-cancelling a ground attack should let him jump diagonally) The direction held on
				# the last takeoff frame sets a walking-speed jump's direction, as Arc System Works games read it at the end
				# of pre-jump - up pressed a frame or two before forward still gives the forward jump (it used to be fixed
				# on the frame up was pressed, so a stick rolled from up to up-forward jumped straight up). Glide and
				# back-dash jumps keep their own momentum.
				_takeoff_vx = WALK_JUMP_VX if forward and not back else (-WALK_JUMP_VX if back and not forward else 0.0)
			_air = true  # leave the floor
			_fast_fall = false
			_vy = -JUMP_SPEED
			_jump2_used = false
			_spin_tick = -1
			_dash_used = false
			_air_t = 0
			_as_used = false
			_af_used = false
			_dash_tick = -1
			_after_dash = false
			_dash_back = false
			_vx = _takeoff_vx
			_air_step()
		elif anim == &"glide_start" and at_end:
			show_anim(&"glide_loop", GLIDE_ENTRY_DRAWING)
		elif anim == &"glide_loop" and not glide_wanted:
			show_anim(&"glide_stop")  # hovering, nothing planted: land after any drawing
		elif anim == &"glide_loop" and at_end:
			show_anim(&"glide_loop")
		elif not at_end:
			show_anim(anim, sprite.frame + 1)
		elif anim == &"idle":
			show_anim(&"idle")
		elif anim == &"crouch_down" or anim == &"crouch_hold":
			show_anim(&"crouch_hold")
		elif anim in [&"attack_clight", &"attack_cmedium", &"attack_cheavy"]:
			# It ends in the crouch guard: stay down, or stand up from the full crouch.
			show_anim(&"crouch_hold" if crouch else &"crouch_up")
		else:
			# End of a step cycle, standing up or the glide landing: the feet are in the idle stance, so
			# he can stand, crouch, switch direction or keep going without any pop.
			show_anim(wanted)


## One game frame of the ground grab: reach and grab (the match checks for the opponent on frame 7 and calls
## grab_connect or grab_whiff), then the throw's drawings by their holds, or a miss's recovery, then the idle.
func _grab_step() -> void:
	grab_t += 1
	var holds: Array = ANIMATIONS[&"grab"][2]
	var drawing := _step_of(grab_t, holds)
	if grab_part == &"whiff":
		# A miss (no drawing of its own yet): the open hand stays out, then draws back to the reach, then the idle -
		# GRAB_WHIFF_RECOVERY frames after the check, punishable.
		var after := grab_t - GRAB_CHECK_FRAME
		if after >= GRAB_WHIFF_RECOVERY:
			grab_t = -1
			grab_part = &""
			show_anim(&"idle")
			return
		drawing = 1 if after < GRAB_WHIFF_RECOVERY / 2 else 0
	elif drawing >= holds.size():
		grab_t = -1
		grab_part = &""
		show_anim(&"idle")
		return
	if sprite.frame != drawing or sprite.animation != &"grab":
		show_anim(&"grab", drawing)


## The match checks the grab on this frame (the last frame of the reach).
func grab_ready() -> bool:
	return grab_part == &"reach" and grab_t == (AGRAB_CHECK_FRAME if grab_air else GRAB_CHECK_FRAME) - 1


func grab_connect() -> void:
	grab_part = &"throw"


func grab_whiff() -> void:
	grab_part = &"whiff"


## The grab drawing showing now (-1 = not grabbing).
func grab_drawing() -> int:
	return sprite.frame if grab_t >= 0 and sprite.animation in [&"grab", &"agrab"] else -1


## Grabbed: held by the opponent (the match places and flips him and picks the held drawing every frame).
func start_held(air := false) -> void:
	_end_moves()
	state = &"held"
	push_v = 0.0
	combo_hits = 0
	tech_request = false
	show_anim(&"agrab_held" if air else &"grab_held", 0)


## Shows held drawing k (in the grabber's frame: the match sets his position and facing to the grabber's).
func show_held(k: int, air := false) -> void:
	var anim := &"agrab_held" if air else &"grab_held"
	if sprite.animation != anim or sprite.frame != k:
		show_anim(anim, k)


## Struck out of the grab: the knockdown from where the held drawing showed him, knocked away (world direction).
func release_from_grab(at: Vector2, away: float, air := false) -> void:
	z_index = 0
	set_facing(-away)
	position = at
	ko = hp == 0
	if air:
		_start_hurt_air(AGRAB_RELEASE_V.y, AGRAB_RELEASE_V.x * away, HURT_GRAVITY)  # thrown down: head-first fall
	else:
		_start_hurt_air(-KNOCK_SPEED * 0.4, KNOCK_VX * 1.6 * away, HURT_GRAVITY)


## Escaped (or the grabber let go): back in control at x, standing.
## Air grab escapes leave him in the air at height y, falling (no second jump or air dash left).
func end_grab(x: float, air := false, y := FLOOR_Y) -> void:
	z_index = 0
	grab_t = -1
	grab_part = &""
	grab_air = false
	tech_request = false
	_use(["medium", "heavy"])  # the escape used the Medium + Heavy press: it doesn't start a grab of its own
	state = &"control"
	if air:
		position = Vector2(x, y)
		_air = true
		_vx = 0.0
		_vy = 0.0
		_jump2_used = true
		_dash_used = true
		show_anim(&"jump_air", 4)
		return
	position = Vector2(x, FLOOR_Y)
	show_anim(&"idle")


## One airborne game frame: move by the vertical speed, apply gravity, pick the air drawing from the
## speed, and land when the feet reach the floor.
func _air_step() -> void:
	if grab_t >= 0 and grab_air:
		grab_t += 1
		var holds_g: Array = ANIMATIONS[&"agrab"][2]
		var drawing := _step_of(grab_t, holds_g)
		if grab_part == &"whiff":
			drawing = 0 if grab_t - AGRAB_CHECK_FRAME < AGRAB_WHIFF_RECOVERY else holds_g.size()  # the miss pose
		if drawing >= holds_g.size():
			grab_t = -1  # over: the jump's own drawings from here
			grab_part = &""
			grab_air = false
		elif grab_part == &"throw" and drawing <= AGRAB_LAST_HELD:
			_vy = 0.0  # holding the opponent: he hangs in place until the release, rising if too low for the throw
			position.y = move_toward(position.y, minf(position.y, FLOOR_Y - AGRAB_HANG_HEIGHT), AGRAB_LIFT)
			if sprite.animation != &"agrab" or sprite.frame != drawing:
				show_anim(&"agrab", drawing)
			return
		else:
			# The reach, a miss and the follow-through: he keeps falling (no steering).
			_vx *= AIR_COAST
			position.x = clampf(position.x + _vx * facing, left_limit, right_limit)
			position.y += _vy
			_vy += JUMP_GRAVITY
			if position.y >= FLOOR_Y:
				_land()
				show_anim(&"jump_land")
				return
			var anim_g := &"agrab_whiff" if grab_part == &"whiff" else &"agrab"
			if sprite.animation != anim_g or sprite.frame != drawing:
				show_anim(anim_g, drawing)
			return
	if _dash_tick >= 0:
		# Air dash: no gravity, a straight horizontal move with its own drawings, holds and speeds. Forward:
		# brief tuck (the apex drawing), burst, dash 1, dash 2, brake. Back: push, hop, hop 2. Then he falls,
		# carrying some sideways momentum.
		var holds_d: Array = BACK_DASH_HOLDS.slice(0, 3) if _dash_back else AIR_DASH_HOLDS
		var speeds_d: Array = BACK_DASH_SPEED.slice(0, 3) if _dash_back else AIR_DASH_SPEED
		var step_d := _step_of(_dash_tick, holds_d)
		_dash_tick += 1
		if step_d < holds_d.size():
			position.x = clampf(position.x + speeds_d[step_d] * facing, left_limit, right_limit)
			if _dash_back:
				if sprite.animation != &"back_dash" or sprite.frame != step_d:
					show_anim(&"back_dash", step_d)
			elif step_d == 0:
				if sprite.animation != &"jump_air" or sprite.frame != 2:
					show_anim(&"jump_air", 2)
			elif sprite.animation != &"jump_dash" or sprite.frame != step_d - 1:
				show_anim(&"jump_dash", step_d - 1)
			return
		_end_air_dash()
	if _hold_vx and _air_atk_tick < 0:
		_hold_vx = false  # the attack is over: the dash speed fades as usual from here
	if _hold_vx:
		pass  # cancelled dash: its speed carries the attack
	elif _air_input != 0.0:
		# Steering: ease toward the held direction's speed; holding the same way as a faster carry keeps it.
		var target := _air_input * AIR_STEER_SPEED
		if absf(_vx) > AIR_STEER_SPEED and signf(_vx) == signf(target):
			pass
		else:
			_vx = move_toward(_vx, target, AIR_STEER_ACCEL)
	elif _after_dash or _dash_back:
		_vx *= AIR_DRAG  # dash momentum fades quickly when not steering
	else:
		_vx *= AIR_COAST
	position.x = clampf(position.x + _vx * facing, left_limit, right_limit)
	position.y += _vy
	if _air_atk_tick >= 0 and attack_hit and fast_fall_hit:
		_fast_fall = true  # (Kvon) on a grounded opponent; on a juggled one only from the Jumping Heavy
	var gravity_mult := FAST_FALL_GRAVITY if _fast_fall else (
		JUMP_RELEASE_GRAVITY if _vy < 0.0 and not _jump_held else 1.0)
	_vy += JUMP_GRAVITY * gravity_mult
	if position.y >= FLOOR_Y:
		_land()
		show_anim(&"jump_land")
		return
	if _air_atk_tick >= 0:
		# Air attack: its drawings by its own holds while the jump carries on; then the speed-picked air drawing.
		var holds_a: Array = ANIMATIONS[_air_atk_anim][2]
		var step_a := _step_of(_air_atk_tick, holds_a)
		_air_atk_tick += 1
		if step_a < holds_a.size():
			if sprite.animation != _air_atk_anim or sprite.frame != step_a:
				show_anim(_air_atk_anim, step_a)
			return
		_air_atk_tick = -1
	if _spin_tick >= 0:
		# Second-jump spin: one drawing every 2 game frames, then back to the speed-picked air drawing.
		var spin_drawing := _spin_tick / 2
		_spin_tick += 1
		if spin_drawing < ANIMATIONS[&"jump_spin"][2].size():
			if sprite.animation != &"jump_spin" or sprite.frame != spin_drawing:
				show_anim(&"jump_spin", spin_drawing)
			return
		if _spin_tick <= SPIN_SWING_END:
			# Then the swing-up drawing (air drawing 3) for a moment, so the Keyblade rises smoothly into the
			# falling pose instead of jumping straight to it.
			if sprite.animation != &"jump_air" or sprite.frame != 3:
				show_anim(&"jump_air", 3)
			return
		_spin_tick = -1
	var t := _vy / JUMP_SPEED  # -1 at launch, 0 at the peak, about +1 on landing
	var drawing := 0 if t < -0.55 else (1 if t < -0.15 else (2 if t <= 0.15 else (
		3 if t < 0.4 else (4 if t < 0.75 else 5))))
	if _after_dash:
		drawing = maxi(drawing, 4)  # the brake already raised the Keyblade: straight into falling 1
	if sprite.animation != &"jump_air" or sprite.frame != drawing:
		show_anim(&"jump_air", drawing)


## An air dash ends (played out, or cancelled into an air attack): he falls, carrying some sideways momentum.
## cancelled: into an air attack - he keeps the dash's current speed through the attack (Kvon, November 6).
func _end_air_dash(cancelled: bool = false) -> void:
	if cancelled:
		var holds_d: Array = BACK_DASH_HOLDS.slice(0, 3) if _dash_back else AIR_DASH_HOLDS
		var speeds_d: Array = BACK_DASH_SPEED.slice(0, 3) if _dash_back else AIR_DASH_SPEED
		_vx = speeds_d[mini(_step_of(maxi(_dash_tick - 1, 0), holds_d), speeds_d.size() - 1)]
		_hold_vx = true
	else:
		_vx = -AIR_DASH_CARRY if _dash_back else AIR_DASH_CARRY
	_dash_tick = -1
	_vy = 0.0
	_after_dash = not _dash_back  # the forward brake already raised the Keyblade


## Whether this frame of the air dash may be cancelled into an air attack: not during the forward dash's tuck or
## the back dash's push (its first drawing).
func _dash_cancellable() -> bool:
	var holds_d: Array = BACK_DASH_HOLDS.slice(0, 3) if _dash_back else AIR_DASH_HOLDS
	return _dash_tick >= 0 and _step_of(_dash_tick, holds_d) >= 1


func _land() -> void:
	position.y = FLOOR_Y
	_air = false
	_air_lock = false
	_sp_kind = &""
	_sp_open = false
	_sp_post = &""
	if grab_air:
		grab_t = -1  # landing ends an air grab's reach, miss or follow-through
		grab_part = &""
		grab_air = false
	_spin_tick = -1
	_dash_tick = -1
	_air_atk_tick = -1  # landing cuts an air attack short
	_hold_vx = false
	_fast_fall = false
	_after_dash = false
	_vx = 0.0


## Sideways speed (px per game frame, + = forward) a jump starts with, from what he was doing on the ground.
func _ground_speed(anim: StringName, forward: bool, back: bool) -> float:
	if _bd_tick >= 0:
		return -BACK_DASH_JUMP_VX
	if anim in GLIDE_ANIMS:
		return GLIDE_JUMP_VX
	if anim == &"shuffle_forward" or (forward and not back):
		return WALK_JUMP_VX
	if anim == &"shuffle_back" or (back and not forward):
		return -WALK_JUMP_VX
	return 0.0


## Which step of a timed move a game frame falls in (the step count once it is over).
static func _step_of(frame: int, holds: Array) -> int:
	var step_i := 0
	for h: int in holds:
		if frame < h:
			return step_i
		frame -= h
		step_i += 1
	return step_i


## One game frame of the ground back-dash: move back, hop low over the hop drawings, then the touch
## down and settle, then the idle.
func _back_dash_step() -> void:
	var step_b := _step_of(_bd_tick, BACK_DASH_HOLDS)
	if step_b >= BACK_DASH_HOLDS.size():
		_bd_tick = -1
		position.y = FLOOR_Y
		show_anim(&"idle")
		return
	var hop_start: int = BACK_DASH_HOLDS[0]
	var hop_len: int = BACK_DASH_HOLDS[1] + BACK_DASH_HOLDS[2]
	var u := float(_bd_tick - hop_start) / hop_len
	position.y = FLOOR_Y - (BACK_DASH_HEIGHT * sin(PI * u) if u > 0.0 and u < 1.0 else 0.0)
	position.x = clampf(position.x + BACK_DASH_SPEED[step_b] * facing, left_limit, right_limit)
	_bd_tick += 1
	if sprite.animation != &"back_dash" or sprite.frame != step_b:
		show_anim(&"back_dash", step_b)


## Shows a drawing and applies its root motion (in the direction he faces) as it starts.
func show_anim(anim: StringName, drawing: int = 0) -> void:
	sprite.animation = anim
	sprite.frame = drawing
	_hold = 0
	if drawing == 0 and String(anim).begins_with("attack_"):
		attack_hit = false  # a new attack: it may hit once
		attack_guarded = false
		fast_fall_hit = false
	var src: StringName = STAND_IN.get(anim, anim)  # a stand-in uses its source's shifts and smears
	var shift: float = DRAW_SHIFT[src][drawing] if DRAW_SHIFT.has(src) else 0.0
	var shift_y: float = DRAW_SHIFT_Y[src][drawing] if DRAW_SHIFT_Y.has(src) else 0.0
	sprite.offset = -(TALL_FEET[src] if TALL_FEET.has(src) else FEET) + Vector2(shift, shift_y)
	_smear.visible = _smear_frames.has(src)
	_smear.z_index = 2 if anim == &"grab" else 0  # the grab's smear / impact burst sits over the held opponent too
	if _smear.visible:
		_smear.texture = _smear_frames[src][drawing]
		_smear.offset = sprite.offset
	var motion: Array = ANIMATIONS[anim][3]
	_glide_left = 0
	if drawing < motion.size() and anim in GLIDE_ANIMS:
		# Ground dash (Kvon, November 19: "refine the forward ground dash so that it doesn't look so buggy"): it moved
		# its whole 45 px at once when each drawing started, then stood still for the rest of the drawing - a jerky
		# stutter the camera copied. Its root motion is now spread evenly over the drawing's game frames (the rest in
		# step(), _glide_left frames of _glide_step px). Walking keeps per-drawing steps (they keep its feet planted).
		var h_g: int = ANIMATIONS[anim][2][drawing]
		_glide_step = motion[drawing] / h_g
		_glide_left = h_g - 1
		position.x = clampf(position.x + _glide_step * facing, left_limit, right_limit)
	elif drawing < motion.size():
		position.x = clampf(position.x + motion[drawing] * facing, left_limit, right_limit)
	if trace_tag != "":
		print(trace_tag, " ", _tick, " ", anim, " ", drawing, " ", snappedf(position.x, 0.01), " ",
			snappedf(position.y, 0.01))


## His boxes for the current drawing in world coordinates (table = BOXES.HURT or BOXES.HIT): stored in the
## drawing's own frame pixels, so they get the sprite's offset, mirrored when he faces left.
func boxes(table: Dictionary) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if sprite.animation in AIR_SPECIAL_ANIMS and is_same(table, BOXES_HIT_TABLE) and not _sp_open:
		return out  # the air specials' drawn hitboxes (along the Key) are live only in their hit windows
	var path := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame).resource_path
	var key := path.get_base_dir().get_file() + "/" + path.get_file()
	if not table.has(key):
		return out
	for r: Rect2 in table[key]:
		var local := Rect2(sprite.offset + r.position, r.size)
		if facing < 0.0:
			local.position.x = -(local.position.x + local.size.x)
		out.append(Rect2(position + local.position, local.size))
	return out


## The middle hurtbox (of a drawing's three, top to bottom) - the push box (Kvon).
func middle_box(table: Dictionary) -> Array[Rect2]:
	var all := boxes(table)
	var out: Array[Rect2] = []
	if not all.is_empty():
		out.append(all[all.size() / 2])
	return out


## The guard pose he blocks an attack of this level with, or &"" if it gets through. Players guard by holding
## back (crouching blocks lows and mids, standing blocks mids and overheads, in the air everything) while not
## attacking, dashing or reeling; the training dummy follows its guard mode.
func guard_pose(level: StringName) -> StringName:
	if state != &"control" and state != &"guard":
		return &""
	if is_attacking() or grab_t >= 0 or _air_atk_tick >= 0 or _dash_tick >= 0 or _bd_tick >= 0 or _qr_tick >= 0 \
			or sprite.animation in GLIDE_ANIMS:
		return &""
	if _air and guard_mode in [&"stand", &"crouch", &"auto"]:
		return &"guard_air"  # a jumping training dummy guards like a player in the air (everything)
	match guard_mode:
		&"input":
			if not _back_held:
				return &""
			if _air:
				return &"guard_air"
			if _down_held:
				return &"guard_crouch" if level != &"overhead" else &""
			return &"guard_stand" if level != &"low" else &""
		&"stand":
			return &"guard_stand" if level != &"low" else &""
		&"crouch":
			return &"guard_crouch" if level != &"overhead" else &""
		&"auto":
			return &"guard_crouch" if level == &"low" else &"guard_stand"
	return &""


## An attack reaches him. strength light / medium / heavy, level low / mid / overhead, launch = the launcher,
## away = the direction he is knocked (world). Returns true if he guarded it.
## info (optional, from hit_info): "damage" / "push" override the strength's, "bounce" = ground bounce.
func take_hit(strength: StringName, level: StringName, launch: bool, away: float, info := {}) -> bool:
	var guard := guard_pose(level)
	push_v = PUSHBACK[strength]
	push_dir = away
	if guard != &"":
		# Blocked: no damage, the guard pose for the blockstun (still falling if in the air), pushback.
		state = &"guard"
		_stun = BLOCKSTUN[strength]
		show_anim(guard)
		return true
	if combo_hits == 0:
		combo_starter = info.get("starter", strength)
	var scaling := 1.0 if combo_hits == 0 else maxf(DAMAGE_FLOOR, 1.0 - STARTER_SCALING[combo_starter] * combo_hits)
	last_damage = roundi(int(info.get("damage", DAMAGE[strength])) * scaling)
	push_v = info.get("push", push_v)
	hp = maxi(hp - last_damage, 0)
	var decay := maxf(DECAY_FLOOR, 1.0 - DECAY_PER_HIT * combo_hits)
	combo_hits += 1
	var was_air := _air  # _end_moves clears it; a jumping fighter hit in the air must be knocked up, not left floating
	_end_moves()
	if hp == 0:
		# Knocked out: thrown down and stays down.
		ko = true
		_start_hurt_air(-KNOCK_SPEED * 0.8, KNOCK_VX * away, HURT_GRAVITY)
	elif info.has("carry_vx") and (was_air or state in [&"hurt_air", &"bounce", &"slam"]):
		# Aerial Spiral: popped up a little and carried along at Sora's speed.
		_start_hurt_air(-AS_POP, float(info["carry_vx"]), LAUNCH_GRAVITY)
	elif info.get("float", false) and (was_air or state in [&"hurt_air", &"bounce", &"slam"]):
		# Aerial Finish's circular slashes: held floating in front of him.
		_start_hurt_air(-AF_FLOAT_V, 0.0, AF_FLOAT_G)
	elif info.get("side", false):
		# Aerial Finish M: knocked away toward the wall.
		_start_hurt_air(-6.0, 13.0 * away, HURT_GRAVITY)
	elif info.get("spike", false):
		# Aerial Finish H: down and away, a hard knockdown (longer on the floor).
		_start_hurt_air(9.0, 5.0 * away, HURT_GRAVITY)
		_hard_down = true
	elif info.get("lift", false):
		# The Quick Run Heavy's rising slash: carried up with Sora (his gravity), launched a little faster so they float
		# above him.
		_start_hurt_air(-QR_LIFT_V, 0.0, QR_RISE_G)
	elif info.get("bounce", false) and position.y < FLOOR_Y - 1.0:
		# The overhead chop in the air: slammed straight down, then the ground bounce when he hits the floor.
		state = &"slam"
		push_v = 0.0
		_hvy = QR_SLAM_V
		_bounce_vx = BOUNCE_VX * away
		show_anim(&"hurt_fall", 1)
	elif info.get("bounce", false):
		# Ground bounce (the Quick Run Heavy's last hit): slammed onto the floor, then bounced up for a juggle.
		state = &"bounce"
		push_v = 0.0
		_htick = 0
		_bounce_vx = BOUNCE_VX * away
		position.y = FLOOR_Y
		show_anim(&"hurt_down", 0)
	elif launch or state in [&"hurt_air", &"bounce", &"slam"] or was_air:  # (other hits in the air: a juggle)
		# The launcher sends him flying; any hit while airborne pops him up again (a juggle) - less each hit.
		if launch:
			_start_hurt_air(-DH_LAUNCH_SPEED * decay, LAUNCH_VX * away, DH_LAUNCH_GRAVITY)
		else:
			_start_hurt_air(-JUGGLE_SPEED * decay, LAUNCH_VX * away, LAUNCH_GRAVITY)
	else:
		var was_reeling := state == &"stun"
		state = &"stun"
		_stun = maxi(1, roundi(int(info.get("stun", HITSTUN[strength])) * decay))
		if info.has("stun_exact"):
			_stun = int(info["stun_exact"])  # (Aerial Spiral on the ground: worked out by the attacker, no decay)
			if was_reeling:
				return false  # keep reeling (restarting the reel's step-back each hit pushed him ~150 px over 4 hits)
		_stun_len = _stun
		show_anim(&"hurt_ground")
	return false


## Knocked down from the ground (the training J test): launched back, head-first fall, lies, gets up.
func knockdown() -> void:
	_end_moves()
	_start_hurt_air(-KNOCK_SPEED, -KNOCK_VX * facing, HURT_GRAVITY)


func _end_moves() -> void:
	_air = false
	grab_t = -1  # a hit during the reach stops the grab
	grab_part = &""
	grab_air = false
	_dash_tick = -1
	_spin_tick = -1
	_air_atk_tick = -1
	_bd_tick = -1
	_qr_tick = -1
	_qr_phase = &""
	_qr_air = false
	_sp_kind = &""
	_sp_open = false
	_air_lock = false
	_sp_post = &""
	_press_at.clear()
	_pending.clear()
	_after_dash = false
	_glide = false
	_hold_vx = false
	_fast_fall = false


func _start_hurt_air(vy: float, vx: float, gravity: float) -> void:
	state = &"hurt_air"
	push_v = 0.0  # in the air he drifts instead
	_hvy = vy
	_hvx = vx
	_hgrav = gravity
	_htick = 0
	_hfall = 0
	show_anim(&"hurt_air", 0)


## One game frame while not in control: reeling, guarding, flying, lying.
func _hurt_step() -> void:
	match state:
		&"bounce":
			_htick += 1
			if _htick >= BOUNCE_FRAMES:
				_start_hurt_air(-BOUNCE_SPEED, _bounce_vx, LAUNCH_GRAVITY)
		&"slam":
			position.y = minf(position.y + _hvy, FLOOR_Y)
			if position.y >= FLOOR_Y:
				state = &"bounce"
				_htick = 0
				show_anim(&"hurt_down", 0)
		&"guard":
			_stun -= 1
			if _air:
				# Air guard: keeps falling in the guard pose; landing ends it.
				_vx *= AIR_COAST
				position.x = clampf(position.x + _vx * facing, left_limit, right_limit)
				position.y += _vy
				_vy += JUMP_GRAVITY
				if position.y >= FLOOR_Y:
					_land()
					state = &"control"
					show_anim(&"jump_land")
				return
			if _stun <= 0:
				_recover()
		&"stun":
			# Reeling: the ground hit animation stretched over the hitstun, then back in control.
			_stun -= 1
			if _stun <= 0:
				_recover()
				return
			var holds_h: Array = ANIMATIONS[&"hurt_ground"][2]
			var total := 0
			for h: int in holds_h:
				total += h
			var elapsed := int(float(_stun_len - _stun) * total / _stun_len)
			var step_h := mini(_step_of(elapsed, holds_h), holds_h.size() - 1)
			if sprite.animation != &"hurt_ground" or sprite.frame != step_h:
				show_anim(&"hurt_ground", step_h)
		&"hurt_air":
			# Flying: the air hit and drift while rising, the head-first fall (timed from the top) coming down.
			var step_a := 0 if _htick < HURT_AIR_HOLDS[0] else 1
			if _hvy >= 0.0:
				_hfall += 1
				step_a = 2 + _step_of(_hfall, HURT_AIR_HOLDS.slice(2))
			_htick += 1
			_hvx *= AIR_COAST
			position.x = clampf(position.x + _hvx, left_limit, right_limit)
			position.y += _hvy
			_hvy += _hgrav
			if position.y >= FLOOR_Y:
				position.y = FLOOR_Y
				state = &"down"
				_htick = 0
				show_anim(&"hurt_down", 0)
				return
			var anim_a: StringName = &"hurt_air" if step_a < 2 else &"hurt_fall"
			var drawing_a := step_a if step_a < 2 else mini(step_a - 2, 3)
			if sprite.animation != anim_a or sprite.frame != drawing_a:
				show_anim(anim_a, drawing_a)
		&"down":
			# Lying (shoulders hit, settle, LIE_FRAMES), then the get-up plays through; knocked out, he stays.
			_htick += 1
			if sprite.animation == &"hurt_down":
				var holds_d: Array = ANIMATIONS[&"hurt_down"][2]
				if _htick >= 13 + LIE_FRAMES + (HARD_LIE if _hard_down else 0) and not ko:
					show_anim(&"hurt_getup", 0)
				else:
					var step_d := mini(_step_of(_htick, holds_d), holds_d.size() - 1)
					if sprite.frame != step_d:
						show_anim(&"hurt_down", step_d)
				return
			_hold += 1
			var holds_g: Array = ANIMATIONS[&"hurt_getup"][2]
			if _hold >= holds_g[sprite.frame]:
				if sprite.frame + 1 < holds_g.size():
					show_anim(&"hurt_getup", sprite.frame + 1)
				else:
					_recover()


## Back in control: standing, or crouching if down is held (or the dummy's crouching-guard mode).
func _recover() -> void:
	if combo_hits > 0:
		combo_recovered_tick = _tick  # a combo on him just ended (match.gd's combo counter measures the gap to the next hit)
	state = &"control"
	_hard_down = false
	combo_hits = 0
	_air = false
	show_anim(&"crouch_hold" if _down_held or guard_mode == &"crouch" else &"idle")


## The quarter circle forward was just finished: down, then down-forward, then forward (in that order, the whole
## motion within QCF_WINDOW frames), forward reached at most QCF_PRESS frames ago.
## A three-step motion was just finished (numpad directions: 2 3 6 = quarter circle forward, 2 1 4 = back): a, b,
## c in order, the whole motion within QCF_WINDOW frames, c reached at most QCF_PRESS frames ago.
func _motion_done(a: int, b: int, c: int) -> bool:
	var stage := c
	var t_end := -1000
	for k in range(_dir_hist.size() - 1, -1, -1):
		var t: int = _dir_hist[k][0]
		var d: int = _dir_hist[k][1]
		if stage == c:
			if d == c:
				t_end = t
				stage = b
			elif _tick - t > QCF_PRESS:
				return false
		elif stage == b and d == b:
			stage = a
		elif stage == a and d == a:
			return t_end - t <= QCF_WINDOW
	return false


func _start_air_special(kind: StringName, strength: StringName) -> void:
	_air_atk_tick = -1
	_spin_tick = -1
	_dash_tick = -1
	_hold_vx = false
	_fast_fall = false
	_sp_kind = kind
	_sp_strength = strength
	_sp_t = 0
	_sp_open = false
	_sp_hit = false
	_sp_hits = 0
	_sp_next = 2
	if kind == &"spiral":
		_as_used = true
	else:
		_af_used = true
	_dir_hist.clear()  # one motion, one special
	_use(["light", "medium", "heavy"])
	if trace_tag != "":
		print(trace_tag, " AIR_SPECIAL ", _tick, " ", kind, " ", strength)
	show_anim(&"attack_as" if kind == &"spiral" else &"attack_af")


## Shows an air special's drawing without restarting its hit (show_anim clears attack_hit on a drawing 0).
func _sp_show(anim: StringName, drawing: int) -> void:
	if sprite.animation == anim and sprite.frame == drawing:
		return
	var hit_was := attack_hit
	show_anim(anim, drawing)
	attack_hit = hit_was


## Hitstun for a Spiral hit on a grounded opponent: the frames left in the roll + his drop to the floor afterwards
## (AS_END_DROP down under fast-fall gravity) + AS_GROUND_LINK.
func _spiral_ground_stun() -> int:
	var left := maxi(0, int(AS_FRAMES[_sp_strength]) - _sp_t)
	var h := maxf(0.0, FLOOR_Y - position.y - _sp_vel.y * left)  # height when the roll ends
	var g := JUMP_GRAVITY * FAST_FALL_GRAVITY
	var fall := (-AS_END_DROP + sqrt(AS_END_DROP * AS_END_DROP + 2.0 * g * h)) / g
	return left + int(ceil(fall)) + AS_GROUND_LINK


## The Spiral has hit an opponent who is on the ground.
func _sp_on_grounded() -> bool:
	return _sp_hits > 0 and foe != null and not foe.is_airborne()


## Keeps him AS_GROUND_GAP px on his own side of a grounded opponent his Spiral has hit.
func _sp_hold_side() -> void:
	if not _sp_on_grounded():
		return
	_sp_vel.y = minf(_sp_vel.y, 0.0)  # H homes down onto them: hold the height so it doesn't hit the floor mid-roll
	if (foe.position.x - position.x) * facing < AS_GROUND_GAP:
		position.x = clampf(foe.position.x - AS_GROUND_GAP * facing, left_limit, right_limit)


## Starts a jumping attack (from a Heavy Spiral's chain).
func _start_air_attack(strength: StringName) -> void:
	_air_atk_anim = StringName("attack_j" + strength)
	_air_atk_tick = 0
	_use(["light", "medium", "heavy"])
	attack_hit = false
	attack_guarded = false
	fast_fall_hit = false
	_spin_tick = -1


func _end_air_special(fall_free := true) -> void:
	_sp_kind = &""
	_sp_open = false
	_vy = 0.0
	_vx = 3.0 if fall_free else 0.0
	_air_lock = not fall_free


## One game frame of an air special. pressed_strength: the attack button pressed now (for the Spiral's cancels).
func _sp_step(pressed_strength: StringName) -> void:
	_sp_t += 1
	if attack_hit and _sp_open:
		_sp_hit = true
	if _sp_kind == &"spiral":
		# Cancels once it has hit: L / M into Aerial Finish only; H also into a jumping attack.
		if _sp_hit and pressed_strength != &"":
			if not _af_used and _motion_done(2, 3, 6):
				_sp_kind = &""
				_start_air_special(&"finish", pressed_strength)
				return
			if _sp_strength == &"heavy" and not _motion_done(2, 1, 4):
				_sp_kind = &""
				_sp_open = false
				_vy = 0.0
				_vx = AS_END_CARRY * 0.5
				_start_air_attack(pressed_strength)
				_air_step()
				return
		var n: int = AS_FRAMES[_sp_strength]
		if _sp_t <= n:
			if _sp_t == 1:
				var v: Vector2 = AS_VEL[_sp_strength]
				_sp_vel = Vector2(v.x * facing, v.y)
			if _sp_strength == &"heavy" and foe != null:
				# H: steers toward the opponent's body every frame (until he has passed them).
				var to: Vector2 = (foe.position + Vector2(-AS_HOME_BEHIND * facing, -110)) - (position + Vector2(0, -110))
				if to.length() > 20.0 and signf(to.x) == facing:
					_sp_vel = _sp_vel.lerp(to.normalized() * AS_HOME_SPEED, AS_HOME_TURN)
					_sp_vel = _sp_vel.normalized() * AS_HOME_SPEED
			position.x = clampf(position.x + _sp_vel.x, left_limit, right_limit)
			position.y += _sp_vel.y
			_sp_hold_side()
			# Kvon (December 9): the hitbox "actually follow[s] the keyblade" - it is the Key on the drawing on screen,
			# live from frame 2 until it touches them; then closed AS_HIT_EVERY frames, live again for the next hit,
			# up to AS_HITS (was a fixed window every 5 frames using the whole wheel the Key traces, so it hit them
			# while the Key was on his far side).
			if _sp_open and attack_hit:
				_sp_hits += 1
				_sp_next = _sp_t - 1 + AS_HIT_EVERY
			var live: bool = _sp_t >= _sp_next and _sp_hits < AS_HITS
			if live and not _sp_open:
				attack_hit = false  # a new hit
			_sp_open = live
			_sp_show(&"attack_as", _sp_t % 8)  # one roll every 8 frames (Kvon, December 9: it "hits only one time or misses" at 16)
		else:
			# The roll is over: its momentum carries him on forward while he is sent toward the ground.
			var hit_ := _sp_hit
			_end_air_special(hit_)
			_vx = 0.0 if _sp_on_grounded() else AS_END_CARRY
			_vy = AS_END_DROP
			_fast_fall = true
			_sp_post = _sp_strength if hit_ else &""
			_air_step()
			return
		if position.y >= FLOOR_Y:
			_land()
			show_anim(&"jump_land")
		return
	# Aerial Finish: he hangs in the air through it.
	_sp_open = false
	var t := _sp_t
	var slashes: Array = AF_SLASHES[_sp_strength]
	var slash_end: int = slashes[-1] + 6
	for k in slashes.size():
		var at: int = slashes[k]
		if t == at:
			attack_hit = false
		if t >= at and t < at + AF_SLASH_OPEN:
			_sp_open = true
	if t < slash_end:
		var ahead := (foe.position.x - position.x) * facing if foe else 0.0
		var drift := AF_DRIFT_FAR if ahead > AF_CLOSE else AF_DRIFT
		position.x = clampf(position.x + drift * facing, left_limit, right_limit)  # keeping close to them
		if foe:
			position.y = minf(move_toward(position.y, foe.position.y + AF_LEVEL, AF_RISE), FLOOR_Y - 1.0)
		# One turn per slash, one drawing per frame: the Key points at them (drawing 1 of the set) mid-window; the steep
		# and the flatter ring alternate slash by slash.
		var ring_set := (maxi(0, t - slashes[0]) / 6) % 2
		_sp_show(&"attack_af", ring_set * 6 + posmod(t - slashes[0], 6))
		return
	if _sp_strength == &"light":
		_end_air_special()
		_air_step()
		return
	var ender: StringName = &"attack_af_m" if _sp_strength == &"medium" else &"attack_af_h"
	var holds: Array = ANIMATIONS[ender][2]
	var et := t - slash_end
	if et == 0:
		attack_hit = false
	var d_e := _step_of(et, holds)
	if d_e >= holds.size():
		_end_air_special()
		_air_step()
		return
	_sp_open = et >= AF_ENDER_OPEN[0] and et <= AF_ENDER_OPEN[1]
	_sp_show(ender, d_e)


func _qcf_done() -> bool:
	var stage := 6
	var t_forward := -1000
	for k in range(_dir_hist.size() - 1, -1, -1):
		var t: int = _dir_hist[k][0]
		var d: int = _dir_hist[k][1]
		if stage == 6:
			if d == 6:
				t_forward = t
				stage = 3
			elif _tick - t > QCF_PRESS:
				return false
		elif stage == 3 and d == 3:
			stage = 2
		elif stage == 2 and d == 2:
			return t_forward - t <= QCF_WINDOW
	return false


func _start_quick_run(strength: StringName) -> void:
	position.y = FLOOR_Y
	_glide = false
	_qr_tick = 0
	_qr_phase = &"start"
	_qr_strength = strength
	_qr_follow = 0
	_qr_contact = false
	_dir_hist.clear()  # one motion, one Quick Run
	_use(["light", "medium", "heavy"])
	if trace_tag != "":
		print(trace_tag, " QUICK_RUN ", _tick, " ", strength)
	show_anim(&"qrun_start")


## Strikes pass through him and the fighters don't push each other while he runs.
func passing_through() -> bool:
	return _qr_phase == &"run"


## One game frame of the Quick Run: startup, run, then the skid (Light) or the follow-up attacks.
func _qr_step() -> void:
	_qr_tick += 1
	_hold += 1
	var anim := sprite.animation
	var holds: Array = ANIMATIONS[anim][2]
	var next: bool = _hold >= holds[sprite.frame]
	match _qr_phase:
		&"start":
			if not next:
				return
			if sprite.frame + 1 < holds.size():
				show_anim(anim, sprite.frame + 1)
				return
			_qr_dir = facing
			var dx := foe.position.x - position.x if foe != null else 0.0
			_qr_homing = foe != null and signf(dx) == _qr_dir and absf(dx) <= QR_RANGE
			_qr_target = position.x + _qr_dir * QR_DIST
			_qr_phase = &"run"
			_qr_tick = 0
			show_anim(&"qrun")
		&"run":
			if _qr_homing:
				_qr_target = foe.position.x + _qr_dir * QR_BEHIND  # stays on them if they move
			var left := (_qr_target - position.x) * _qr_dir
			var x0 := position.x
			position.x = clampf(position.x + minf(QR_SPEED, maxf(left, 0.0)) * _qr_dir, left_limit, right_limit)
			if _qr_homing and (foe.position.x - position.x) * _qr_dir <= QR_CONTACT:
				_qr_contact = true
			if not _qr_homing and left <= qr_spin_distance():
				_qr_phase = &"spin"  # out of range: spin early, keeping his speed, then slowing to a stop
				_qr_slide = QR_SPEED
				_qr_spin_t = 0
				show_anim(&"qrun_spin")
			elif left <= QR_SPEED or absf(position.x - x0) < 0.5 or _qr_tick >= QR_MAX_RUN:
				if _qr_contact:
					_end_run()
				else:
					_qr_phase = &"spin"  # stopped short of them (a wall): spin in place
					_qr_slide = 0.0
					_qr_spin_t = 0
					show_anim(&"qrun_spin")
			elif next:
				show_anim(&"qrun", (sprite.frame + 1) % holds.size())
		&"spin":
			_qr_spin_t += 1
			if _qr_spin_t > QR_SPIN_KEEP:
				_qr_slide *= QR_SPIN_SLOW
			position.x = clampf(position.x + _qr_slide * _qr_dir, left_limit, right_limit)
			if next:
				if sprite.frame + 1 < holds.size():
					show_anim(anim, sprite.frame + 1)
				else:
					_end_run()
		&"stop":
			if next:
				if sprite.frame + 1 < holds.size():
					show_anim(anim, sprite.frame + 1)
				else:
					_end_quick_run()
		&"follow":
			if _qr_air:
				# Risen by hit 2: rise and fall; after the chop he falls faster; landing on the floor ends it.
				position.y += _qr_vy
				var past_chop: bool = anim == &"attack_qr_h3" and sprite.frame >= QR_H3_CHOP
				_qr_vy += QR_FALL_G if past_chop else QR_RISE_G
				if position.y >= FLOOR_Y and _qr_vy > 0.0:
					position.y = FLOOR_Y
					_qr_air = false
					_air = false
					if anim == &"attack_qr_h3" and sprite.frame <= QR_H3_LOW:
						show_anim(anim, QR_H3_LOW + 1)  # touched down: the landing drawing
						return
			if anim == &"attack_qr_h3" and sprite.frame == QR_H3_CHOP and _qr_air 					and FLOOR_Y - position.y > QR_H3_SWING_H:
				return  # the wind-up holds while he drops, until the swing has just time to come down
			if anim == &"attack_qr_h3" and sprite.frame == QR_H3_LOW and _qr_air:
				return  # the last in-between holds until he lands
			if next:
				if sprite.frame + 1 < holds.size():
					show_anim(anim, sprite.frame + 1)
					if anim == &"attack_qr_h2" and sprite.frame == QR_H2_TAKEOFF:
						_qr_air = true  # the rising slash leaves the floor
						_air = true
						_qr_vy = -QR_RISE_V
					return
				var list: Array = QR_FOLLOW[_qr_strength]
				_qr_follow += 1
				if _qr_follow < list.size():
					show_anim(list[_qr_follow])
				else:
					_end_quick_run()


## Arrived behind them (or ran out of road): turn to face them, then skid (Light) or start the follow-up.
func _end_run() -> void:
	if foe != null and absf(foe.position.x - position.x) > 1.0 and signf(foe.position.x - position.x) != facing:
		_turn(signf(foe.position.x - position.x))
	var list: Array = QR_FOLLOW[_qr_strength]
	if list.is_empty():
		_qr_phase = &"stop"
		show_anim(&"qrun_stop")
	else:
		_qr_phase = &"follow"
		_qr_follow = 0
		show_anim(list[0])


func _end_quick_run() -> void:
	_qr_tick = -1
	_qr_phase = &""
	show_anim(&"crouch_hold" if _down_held else &"idle")


## What his current attack drawing does on contact: strength (hit-freeze / stun), level (low / mid / overhead),
## launch, and for the Quick Run follow-ups the damage / push / bounce overrides (QR_HITS).
func hit_info() -> Dictionary:
	var anim := sprite.animation
	if AIR_HITS.has(anim):
		var a_h: Dictionary = AIR_HITS[anim].duplicate()
		a_h["launch"] = false
		if anim == &"attack_as":
			a_h["carry_vx"] = _sp_vel.x * (AS_CARRY_H if _sp_strength == &"heavy" else AS_CARRY)  # they travel with him
			a_h["stun_exact"] = _spiral_ground_stun()
			if foe != null and not foe.is_airborne():
				a_h["push"] = 1.0  # a grounded opponent stays in reach for the follow-up after he lands
		return a_h
	if QR_HITS.has(anim):
		var h: Dictionary = QR_HITS[anim].duplicate()
		h["level"] = &"mid"
		h["launch"] = false
		return h
	var attack := String(anim)
	# Crouching attacks hit low, jumping attacks overhead, standing attacks mid (Kvon's guard rule).
	return {"strength": &"heavy" if attack.ends_with("heavy") else (&"medium" if attack.ends_with("medium") else &"light"),
		"level": &"low" if attack.begins_with("attack_c") else (&"overhead" if attack.begins_with("attack_j") else &"mid"),
		"launch": anim == &"attack_cheavy"}


## How far the miss spin carries him: QR_SPIN_KEEP frames at run speed, then slowing by QR_SPIN_SLOW until it ends.
func qr_spin_distance() -> float:
	var frames := 0
	for h: int in ANIMATIONS[&"qrun_spin"][2]:
		frames += h
	var d := QR_SPEED * QR_SPIN_KEEP
	var v := QR_SPEED
	for i in frames - QR_SPIN_KEEP:
		v *= QR_SPIN_SLOW
		d += v
	return d
