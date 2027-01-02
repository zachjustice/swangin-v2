# Canopy Adventure

Swing through the branches of a colossal tree using physics-based grapple mechanics

## Language

### Rangers

**Ranger**:
A playable character under the control of the player or a bot.
_Avoid_: Explorer, climber

**Player**:
The person controlling a ranger.

**Bot**:
A computer-controlled opponent.

### Grappling

**Grapple**:
The ranger's tool for attaching a rope to the environment to swing or zip.

**Anchor**:
A point on a solid surface where a grapple can attach.
_Avoid_: Handhold, grip (for a grapple attachment point)

**Anchor hint**:
A designer-placed guide that helps the grapple find a nearby anchor.

**Current anchor**:
The anchor where the ranger's grapple is attached. The attachment stays there when the rope wraps around a branch.

**Candidate anchor**:
An anchor under consideration for a cast.

**Target anchor**:
The anchor selected for a cast. During a swing, the target anchor for a recast can differ from the current anchor. Its marker can appear away from the weapon reticle.

**Grapple aim point**:
The point the grapple is aimed at. It can be in open air or on a surface the grapple cannot reach.

**Cast**:
An attempt to attach the grapple to an anchor.

**Quick cast**:
A cast guided by a chosen direction, such as forward or high.

**Recast**:
Another cast made while the grapple is attached or during free flight after release.

**Transfer**:
A successful switch from one anchor to another without entering free flight.

**Reel**:
To shorten or lengthen the deployed rope.

**Slack**:
The extra length in the rope before it pulls taut.

**Rope bend**:
A point where the rope changes direction around an obstacle.

**Swing pivot**:
The point a ranger swings around. It is the current anchor when the rope runs straight and the nearest rope bend when the rope wraps around an obstacle.

### Movement

**Swing**:
Movement around a swing pivot while the rope constrains the ranger's path.

**Zip**:
A grapple maneuver that pulls a ranger rapidly toward an anchor for as long as the player holds the input, up to contact.

**Swing reversal**:
The moment a ranger changes direction at the end of a swing arc while still attached to the rope.

**Release**:
The moment a ranger lets go of the grapple and carries momentum from a swing or zip into free flight.

**Free flight**:
Airborne movement without support from the rope or a surface.

**Air brake**:
A move that slows a ranger in midair.

**Recovery**:
A grapple maneuver that lets a ranger escape a potentially fatal fall.

**First contact**:
The first time a ranger touches a surface after release. The ring predicts this contact, which may leave the ranger without footing.

**Landing**:
The transition from airborne movement to stable footing.

### Surface movement

**Footing**:
Support under a ranger's feet on a surface they can stand on.

**Grip**:
A ranger's direct hold on a surface with one or both hands.

**One-arm hang**:
A grip beneath a surface where the ranger hangs from one planted hand and the body can swing underneath it.

**Hero landing**:
A three-point landing on both feet and one hand that brings a Zip to a stop.

**Shimmy**:
Sideways movement along a ledge while hanging from it.

**Mantle**:
The pull up from a ledge hang onto the surface above.

### Competition

**Arena**:
A place where rangers compete, such as High Canyon.

**Round**:
A free-for-all contest in one arena between a player and three bots, each controlling a ranger.
_Avoid_: Match, duel, bout

**Round target**:
The number of KOs a ranger needs to win a round. Endless rounds have no target.
_Avoid_: Score limit

### Combat

**Spawn shield**:
Temporary protection from damage when a ranger enters play.

**Guard**:
A defensive sword stance that blocks incoming blade strikes from the front.
_Avoid_: Shield

**Ram**:
A high-speed collision in which the faster ranger can damage the slower one.

### Scoring

**Death**:
The end of a ranger's life, whether caused by a rival, a fatal fall or a recall.
_Avoid_: Fall (for every death)

**KO**:
Credit awarded to a ranger for causing a rival's death.
_Avoid_: Kill, point

**Assist**:
Credit for dealing substantial damage to a rival before their death without earning the KO.

**Streak**:
The number of KOs a ranger earns in one life. Best streak is the highest such count across lives in the round.

**Recall**:
A voluntary end to the player-controlled ranger's current life.
_Avoid_: Round reset

**Respawn**:
A ranger's return to the same round with full health and a temporary spawn shield.
