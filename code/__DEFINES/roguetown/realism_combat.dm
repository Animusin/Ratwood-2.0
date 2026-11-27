// Core config toggle macro for Combat Realism (R1-R4).
// Safe before config load via CONFIG_GET_OR_DEFAULT; defaults to FALSE.
#define REALISTIC_COMBAT_ENABLED CONFIG_GET_OR_DEFAULT(flag/realistic_combat)

// Armor material rigidity tiers (R1 / M2)
#define ARMOR_RIGIDITY_NONE 0
#define ARMOR_RIGIDITY_CLOTH_LEATHER 1
#define ARMOR_RIGIDITY_GAMBESON 2
#define ARMOR_RIGIDITY_MAILLE 3
#define ARMOR_RIGIDITY_PLATE 4

// Armor rigidity classification helpers (M2)
#define ARMOR_IS_RIGID(rigidity) ((rigidity) >= ARMOR_RIGIDITY_PLATE)
#define ARMOR_IS_METALLIC(rigidity) ((rigidity) >= ARMOR_RIGIDITY_MAILLE)
#define ARMOR_IS_SOFT(rigidity) ((rigidity) > ARMOR_RIGIDITY_NONE && (rigidity) <= ARMOR_RIGIDITY_GAMBESON)

// Zone difficulty penalties for melee accuracy & scatter/deflection (R2 / M3)
#define ZONE_DIFFICULTY_CHEST 0
#define ZONE_DIFFICULTY_LIMB 10
#define ZONE_DIFFICULTY_HEAD 15
#define ZONE_DIFFICULTY_EXTREMITY 20
#define ZONE_DIFFICULTY_NECK 30
#define ZONE_DIFFICULTY_FACE_CRITICAL 35
#define ZONE_DIFFICULTY_GAP 40

// Realistic melee accuracy baseline & target evasion penalties (R2 / M3)
#define REALISTIC_ACC_BASE 40
#define REALISTIC_ACC_MOVE_WINDOW (1.5 SECONDS)
#define REALISTIC_ACC_MOVE_PENALTY 10
#define REALISTIC_ACC_SPRINT_WINDOW (1.2 SECONDS)
#define REALISTIC_ACC_SPRINT_PENALTY 10
#define REALISTIC_ACC_STAMINA_PENALTY_MAX 10
#define REALISTIC_ACC_DEF_SKILL_MULT 4
#define REALISTIC_ACC_DEF_SKILL_CAP 20
#define REALISTIC_ACC_TARGET_PENALTY_CAP 30

// Aimed / Precise Strike windup (in deciseconds: 6..9 ds = 0.6..0.9s) & combat window (R2 / M3)
#define AIMED_STRIKE_WINDUP_MIN 6
#define AIMED_STRIKE_WINDUP_DEFAULT 8
#define AIMED_STRIKE_WINDUP_MAX 9
#define AIMED_STRIKE_STAMINA_MULT 1.5
/// Post-attempt vulnerability window duration in deciseconds (1.2 SECONDS = 12 ds)
#define AIMED_STRIKE_VULN_DURATION (1.2 SECONDS)
#define AIMED_STRIKE_PARRY_PENALTY 25
#define AIMED_STRIKE_DODGE_PENALTY 25
#define AIMED_STRIKE_MOVE_WINDOW (1.2 SECONDS)
#define AIMED_STRIKE_MOVE_PENALTY 10
#define AIMED_STRIKE_SPRINT_PENALTY 20

// Closed helmet visor penalties (R2 / M3-M4; prefixed HELMET_VISOR_ to avoid sight.dm VISOR_* flags)
#define HELMET_VISOR_CLOSED_FOV (FOV_LEFT | FOV_RIGHT | FOV_BEHIND)
#define HELMET_VISOR_STAM_REGEN_MULT 0.75

// 4-stage paincrit tiers & adrenaline buffer parameters (R3 / M4)
#define PAIN_STAGE_NONE 0
/// Stage 1: acute pain / moan / discomfort
#define PAIN_STAGE_PAIN 1
/// Stage 2: pain spasm / micro-stagger
#define PAIN_STAGE_SPASM 2
/// Stage 3: conscious paincrit collapse & combat incapacitation
#define PAIN_STAGE_PAINCRIT 3
/// Stage 4: shock knockout (unconsciousness)
#define PAIN_STAGE_SHOCK_KO 4

#define PAIN_STAGE_PAIN_THRESHOLD 50
#define PAIN_STAGE_SPASM_THRESHOLD 75
#define PAIN_STAGE_PAINCRIT_THRESHOLD 100
#define PAIN_STAGE_SHOCK_KO_THRESHOLD 135

#define ADRENALINE_BUFFER_DURATION (12 SECONDS)
#define ADRENALINE_PAIN_DAMPEN 0.5
#define ADRENALINE_DELAYED_SHOCK_FACTOR 0.6
#define ADRENALINE_BUFFER_COOLDOWN (45 SECONDS)
#define ADRENALINE_TRIGGER_MIN_DAMAGE 6

// Contextual crit real-damage thresholds & probability bonuses (R3 / M4)
#define REALISTIC_CRIT_MIN_DAMAGE 10
#define REALISTIC_CRIT_BARE_FLESH_MIN_DAMAGE 12
#define REALISTIC_CRIT_CONCUSSION_MIN_DAMAGE 14
#define REALISTIC_CRIT_SEVERE_MIN_DAMAGE 14
#define REALISTIC_CRIT_LETHAL_MIN_DAMAGE 16

#define REALISTIC_CRIT_BONUS_BARE_FLESH 10
#define REALISTIC_CRIT_BONUS_GAP 20
#define REALISTIC_CRIT_BONUS_COUNTER 15
#define REALISTIC_CRIT_BONUS_CHARGE 20
#define REALISTIC_CRIT_BONUS_PRONE 15
#define REALISTIC_CRIT_BONUS_BACKSTAB 20
#define REALISTIC_CRIT_BONUS_AIMED 10
#define REALISTIC_CRIT_CONTEXT_PROB_CAP 65

#define WINDED_WOUND_DURATION (10 SECONDS)

// Combat shock pool & damage-type shock profiles (R3 / M4)
#define COMBAT_SHOCK_CAP 150
#define COMBAT_SHOCK_DECAY_PER_SEC 1.25
#define COMBAT_SHOCK_DECAY_REST_MULT 1.6

#define SHOCK_MULT_BLUNT 1.4
#define SHOCK_MULT_CONVERTED_BLUNT 1.6
#define SHOCK_MULT_SLASH 0.55
#define SHOCK_MULT_STAB 0.5
#define DELAYED_SHOCK_MULT_BLUNT 0.4
#define DELAYED_SHOCK_MULT_SLASH 1.05
#define DELAYED_SHOCK_MULT_STAB 1.1
#define BLUNT_STAMINA_DRAIN_RATIO 0.85

// Heavy armor fatigue parameters (R4 / M4)
#define HEAVY_ARMOR_STEP_DRAIN_BASE 0.45
#define HEAVY_ARMOR_RUN_MULT 1.6
#define HEAVY_ARMOR_UNTRAINED_MULT 1.5
#define HEAVY_ARMOR_TRAINED_MULT 0.6
#define HEAVY_ARMOR_DODGE_STAM_PER_LOAD 1.5
