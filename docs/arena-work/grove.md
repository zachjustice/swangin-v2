# Grove

Design review in progress. Add four giant trees in the gaps beyond the lookouts. Their lower boughs give broad intermediate footholds to the side of the decks. Upper arms reach across the existing forest to four new suspended rings roughly 20–31 m high. Keep the inner fight clear, preserve the eight deck identities, retain the old ring order for bots, reuse the bark, lashing, foliage and collision builders. Expose new ring positions in the same anchors array, keep the old eight first. Tree bodies continue to carry bark metadata. Actor rope limit is 52 m and elimination radius is 85 m.

Tests planned for flight paths, unobstructed deck and center views, grippable supports, footholds and player clearance. Monitor bounce, camera, bot and timing regressions as work lands.

## Implemented and reviewed

Four new trees rise 44–57 m above deck level. The high branches carry gold loops at roughly 19–31 m. Angled toward the decks and central lane, the loops keep the actual aim and grip in sync with their mesh. Branches use the existing curved surfaces, boot metadata and contact mesh. Heartwood now reserves shape zero for living bark. The boards and truss have separate shapes on the same body.

The smoke test simulates a full climb from each cardinal deck. From the starting deck, aim almost straight up and a little right at the gold hoop. Reel for about a second, steer right as you rise, release over the mossy fork to your right and land about 8.5 m above the deck. The core is in clear casting range from that ledge. The other three routes have different timing. The demo still crosses the gap under the first fork.

Review found two foliage obstructions and an edge-on ring. Trimmed the intervening sprays, adjusted high limb positions and canted the hoops. Inspected high-ring, high-west, high-east, high-north, shelf, upper-route and giants across successive captures. The truss posts in the low angle connect by a continuous lower polygon and diagonal beams. The off-axis giants shot now includes sky above the central fight. Moved the east and west lower forks to preserve clearance in camera and low-grip recovery tests. Raised the south shelf to clear the running dash to the southeast platform.

The new tests check each high knot against the collision hull, sightlines from the matching deck and center, and traversal onto the lower fork. Headless smoke passed including 2,520 flight probes. All 390 gameplay checks passed. The demo finished at five KOs without a return. Additional temporary probes found a clear view through static leaf geometry to each corresponding loop from the four decks and shelves. From other viewpoints foliage can still occlude a target.
