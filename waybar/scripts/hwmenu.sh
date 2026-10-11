#!/usr/bin/env bash
#
# Resumen de hardware para el popup de waybar (custom/sysinfo).

battery_path=/sys/class/power_supply/BAT0
pkg_temp=/sys/class/thermal/thermal_zone15/temp

cpu_usage() {
    awk 'function snap(   line, f, i, t, it) {
             while ((getline line < "/proc/stat") > 0) {
                 if (line ~ /^cpu /) {
                     split(line, f, " ")
                     t = 0
                     for (i = 2; i <= 9; i++) t += f[i]
                     it = f[5] + f[6]
                     break
                 }
             }
             close("/proc/stat")
             return t " " it
         }
         BEGIN {
             split(snap(), a, " ")
             system("sleep 0.3")
             split(snap(), b, " ")
             d = b[1] - a[1]
             i = b[2] - a[2]
             if (d > 0) printf "%d%%", (1 - i / d) * 100
         }'
}

mem_usage() {
    free -b | awk '/^Mem:/ {
        printf "%.1fG de %.1fG (%d%%)", ($2 - $7) / 1073741824, $2 / 1073741824, ($2 - $7) * 100 / $2
    }'
}

battery_info() {
    if [[ -r $battery_path/capacity ]]; then
        local st
        case $(< "$battery_path/status") in
            Charging)    st=cargando ;;
            Discharging) st=descargando ;;
            Full)        st=cargada ;;
            *)           st=$(< "$battery_path/status") ;;
        esac
        printf "%d%% (%s)" "$(< "$battery_path/capacity")" "$st"
    else
        printf "N/A"
    fi
}

temp_info() {
    local t
    t=$(sensors 2>/dev/null | grep -m1 'Package id 0' | awk -F' ' '{print $4}')
    t="${t#+}"
    t="${t%°C}"
    if [[ -z $t && -r $pkg_temp ]]; then
        t=$(awk '{printf "%.0f", $1 / 1000}' "$pkg_temp")
    fi
    [[ -n $t ]] && t=$(printf '%.0f' "$t")
    printf "%s°C" "${t:-N/A}"
}

disk_info() {
    df -Ph / | awk 'NR == 2 { printf "%s de %s (%s)", $3, $2, $5 }'
}

summary() {
    printf 'CPU:        %s\n' "$(cpu_usage)"
    printf 'Memoria:    %s\n' "$(mem_usage)"
    printf 'Batería:    %s\n' "$(battery_info)"
    printf 'Temp:       %s\n' "$(temp_info)"
    printf 'Disco /:    %s\n' "$(disk_info)"
}

# --------------------------------------------------
# Popup anclado bajo la barra
# --------------------------------------------------

popup() {
    local style="$HOME/.config/waybar/wofi-hwmenu.css"

    # Tamaño fijo: los offsets de wofi son relativos al centro de la pantalla,
    # así que la altura debe ser conocida para caer justo debajo de la barra.
    local pw=360 ph=130 gap=8

    local lw lh bar
    read -r lw lh bar < <(
        hyprctl monitors -j | jq -r '
            (map(select(.focused))[0] // .[0]) |
            "\(.width / .scale | floor) \(.height / .scale | floor) \(.reserved[1])"
    '
    ) || return 1

    # esquina superior izquierda deseada: pegado a la barra, al borde derecho
    local want_x=$(( lw - gap - pw ))
    local want_y=$(( bar + 4 ))

    # wofi posiciona centrado; los offsets corrigen desde el centro
    local off_x=$(( want_x - (lw - pw) / 2 ))
    local off_y=$(( want_y - (lh - ph) / 2 ))

    summary | wofi \
        --dmenu \
        --no-custom-entry \
        --no-actions \
        --hide-search \
        --hide-scroll \
        --gtk-dark \
        --style "$style" \
        --width "$pw" \
        --height "$ph" \
        --lines 5 \
        --xoffset "$off_x" \
        --yoffset "$off_y" \
        > /dev/null
}

case "${1:-summary}" in
    popup)   popup ;;
    summary) summary ;;
esac
