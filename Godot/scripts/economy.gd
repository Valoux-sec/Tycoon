class_name TycoonEconomy
extends RefCounted
## Règles économiques centralisées du tycoon. Toutes les formules de revenus,
## coûts, qualité et progression passent par ici (aucune copie dans l'interface).

# Équilibrage validé par partie simulée : matériaux ≈ 20 % du prix payé, salaires ≈ 25 % des revenus.
const MAX_REPUTATION := 2000.0
const MATERIAL_COST_PER_DIFFICULTY := 8.0
const MATERIAL_COST_MAX_RATIO := 0.5
const QUALITY_FACTOR_MIN := 0.7
const QUALITY_FACTOR_MAX := 2.0
const QUALITY_REP_MIN := 0.8
const QUALITY_REP_MAX := 1.25
# Note de base 4,23 à satisfaction pleine et qualité normale ; la garantie n'arrive qu'après une attente très longue.
const RATING_BASE := 2.8
const RATING_QUALITY_WEIGHT := 1.0
const RATING_PATIENCE_WEIGHT := 1.2
const RATING_EXCELLENT_THRESHOLD := 4.5
const RATING_BAD_THRESHOLD := 3.3
const WARRANTY_THRESHOLD := 3.4
const WARRANTY_REP_PENALTY := 4.0
const LOST_CUSTOMER_REP_PENALTY := 12.0
const BAD_REVIEW_REP_PENALTY := 2.0
const EXCELLENT_REVIEW_REP_BONUS := 1.5
const MAX_SEGMENT_BUDGET := 2.0
const MAX_SEGMENT_REP_MULT := 1.5
const XP_PER_LEVEL := 100
const PLAYER_LEVEL_MAX := 8
const PLAYER_LEVEL_SPEED_STEP := 0.02
const XP_FOR_MAX_LEVEL := XP_PER_LEVEL * (PLAYER_LEVEL_MAX - 1)
const SALARY_INTERVAL := 60.0
const DELIVERY_INTERVAL := 30.0
const OFFLINE_MAX_DELIVERIES := 120
# Progression hors ligne : gains forfaitaires par réparation simulée.
const OFFLINE_MIN_SECONDS := 60.0
const OFFLINE_CAP_SECONDS := 14400.0
const OFFLINE_MAX_REPAIRS := 120
const OFFLINE_MONEY_PER_REPAIR := 35.0
const OFFLINE_REP_PER_REPAIR := 0.8
const OFFLINE_XP_PER_REPAIR := 4.0
const CASHIER_CALL_BONUS := 0.2
const CASHIER_SPAWN_BONUS := 0.15
const SATISFACTION_REVIEW_SMOOTHING := 0.12
const WARRANTY_SATISFACTION_LOSS := 0.06
const WARRANTY_DELAY := 45.0
const LOST_CUSTOMER_SATISFACTION_LOSS := 0.025

## Coût des matériaux d'une réparation : 8 € par point de difficulté, plafonné à 50 % du prix.
static func material_cost(payout: float, difficulty: float) -> float:
	return minf(difficulty * MATERIAL_COST_PER_DIFFICULTY, payout * MATERIAL_COST_MAX_RATIO)

## Revenu net d'une réparation : prix payé par le client moins les matériaux.
static func repair_income(payout: float, difficulty: float) -> Dictionary:
	var cost := material_cost(payout, difficulty)
	return {"payout": payout, "material_cost": cost, "net": maxf(0.0, payout - cost)}

static func quality_factor(quality_mod: float) -> float:
	return clampf((quality_mod - QUALITY_FACTOR_MIN) / (QUALITY_FACTOR_MAX - QUALITY_FACTOR_MIN), 0.0, 1.0)

static func quality_rep_multiplier(quality_mod: float) -> float:
	return lerpf(QUALITY_REP_MIN, QUALITY_REP_MAX, quality_factor(quality_mod))

## Note du client (2,8 à 5) : socle, qualité de la réparation et satisfaction d'attente.
static func review_rating(quality_mod: float, satisfaction: float) -> float:
	var qf := quality_factor(quality_mod)
	return clampf(RATING_BASE + RATING_QUALITY_WEIGHT * qf + RATING_PATIENCE_WEIGHT * clampf(satisfaction, 0.0, 1.0), 1.0, 5.0)

