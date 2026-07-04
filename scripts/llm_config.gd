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

# Turn the reasoning model's <think> block OFF for ALL calls (qwen3 has no graduated "less thinking" —
# only on/off). With it off, every step is a fast snap decision on the (already richly pre-computed)
# options instead of a ~100s deliberation. Sent as chat_template_kwargs.enable_thinking=false on every
# request, so it also lets the GBNF-constrained orders step share ONE instance (see GRAMMAR_ENDPOINT).
# DEFAULT true per the A/B/C reasoning-budget study (FUT-37 §14): budget 4000/2000/0 all reached the
# same persona-driven outcome with the same illegal-order rate; reasoning-off was ~6× faster, had no
# hollow doctrines, and its visible `reason` text was as good or denser. Reasoning buys no measurable
# game strength here, so it stays off. Set false only for readable <think> traces in demos.
const DISABLE_THINKING: bool = true

# Stage 2 (orders) routing. GBNF grammar and a <think> block conflict (an unconstrained think block vs a
# JSON-only grammar failed 8/8 in the eval log) — historically that forced the orders step onto a SECOND,
# reasoning-free instance. With DISABLE_THINKING=true every request now suppresses the think block, so a
# single reasoning-capable instance serves BOTH stages AND the grammar: point GRAMMAR_ENDPOINT at the
# same host:port as ENDPOINT. Routing is by reachability of GRAMMAR_ENDPOINT:
#   - reachable → run the orders step under the GBNF grammar → guaranteed JSON;
#   - empty or unreachable → run the orders step on the primary ENDPOINT WITHOUT grammar (JSON recovered
#     via _extract_json).
# The controller probes reachability at runtime and falls back automatically (see _orders_use_grammar).
# NOTE: if you re-enable thinking (DISABLE_THINKING=false), point this at a separate /no_think instance
# again — grammar on a thinking instance will break.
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
