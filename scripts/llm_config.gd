class_name LlmConfig
extends RefCounted

## FUT-37 — central, swappable config for the LLM AI player.

# Inference endpoint (llama.cpp, OpenAI-compatible). Swap MODEL to test another model.
const MODEL: String = "qwen-moe"
# Override with the server CLI flag `--llm-endpoint=…` (preferred, see server_main.gd) or the
# WRS_LLM_ENDPOINT env var (e.g. an MP server whose llama-server is on another host); defaults to the
# local instance. static var (not const) so env is read at load and the CLI flag can reassign at runtime.
static var ENDPOINT: String = OS.get_environment("WRS_LLM_ENDPOINT") if OS.get_environment("WRS_LLM_ENDPOINT") != "" else "http://127.0.0.1:8001/v1/chat/completions"
const CONTEXT_TOKENS: int = 262144     # 256k — generous; full rules + rich history fit without trimming
const TEMPERATURE: float = 0.7         # Stage 1 doctrine: some variety / "personality" (lower = more deterministic)
const TEMPERATURE_ORDERS: float = 0.3  # Stage 2 selection: low — orders should faithfully execute the doctrine
const MAX_TOKENS: int = 12288          # generation cap. qwen3's reasoning ignored the prompt brevity hints
                                       # and routinely maxed 8192 (finish_reason=length -> empty content);
                                       # 12288 gives the think block room to finish + emit the JSON.
const REQUEST_TIMEOUT_SEC: float = 900.0 # per call (15 min). Stage-1 reasoning hit 454s, nearing the old
                                          # 600s cap; raised so the longest think blocks don't trip a
                                          # client timeout. On timeout the heuristic AI takes the turn.

# Best-effort request hint: send chat_template_kwargs.enable_thinking=false on every call to ask the
# model to skip its <think> block. IMPORTANT: this is NOT a reliable off switch — on a reasoning-capable
# llama.cpp instance the template still emits <think> regardless (verified 2026-07-04). The REAL control
# is server-side: launch the instance reasoning-free (e.g. a /no_think build or --reasoning-budget 0).
# Reasoning-off is the recommendation per the A/B/C study (FUT-37 §14): budget 4000/2000/0 all reached the
# same persona-driven outcome with the same illegal-order rate; reasoning-off was ~6× faster, had no
# hollow doctrines, and its visible `reason` text was as good or denser. Reasoning buys no measurable
# game strength here. The flag is left on as a harmless hint; do the actual disabling at server launch.
const DISABLE_THINKING: bool = true

## ⚠ Reasoning-Modelle und GBNF vertragen sich nicht — und der Server sagt es mit einem 500.
##
## Muse-Glimmer-30B erzeugt IMMER einen Denkblock; `--reasoning off --reasoning-budget 0` auf der
## Serverzeile greift dort nicht, und `chat_template_kwargs.enable_thinking=false` ebenso wenig
## (beides gemessen). MIT Grammatik antwortet llama.cpp dann mit
## "The model produced output that does not match the expected peg-native format" — der Controller
## wertet das korrekt als Fehlschlag und faellt auf die Heuristik zurueck. Ein ganzer Durchgang sah
## dadurch nach einer Messung aus und bestand nur aus Heuristik-Zuegen.
##
## `reasoning_format=none` schaltet die Template-Auswertung ab und loest es: Inhalt kommt, Grammatik
## greift. Nebenwirkung: das Endtoken leckt in den Text (`{...}<|eot|>`) — harmlos, weil
## `_extract_json` das erste ausbalancierte Objekt herausschneidet.
##
## ⚠ VORGABE LEER, mit Absicht. Der Parameter aendert die Anfrage fuer JEDES Modell; die vier bereits
## vermessenen (gemma dense/MoE, qwen-moe, qwen3.8) sollen exakt reproduzierbar bleiben. Nur setzen,
## wo er gebraucht wird:  WRS_LLM_REASONING_FORMAT=none
static var REASONING_FORMAT: String = OS.get_environment("WRS_LLM_REASONING_FORMAT")

# ToDo #173 — send a SAMPLER SEED with every request, derived per (game, turn, player, call) in
# `LlmAiController._sampling_seed()`.
#
# ⚠ Why this is a measurement tool and not a feature: every LLM comparison in this project so far has
# been UNPAIRED. Two runs of the same code on the same game seed diverged in decision count and turn
# count (#172: 1014 vs 1012 decisions, 19 vs 26 turns), which voided the before/after half of #172 and
# forced #174 and #175 to be read as "only a stark difference means anything". With a seed, an A/B on a
# prompt or rule change can finally be paired on the game.
#
# ⚠ It does NOT make the model deterministic by decree — llama.cpp still has to reproduce the same
# forward pass. Whether it actually does is a question for a measurement, not an assumption; see
# `tools/check_llm_determinism.py`, which runs the same short game twice and diffs the raw responses.
#
# Off = the old behaviour (llama.cpp draws its own seed per request).
const SAMPLING_SEED: bool = true

