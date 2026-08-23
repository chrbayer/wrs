#!/usr/bin/env bash
# Pre-commit sanity pass — "did I break anything?" in one command.
#
#   1. parse    every scripts/*.gd and tools/*.gd is parseable
#   2. sim      a short headless simulation actually plays games to a winner
#   2b. snap    a frozen order set on a fixed snapshot resolves to a golden outcome — the ENGINE
#              alone, since the moves are data and no AI runs (ToDo #182)
#   3. save     save/load restores the module set a game was played with (RS-18)
#   4. al69    persona-gated alliance betrayal decided correctly (AL-69 pure-function unit test)
#   5. alhaz   client-side alliance ingestion: JSON float/int hazard + the MP personalised shape
#   6. blip    allied sensors share BOTH blips of a contact, bright + dim trail (AL-49a)
#   7. raid    the raid combat report renders localized, drops zero components, names both forces
#   8. notice  the alliance notice period binds both sides; vision ends only for the terminator
#   8b. term   a pact ends at its own date, without notice, terminator or cooldown (FUT-49 Stufe 4)
#   9. stats   the statistics snapshot reads memory only — unknown stays unknown, intel shows its age
#  10. defer   a session restored with nobody connected defers its AI/LLM gathering (MP-47)
#  11. overlay modals stay on top and in-game overlays do not outlive the game (UI-40) — drives the
#              REAL scene headlessly, since layering is a property of the node tree
#  12. fow     the fog overlay is filled by row spans, pixel-identical to the per-pixel reference and
#              without its 5.3 s cost (PERF-01)
#  13. draw    every drawing call sizes its lines in DEVICE pixels, so nothing vanishes under the
#              canvas scaling or the map zoom (SC-25b)
#  14. situ   the map situation the AI could not derive: where it sits, where it has seen nothing,
#              who has growth room, who borders it how broadly, how old its picture is (FUT-49 §6)
#  15. score  the OBJECTIVE line states what a solo / shared / no win is worth (FUT-49 Stufe 2)
#  16. bloc   a bloc is one entity for BOTH the shared win and the revolt check (FUT-49 Stufe 3)
#  17. alli    an allied player gets no new alliance partners in its options (#45)
#  18. llmc   cancelling an in-flight LLM request is silent, a real failure still speaks (LM-86)
#  19. exit   quitting from a RUNNING game leaves nothing suspended — checked on the process OUTPUT,
#              since Godot reports leaks after the last line of GDScript (UI-42)
#  20. hotseat two humans + an AI play three rounds; the handover screen stays leavable (UI-43)
#  21. mp      MP integration: FUT-45 toggles, FUT-46 ordering, protocol, AI diplomacy, two humans
#
# Usage: ./run_checks.sh [step ...]  (parse sim snap state tele save al69 alhaz blip raid notice term stats
# defer overlay fow draw situ score bloc tbloc hdip cons nledger join bchat motion cool alli llmc exit
# hotseat mp)
# Exits non-zero if any step fails. Each step prints one PASS/FAIL line.
#
# NOT covered — these need a UI and stay playtests: hotseat snapshot/restore across the human
# handover, and the single-player transition screens.

set -uo pipefail
cd "$(dirname "$0")"

