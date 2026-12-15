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
const DAMAGE_FACTOR := 4.65
const HEAD_HP := 60
const TORSO_HP := 100
const STAGGER_TIME := 0.32
const SHOCK_PER_IMPULSE := 1.0 / 44.0
const MAX_SHOCK := 0.23

# Rates are per second. Blocking spends energy on impact.
const ARM_HP := 46
const HEAVY_ARM_HP := 80
const LEG_HP := 22
const LIGHT_LEG_HP := 14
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
const GAIT_TIME := 0.76
const STRIDE_LENGTH := 0.105
const STRIDE_LIFT := 0.072
const AIM_INWARD := 0.42
const TURN_GAIN := 580.0
const TURN_DAMP := 86.0
const TURN_LIMIT := 190.0
const OPENING_DISTANCE := 2.45
const ATTACK_DISTANCE := 1.16
const RETREAT_DISTANCE := 0.96
const REACTION_MIN := 0.08
const REACTION_MAX := 0.16
const GUARD_TIME := 0.44
const RESUME_STAMINA := 64.0
const HEAD_SHOCK := 5.0
const BODY_SHOCK := 12.0
const ROUNDS := 3
const ROUND_SECONDS := 10.0
const ROUND_LENGTHS := [ROUND_SECONDS, 15.0, 45.0]
const CORNER_SECONDS := 30.0
const REPAIR_POINTS := 15
# Longer-lived armour for a full match. The single-hit test stand is unchanged.
const MATCH_DAMAGE_FACTOR := 1.15
const COUNT_LIMIT := 10.0
const DOUBLE_WINDOW := 0.15
const KNOCKDOWN_POINTS := 10
const TKO_LIMIT := 3

# Both current builds use the same head. Clock is in MHz, latency in seconds.
const CPU_CLOCK_MHZ := 100
const THROTTLE_PER_MHZ := 0.004
const CHIP_FATIGUE := 40.0
const CHIP_WEAK_HP := 0.40
const CHIP_THREAT_RANGE := 1.40
const CHIP_BACKSTEP_RANGE := 1.60
const CHIP_REST_RANGE := 1.32