static func repair_reputation(device_rep: float, segment_rep_mult: float, quality_mod: float) -> float:
	return device_rep * clampf(segment_rep_mult, 0.1, MAX_SEGMENT_REP_MULT) * quality_rep_multiplier(quality_mod)

static func repair_xp(device_xp: int, room_xp_bonus: float) -> int:
	return int(round(float(device_xp) * (1.0 + maxf(0.0, room_xp_bonus))))

static func warranty_triggered(rating: float) -> bool:
	return rating < WARRANTY_THRESHOLD

## Catégorie visuelle d'un avis : réussite, avertissement ou neutre, alignée sur les seuils métier.
static func review_kind(rating: float) -> String:
	if rating >= RATING_EXCELLENT_THRESHOLD:
		return "success"
	if rating < WARRANTY_THRESHOLD:
		return "warning"
	return "info"

static func contract_reward(def: Dictionary, contract_money_bonus: float = 0.0) -> Dictionary:
	return {
		"money": float(def.get("money", 0.0)) * (1.0 + maxf(0.0, contract_money_bonus)),
		"rep": float(def.get("rep", 0.0)),
		"xp": maxi(0, int(def.get("xp", 0))),
	}

static func phone_call_interval(base_interval: float, min_interval: float, cashier_count: int, phone_bonus: float) -> float:
	## Appels téléphoniques : chaque caissier accélère de 20 %, le bonus téléphone est multiplicatif (×1,15).
	var speed_mult := (1.0 + float(maxi(0, cashier_count)) * CASHIER_CALL_BONUS) * (1.0 + maxf(0.0, phone_bonus))
	return maxf(min_interval, base_interval / maxf(0.2, speed_mult))

static func delivery_income(level: int, trips: int = 1) -> float:
	var tier: Dictionary = GameContent.DELIVERY_TIERS[clampi(level, 0, GameContent.DELIVERY_TIERS.size() - 1)]
	return float(tier.payout) * maxi(trips, 0)

static func operating_profit(repair_net: float, wages: float, delivery_tier: int) -> float:
	## Estimation par minute de simulation. Le coût des matériaux est déjà
	## déduit lors de l'encaissement. Les investissements restent ponctuels.
	var freight := delivery_income(delivery_tier, 1) * (60.0 / DELIVERY_INTERVAL) if delivery_tier >= 0 else 0.0
	return repair_net + freight - wages * (60.0 / SALARY_INTERVAL)

static func offline_rewards(elapsed: float, staffed_benches: int) -> Dictionary:
	## Récompenses de retour hors ligne ; dictionnaire vide si l'absence est trop courte,
	## sans établi actif ou sans réparation complète (pas de réparation gratuite garantie).
	if elapsed < OFFLINE_MIN_SECONDS or staffed_benches <= 0:
		return {}
	var capped := minf(elapsed, OFFLINE_CAP_SECONDS)
	# Chaque établi termine une réparation à la minute entière. Les fractions
	# de minute de plusieurs établis ne peuvent pas se cumuler.
	var repairs := mini(OFFLINE_MAX_REPAIRS, floori(capped / 60.0) * staffed_benches)
	if repairs <= 0:
		return {}
	return {
		"repairs": repairs,
		"elapsed": capped,
		"money": float(repairs) * OFFLINE_MONEY_PER_REPAIR,
		"reputation": float(repairs) * OFFLINE_REP_PER_REPAIR,
		"xp": int(round(float(repairs) * OFFLINE_XP_PER_REPAIR)),
	}

static func level_from_xp(total_xp: int) -> int:
	return clampi(1 + maxi(0, total_xp) / XP_PER_LEVEL, 1, PLAYER_LEVEL_MAX)

static func player_level_speed_bonus(level_value: int) -> float:
	return minf(float(PLAYER_LEVEL_SPEED_STEP) * float(maxi(0, level_value - 1)), float(PLAYER_LEVEL_SPEED_STEP) * float(PLAYER_LEVEL_MAX - 1))

static func clamp_reputation(value: float) -> float:
	return clampf(value, 0.0, MAX_REPUTATION)

static func clamp_segment_budget(value: float) -> float:
	return clampf(value, 0.1, MAX_SEGMENT_BUDGET)

static func clamp_segment_rep_mult(value: float) -> float:
	return clampf(value, 0.1, MAX_SEGMENT_REP_MULT)
