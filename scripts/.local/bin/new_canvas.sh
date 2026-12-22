#!/bin/sh

project_dir="$HOME/Projekte"

printf 'Name des neuen Projekts: ' >&2
IFS= read -r selected_project

if [ -z "$selected_project" ]; then
    printf 'Fehler: Kein Projektname angegeben.\n' >&2
    exit 1
fi

if [ -d "$project_dir/$selected_project" ]; then
    printf 'Fehler: Das Projekt existiert bereits.\n' >&2
    exit 1
fi

if ! mkdir -p "$project_dir/$selected_project"; then
    printf 'Fehler: Projekt konnte nicht erstellt werden.\n' >&2
    exit 1
fi

printf '%s\n' "$selected_project"
