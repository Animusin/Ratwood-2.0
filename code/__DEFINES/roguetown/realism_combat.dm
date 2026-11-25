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

// Aimed / Precise Strike windup (in deciseconds: 6..9 ds = 0.6..0.9s) & combat window (R2 / M3)
#define AIMED_STRIKE_WINDUP_MIN 6
#define AIMED_STRIKE_WINDUP_DEFAULT 8
#define AIMED_STRIKE_WINDUP_MAX 9
#define AIMED_STRIKE_STAMINA_MULT 1.5
#define AIMED_STRIKE_VULN_DURATION 12
#define AIMED_STRIKE_PARRY_PENALTY 25
#define AIMED_STRIKE_DODGE_PENALTY 25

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
