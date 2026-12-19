extends RefCounted

# Mass in kg per segment, lengths in metres, time in seconds.
const PELVIS_MASS := 8.0
const TORSO_MASS := 18.0
const HEAD_MASS := 6.0
const CORE_MASS := PELVIS_MASS + TORSO_MASS + HEAD_MASS
const ARM_MEDIUM := 6.0
const ARM_HEAVY := 17.0
const LEG_MEDIUM := 9.0
const LEG_LIGHT := 4.5
const TOE := 0.19
const GRAVITY := 9.81
const STEP_TIME := 0.38
const STRIKE_TIME := 0.48
const RETURN_TIME := 0.8

# Joint drives. Angles in radians, motor impulse in N m s.
const SEGMENT := 0.49
const HIP_HEIGHT := 0.91
const HIP_X := -0.035
const ANKLE_Y := 0.12
const STANCE := 0.04
const DRIVE_GAIN := 13.0
const DRIVE_LIMIT := 6.0
const LEAN := 0.12
const SHIFT := 0.055
const LIFT := 0.055
const SETTLE := 0.5
const ROTOR_INERTIA_PER_KG := 0.06
const LINEAR_DAMP := 2.5
const ANGULAR_DAMP := 3.0
const SPEED_FILTER := 0.2
const MOTION_RATE := 0.65
const STEP_LEAD := 0.65
const STEP_MIN := 0.15
const STEP_MAX := 0.36
const HIP_FOLLOW := 0.28

# Three-axis waist drive and lateral balance.
const WAIST_TORQUE := 650.0
const TWIST := 0.26
const COUNTER_LEAN := 0.26
const SIDE_PUSH := 88.0
const HARD_PUSH := 235.0
const GYRO_GAIN := 820.0
const GYRO_DAMP := 210.0
const GYRO_LIMIT := 150.0
const FALL_COS := 0.78
const REST_TIME := 0.85
const RIGHTING_GAIN := 17.0
const RIGHTING_DAMP := 5.2
const RIGHTING_LIMIT := 13.0
const FOOT_HALF_WIDTH := 0.125
const SOLE_TOLERANCE := 0.018
const STABLE_TIME := 0.25

# Contact stand. Normal impulse in N s, hit points per N s.
const DRAW := 0.12
const EXTENSION := 0.245
const HEAVY_EXTENSION := 0.285
const CONTACT_HOLD := 0.048
const RETURN := 0.43
const RESET_DELAY := 0.22
const PUNCH_GAIN := 22.0
const CONTACT_DISTANCE := 1.16
const LANE_OFFSET := 0.46
const MIN_IMPULSE := 0.6
const DAMAGE_FACTOR := 1.65
const HEAD_HP := 90
const TORSO_HP := 150
const STAGGER_TIME := 0.32
const SHOCK_PER_IMPULSE := 1.0 / 44.0
const MAX_SHOCK := 0.23

# Rates are per second. Blocking spends energy on impact.
const ARM_HP := 72
const HEAVY_ARM_HP := 120
const LEG_HP := 44
const LIGHT_LEG_HP := 28
const BLOCK_DAMAGE := 0.30
const BLOCK_RECOIL := 0.25
const ARMOR_RECOIL := 0.10
const STRIKE_COST := 22.0
const HEAVY_COST := 33.0
const BLOCK_COST := 16.0
const REGEN_DELAY := 1.15
const REGEN_RATE := 26.0
const OVERHEAT := 15.0
const HOT_RATE := 0.50
const WORN_RATE := 0.70

