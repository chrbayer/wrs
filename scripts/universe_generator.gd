class_name UniverseGenerator
extends RefCounted

## Generates a universe with star systems

const MIN_SYSTEM_DISTANCE: float = 120.0
const MAX_SYSTEM_DISTANCE: float = 250.0  # Max distance for visibility/connectivity
const MAP_EDGE_MARGIN: float = 100.0  # Minimum distance from viewport edges
const MAX_PLACEMENT_ATTEMPTS: int = 100
const BOTTOM_HUD_MARGIN: float = 100.0  # Extra margin for the bottom HUD bar

# FUT-23 start fairness: brute-force the max-min-dispersion start selection when the combination count
# is at or below this; larger maps fall back to the greedy pick.
const MAX_START_COMBINATIONS: int = 1000000

## Star name components for procedural generation
const STAR_PREFIXES = ["Alpha", "Beta", "Gamma", "Delta", "Epsilon", "Zeta",
					   "Nova", "Proxima", "Sirius", "Vega", "Rigel", "Altair"]
const STAR_SUFFIXES = ["Prime", "Major", "Minor", "I", "II", "III", "IV", "V"]


## The world-space rect systems are placed within, derived from the project's design resolution
## (identical on server and client, see main._generate_universe()) rather than any live viewport —
## so it can also be recomputed client-side for #48's universe border without needing systems data.
static func generation_bounds() -> Rect2:
	var viewport_size = Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height")
	)
	var edge = MAP_EDGE_MARGIN
	return Rect2(edge, edge, viewport_size.x - edge * 2, viewport_size.y - edge * 2 - BOTTOM_HUD_MARGIN)


## Generate star system positions
static func generate_system_positions(count: int, bounds: Rect2,
									  player_count: int) -> Dictionary:
	var positions: Array[Vector2] = []
	for i in range(count):
		var pos = _find_valid_position(positions, bounds)
		if pos != Vector2.INF:
			positions.append(pos)
	# U-08: placement is rejection sampling, so a map dense enough that MAX_PLACEMENT_ATTEMPTS draws all
	# fail simply yields fewer systems. That is acceptable (geometry caps density, and the result stays
	# seed-deterministic), but it must not be SILENT — an unnoticed shortfall would quietly change map
	# size in a balance run. Report it once with both numbers.
	if positions.size() < count:
		push_warning("UniverseGenerator: placed %d of %d systems — no valid position left after %d attempts (map too dense for these bounds)" % [
			positions.size(), count, MAX_PLACEMENT_ATTEMPTS])
	return {
		"positions": positions,
		"player_starts": _select_player_starts(positions, player_count)
	}


static func _find_valid_position(existing: Array[Vector2], bounds: Rect2) -> Vector2:
	var margin = MIN_SYSTEM_DISTANCE

	for _attempt in range(MAX_PLACEMENT_ATTEMPTS):
		var pos = Vector2(
			randf_range(bounds.position.x + margin, bounds.end.x - margin),
			randf_range(bounds.position.y + margin, bounds.end.y - margin)
		)

		var valid = true
		var has_neighbor = existing.is_empty()  # First star doesn't need neighbor

		for existing_pos in existing:
			var dist = pos.distance_to(existing_pos)
			if dist < MIN_SYSTEM_DISTANCE:
				valid = false
				break
			if dist <= MAX_SYSTEM_DISTANCE:
				has_neighbor = true

		if valid and has_neighbor:
			return pos

	return Vector2.INF  # Failed to find position


