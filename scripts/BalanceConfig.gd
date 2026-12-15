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
const SPARRING_RATE := 1.10
const CONTACT_DISTANCE := 1.20
const LANE_OFFSET := 0.36
const MIN_IMPULSE := 0.6
const DAMAGE_FACTOR := 3.0
const HEAD_HP := 60
const TORSO_HP := 100
const STAGGER_TIME := 0.32
