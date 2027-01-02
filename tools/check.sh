#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
engine=${GODOT:-godot}
export HOME="$PWD/build/home"
results=build/checks/results.tsv
selected="$*"
count=0

check() {
    check_at 60 "$@"
}

check_at() {
    fps=$1
    id=$2
    script=$3
    complete=$4
    shift 4
    if [ "$listing" = yes ]; then
        echo "$id"
        return
    fi
    if [ -n "$selected" ]; then
        case " $selected " in
            *" $id "*) ;;
            *) return 0 ;;
        esac
    fi

    log="build/checks/$id.log"
    if ! "$engine" --headless --path game --fixed-fps "$fps" --quit-after 16000 \
            --log-file "$PWD/build/checks/$id-engine.log" --script "../$script.gd" "$@" > "$log" 2>&1 ||
            grep -Eq 'ERROR:|SCRIPT ERROR|Warning treated as error' "$log" ||
            ! grep -Fq "$complete" "$log"; then
        printf '%s\t%s\tfail\t%s\n' "$id" "$fps" "$log" >> "$results"
        printf 'Failed in %s. See %s\n' "$id" "$log" >&2
        grep -m 1 -A 6 -E 'ERROR:|SCRIPT ERROR|Warning treated as error' "$log" >&2 || tail -12 "$log" >&2
        exit 1
    fi
    printf '%s\t%s\tpass\t%s\n' "$id" "$fps" "$log" >> "$results"
    count=$((count+1))
}

suite() {
    check hardware tests/relic_review 'Model review passed'
    check outposts tests/relic_review 'Model review passed' -- --outpost
    check lookouts tests/relic_review 'Model review passed' -- --lookouts
    check standards tests/relic_review 'Model review passed' -- --standards
    check ridge tests/relic_review 'Model review passed' -- --ridge
    check kite tests/kite_review 'Red kite checked'
    check boughs tests/forest_review 'landings and overhead boughs passed'
    check decks tests/forest_collision 'Forest  '
    check cast tests/explorer_review 'Explorer passed'
    check animations tests/animation_viewer 'Animation viewer passed' -- --no-save --raw-render
    check motion tests/motion_poses 'Motion lab  ' -- --no-save
    check motion-pads tests/motion_input 'Motion lab  ' -- --no-save --drill=footwork
    check_at 90 motion-90 tests/motion_poses 'Motion lab  ' -- --no-save
    check feedback tests/impact_feedback 'Impact feedback passed' -- --no-save
    check controls tests/controller 'Controller  '
    check steering tests/steering 'Camera steering  '
    check air tests/air_control 'Air control  '
    check forecast tests/forecast 'Trajectory  '
    check flight tests/movement_review 'Movement review' -- --flight --no-save
    check brake tests/movement_review 'Movement review' -- --brake --no-save
    check combat-pose tests/combat_pose 'Armed poses passed' -- --no-save
    check actions tests/combat_actions 'Live combat actions  ' -- --no-save
    check geometry tests/combat_geometry 'Combat geometry  ' -- --no-save
    check encounters tests/combat_encounters 'Armed encounters  0 failures' -- --no-save
    check weapons tests/combat 'Armed Arena  ' -- --no-save
    check combat-effects tests/combat_effects 'Combat effects passed' -- --no-save
    check arena tests/gameplay 'Canopy Adventure  '
    check trial tests/time_trial 'Time Trial  ' -- --no-save --bare
    check canyon tests/canyon 'High Canyon  ' -- --canyon --no-save
    check_at 30 play-log tests/play_log 'Play log passed' -- --sunreach --bare --no-save --debug-log --debug-build=test
    check sunreach tests/sunreach 'Sunreach 0 failures' -- --sunreach --bare --no-save
    check sound tools/soundtrack_check 'Arena audio check passed'
}

listing=yes
if [ "$#" -eq 1 ] && [ "$1" = --list ]; then
    suite
    exit 0
fi
names=$(suite)
for name do
    for id in $names; do
        [ "$name" = "$id" ] && continue 2
    done
    printf 'Unknown check "%s". Run tools/check.sh --list.\n' "$name" >&2
    exit 2
done

listing=no
mkdir -p "$HOME" build/checks
printf 'check\tfps\tstatus\tlog\n' > "$results"
suite
if [ -z "$selected" ]; then
    printf 'All arena checks passed. %d results in %s\n' "$count" "$results"
else
    printf 'Selected checks passed (%d). See %s\n' "$count" "$results"
fi
