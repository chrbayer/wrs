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

# Grammar endpoint. BOTH stages are now GBNF-constrained (guaranteed well-formed JSON) — there is no
# unconstrained path left, so the grammar instance is MANDATORY, not optional/probed. GBNF and a <think>
# block conflict (an unconstrained think block vs a JSON-only grammar failed 8/8 in the eval log), and the
# enable_thinking=false request hint does NOT suppress it on a reasoning instance — so this instance MUST be
# genuinely reasoning-FREE. Whether that is the SAME process or a SECOND one is a deployment choice:
#   - launch :8001 reasoning-FREE → it serves both stages, GRAMMAR_ENDPOINT = :8001 (ONE instance). Default.
#   - launch :8001 WITH reasoning → grammar there breaks; run a separate /no_think instance (e.g. :8002)
#     and point GRAMMAR_ENDPOINT at it (TWO instances).
# Empty → grammar calls fall back to the primary ENDPOINT (_grammar_ep). If the grammar endpoint is down,
# calls error and the turn cleanly falls back to the heuristic AI — no silent unconstrained degradation.
# Override with WRS_LLM_GRAMMAR_ENDPOINT; defaults to ENDPOINT (so setting just WRS_LLM_ENDPOINT points both
# stages at the remote host — override this only for the separate-grammar-instance deployment).
static var GRAMMAR_ENDPOINT: String = OS.get_environment("WRS_LLM_GRAMMAR_ENDPOINT") if OS.get_environment("WRS_LLM_GRAMMAR_ENDPOINT") != "" else ENDPOINT
const GRAMMAR_MODEL: String = "qwen-moe"

# ── Chat-text offload (FUT-37, planned llama-3.3) ──────────────────────────────────────────────────
# The small qwen model runs the whole game (doctrine, orders, the speak-gate, recipient and message
# INTENT) but writes flat, repetitive chat prose. When CHAT_ENDPOINT is set, the ACTUAL chat TEXT is
# authored by a SEPARATE, grammar-FREE call to a larger prose model (e.g. llama-3.3-70B on :8003) from
# qwen's intent + persona + relationship + the recent thread; qwen still gates WHETHER and TO WHOM.
# EMPTY (default) = feature OFF → qwen writes the text itself (the small-model fallback, committed 3106a22),
# so every sim/deploy without a llama instance is unaffected. Opt in with WRS_LLM_CHAT_ENDPOINT, e.g.
#   WRS_LLM_CHAT_ENDPOINT=http://127.0.0.1:8003/v1/chat/completions
# A failed/timed-out authoring call is non-fatal: the turn keeps qwen's own text (graceful degrade).
static var CHAT_ENDPOINT: String = OS.get_environment("WRS_LLM_CHAT_ENDPOINT")
const CHAT_MODEL: String = "llama"        # llama.cpp ignores this; the loaded model answers
const CHAT_TEMPERATURE: float = 0.85      # prose wants more variety than the low-temp order stages
const CHAT_MAX_TOKENS: int = 200          # one or two sentences — bounds the extra latency

# Master switch for the DEDICATED chat-authoring call. true (default): whenever qwen sets speak=true, the
# chat TEXT is written by a separate grammar-FREE call at CHAT_TEMPERATURE (0.85) — on CHAT_ENDPOINT (:8003,
# big model) if configured, ELSE on the primary ENDPOINT (:8001, the small model itself). A dedicated call
# beats qwen's inline Stage-1 text even on the small model: the higher temp + no GBNF straitjacket lift the
# prose markedly, at ~1.8s (measured). false: no separate call — use qwen's inline Stage-1 message.text (the
# original small-model fallback), zero extra latency. Set false for a fast/repro sim that doesn't want chat prose.
const CHAT_AUTHORING: bool = true

# true only when the BIG prose model (:8003) is configured. Selects the authoring endpoint/model inside
# _author_chat_text; the dedicated call itself is governed by CHAT_AUTHORING above.
static func chat_authoring_enabled() -> bool:
	return not CHAT_ENDPOINT.strip_edges().is_empty()


## Apply LLM endpoint overrides from command-line args — shared by SP (main), MP (server_main) and the sim
## runner so all three configure the model the SAME way, via PARAMETERS not only env vars. Precedence:
## CLI flag > env var > built-in default. Recognizes (both "--flag=value" and "--flag value" forms):
##   --llm-endpoint          primary inference endpoint (both order stages)     e.g. http://HOST:8001/v1/chat/completions
##   --llm-grammar-endpoint  GBNF grammar endpoint (defaults to follow --llm-endpoint)
##   --llm-chat-endpoint     prose model that authors chat text (:8003); empty leaves the qwen self-author fallback
## Call ONCE at startup before any LlmAiController runs. `args` = OS.get_cmdline_args() + get_cmdline_user_args().
static func apply_cli_overrides(args: PackedStringArray) -> void:
	var grammar_cli := false
	var i := 0
	while i < args.size():
		var a := args[i]
		var inline := a.find("=") >= 0
		var val := a.substr(a.find("=") + 1) if inline else (str(args[i + 1]) if i + 1 < args.size() else "")
		var have_val := inline or i + 1 < args.size()
		var consumed_next := false
		# order matters: check the longer-prefixed flags are distinct ("--llm-grammar-"/"--llm-chat-" do not
		# begin with "--llm-endpoint"), so a plain begins_with is unambiguous.
		if a.begins_with("--llm-endpoint") and have_val:
			ENDPOINT = val; consumed_next = not inline
		elif a.begins_with("--llm-grammar-endpoint") and have_val:
			GRAMMAR_ENDPOINT = val; grammar_cli = true; consumed_next = not inline
		elif a.begins_with("--llm-chat-endpoint") and have_val:
			CHAT_ENDPOINT = val; consumed_next = not inline
		if consumed_next:
			i += 1
		i += 1
	# Grammar endpoint follows the (possibly overridden) primary unless explicitly set via CLI or env.
	if not grammar_cli and OS.get_environment("WRS_LLM_GRAMMAR_ENDPOINT") == "":
		GRAMMAR_ENDPOINT = ENDPOINT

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
