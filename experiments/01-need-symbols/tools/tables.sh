#!/bin/bash
# Prints the tables and locale anchors that are in each app. Usage: tools/tables.sh <folder with the apps>
for app in "$1"/App*; do
    case "$app" in *.dSYM|*.swiftmodule|*.build) continue ;; esac
    [ -f "$app" ] && [ -x "$app" ] || continue
    tables=$(strings -a "$app" | grep -o 'ICU4S-TABLE:[a-z_]*' | sort -u | sed 's/ICU4S-TABLE:dates_names_//; s/ICU4S-TABLE://' | tr '\n' ' ')
    anchors=$(nm "$app" 2>/dev/null | grep -o '_icu4s_locale_[a-z]*$' | sed 's/_icu4s_locale_//' | sort -u | tr '\n' ' ')
    printf "%-18s tables: %-36s locales: %-10s file: %s\n" "$(basename "$app")" "${tables:-(none)}" "${anchors:-(none)}" "$(stat -f%z "$app")"
done
