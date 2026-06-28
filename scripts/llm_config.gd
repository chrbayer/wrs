class_name LlmConfig
extends RefCounted

## FUT-37 — central, swappable config for the LLM AI player.

# Inference endpoint (llama.cpp, OpenAI-compatible). Swap MODEL to test another model.
const MODEL: String = "qwen-moe"
const ENDPOINT: String = "http://127.0.0.1:8001/v1/chat/completions"
const CONTEXT_TOKENS: int = 262144     # 256k — generous; full rules + rich history fit without trimming
const TEMPERATURE: float = 0.7         # Stage 1 doctrine: some variety / "personality" (lower = more deterministic)
const TEMPERATURE_ORDERS: float = 0.3  # Stage 2 selection: low — orders should faithfully execute the doctrine
const MAX_TOKENS: int = 8192           # generation cap — generous so long reasoning + JSON aren't truncated
const REQUEST_TIMEOUT_SEC: float = 600.0 # per call (10 min); generous for a slow local MoE / cold cache.
                                          # On timeout the heuristic AI takes the turn (fallback). 0 = no limit.

# Stage 2 GBNF grammar — hard-constrains the orders JSON (no reasoning text, all keys present).
# Stage 1 (doctrine) is left free so the model can reason. If the server build rejects `grammar`,
# the controller transparently retries the call unconstrained, so this never silently kills a turn.
# DISABLED: the reasoning model's chat template forces a <think> block, which conflicts with a
# JSON-only GBNF on the SAME instance (8/8 grammar_retry in the eval log). The unconstrained Stage 2
# returns clean JSON (parsed via _extract_json); GBNF here only wasted a request + doubled latency.
const USE_GRAMMAR_STAGE2: bool = false

# Optional SECOND inference instance WITHOUT reasoning, used purely to coerce Stage-2 output into valid
# GBNF-constrained JSON when the reasoning model's own text can't be parsed (its forced <think> block
# is why GBNF can't run on the primary instance). Empty = disabled → fall back to _extract_json then
# heuristic. Point it at a no-reasoning endpoint/model, e.g. a /no_think llama.cpp slot on another port.
const STRUCTURE_ENDPOINT: String = ""  # e.g. "http://127.0.0.1:8002/v1/chat/completions"
const STRUCTURE_MODEL: String = "qwen-moe"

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
	"opportunist": "You are a cunning OPPORTUNIST. You avoid fair fights, pick off the weakest neighbour, shift fronts to wherever the enemy is exposed, and exploit every opening.",
}
const DEFAULT_PERSONA: String = "opportunist"


static func persona_text(key: String) -> String:
	return PERSONAS.get(key, PERSONAS.get(DEFAULT_PERSONA, ""))
