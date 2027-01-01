#!/bin/bash
# Test ytdl without the internet: yt-dlp is replaced by a function that
# creates small silent files and prints the error messages YouTube would give.
# Test another version: YTDL=/path/to/ytdl bash ytdl_test.sh

here=$(cd "$(dirname "$0")" && pwd)
YTDL=${YTDL:-$here/../scripts/.local/bin/ytdl}
WORK=$(mktemp -d) || exit 1        # small, stays in /tmp until the next boot
failed=0

PRIVATE='ERROR: [youtube] abc: Private video. If the owner of this video has granted you access, please sign in.'
DELETED='ERROR: [youtube] abc: Video unavailable. This video has been removed by the uploader'
BOT='ERROR: [youtube] abc: Sign in to confirm you’re not a bot. Use --cookies-from-browser'
LIMIT="ERROR: [youtube] abc: Video unavailable. This content isn't available, try again later."

# --- replacements for the real programs ---

ffmpeg -v error -f lavfi -i anullsrc -t 1 -c:a libopus "$WORK/silence.opus" </dev/null || exit 1

# What it does is set by $tracks (numbers), $video and $errors (one per line)
yt-dlp() (
    printf '%s\n' "$@" >"$HOME/args"
    while [ "$#" -gt 0 ]; do
        [ "$1" = -P ] && stage=$2
        [ "$1" = after_move:filepath ] && finished=$2
        shift
    done
    for n in $tracks; do
        song="$stage/My List/0${n}_Song $n"
        mkdir -p "$song"
        cp "$WORK/silence.opus" "$song.opus"
        printf '{"id":"id%s","title":"Song %s","playlist_id":"P","playlist_title":"My List","playlist_index":%s,"n_entries":3}\n' \
            "$n" "$n" "$n" >"$song/chapters.info.json"
        printf '%s\n' "$song.opus" >>"$finished"
    done
    [ -n "$video" ] && : >"$stage/$video"
    [ -n "$abort" ] && kill -INT "$ytdl_pid"      # like Ctrl-C
    [ -z "$errors" ] && exit 0
    printf '%s\n' "$errors" >&2
    exit 1
)
notify-send() { :; }
systemctl() { :; }

# --- helpers ---

# start NAME ARGS...: run ytdl in an empty home folder
start() {
    name=$1
    shift
    home="$WORK/$name"
    mkdir -p "$home"
    ( unset DISPLAY WAYLAND_DISPLAY    # no rofi
      HOME=$home ytdl_pid=$BASHPID
      set -- "$@"
      . "$YTDL" ) >"$home/output" 2>&1
    status=$?
}

# check TEXT COMMAND...: the command has to succeed
check() {
    text=$1
    shift
    if "$@"; then
        printf 'ok      %s: %s\n' "$name" "$text"
    else
        printf 'FAILED  %s: %s\n' "$name" "$text"
        sed 's/^/        | /' "$home/output"
        failed=1
    fi
}

succeeded() { [ "$status" -eq 0 ]; }
gave_error() { [ "$status" -ne 0 ]; }
music() { [ "$(cd "$home/Musik" && find . -name '*.opus' -not -path './.ytdl.*' | sort | tr '\n' ' ')" = "$1" ]; }
no_leftovers() { [ -z "$(find "$home" -name '.ytdl.*')" ]; }
kept() { [ -n "$(find "$home/Musik" -path '*/.ytdl.*' -name '*.opus')" ]; }
says() { grep -q -- "$1" "$home/output"; }
passes() { grep -qx -- "$1" "$home/args"; }
track_number() {
    python3 -I -c 'import sys; from mutagen.oggopus import OggOpus
sys.exit(OggOpus(sys.argv[1])["tracknumber"] != [sys.argv[2]])' "$home/Musik/$1" "$2"
}

# --- tests ---

tracks='1 2 3' errors='' video='' abort=''
start playlist -m URL
check 'succeeds' succeeded
check 'files are renamed and moved' music './my_list/01_song_1.opus ./my_list/02_song_2.opus ./my_list/03_song_3.opus '
check 'no temporary folder left' no_leftovers
check 'track number is written' track_number my_list/03_song_3.opus 3
check 'waits between downloads' passes --sleep-interval

tracks='1 3' errors=$PRIVATE
start private_video -m URL
check 'succeeds' succeeded
check 'the other songs are finished' music './my_list/01_song_1.opus ./my_list/03_song_3.opus '
check 'says how many are missing' says '1 private or deleted'
check 'no temporary folder left' no_leftovers

tracks='1' errors="$PRIVATE
$DELETED"
start two_missing -m URL
check 'succeeds' succeeded
check 'says how many are missing' says '2 private or deleted'

tracks='' errors=$PRIVATE
start only_private -m URL
check 'fails, nothing was downloaded' gave_error
check 'no temporary folder left' no_leftovers

tracks='1' errors="$PRIVATE
$BOT"
start bot_block -m URL
check 'fails' gave_error
check 'finished songs are kept' kept

tracks='1' errors=$LIMIT
start rate_limit -m URL
check 'fails, although it says "unavailable"' gave_error
check 'finished songs are kept' kept

tracks='' video='My Film.mkv' errors=''
start video -v URL
check 'succeeds' succeeded
check 'goes to Videos' test -e "$home/Videos/my_film.mkv"

tracks='1 2' video='' abort=1
start abort -m URL
check 'fails' gave_error
check 'finished songs are kept' kept
check 'says how many' says '2 finished file'

tracks=''
start abort_first -m URL
check 'fails' gave_error
check 'no temporary folder left' no_leftovers
abort=''

start no_url -m
check 'fails and shows the usage' says '^Usage:'

exit "$failed"