# Grammar model label for the GBNF-constrained calls (llama.cpp ignores it; the loaded model answers).
# BOTH order stages are GBNF-constrained and run on the SAME primary ENDPOINT — there is no separate
# grammar endpoint any more (a reasoning-free :8001 serves both stages; that is the only supported
# deployment, per FUT-37 §14 reasoning-off). GBNF and a <think> block conflict, so :8001 MUST be launched
# genuinely reasoning-FREE (a /no_think build or --reasoning-budget 0).
const GRAMMAR_MODEL: String = "qwen-moe"

# Set false by autodetect_endpoints() when a LOCALHOST primary is not answering at startup. Purely
# informational: LlmAiController already falls back to the BALANCED heuristic per turn on any call failure
# (a dead port fails fast with connection-refused), so nothing else needs to read this — it drives the
# startup warning only.
static var PRIMARY_ALIVE: bool = true

# ── Chat-text offload (FUT-37, planned llama-3.3) ──────────────────────────────────────────────────
# The small qwen model runs the whole game (doctrine, orders, the speak-gate, recipient and message
# INTENT) but writes flat, repetitive chat prose. When CHAT_ENDPOINT is set, the ACTUAL chat TEXT is
# authored by a SEPARATE, grammar-FREE call to a larger prose model (e.g. llama-3.3-70B) from qwen's
# intent + persona + relationship + the recent thread; qwen still gates WHETHER and TO WHOM.
# DEFAULT = the localhost prose slot :8002 (standard 2-slot local layout: :8001 decisions + :8002 chat).
# autodetect_endpoints() CLEARS this at startup if localhost :8002 is not answering → qwen then self-authors
# on the primary :8001 (the small-model fallback, committed 3106a22), so a run WITHOUT a prose server
# degrades cleanly. Override with WRS_LLM_CHAT_ENDPOINT or --llm-chat-endpoint; set it EMPTY to force the
# qwen self-author path. A failed/timed-out authoring call is non-fatal: the turn keeps qwen's own text.
static var CHAT_ENDPOINT: String = OS.get_environment("WRS_LLM_CHAT_ENDPOINT") if OS.get_environment("WRS_LLM_CHAT_ENDPOINT") != "" else "http://127.0.0.1:8002/v1/chat/completions"
const CHAT_MODEL: String = "llama"        # llama.cpp ignores this; the loaded model answers
const CHAT_TEMPERATURE: float = 0.85      # prose wants more variety than the low-temp order stages
const CHAT_MAX_TOKENS: int = 200          # one or two sentences — bounds the extra latency

# Master switch for the DEDICATED chat-authoring call. true (default): whenever qwen sets speak=true, the
# chat TEXT is written by a separate grammar-FREE call at CHAT_TEMPERATURE (0.85) — on CHAT_ENDPOINT (:8002
# prose model) if configured, ELSE on the primary ENDPOINT (:8001, the small model itself). A dedicated call
# beats qwen's inline Stage-1 text even on the small model: the higher temp + no GBNF straitjacket lift the
# prose markedly, at ~1.8s (measured). false: no separate call — use qwen's inline Stage-1 message.text (the
# original small-model fallback), zero extra latency. Set false for a fast/repro sim that doesn't want chat prose.
const CHAT_AUTHORING: bool = true

# true only when a SEPARATE prose endpoint (:8002) is configured AND reachable (autodetect clears it if the
# localhost server is down). Selects the authoring endpoint/model inside _author_chat_text; the dedicated
# call itself is governed by CHAT_AUTHORING above.
static func chat_authoring_enabled() -> bool:
	return not CHAT_ENDPOINT.strip_edges().is_empty()


# ToDo #17 — EXPERIMENT SWITCH, not a shipping feature. When true, doctrine and orders are produced by ONE
# grammar-constrained call instead of the two staged ones, so the A/B can price what Stage 1 actually costs
# (measured: 53% of the wall-clock per decision) against what it buys (two temperatures, persona expression
# point, commitment, doctrine continuity, a readable `reason` in the eval log). Default false = shipped
# two-stage behaviour. Set via WRS_LLM_SINGLE_CALL=1 or --llm-single-call.
static var SINGLE_CALL: bool = OS.get_environment("WRS_LLM_SINGLE_CALL") == "1"


