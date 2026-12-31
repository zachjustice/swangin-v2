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
    check grove tests/smoke 'Grove smoke test.'
    check hardware tests/relic_review 'Model review passed'
    check outposts tests/relic_review 'Model review passed' -- --outpost
    check lookouts tests/relic_review 'Model review passed' -- --lookouts
    check standards tests/relic_review 'Model review passed' -- --standards
    check ridge tests/relic_review 'Model review passed' -- --ridge
    check kite tests/kite_review 'Red kite checked'
    check boughs tests/forest_review 'landings and overhead boughs passed'
    check decks tests/forest_collision 'Forest  '
    check cast tests/explorer_review 'Explorer passed'
    check poses tests/swing_poses 'Swing poses  0 failures' -- --no-save
    check animations tests/animation_viewer 'Animation viewer passed' -- --no-save --raw-render
    check motion tests/motion_poses 'Motion lab  ' -- --no-save
    check motion-pads tests/motion_input 'Motion lab  ' -- --no-save --drill=footwork
    check_at 90 motion-90 tests/motion_poses 'Motion lab  ' -- --no-save
    check feedback tests/impact_feedback 'Impact feedback passed' -- --no-save
    check controls tests/controller 'Controller  '
    check steering tests/steering 'Camera steering  '
    check air tests/air_control 'Air control  '
    check swing tests/swing 'Three Oaks swing'
    check quick-cast tests/quick_cast 'Quick Cast  0 failures'
    check forecast tests/forecast 'Trajectory  '
    check release tests/release_preview 'Release preview passed' -- --no-save --release-preview
    check flight tests/movement_review 'Movement review' -- --flight --no-save
    check brake tests/movement_review 'Movement review' -- --brake --no-save
    check impact tests/movement_review 'Movement review' -- --impact --no-save
    check climbing tests/climbing 'Climbing  '
    check underdeck tests/underdeck 'Underdeck  ' -- --no-save
    check spring tests/recovery 'Spring recovery  ' -- --no-save
    check grips tests/movement_review 'Movement review' -- --climb --no-save
    check view tests/view 'Three Oaks camera passed'
    check sightlines tests/sightlines 'Low approaches passed' -- --no-save
    check combat-pose tests/combat_pose 'Armed poses passed' -- --no-save
    check actions tests/combat_actions 'Live combat actions  ' -- --no-save
    check geometry tests/combat_geometry 'Combat geometry  ' -- --no-save
    check violet-geometry tests/combat_geometry 'Combat geometry  ' -- --no-save --violet
    check crossing tests/combat_crossing 'Armed crossings  0 failures' -- --no-save
    check reversal tests/combat_crossing 'Armed crossings  0 failures' -- --no-save --violet --reversal
    check transfer tests/combat_crossing 'Armed transfer  0 failures' -- --no-save --transfer
    check recast-fire tests/combat_crossing 'Armed transfer  0 failures' -- --no-save --transfer --immediate
    check encounters tests/combat_encounters 'Armed encounters  0 failures' -- --no-save
    check weapons tests/combat 'Armed Arena  ' -- --no-save
    check combat-effects tests/combat_effects 'Combat effects passed' -- --no-save
    check arena tests/gameplay 'Canopy Adventure  '
    check canyon tests/canyon 'High Canyon  ' -- --canyon --no-save
    check_at 30 play-log tests/play_log 'Play log passed' -- --sunreach --bare --no-save --debug-log --debug-build=test
    check sunreach tests/sunreach 'Sunreach 0 failures' -- --sunreach --bare --no-save
    check violet tests/violet 'Violet Reach  ' -- --violet --no-save
    check violet-bout tests/bout 'RESULT Regular' -- --regular --arena=violet --seed=16 --no-save
    check shared tests/classic_gameplay 'Gameplay passed'
    check recovery tests/replay 'Recorder collected'
    check match tests/replay 'Recorder collected' -- --demo
    check rally tests/rally 'Rally  0 differences' -- --no-save
    check_at 90 rally-90 tests/rally 'Rally  0 differences' -- --no-save --pause-climb
    check traverse tests/traversal 'Traversal crossing' -- --no-save crossing --hidden
    check homebound tests/traversal 'Traversal crossing live true' -- --no-save crossing --live --early-return
    check skim tests/traversal 'Traversal skim live true' -- --no-save skim --live
    check poses-slack tests/swing_poses 'Slack stance passed' -- --no-save crossing --late-return
    check slack-jump tests/slack_takeoff 'Slack takeoff passed' -- --no-save crossing --late-return --hidden
    check slack-recast tests/slack_takeoff 'Slack takeoff passed' -- --no-save crossing --late-return --hidden --recast
    check slack-dash tests/slack_takeoff 'Slack takeoff passed' -- --no-save crossing --late-return --hidden --dash
    check slack-released tests/slack_takeoff 'Slack takeoff passed' -- --no-save crossing --late-return --hidden --after-release
    check counter tests/traversal 'Traversal attack' -- --no-save attack --live
    check trunk tests/trunk 'Traversal attack' -- --no-save
    check trunk-turn tests/trunk 'Traversal attack' -- --no-save --nudge
    check bout tests/bout 'RESULT Regular' -- --regular --seed=16
    check counterdash tests/bout 'Counterdash brake verified' -- --novice --target=10 --seed=16 --check-brake --no-save
    check_at 30 counterdash-30 tests/bout 'Counterdash brake verified' -- --novice --target=5 --seed=16 --check-brake --no-save
    check sound tools/soundtrack_check 'Arena audio check passed'
    check score tools/soundtrack_check 'Arena audio check passed' -- --bout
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