## Select player starting positions with GLOBAL max-min dispersion (FUT-23 fairness): choose the set of
## player_count systems that maximises the MINIMUM pairwise distance — a balanced, symmetric spread where
## no start sits in a more contested/central spot than another. Replaces the greedy-sequential pick, which
## biased late-picked slots into the surrounded middle (slots 2/3 won far less than 0/1). Brute-forces all
## combinations when tractable; falls back to greedy for very large maps.
static func _select_player_starts(positions: Array[Vector2], player_count: int) -> Array[int]:
	if positions.size() < player_count:
		push_error("Not enough systems for players!")
		return []
	if player_count <= 1:
		# #62: the ternary built an UNTYPED Array, which cannot be returned as Array[int] — the call
		# failed at runtime and the caller got nothing. A one-player game therefore started with no
		# owned system at all, its only player was marked eliminated on the first resolution, and the
		# conquest check (which needs exactly ONE surviving player) could never fire again, so the
		# session resolved rounds forever. Only ever reachable with player_count == 1, which is why
		# it went unnoticed.
		var single: Array[int] = []
		if player_count == 1:
			single.append(0)
		return single
	var result: Array[int]
	if _n_choose_k(positions.size(), player_count) <= MAX_START_COMBINATIONS:
		result = _best_dispersed_set(positions, player_count)
	else:
		result = _greedy_starts(positions, player_count)
	# Randomise which player gets which of the (balanced) positions, so no slot index is systematically
	# advantaged by any residual quality difference between the chosen positions. Seeded RNG → reproducible.
	result.shuffle()
	return result


## C(n, k), short-circuited once it exceeds the brute-force cap (exact value then irrelevant).
static func _n_choose_k(n: int, k: int) -> int:
	if k < 0 or k > n:
		return 0
	k = min(k, n - k)
	var result: int = 1
	for i in range(k):
		result = result * (n - i) / (i + 1)
		if result > MAX_START_COMBINATIONS:
			return result
	return result


## The k position-indices maximising the minimum pairwise distance (max-min dispersion).
static func _best_dispersed_set(positions: Array[Vector2], k: int) -> Array[int]:
	var n: int = positions.size()
	var idx: Array[int] = []
	for i in range(k):
		idx.append(i)
	var best_set: Array[int] = idx.duplicate()
	var best_min: float = -1.0
	while true:
		var md: float = INF
		var pruned: bool = false
		for a in range(k):
			for b in range(a + 1, k):
				var d: float = positions[idx[a]].distance_to(positions[idx[b]])
				if d < md:
					md = d
					if md <= best_min:
						pruned = true
						break
			if pruned:
				break
		if not pruned and md > best_min:
			best_min = md
			best_set = idx.duplicate()
		var i: int = k - 1
		while i >= 0 and idx[i] == n - k + i:
			i -= 1
		if i < 0:
			break
		idx[i] += 1
		for j in range(i + 1, k):
			idx[j] = idx[j - 1] + 1
	return best_set


## Old greedy max-min pick — fallback for maps too large to brute-force.
static func _greedy_starts(positions: Array[Vector2], player_count: int) -> Array[int]:
	var selected: Array[int] = []
	var available = range(positions.size())
	var first_idx = available.pick_random()
	selected.append(first_idx)
	available.erase(first_idx)
	for _p in range(player_count - 1):
		var best_idx = -1
		var best_min_dist = 0.0
		for idx in available:
			var min_dist = INF
			for sel_idx in selected:
				min_dist = min(min_dist, positions[idx].distance_to(positions[sel_idx]))
			if min_dist > best_min_dist:
				best_min_dist = min_dist
				best_idx = idx
		if best_idx >= 0:
			selected.append(best_idx)
			available.erase(best_idx)
	return selected


## Generate a random star name. `used` collects names already given out this universe (system_name ->
## true) so callers can avoid duplicates (#52: bare prefixes only have 12 possible values, so without
## rejection sampling a ~20-system map collides quickly, e.g. two "Altair"). Falls back to a numbered
## name once the ~108-combination pool is exhausted (large maps) — still deterministic under the seeded RNG.
static func generate_star_name(used: Dictionary = {}) -> String:
	for _attempt in range(50):
		var prefix = STAR_PREFIXES.pick_random()
		var name = prefix + " " + STAR_SUFFIXES.pick_random() if randf() > 0.5 else prefix
		if not used.has(name):
			return name
	var n = 1
	while used.has("Star %d" % n):
		n += 1
	return "Star %d" % n


