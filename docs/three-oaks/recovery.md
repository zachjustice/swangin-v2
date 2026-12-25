# Returning to a low bough

After a rope impact, jump and steer back. When the capsule starts under a lip, it checks about half a metre ahead at running speed. A glancing return to the wood redirects the rise along the surface. The turn adds neither speed nor lift. Coasting, head-on impacts and steering in open air keep their usual response.

A climber hanging under a rounded rim can lean out 16 cm before pulling up. The capsule must clear each sweep. Rails and roofs still block the climb.

## Repeat the comparison

Run `make import`, then the command below with and without `--live` (three active bots, player spawn protection off). For the baseline, use game revision `b76b6bc` with the same [climbing](../../tests/climbing.gd) and [recovery](../../tests/recovery.gd) scripts.

```sh
godot --headless --path game --fixed-fps 60 --script ../tests/recovery.gd -- --no-save --sweep
```

Seed 17, camera facing west, air jump spent. Hold the cast and press Space six ticks after contact. Hold W from before impact or start it 0–75 ticks after jumping. Release W and Space on touchdown. For lower starts at +45 or later, release both after 42 ticks of W, even on blocked climbs.

Each row covers 77 attempts with rivals parked. A landing requires 30 more ticks of footing. An exit passes the far edge above the bough. A descent unresolved after 180 ticks counts as a fall.

| Start | Direct landing | Catch and mantle before | Catch and mantle after | Other outcomes after |
| --- | --- | --- | --- | --- |
| Bough | 47–66 | 67–75 | 67–75 | 41 exits, 7 falls |
| 1.5 m lower | 33–44 | 45–65 | 45–74 | 26 exits, 9 falls |
| Yellow porch | 23–64 | 65–75 | 65–75 | 24 still hanging |

At the lower start, W at +70 used to leave the player hanging. Now they stand by tick 125. At +75 the edge is still out of reach. With rivals active, five upper-bough arrivals (+67–71) lost footing in both versions. The other outcomes matched.

## Steering checks

- On the lower approach, W at +0 through +6 caused 25 extra contact ticks in seven attempts. All seven now pass cleanly. Horizontal reversal still occurs 8–13 ticks after the jump.
- At 12, 18 and 25 m/s, vary the heading by 0°, ±5°, ±10° and ±20° and start W at +1 or +3. All 42 pass over the branch in both versions. Additional impacts fell from 10/42 to 0/42. Turning at +1 takes 4–6 ticks after input, up from 4–5.
- At 10 m/s, start W at +0 through +7, release it after 6, 9, 11–15, 18, 21 or 24 ticks or keep it held. All 48 stable landings in 88 attempts held up. Six more now land. The +1 through +3 inputs held for 11–15 ticks improve from 13/15 to 14/15, including with live rivals.

Playtest short taps near the rim. Three former hangs became falls (+0 for 12 ticks, +4 for 9, +5 for 6). Two former exits became stable landings (+1 for 24 ticks, +2 for 21).

In extra trials starting W at +1 and releasing after 27 or 30 ticks, the player crosses below the exit threshold (y = −4.29 and −4.15 m, formerly −3.17 and −3.09). Holding W through the arc still clears it. Without another action, both releases were still falling after 360 ticks on both builds. A jump 15 ticks after impact with W at +5 landed in isolation in both versions but slipped once in a longer sequence. Check that late jump under real play.

The shorter `make check` replay also covers partial and full stick, a held trigger and A, fast stops and run-throughs on both porches, dives, a trunk graze and a head-on catch.
