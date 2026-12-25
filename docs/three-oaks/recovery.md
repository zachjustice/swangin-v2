# Returning to a low bough

After a rope impact, jump and steer back. If the way up is blocked, the jump briefly resists steering into the wood. Steering along the branch stays available. A climber hanging under a rounded rim can lean out 16 cm before pulling up. The capsule must clear each sweep. Rails and roofs still block the climb.

## Repeat the comparison

Run `make import`, then run this command with and without `--live` (three active bots). For the baseline, use game revision `b76b6bc` with the same [climbing](../../tests/climbing.gd) and [recovery](../../tests/recovery.gd) scripts.

```sh
godot --headless --path game --fixed-fps 60 --script ../tests/recovery.gd -- --no-save --sweep
```

Seed 17, camera facing west, air jump spent. Hold the cast and press Space six ticks after contact. Hold W from before impact or start it 0–75 ticks after jumping. Release W and Space on touchdown. For lower starts at +45 or later, release both after 42 ticks of W, even on blocked climbs. Count only continuous footing for 30 further ticks. Each row has 77 attempts per run, none excluded.

| Start | Direct landing | Catch and mantle before | Catch and mantle after | Other outcomes after |
| --- | --- | --- | --- | --- |
| Bough | 47–66 | 67–75 | 67–75 | 41 exits, 7 falls |
| 1.5 m lower | 33–44 | 45–65 | 45–74 | 26 exits, 9 falls |
| Yellow porch | 23–64 | 65–75 | 65–75 | 24 still hanging |

An exit passes the far edge in flight above the bough. An unresolved descent at 180 ticks counts as a fall. In the lower start, W at +70 used to leave the player hanging. Now they stand by tick 125. At +75 the edge is still out of reach.

On the lower approach, steering at +0 through +6 caused 25 extra contact ticks in seven attempts, up to seven in one jump. All seven now pass cleanly. The horizontal reversal moves from tick 8–13 to tick 14 after jumping.

A second set varied speed (12, 18, 25 m/s), heading (0°, ±5°, ±10°, ±20°) and W (+1 or +3). All 42 passed over the branch before and after. Repeat impacts fell from 10/42 to 0/42. With W at +1, changing direction took 13 ticks after input, up from 4–5. At +3 it still took 4–5. Check that extra clearance by feel. The outcomes matched with rivals active.

The shorter `make check` replay also covers partial and full stick, a held trigger and A, fast stops and run-throughs on both porches, dives, a trunk graze and a head-on catch.