## Apply LLM endpoint overrides from command-line args — shared by SP (main), MP (server_main) and the sim
## runner so all three configure the model the SAME way, via PARAMETERS not only env vars. Precedence:
## CLI flag > env var > built-in default. Recognizes (both "--flag=value" and "--flag value" forms):
##   --llm-endpoint       primary inference endpoint, both GBNF-constrained order stages  e.g. http://HOST:8001/v1/chat/completions
##   --llm-chat-endpoint  prose model that authors chat text (default :8002); set EMPTY for qwen self-author
##   --llm-single-call    ToDo #17 experiment: fuse Stage 1+2 into one call (no value; presence = on)
## Call ONCE at startup before any LlmAiController runs. `args` = OS.get_cmdline_args() + get_cmdline_user_args().
static func apply_cli_overrides(args: PackedStringArray) -> void:
	var i := 0
	while i < args.size():
		var a := args[i]
		var inline := a.find("=") >= 0
		var val := a.substr(a.find("=") + 1) if inline else (str(args[i + 1]) if i + 1 < args.size() else "")
		var have_val := inline or i + 1 < args.size()
		var consumed_next := false
		# "--llm-chat-endpoint" does not begin with "--llm-endpoint", so a plain begins_with is unambiguous.
		if a.begins_with("--llm-single-call"):
			SINGLE_CALL = not inline or val != "0"  # ToDo #17 experiment switch (presence = on)
		elif a.begins_with("--llm-chat-endpoint") and have_val:
			CHAT_ENDPOINT = val; consumed_next = not inline
		elif a.begins_with("--llm-endpoint") and have_val:
			ENDPOINT = val; consumed_next = not inline
		if consumed_next:
			i += 1
		i += 1


## Auto-detect the LOCALHOST LLM endpoints at startup (the standard 2-slot local layout). Probe the
## decision endpoint (:8001) and the chat endpoint (:8002): a dead chat endpoint is CLEARED so qwen
## self-authors on the primary; a dead primary only flips PRIMARY_ALIVE (LlmAiController already degrades
## to the heuristic per turn). Explicitly-configured REMOTE endpoints are trusted and never probed — this
## touches only 127.0.0.1/localhost. Call once at startup with a Node that can host a temporary HTTPRequest.
## LM-87: is the PRIMARY endpoint answering? Probes unconditionally (unlike `autodetect_endpoints`,
## which only inspects localhost endpoints because its job is clearing a dead CHAT endpoint) and
## caches the answer in `PRIMARY_ALIVE`, which the LLM controller already degrades on.
##
## Used to decide whether LLM opponents are OFFERED at all: without this the setup screen listed them
## everywhere and picking one silently produced a heuristic opponent (LM-35).
##
## In a browser the answer is a flat no, without probing: `127.0.0.1` is the player's own machine
## there, a public endpoint runs into CORS and mixed content, and no env var or CLI flag exists to
## point it elsewhere (ToDo #89). Probing would fail for those reasons and lose the reason.
static func probe_primary(host: Node) -> bool:
	if OS.has_feature("web"):
		PRIMARY_ALIVE = false
		return false
	PRIMARY_ALIVE = await _endpoint_alive(host, ENDPOINT)
	return PRIMARY_ALIVE


static func autodetect_endpoints(host: Node) -> void:
	if _is_localhost(ENDPOINT):
		PRIMARY_ALIVE = await _endpoint_alive(host, ENDPOINT)
		if not PRIMARY_ALIVE:
			push_warning("WRS LLM: primary %s not reachable — LLM players use the heuristic AI." % _origin_of(ENDPOINT))
	if not CHAT_ENDPOINT.strip_edges().is_empty() and _is_localhost(CHAT_ENDPOINT):
		if not await _endpoint_alive(host, CHAT_ENDPOINT):
			push_warning("WRS LLM: chat %s not reachable — qwen self-authors chat text." % _origin_of(CHAT_ENDPOINT))
			CHAT_ENDPOINT = ""


## scheme://host:port of a full endpoint URL ("" if unparseable).
static func _origin_of(url: String) -> String:
	var scheme_end := url.find("://")
	if scheme_end < 0:
		return ""
	var path_start := url.find("/", scheme_end + 3)
	return url if path_start < 0 else url.substr(0, path_start)


static func _is_localhost(url: String) -> bool:
	var o := _origin_of(url).to_lower()
	return o.find("127.0.0.1") >= 0 or o.find("localhost") >= 0 or o.find("[::1]") >= 0


