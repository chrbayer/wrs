class_name LlmConfig
extends RefCounted

## FUT-37 — central, swappable config for the LLM AI player.

# Inference endpoint (llama.cpp, OpenAI-compatible). Swap MODEL to test another model.
const MODEL: String = "qwen-moe"
const ENDPOINT: String = "http://127.0.0.1:8001/v1/chat/completions"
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

# Stage 2 (orders) routing. GBNF grammar and a <think> block conflict (an unconstrained think block vs a
# JSON-only grammar failed 8/8 in the eval log), and the enable_thinking=false request hint does NOT
# suppress it on a reasoning instance — so the grammar step needs a genuinely reasoning-FREE instance.
# Whether that is a SECOND process or the SAME one is purely a deployment choice you make at server launch:
#   - launch :8001 reasoning-FREE → it already serves both stages, so GRAMMAR_ENDPOINT = :8001 (ONE
#     instance total). This is the default and matches the reasoning-off recommendation.
#   - launch :8001 WITH reasoning → grammar there breaks; run a separate /no_think instance (e.g. :8002)
#     and point GRAMMAR_ENDPOINT at it (TWO instances).
# Routing is by reachability of GRAMMAR_ENDPOINT (probed once via _orders_use_grammar):
#   - reachable → run the orders step under the GBNF grammar → guaranteed JSON;
#   - empty or unreachable → run the orders step on the primary ENDPOINT WITHOUT grammar (JSON recovered
#     via _extract_json).
const GRAMMAR_ENDPOINT: String = "http://127.0.0.1:8001/v1/chat/completions"  # same instance as ENDPOINT; "" = no grammar
const GRAMMAR_MODEL: String = "qwen-moe"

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