## Generate random production rate
static func generate_production_rate() -> int:
	return randi_range(1, 5)


## Generate random initial fighter count based on production rate
## Higher production = more defenders on average
static func generate_initial_fighters(production_rate: int) -> int:
	var min_fighters = production_rate * 2
	var max_fighters = production_rate * 5
	return randi_range(min_fighters, max_fighters)


## Generate starting fighters distributed by home world connectivity (compensation model).
## Players with fewer/weaker neutral neighbors get more fighters to offset their weaker position.
## Scoring considers both neighbor count and their production rates.
## Total pool is fixed (FIGHTERS_PER_PLAYER × player_count), distributed inversely to score.
const FIGHTERS_PER_PLAYER: int = 30
const MIN_START_FIGHTERS: int = 20
const MAX_START_FIGHTERS: int = 40
const SECOND_HOP_WEIGHT: float = 0.5

static func generate_player_start_fighters(positions: Array, player_starts: Array,
										   production_rates: Array = []) -> Array[int]:
	## Scoring considers direct neighbors (full weight) and second-hop neighbors (half weight).
	var player_count: int = player_starts.size()
	var total_pool: int = FIGHTERS_PER_PLAYER * player_count

	# Score each player's starting position by neighbor production, including 2-hop neighbors
	var position_scores: Array[float] = []
	for p_idx in range(player_count):
		var home_pos: Vector2 = positions[player_starts[p_idx]]
		var home_idx: int = player_starts[p_idx]
		var score: float = 0.0
		var direct_neighbors: Array[int] = []

		# 1-hop: direct neighbors (full weight)
		for i in range(positions.size()):
			if i in player_starts or i == home_idx:
				continue
			if home_pos.distance_to(positions[i]) <= MAX_SYSTEM_DISTANCE:
				var prod_rate: float = production_rates[i] if production_rates.size() > i else 3.0
				score += prod_rate
				direct_neighbors.append(i)

		# 2-hop: neighbors of neighbors (half weight), excluding direct neighbors and player starts
		var visited: Dictionary = {}
		for dn in direct_neighbors:
			visited[dn] = true
		visited[home_idx] = true
		for ps in player_starts:
			visited[ps] = true

		for dn in direct_neighbors:
			var dn_pos: Vector2 = positions[dn]
			for i in range(positions.size()):
				if visited.has(i):
					continue
				if dn_pos.distance_to(positions[i]) <= MAX_SYSTEM_DISTANCE:
					var prod_rate: float = production_rates[i] if production_rates.size() > i else 3.0
					score += prod_rate * SECOND_HOP_WEIGHT
					visited[i] = true

		position_scores.append(maxf(1.0, score))

	# Inverse proportional distribution: lower score → larger share
	var inverse_sum: float = 0.0
	for score in position_scores:
		inverse_sum += 1.0 / score

	var fighter_counts: Array[int] = []
	var assigned_total: int = 0
	for p_idx in range(player_count):
		var share: float = (1.0 / position_scores[p_idx]) / inverse_sum
		var fighters: int = clampi(roundi(share * total_pool), MIN_START_FIGHTERS, MAX_START_FIGHTERS)
		fighter_counts.append(fighters)
		assigned_total += fighters

	# Distribute remainder (or remove excess) to keep total_pool exact
	var remainder: int = total_pool - assigned_total
	while remainder != 0:
		if remainder > 0:
			var min_idx: int = 0
			for i in range(1, player_count):
				if fighter_counts[i] < fighter_counts[min_idx]:
					min_idx = i
			if fighter_counts[min_idx] < MAX_START_FIGHTERS:
				fighter_counts[min_idx] += 1
				remainder -= 1
			else:
				break
		else:
			var max_idx: int = 0
			for i in range(1, player_count):
				if fighter_counts[i] > fighter_counts[max_idx]:
					max_idx = i
			if fighter_counts[max_idx] > MIN_START_FIGHTERS:
				fighter_counts[max_idx] -= 1
				remainder += 1
			else:
				break

	return fighter_counts