# Sparring. Foot offsets in metres, gait period in seconds.
const BOXING_STANCE := .139
const GAIT_TIME := 0.76
const STRIDE_LENGTH := .176
const STRIDE_LIFT := 0.096
# Boxer geometry. Lengths are shoulder to elbow and elbow to knuckle centre.
const UPPER_ARM := 0.35
const LOWER_ARM := 0.395
const HIP_SPAN := 0.174
const STEP_SIDE := .225
const GUARD_GAIN := 19.0
const STRIKE_GAIN := 26.0
const LEG_GAIN := 20.0
const RISE_GAIN := 8.5
const CHEST_GAIN := 18.5
const FIGHT_ANGULAR_DAMP := 5.2
# Unpowered joints retain their limits. The chassis can roll and the boots can slip.
const FALL_LINEAR_DAMP := .65
const FALL_ANGULAR_DAMP := 1.7
const FALL_FRICTION := .12
const DOWN_CHEST_HEIGHT := .45
const FALL_TIMEOUT := 2.
const JAB_DRAW := .068
const CROSS_DRAW := .159
const JAB_RETURN := .258
const CROSS_RETURN := .335
const VISOR_BIAS := .19
const LEG_BIAS := -.085
const RIB_BIAS := -.155
const TURN_GAIN := 1180.0
const TURN_DAMP := 132.0
const TURN_LIMIT := 320.0
const OPENING_DISTANCE := 2.45
const ATTACK_DISTANCE := 1.105
const RETREAT_DISTANCE := 0.80
const REACTION_MIN := 0.08
const REACTION_MAX := 0.16
const DODGE_COST := 8.
const DODGE_TIME := .55
const DODGE_RECOVERY := 1.55
const DODGE_ROLL := .352
const DODGE_DROP := .115
const DODGE_SHIFT := .079
const GUARD_TIME := 0.44
const MATCH_BLOCK_COST := 10.
const COUNTER_WINDOW := .69
const DEFENSE_REGEN_DELAY := .62
const MATCH_REGEN_DELAY := .91
const RESUME_STAMINA := 64.0
# Torque per kg. Heavy arms need more support than the passive balance stand.
const FIGHT_GAIN := 49.0
const FIGHT_DAMP := 6.8
const FIGHT_LIMIT := 10.0
# Follow-through actuator. Multipliers are additional to the actual normal impulse.
const MIN_HAND_CONTACT := 2.4
const PUNCH_HOLD := .094
# Release the compressed limb before it can rake past the point of contact.
const CONTACT_GRIP := .72
const GRIP_HOLD := .084
const CONTACT_BRAKE := 22.
const LIMB_BRACE := .055
const LIMB_RECOVER := .175
const STRAIGHT_ALIGNMENT := .42
const BOXING_THRUST := 5.4
const BOXING_SPEED := .94
const BODY_DRIVE := .36
const JAB_DRIVE := 1.15
const CROSS_DRIVE := 1.5
const ARC_DRIVE := 2.21
const MAX_DRIVE_IMPULSE := 35.
const MATCH_SHOCK_PER_IMPULSE := 1. / 115.
const MAX_MATCH_SHOCK := .30
# Committed entries, short-range head contacts and withdrawal punches.
const OPENING_READ := 1.94
const RUN_START := 1.42
const RUN_RANGE := 2.62
const HIP_YAW := .34
const RUN_LENGTH := .245
const RUN_SPEED := 1.59
const RUN_PACE := 2.30
const RUN_ACCEL := 7.6
const RUN_LIMIT := 1.85
const RUN_COST := 8.
# The run-up and the striking motion have separate activation conditions.
const MIN_RUN_TRAVEL := .20
const MIN_RUN_SPEED := .65
const RUSH_LANE := .245
const BUTT_LANE := .155
const BOX_TWIST := .82
const RAM_TWIST := 1.24
const RAM_LANE := .26
const HEAD_STEP := .86
const HEAD_STEP_LIMIT := .72
const HEAD_COST := 23.
const HEAD_RANGE := .99
const MIN_HEAD_RATIO := .38
const HEAD_DRIVE := 1.25
# Shoulder drive is limited both by the measured collision and by the
# momentum available along the approach. Contact with a guard yields early.
const RAM_DRIVE := 9.
const RAM_TRANSFER := .31
const RAM_LIMIT := 54.
const RAM_GUARD := .36
const RAM_FRAME_SHARE := .82
const RAM_MIN_SPEED := .95
const RAM_MIN_CLOSING := .65
const RAM_ALIGNMENT := .42
const HEAD_RECOIL := .38
const WITHDRAW_RANGE := 1.06
const KICK_COST := 32.
const KICK_RANGE := 1.16
const KICK_MIN := .94
const KICK_DRIVE := 1.88
const MIN_KICK_CONTACT := 2.4
const KICK_SHOCK := 19.
const KICK_DRAW := .26
const KICK_EXTEND := .19
const KICK_RETURN := .49
const HEAD_SHOCK := 37.
# Secondary impacts. Normal speed (m/s), impulse (N s), HP per joule, seconds.
const CRASH_SPEED := 2.0
const BOOT_LANDING_SPEED := 4.8
const CRASH_IMPULSE := 12.
const CRASH_WEAR := .085
const CRASH_MAX := 16.
const CRASH_HEAD_WEAR := 3.
const PAD_WEAR := .60
const ROPE_WEAR := .42
const CRASH_REARM := .20
const CRASH_FOLLOW := .12
const BODY_SHOCK := 66.
# The inner rectangle is the AI's footwork margin. Impacts happen at the
# actual rails, never at the tactical boundary.
const RING_HALF_SIZE := Vector2(2.35, 1.98)
const POST_OFFSET := Vector2(2.78, 2.36)
const POST_WIDTH := .24
const POST_HEIGHT := 1.92
const PAD_WIDTH := .46
const PAD_HEIGHT := 1.46
const PAD_Y := .99
const PAD_MASS := 14.
const PAD_STIFFNESS := 135000.
const PAD_DAMPING := 1550.
const ROPE_HEIGHTS := [.37, .76, 1.15, 1.54]
const ROPE_LINKS := 8
const ROPE_RADIUS := .034
const ROPE_MASS_PER_M := 4.5
const ROPE_TENSION := 4650.
const ROPE_SPRING := 115000.
const ROPE_DAMPING := 1150.
const ROPE_SLIDER_MASS := 14.
const ROPE_DRAG := 9.0
const ROPE_FRICTION := .64
const RAIL_LAYER := 16
const CORNER_MARK := Vector3(2.12, 0, -1.32)
const RETURN_GAIT := .66
const RETURN_STRIDE := .148
const RETURN_HIP_TORQUE_PER_KG := 10.5
const RETURN_LIMIT := 10.0
const ROUNDS := 3
const MAX_ROUNDS := 10
const ROUND_SECONDS := 30.0
const ROUND_LENGTHS := [ROUND_SECONDS, 45.0, 60., 10.0, 15.0]
const CORNER_SECONDS := 30.0
const REPAIR_POINTS := 15
# Failure probabilities are per use, never per frame.
const RESTART_COST := 3
const ARM_FAILURE := .002
const LEG_FAILURE := .00055
const ARM_WEAR_RISK := .14
const LEG_WEAR_RISK := .035
const CPU_COOL_RATE := .18
const CPU_REPAIR := 3.
const MODULE_SWAPS := 2
const CPU_PER_DOWN := 16.
const CPU_HEAD_WEAR := 14.
# Parts on a mixed chassis contribute separately. Entries are percentages,
# indexed by 2 * primary series + companion series (workshop 0, league 1).
const HEAT_PERCENT := [80, 90, 110, 120]
const FAILURE_PERCENT := [70, 90, 110, 130]
const WORN_SHOCK := .28
const SUPPORT_SHOCK := .12
# The manual impact stand still accelerates destruction tests.
const MATCH_DAMAGE_FACTOR := .17
# Above this load a larger fraction of the stroke moves the chassis.
const ARMOR_YIELD := 32.
const ARMOR_WEAR := .42
const COUNT_LIMIT := 10.0
const DOUBLE_WINDOW := 0.15
const KNOCKDOWN_POINTS := 10

# Reference clock for the two quick builds, in MHz. Latency in seconds.
const CPU_CLOCK_MHZ := 100
const THROTTLE_PER_MHZ := .002
const RULE_COST_SCALE := .60
const CHIP_FATIGUE := 40.0
const CHIP_WEAK_HP := 0.40
const CHIP_THREAT_RANGE := 1.40
const CHIP_BACKSTEP_RANGE := 1.60
const CHIP_REST_RANGE := 1.21

# Linear speeds at push-off, before damping and the reaction from the canvas.
const PUSH_SPEED := 3.32
const PUSH_RISE := 1.08
const PUSH_COST := 12.
const PUSH_RECOVERY := 1.48
const LEAP_COST := 36.
const LEAP_RISE := 2.81
const LEAP_FORWARD := 2.85
const RAM_SPEED := 3.52
const TOE_OFF := .46
