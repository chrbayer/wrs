class_name ServerLlmStatus
extends RefCounted

## Whether THIS server can reach an inference endpoint (LM-87).
##
## A multiplayer client cannot answer that question for itself: its own machine says nothing about
## the host's, and the LLM turn runs entirely server-side (`game_session._gather_ai_orders`). The
## server therefore probes once at startup and publishes the result in every `lobby_state`, so the
## lobby can offer LLM slots only where they will actually be LLM slots — instead of falling back to
## the heuristic (LM-35) with nothing on screen saying so.
##
## The probe itself lives in `LlmConfig` (`probe_primary`), next to the endpoint it tests and the
## `PRIMARY_ALIVE` flag the controller already degrades on — a second probe beside it would drift.
##
## A plain static flag rather than a member: the lobby broadcast sits in `game_session`, the probe in
## `server_main`, and threading one bool through both for a value that is per-PROCESS would be worse.

## False until the probe says otherwise — the honest default when nothing has been checked.
static var available: bool = false


## Probe and store. Safe to call again (an operator starting the model server later can be picked up
## by calling this from a periodic hook without touching anything else).
static func refresh(host: Node) -> void:
	available = await LlmConfig.probe_primary(host)
	print("Server: LLM endpoint %s — %s" % [LlmConfig.ENDPOINT,
		"reachable, LLM slots offered" if available else "no answer, LLM slots hidden"])