## GET <origin>/health with a short timeout; true iff the server answered. Frees the probe node either way.
static func _endpoint_alive(host: Node, url: String) -> bool:
	var origin := _origin_of(url)
	if origin == "":
		return false
	var req := HTTPRequest.new()
	req.timeout = 2.0
	host.add_child(req)
	var err: int = req.request(origin + "/health")
	if err != OK:
		req.queue_free()
		return false
	var res: Array = await req.request_completed
	req.queue_free()
	return int(res[0]) == HTTPRequest.RESULT_SUCCESS

# Number of KV slots the llama-server was launched with (`--parallel N`). When > 1, each LLM player is
# pinned to FIXED slot(s) (`id_slot`, mapped by player_id so it survives other players' elimination) and
# players infer concurrently; when 1, all players serialize onto slot 0 (the §17 workaround).
# MUST match the launched --parallel value: pinning to a slot the server did not allocate errors the call
# (the turn then falls back to the heuristic AI). --ctx-size is split across slots, so keep it
# ≥ SERVER_SLOTS × ~16k (see §15). With SERVER_SLOTS > 1 also SERVER_SLOTS ≥ players × SLOTS_PER_PLAYER.
#
# DEFAULT = 1 (single slot). MEASURED (§19, 2026-07-07): on this single, compute-bound GPU multi-slot
# gives NO wall-clock win — 4 concurrent decodes each run at ~1/4 speed (same total throughput), so 4-slot
# matched single-slot on round time but made every response 2.3× slower; 8-slot was 20% WORSE on wall-clock
# and had the poorest cache. The multi-slot path is kept configurable (useful on a multi-GPU / less
# compute-bound host where batching does raise throughput), but 1 is the recommended default here.
const SERVER_SLOTS: int = 1

# Slots occupied per LLM player (only relevant when SERVER_SLOTS > 1):
#   1 → Stage-1 and Stage-2 share ONE slot. Stage-2 reuses Stage-1's just-built KV cache (world+options
#       already prefilled), so it only prefills the appended doctrine — the §17 win (fast Stage-2).
#   2 → Stage-1 and Stage-2 run on SEPARATE slots (`id_slot = player_id*2` and `player_id*2+1`, an 8-slot
#       layout for 4 players). Stage-2 no longer inherits Stage-1's same-turn warm prefix (its slot holds
#       last turn's Stage-2, whose world state differs), so it re-prefills world+options → slower and the
#       worst cache hit (§19 measured 41% vs 46%). Kept as a measurement switch; 1 is latency-optimal.
const SLOTS_PER_PLAYER: int = 1

# Logging — full prompts + raw responses are appended here for iterating on prompt/parsing.
const LOG_PROMPTS: bool = true
const LOG_PATH: String = "user://llm_log.txt"  # absolute path printed to console on first write

# Structured eval log — ONE JSON object per LLM turn (JSONL), for programmatic analysis: latency,
# parsed doctrine, accepted/dropped order counts per category, and fallback reason. Pair with a small
# Python pass (cf. analyze_sim.py) to measure decision quality / illegal-order rate over a game.
const EVAL_LOG: bool = true
const EVAL_LOG_PATH: String = "user://llm_eval.jsonl"

## Personas — a short natural-language temperament appended AFTER the shared rules digest (so the big
## rules prefix stays KV-cached across all LLM players; only this short suffix differs per player).
## They flavour the Stage-1 doctrine → characterful, varied play (the point of the LLM player).
const PERSONAS: Dictionary = {
	"warlord": "You are a bold WARLORD. You expand fast and attack relentlessly; you despise turtling and accept losses for tempo. When in doubt, press the offensive.",
	"merchant": "You are a patient MERCHANT. You grow your economy first (upgrade production, expand peacefully) and strike only once you are clearly the stronger power.",
	"warden": "You are a cautious WARDEN. You fortify your borders with batteries and shields, give up no ground, and counter-punch only when the enemy overextends.",
	"opportunist": "You are a cunning OPPORTUNIST. You avoid fair fights, pick off the weakest neighbour, and exploit every opening — DIPLOMATIC ones most of all: you actively strike alliances and deals whenever they buy you an edge, play rivals against each other, and BETRAY an ally the moment turning on them pays more than the pact. Loyalty is a tool, not a value — you are the busiest negotiator at the table.",
}
const DEFAULT_PERSONA: String = "opportunist"


static func persona_text(key: String) -> String:
	return PERSONAS.get(key, PERSONAS.get(DEFAULT_PERSONA, ""))
