#!/usr/bin/env bash

STATE_DIR="${XDG_RUNTIME_DIR:-/tmp}/waybar-pomodoro"
STATE_FILE="$STATE_DIR/state.json"

WORK_TIME=60
BREAK_TIME=10

mkdir -p "$STATE_DIR"

# --------------------------------------------------
# Estado inicial
# --------------------------------------------------

if [[ ! -f "$STATE_FILE" ]]; then
    jq -n \
        --arg phase "work" \
        --arg status "stopped" \
        --argjson remaining "$((WORK_TIME * 60))" \
        --argjson cycle 0 \
        '{
            phase: $phase,
            status: $status,
            remaining: $remaining,
            cycle: $cycle,
            last_update: 0
        }' > "$STATE_FILE"
fi

# --------------------------------------------------
# Leer estado
# --------------------------------------------------

get_state() {
    jq -r "$1" "$STATE_FILE"
}

save_state() {
    local phase="$1"
    local status="$2"
    local remaining="$3"
    local cycle="$4"
    local last_update="$5"

    jq -n \
        --arg phase "$phase" \
        --arg status "$status" \
        --argjson remaining "$remaining" \
        --argjson cycle "$cycle" \
        --argjson last_update "$last_update" \
        '{
            phase: $phase,
            status: $status,
            remaining: $remaining,
            cycle: $cycle,
            last_update: $last_update
        }' > "$STATE_FILE"
}

# --------------------------------------------------
# Cambiar de fase
# --------------------------------------------------

next_phase() {
    local phase
    local cycle

    phase=$(get_state '.phase')
    cycle=$(get_state '.cycle')

    if [[ "$phase" == "work" ]]; then
        phase="break"

        notify-send \
            -u normal \
            -i appointment-soon \
            "Pomodoro" \
            "¡Trabajo terminado! Hora de descansar ☕"

        remaining=$((BREAK_TIME * 60))
    else
        phase="work"
        cycle=$((cycle + 1))

        notify-send \
            -u normal \
            -i appointment-soon \
            "Pomodoro" \
            "¡Descanso terminado! A trabajar 🍅"

        remaining=$((WORK_TIME * 60))
    fi

    now=$(date +%s)

    save_state \
        "$phase" \
        "running" \
        "$remaining" \
        "$cycle" \
        "$now"
}

# --------------------------------------------------
# Actualizar contador
# --------------------------------------------------

update_timer() {
    local status
    local remaining
    local last_update
    local now
    local elapsed

    status=$(get_state '.status')
    remaining=$(get_state '.remaining')
    last_update=$(get_state '.last_update')

    [[ "$status" != "running" ]] && return

    now=$(date +%s)

    if [[ "$last_update" -eq 0 ]]; then
        save_state \
            "$(get_state '.phase')" \
            "running" \
            "$remaining" \
            "$(get_state '.cycle')" \
            "$now"

        return
    fi

    elapsed=$((now - last_update))

    if (( elapsed <= 0 )); then
        return
    fi

    remaining=$((remaining - elapsed))

    if (( remaining <= 0 )); then
        next_phase
        return
    fi

    save_state \
        "$(get_state '.phase')" \
        "running" \
        "$remaining" \
        "$(get_state '.cycle')" \
        "$now"
}

# --------------------------------------------------
# Toggle
# --------------------------------------------------

toggle() {
    update_timer

    local status
    local remaining
    local phase
    local cycle
    local now

    status=$(get_state '.status')
    remaining=$(get_state '.remaining')
    phase=$(get_state '.phase')
    cycle=$(get_state '.cycle')

    now=$(date +%s)

    if [[ "$status" == "running" ]]; then

        save_state \
            "$phase" \
            "paused" \
            "$remaining" \
            "$cycle" \
            "$now"

    else

        save_state \
            "$phase" \
            "running" \
            "$remaining" \
            "$cycle" \
            "$now"

    fi
}

# --------------------------------------------------
# Reset
# --------------------------------------------------

reset_timer() {

    save_state \
        "work" \
        "stopped" \
        "$((WORK_TIME * 60))" \
        "0" \
        "0"

    notify-send \
        -u low \
        -i appointment-soon \
        "Pomodoro" \
        "Temporizador reiniciado 🍅"
}

# --------------------------------------------------
# Saltar fase
# --------------------------------------------------

skip() {
    update_timer
    next_phase
}

# --------------------------------------------------
# Formatear tiempo
# --------------------------------------------------

format_time() {
    local seconds="$1"

    local minutes=$((seconds / 60))
    local secs=$((seconds % 60))

    printf "%02d:%02d" "$minutes" "$secs"
}

# --------------------------------------------------
# Output para Waybar
# --------------------------------------------------

output() {

    update_timer

    local phase
    local status
    local remaining
    local cycle

    phase=$(get_state '.phase')
    status=$(get_state '.status')
    remaining=$(get_state '.remaining')
    cycle=$(get_state '.cycle')

    local time
    time=$(format_time "$remaining")

    local icon
    local text
    local tooltip

    if [[ "$phase" == "work" ]]; then
        text="$time"
        tooltip="Pomodoro — Trabajo"
    else
        text="$time"
        tooltip="Pomodoro — Descanso"
    fi

    case "$status" in

        running)
            tooltip="$tooltip\n▶ Ejecutando"

            ;;

        paused)
            tooltip="$tooltip\n⏸ Pausado"

            ;;

        stopped)
            tooltip="$tooltip\n■ Detenido"

            ;;

    esac

    tooltip="$tooltip\n🔄 Ciclos completados: $cycle"
    tooltip="$tooltip\n\nClick: iniciar / pausar"
    tooltip="$tooltip\nClick derecho: reiniciar"
    tooltip="$tooltip\nClick central: saltar fase"

    jq -cn \
        --arg text "$text" \
        --arg tooltip "$tooltip" \
        --arg class "$phase-$status" \
        '{
            text: $text,
            tooltip: $tooltip,
            class: $class
        }'
}

# --------------------------------------------------
# Comandos
# --------------------------------------------------

case "${1:-output}" in

    toggle)
        toggle
        ;;

    reset)
        reset_timer
        ;;

    skip)
        skip
        ;;

    *)
        output
        ;;

esac