GODOT="${GODOT:-godot}"
STEPS=("$@")
if [ ${#STEPS[@]} -eq 0 ]; then
    STEPS=(parse sim snap state tele prior save al69 alhaz blip raid notice term stats defer overlay fow draw situ score bloc tbloc hdip cons nledger join bchat motion cool alli llmc exit hotseat mp)
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
FAILED=0

step_header() { printf '\n══ %s ══════════════════════════════════════\n' "$1"; }
verdict() {  # verdict <ok:0|1> <label> <detail>
    if [ "$1" -eq 0 ]; then printf '   PASS  %s — %s\n' "$2" "$3"
    else printf '   FAIL  %s — %s\n' "$2" "$3"; FAILED=1; fi
}

run_parse() {
    step_header "parse"
    local bad=0 count=0 f out
    for f in scripts/*.gd tools/*.gd; do
        [ -e "$f" ] || continue
        count=$((count + 1))
        out=$("$GODOT" --headless --check-only --script "$f" 2>&1 | grep -iE "^(SCRIPT )?ERROR|Parse Error" | head -3)
        if [ -n "$out" ]; then
            printf '   %s\n%s\n' "$f" "$out"
            bad=$((bad + 1))
        fi
    done
    verdict "$([ "$bad" -eq 0 ] && echo 0 || echo 1)" "parse" "$((count - bad))/$count scripts clean"
}

run_sim() {
    step_header "sim"
    local out games
    out=$("$GODOT" --headless scenes/simulation.tscn -- --sim --games=2 --players=3 \
        --tactics=BALANCED,RUSH,FORTRESS --map=small --seed=77 --max-turns=150 \
        --out="$WORK/sim" 2>&1)
    games=$(wc -l < "$WORK/sim/games.jsonl" 2>/dev/null || echo 0)
    if [ "$games" -ge 2 ]; then
        verdict 0 "sim" "$games games played to a result"
    else
        echo "$out" | tail -15
        verdict 1 "sim" "expected 2 finished games, got $games"
    fi
}

run_snap() {
    step_header "snap"
    local out rc
    # Schicht A: die Zuege kommen als DATEN aus der Fixture, nicht von der KI. Geprueft wird damit
    # ausschliesslich die ENGINE — Kampf, Produktion, Rebellion, Buendnisaufloesung, Sieg. Eine
    # Aenderung an der KI oder an einer Persona darf diesen Schritt NICHT bewegen; tut sie es, ist
    # der Zugsatz undicht. Umgekehrt ist jede Bewegung hier ein Engine-Befund.
    out=$("$GODOT" --headless scenes/simulation.tscn -- --sim --games=1 --seed=1000 \
        --replay-snapshot=tools/fixtures/snap_s1000_t20.json \
        --replay-orders=tools/fixtures/orders_s1000_t20.json \
        --expect=tools/fixtures/expect_s1000_t20.json 2>&1)
    rc=$?
    echo "$out" | grep -E "^\[replay\]" | sed 's/^/   /'
    if [ "$rc" -ne 0 ]; then
        verdict 1 "snap" "frozen HEURISTIC orders on a fixed snapshot missed the golden outcome"
        return
    fi
    # Zweiter Zugsatz auf DEMSELBEN Brett, aber aus dem LLM-Zweig (Persona warlord). Eingefroren ist
    # er genauso — es laeuft kein Modell. Der Gewinn ist Engine-Flaeche: das LLM greift andere Ziele
    # an als die Heuristik (201 statt 196 Jaeger), also trifft eine Kampfaenderung hier anders.
    out=$("$GODOT" --headless scenes/simulation.tscn -- --sim --games=1 --seed=1000 \
        --replay-snapshot=tools/fixtures/snap_s1000_t20.json \
        --replay-orders=tools/fixtures/orders_llm_s1000_t20.json \
        --expect=tools/fixtures/expect_llm_s1000_t20.json 2>&1)
    rc=$?
    echo "$out" | grep -E "^\[replay\]" | sed 's/^/   /'
    verdict "$rc" "snap" "two frozen order sets (heuristic + LLM origin) resolve to their golden outcomes"
}

run_state() {
    step_header "state"
    local out rc
    # ⚠ Bewacht einen STILLEN Totalausfall: nach einem JSON-Round-Trip sind Dictionary-Schluessel
    # Strings, und eine einzige ungesicherte Zuweisung liess `_build_state` `{}` zurueckgeben — die
    # KI stand in JEDEM geladenen Spielstand ohne eigene Systeme und ohne Gedaechtnis da.
    out=$("$GODOT" --headless --script res://tools/build_state_test.gd 2>&1 | grep -E "^\[state\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL" | sed 's/^/   /'
    verdict "$rc" "state" "_build_state survives an ai_state loaded from JSON"
}

run_telemetry() {
    step_header "tele"
    local out rc
    # FUT-49 Stufe 5: Sicht kommt aus dem TERM, nicht aus dem Bestehen des Pakts — und die Stufe ist
    # EINSEITIG. Die Richtung ist die Fehlerquelle: sie dreht sich lautlos um, und ein Pakt, der Sicht
    # falschherum gibt, sieht von aussen normal aus.
    out=$("$GODOT" --headless --script res://tools/telemetry_test.gd 2>&1 | grep -E "^\[telemetry\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL" | sed 's/^/   /'
    verdict "$rc" "tele" "vision follows the negotiated telemetry level, in the right direction"
}

run_size_prior() {
    step_header "prior"
    local out rc
    # ToDo #186: `_seen_systems_of` zaehlt nur Gesehenes, der Nenner der Groessenquote ist aber die
    # EXAKTE eigene Zahl — also hielt sich jeder fuer den Groesseren (527 geglaubt gegen 376 wahr).
    # Der Schaetzer gleicht das aus und darf dabei die Grundwahrheit in `all_systems` NICHT lesen.
    out=$("$GODOT" --headless --script res://tools/size_prior_test.gd 2>&1 | grep -E "^\[prior\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL" | sed 's/^/   /'
    verdict "$rc" "prior" "unseen rivals are estimated from the map, not read from ground truth"
}

run_save() {
    step_header "save"
    local out rc
    out=$("$GODOT" --headless --script res://tools/save_load_test.gd 2>&1 | grep -E "^\[save\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|MISMATCH" | sed 's/^/   /'
    verdict "$rc" "save" "module toggles survive save/load"
}

run_al69() {
    step_header "al69"
    local out rc
    out=$("$GODOT" --headless --script res://tools/al69_test.gd 2>&1 | grep -E "^\[al69\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "al69" "persona-gated betrayal (FORTRESS loyal, BALANCED/ECONOMY gated)"
}

run_alhaz() {
    step_header "alhaz"
    local out rc
    out=$("$GODOT" --headless --script res://tools/alliance_json_hazard_test.gd 2>&1 | grep -E "^\[alhaz\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT" | sed 's/^/   /'
    verdict "$rc" "alhaz" "ally lookup works for both alliance shapes after a JSON round-trip"
}

run_blip() {
    step_header "blip"
    local out rc
    out=$("$GODOT" --headless --script res://tools/ally_blip_test.gd 2>&1 | grep -E "^\[blip\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT" | sed 's/^/   /'
    verdict "$rc" "blip" "an ally-detected contact arrives with its direction trail"
}

run_raid() {
    step_header "raid"
    local out rc
    out=$("$GODOT" --headless --script res://tools/raid_report_test.gd 2>&1 | grep -E "^\[raid\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "raid" "DE+EN, no zero components, both forces named, wiped/stranded cases"
}

run_notice() {
    step_header "notice"
    local out rc
    out=$("$GODOT" --headless --script res://tools/alliance_notice_test.gd 2>&1 | grep -E "^\[notice\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "notice" "AL-23a binds through the notice period, AL-23b vision asymmetry"
}

run_term() {
    step_header "term"
    local out rc
    out=$("$GODOT" --headless --script res://tools/pact_term_test.gd 2>&1 | grep -E "^\[term\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "term" "a pact expires on its own date; the bloc shares one (AL-94)"
}

run_stats() {
    step_header "stats"
    local out rc
    out=$("$GODOT" --headless --script res://tools/stats_snapshot_test.gd 2>&1 | grep -E "^\[stats\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "stats" "no FoW leak, unscouted stays unknown, stale intel keeps its age"
}

run_hotseat() {
    step_header "hotseat"
    local out rc
    out=$("$GODOT" --headless --script res://tools/hotseat_flow_test.gd 2>&1 | grep -E "^\[hot\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL |played" | sed 's/^/   /'
    verdict "$rc" "hotseat" "handover screen stays leavable, rounds advance"
}

run_exit() {
    step_header "exit"
    local out_app out_raw started_app started_raw leak_app leak_raw
    # Two pairs: quitting with nothing waiting, and quitting with a wait LOOP genuinely parked — the
    # loops re-park themselves on resume, so the second pair is the one that exercises the guard.
    out_app=$("$GODOT" --headless --script res://tools/exit_clean_test.gd -- --case=parked_app 2>&1)
    # ToDo #94: the control is no longer "the raw exit must leak" — under 4.7.1 it does not, and a
    # control that depends on the engine still reporting a side effect is one release from silence.
    # These two assert the MECHANISM: the unparking step frees a parked waiter, and nothing else does.
    out_raw=$("$GODOT" --headless --script res://tools/exit_clean_test.gd -- --case=unpark 2>&1)
    local out_ctl
    out_ctl=$("$GODOT" --headless --script res://tools/exit_clean_test.gd -- --case=no-unpark 2>&1)
    started_app=$(echo "$out_app" | grep -c "a wait loop is parked")
    started_raw=$(echo "$out_raw" | grep -c "a wait loop is parked")
    leak_app=$(echo "$out_app" | grep -cE "leaked|RID allocations")
    leak_raw=0
    echo "$out_app" | grep "^\[exit\]" | sed 's/^/   /'
    local rc=0
    if [ "$started_app" -eq 0 ] || [ "$started_raw" -eq 0 ]; then
        echo "   no game ran with a parked waiter — the check would prove nothing" >&2; rc=1
    fi
    if [ "$leak_app" -ne 0 ]; then
        echo "   quitting through _quit_app() still leaked:" >&2
        echo "$out_app" | grep -E "leaked|RID allocations" | head -4 | sed 's/^/      /' >&2
        rc=1
    fi
    if ! echo "$out_raw" | grep -q "RESULT PASS"; then
        echo "   the unparking step did NOT free a parked waiter — UI-42 is not being enforced:" >&2
        echo "$out_raw" | grep "^\[exit\]" | tail -2 | sed 's/^/      /' >&2
        rc=1
    fi
    if ! echo "$out_ctl" | grep -q "RESULT PASS"; then
        echo "   CONTROL: the waiter came back without the unparking step, so the check above cannot" >&2
        echo "   tell the safeguard from a board where nothing would hang anyway:" >&2
        echo "$out_ctl" | grep "^\[exit\]" | tail -2 | sed 's/^/      /' >&2
        rc=1
    fi
    verdict "$rc" "exit" "quitting a running game leaves nothing suspended"
}

run_tbloc() {
    step_header "tbloc"
    local out rc
    out=$("$GODOT" --headless --script res://tools/total_bloc_dialog_test.gd 2>&1 | grep -E "^\[tbloc\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "tbloc" "the total-bloc notice appears once, is gated, and leaving is bloc-wide (#134)"
}

run_nledger() {
    step_header "nledger"
    local out rc
    out=$("$GODOT" --headless --script res://tools/negotiation_ledger_test.gd 2>&1 | grep -E "^\[nledger\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "nledger" "every negotiation ends with exactly one recorded outcome (#154)"
}

run_cons() {
    step_header "cons"
    local out rc
    out=$("$GODOT" --headless --script res://tools/alliance_consistency_test.gd 2>&1 | grep -E "^\[cons\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL |erreicht" | sed 's/^/   /'
    verdict "$rc" "cons" "entry and exit never contradict each other, and every exit reason is reachable"
}

run_hdip() {
    step_header "hdip"
    local out rc
    out=$("$GODOT" --headless --script res://tools/heuristic_diplomacy_test.gd 2>&1 | grep -E "^\[hdip\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "hdip" "the heuristic decides alliances from fronts, threats and hindrance (#137)"
}

run_bloc() {
    step_header "bloc"
    local out rc
    out=$("$GODOT" --headless --script res://tools/bloc_rules_test.gd 2>&1 | grep -E "^\[bloc\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "bloc" "shared win = combined share, no member floor; revolts see the bloc (FUT-49 Stufe 3)"
}

run_score() {
    step_header "score"
    local out rc
    out=$("$GODOT" --headless --script res://tools/scoring_objective_test.gd 2>&1 | grep -E "^\[score\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "score" "the objective states what each outcome is worth (FUT-49 Stufe 2)"
}

run_situ() {
    step_header "situ"
    local out rc
    out=$("$GODOT" --headless --script res://tools/situation_block_test.gd 2>&1 | grep -E "^\[situ\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "situ" "map situation: position, darkness, growth room, borders, intel age (FUT-49 §6)"
}

run_cool() {
    step_header "cool"
    local out rc
    out=$("$GODOT" --headless --script res://tools/alliance_cooldown_test.gd 2>&1 | grep -E "^\[cool\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "cool" "a cooldown is written, survives the turn, and shuts the option (#105)"
}

run_motion() {
    step_header "motion"
    local out rc
    out=$("$GODOT" --headless --script res://tools/bloc_motion_test.gd 2>&1 | grep -E "^\[motion\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "motion" "expulsion and the notice amendment are unanimous acts (FUT-49 3'f/3'g)"
}

run_bchat() {
    step_header "bchat"
    local out rc
    out=$("$GODOT" --headless --script res://tools/bloc_chat_test.gd 2>&1 | grep -E "^\[chat\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "bchat" "the bloc chat room is its own recipients snapshot (FUT-49 3'e)"
}

run_join() {
    step_header "join"
    local out rc
    out=$("$GODOT" --headless --script res://tools/bloc_join_test.gd 2>&1 | grep -E "^\[join\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "join" "an admission is atomic and leaves a clique (FUT-49 Stufe 3'a)"
}

run_alli() {
    step_header "alli"
    local out rc
    out=$("$GODOT" --headless --script res://tools/alliance_options_test.gd 2>&1 | grep -E "^\[alli\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "alli" "offers match the join rule; each member gets its own negotiation (#45, 3'a)"
}

run_llmc() {
    step_header "llmc"
    local out rc
    out=$("$GODOT" --headless --script res://tools/llm_cancel_test.gd 2>&1 | grep -E "^\[llmc\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL |reported" | sed 's/^/   /'
    verdict "$rc" "llmc" "cancel is silent, real failures still reported"
}

run_draw() {
    step_header "draw"
    local out rc
    out=$("$GODOT" --headless --script res://tools/draw_scale_test.gd 2>&1 | grep -E "^\[draw\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL |swept" | sed 's/^/   /'
    verdict "$rc" "draw" "line widths survive canvas scaling and map zoom"
}

run_fow() {
    step_header "fow"
    local out rc
    out=$("$GODOT" --headless --script res://tools/fow_texture_test.gd 2>&1 | grep -E "^\[fow\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL |ms" | sed 's/^/   /'
    verdict "$rc" "fow" "overlay matches the per-pixel picture and stays fast"
}

run_overlay() {
    step_header "overlay"
    local out rc
    out=$("$GODOT" --headless --script res://tools/overlay_layer_test.gd 2>&1 | grep -E "^\[overlay\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "overlay" "save dialog on top, no overlay outlives the game"
}

run_defer() {
    step_header "defer"
    local out rc
    out=$("$GODOT" --headless --script res://tools/deferred_gather_test.gd 2>&1 | grep -E "^\[defer\]")
    rc=${PIPESTATUS[0]}
    echo "$out" | grep -E "RESULT|FAIL " | sed 's/^/   /'
    verdict "$rc" "defer" "an unattended restored session waits for a human before gathering AI turns"
}

run_mp() {
    step_header "mp"
    local out rc
    out=$(./run_mp_test.sh 2>&1)
    rc=$?
    echo "$out" | grep -E "^\[(mp|multi|bjoin|hb|hat|psub|rev)\] RESULT" | sed 's/^/   /'
    verdict "$rc" "mp" "toggles, ordering, protocol, diplomacy, two clients, bloc join, heartbeat, host reclaim, post-submit, fog"
}

for step in "${STEPS[@]}"; do
    case "$step" in
        parse) run_parse ;;
        sim)   run_sim ;;
        snap)  run_snap ;;
        state) run_state ;;
        tele)  run_telemetry ;;
        prior) run_size_prior ;;
        save)  run_save ;;
        al69)  run_al69 ;;
        alhaz) run_alhaz ;;
        blip)  run_blip ;;
        raid)  run_raid ;;
        notice) run_notice ;;
        term)  run_term ;;
        stats) run_stats ;;
        defer) run_defer ;;
        overlay) run_overlay ;;
        fow)   run_fow ;;
        draw)  run_draw ;;
        situ)  run_situ ;;
        score) run_score ;;
        bloc)  run_bloc ;;
        hdip)  run_hdip ;;
        cons)  run_cons ;;
        nledger) run_nledger ;;
        tbloc) run_tbloc ;;
        alli)  run_alli ;;
        join)  run_join ;;
        bchat) run_bchat ;;
        motion) run_motion ;;
        cool)  run_cool ;;
        llmc)  run_llmc ;;
        exit)  run_exit ;;
        hotseat) run_hotseat ;;
        mp)    run_mp ;;
        *)     echo "unknown step: $step (parse|sim|save|al69|alhaz|blip|raid|notice|stats|defer|overlay|fow|draw|situ|score|bloc|hdip|cons|nledger|join|bchat|motion|cool|alli|llmc|exit|hotseat|mp)" >&2; FAILED=1 ;;
    esac
done

printf '\n'
if [ "$FAILED" -eq 0 ]; then echo "ALL CHECKS PASSED"; else echo "CHECKS FAILED — see above"; fi
exit "$FAILED"
