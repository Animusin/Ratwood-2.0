# TGM map audit

`render_tgm.py` creates a compact PNG overview for every z-level of a
TGM-formatted `.dmm` map and a CSV list of items placed on closed turfs,
doors, windows, bars, stairs, or railings.

```powershell
python tools/map_audit/render_tgm.py `
  _maps/map_files/roguetown/otherz/roguehamlet.dmm `
  tmp/roguehamlet-audit
```

The overview uses dark gray for closed turfs, blue for water, green for
grass, brown for dirt and wood, cyan for doors/windows, magenta outlines for
tables, yellow dots for items, green squares for job starts, and solid red for
placement issues. `spawn_points.csv` lists every role landmark and any solid
object sharing its tile.

`render_rooms.py` creates a separate enlarged image for every indoor room.
It marks furniture with letter glyphs and draws job starts as green rings;
suspicious starts that share a tile with a solid structure are red.

```powershell
python tools/map_audit/render_rooms.py `
  _maps/map_files/roguetown/otherz/roguehamlet.dmm `
  tmp/roguehamlet-rooms
```

`inspect_tgm.py` prints area, turf and movable inventories and can locate
paths or inspect exact coordinates without Dream Maker:

```powershell
python tools/map_audit/inspect_tgm.py `
  _maps/map_files/otherz/smallforest.dmm --z 1 --top 15 `
  --find dungeon_entry --at 112,18,1
```

`audit_smallforest.py` enforces Rogue Hamlet's forest invariants: three
levels, nine stair pairs, connected and generator-proof cave routes, curated
mini-dungeon populations, matching keys and locks, the surface tree count and
the repaired canopy bridge. It checks the cabin floor around the stairwell,
wall candle mounts, the landing at the gate and selected table settings.

```powershell
python tools/map_audit/audit_smallforest.py
```

Write generated PNG and CSV output below `tmp/`; do not commit audit output.

## Full Hamlet stack

Run `python tools/map_audit/audit_roguehamlet.py` from the repository root.
It loads the map JSONs, checks travel destinations in both directions, tests
city access with selected job keys, verifies both dungeon branches and checks
the economic terminals, quest coverage and trade routes. This includes the
smallforest checks. The grid walk assumes the drawbridge can be lowered.
See [Rogue Hamlet](../../docs/roguehamlet.md) for server checks and playtesting.

## Locks and directed routes

Run `python tools/map_audit/audit_access.py` from the repository root for
a DMM preview. The full audit above includes this check. For a live capture,
run both commands on the same post-generation city survey.

```powershell
python tools/map_audit/climb_routes.py tmp/survey/city.jsonl
python tools/map_audit/audit_access.py tmp/survey/city.jsonl
```

The second command uses the adjacent `climbs.csv`. It checks actual lock
hashes, source items, reserve key locations, protected controls and routes
in both directions. The city object provides `search` for one set of keys
and `collect` for iterative pickup. Pass `jumps=2` to include ordinary
jumps and `team=True` to model a helper on the first climbing move.
`jump_edges(2)` returns intermediate cells for inspecting risky crossings.
Use `jump_from_hang=True` to test the additional upper bound where a
character can initiate a jump while actively hanging in open space.
The geometrical search excludes breakage, combat, and lockpicking.
It permits waiting between actions, so a sequence of hangs still needs
an in-game stamina check.

## Hamlet restoration

The regular stack audit includes per-level counts of occupied cells for
windows, walls, bars, stairs, doors and furniture. To detect replacements
at the wrong coordinates, supply a local copy of the
[original OpenKeep DMM](https://github.com/Animusin/OpenKeep/blob/92e58e24d162465274a7ad17ea75374b9cbae846/_maps/map_files/roguetown/otherz/roguehamlet.dmm).
Use the raw file. Its SHA-256 is checked before parsing. No network
access is needed for either test.

```powershell
python tools/map_audit/audit_hamlet_layout.py --reference tmp/openkeep-roguehamlet.dmm
```

The OpenKeep comparison also checks the material of every mapped wall
(except the two doorway conversions), all retained railing directions,
the bowsprit and the three pipe locations. Use `--world PATH/city.jsonl`
to compare initialized walls and railing edges and check the new trim's
actual icons, directions, offsets and visible layers.

To exercise the passages, append
`#include "tools\map_audit\hamlet_passage_test.dm"` to a separate disposable
DME and start an empty offline Hamlet world. Allow the check to run until
`PASSAGE complete errors=0`. Expect eight arrivals, two cabin locks and one
hatch. The actors start on the registered latejoin turfs and walk ashore.
Both cabin doors must reject a visitor without a key, admit the keyholder,
then relock. Opening the foredeck hatch must leave the other grille shut.

For a city and forest run only, create an empty `tmp/production/town-forest`
in that disposable world. Require `PASSAGE complete errors=0`. The east
road checks cover the courtyard cupboard, both tent flaps and the walk
from the undertaker's shelf to both beds in the old dispensary and back.
The walker picks up the mapped key and relocks the door. A separate walker
starts upstairs at the company landmark with a test company key, uses the
street door and both cellar grilles, then returns upstairs. Expect
`PASSAGE east errors=0` and `PASSAGE cloister aisle steps=16`. The latter
walks around the altar in both directions in the empty test world.

Expect `PASSAGE tower errors=0` and `PASSAGE archive printed=1 returned=1`.
One actor stays on their start while the other walks the tower. The vault
rejects the apprentice ring and accepts the magician ring. The apprentice
can still reach the spare key in the loft. The walk checks the circle,
mortar, cauldron, wood chest, telescope and return. The light ritual uses
four test ingredients. The archivist walks from the start to the mapped
paper chest, loads the press and collects the law book after the timer.
An early pickup must fail. Both recipes use game procs directly. Check
the selection menus in a client.

Expect `PASSAGE choir reader=1 steps=38 rail=1`. A reader moves
onto the west gallery chair tile, tries a step east over the railing
and picks up the book. With that tile still occupied, a second actor
walks from the south ladder to the east ladder and back via the north turn.

Expect `PASSAGE sluices grates=2 shelters=4`. At each outer grate
the actor tries a garrison key, unlocks with a walls key, steps through
both ways and relocks. Separate walks cover the two interior gates and
four shelters. The route starts on the west walkway beside the drain.
`PASSAGE dining garrison=1 den=1` checks the kitchen door with a
garrison key, both sides of the work area and the two steps between
the stool rows in the forest den in each direction.

Expect `PASSAGE crypt churchie=1 sheet=1 returned=1`. The walk starts outside
the cemetery gate, uses the church key ring on the lower grille, visits the
bunks and takes a winding sheet to the wash room and back to the street.
For `PASSAGE veteran doors=2 bill=1 returned=1` the guardcastle ring must
open and relock both doors in both directions. The actor returns to the
landing carrying the watch bill. For `PASSAGE yard store crates=4 shelves=5 cup=1 returned=1`
the actor walks down from the street, approaches each crate from the east
and each shelf from the south, picks up the cup, visits the keg and goes
back upstairs with the cup.

Expect `PASSAGE guest wing doors=2 chests=2 keys=4 returned=1`. The servant
ring opens the hall and the key chest. Check both bedrooms, including
the private chests. Reject the staff ring and the other room's key.
Return both keys to the spares and relock the outer door.

For `PASSAGE jester laws=1 stable=1 returned=1` the actor starts at the
Jester landmark, takes the paper from the west shelf and returns with
it via the stable ladder and grille. For `PASSAGE watch terrace bunks=2 circuit=1 returned=1`
the watch visits both bunks and walks around the deck, locking the
doors behind them.

Expect `PASSAGE shop dress=1 boots=1 returned=1`. The merchant walks
through the locked shop door, takes boots and a dress from the same
spot and returns with both items. For `PASSAGE attic crates=7 silver=1 returned=1`
the actor climbs up from the Steward's office, collects the inventory,
visits all seven crates, verifies the silver is still inside after closing
the crate and climbs back down. The city fixture audit also checks
each freestanding shelf for overlap with solid objects and a clear
approach from at least one cardinal direction.

Expect `PASSAGE shelf aisles=4`. For the wine cellar, bathhouse,
warden's kitchen and washroom, check the shelf and item offsets against
the supporting wall. Walk in, take an item and walk out. The village key
test also checks the south wall mount. A shelf without density can pass
a movement test even when the sprite covers the aisle.

Run `audit_fixtures.py` on the same city survey. It matches terminals
on solid tiles and one-tile wall offsets against other terminals,
wall lights and wall decorations mounted from either side. Use the
client to check partial overlaps and confirm the visible service side.

Check the Heart Beast separately with
`PASSAGE sanctum shutters=3 rack=1 returned=1`. From the landing the
walker tries both Keeper keys, reaches the linked stone rack, opens all
three shutters, walks across the entire front row and returns to relock
the room. The six solid tiles must contain no storage racks or items.
This tests the link and access without feeding the beast.

Expect `PASSAGE well and toll errors=0`. One actor takes the bucket
from the table north of the farm well and returns along the wall. A second
approaches the chain from behind the toll table, crosses the west passage
in both directions and closes it from inside the den.

The mountain shelter check opens the flap, walks to each of three beds from the aisle,
returns and closes the flap. It checks access to the full barrel outside.
Expect `PASSAGE bunkhouse beds=3 water=900 returned=1` and
`PASSAGE square steps=24`. The latter walks from between the seats to the
raised town platform and back through its unmarked west entrance. This mode checks
the actual walking step onto and off the operating tile of 87 wall devices,
a reachable side of 35 other terminals and 38 production stations. Cameras,
balloon pads and the multi-tile Heart Beast are outside that count. This checks
access and adjacency. All five mapped delivery tiles must also be reachable
from a neighboring dry square. Both commission machines must reject a test
order for a different customer and release a paper sample to the owner on
the configured tile. The customer must then pick it up. Look for two
`PASSAGE pickup` entries with `held=1`. Use the job tests for other transactions.

In the gate cellar, require `PASSAGE gate cellar tally=1 east=1 returned=1`.
Walk from the foot of the stairs to the west alcove to take the inventory.
Reach the east bottles, approach the door and return with the scroll.
Reaching over the railing from the other corridor misses the blocked aisle.

Expect `PASSAGE monastery jumps=4 doors=6 rune=1 iron=1 returned=1`.
Walk from the northern sign, jump twice on the way up and twice on
the return, and use the ore ladder and both stairs in the monastery.
Use the key from the table, take one ingot and lock the other two
back inside. Return to the sign with the ingot and key. The test
advances the actor's jumps and processes expired balance effects in
the lobby. Call normal stamina recovery before each jump.
Keep the pass clear of mountain generator road tiles, which
can roll a solid boulder even on a single-file section. Test pursuit
separately.

The same run traverses 94 town and 16 forest stair pairs, 52 ladder links
and counts 52 single steps. It then opens the 354 pedestrian doors, including
the extra powered shutter at the merchant's entrance, and walks into each
threshold and back from at least two sides. The nine counter shutters are
counted separately. Check the service sides of the seven counters and the
inside of both tower slits with `audit_fixtures.py`. Door opening here ignores locks. Use `audit_access.py`
and the job tests to verify keys and permissions. On a city survey,
`audit_access.py` also requires a clear lane across each door. Only the two
turns on the mage tower stairs allow a right angle. Two adjacent leaves
of a double door cannot substitute for a missing approach. The town and
forest run does not visit the other maps or test arrivals.

The check walks paired stairs both ways and calls the ladder travel handler
in both directions with accelerated action time. It starts at the step,
so the separate route checks still matter. Middle ladder landings bypass
the client direction prompt. Single steps have no inter-level destination.
The forest and manor share world levels, as do the dream and lair. Check
the loader offsets if their bounds change. Dungeon counts vary by round.
This diagnostic does not change ordinary round start, equipment or arrivals.

The reference check counts both layers of barred windows and collapses
two duplicate frames. It accounts for the dungeon approach, the locked
church doors, the gate platforms, the steward's counter, the moved guild
and watch-room stools, the Keeper's room and the bunks directly below it.
In guest room II the bed and drawer have traded places so the guest can
reach the bed without climbing. At least 65 beds must carry sheets with
nonzero mapped offsets to prevent random displacement on initialization.
The survey verifies their exact coordinates, types and offsets in the world.
Eleven former table locations serve starts, equipment or storage. Ten
other cells have tables, including the courtyard stands, the warden's
desk and the two stone tables in the tower.

The stack audit checks for supplies left on bare floors inside homes,
shops, workshops, basements and village yards. The layout audit repeats
the check on a world capture. Floor fixtures, animals, natural debris,
cookware on a hearth and abandoned camps have separate rules. The
access audit also walks to the relocated keys from their former tiles
without assuming the character already has a key.

The runtime map reader resolves quoted file references relative to the
server root. Include `icons/turf` and `icons/roguetown/misc` when staging a
test, including the foliage and window DMIs used on the ship and by the
outdoor benches and tables.

## Engine surveys and visual checks

The optional DM files in this directory are for an empty, isolated test
server only. Keep the normal game DME unchanged. Append one of the includes
below to a separate copy of the DME in the repository root. Compile the
copy, select Hamlet for that temporary world, and wait for initialization.

* `#include "tools\map_audit\hamlet_survey.dm"` writes one JSONL stream per
  map and the SSjob register. Create an empty `tmp/production/capture`
  directory first. The survey runs after map generation and icon smoothing.
  It waits for the delayed container callbacks. Wait for `SURVEY complete`
  in the DreamDaemon log before stopping the test world. Start each
  capture in an empty directory.
* `#include "tools\map_audit\hamlet_payroll_test.dm"` advances the
  economy one day on ten test accounts. Run on both Hamlet and Rockhill
  under the default configuration. Require `PAYROLL complete accounts=10
  credited=245 expected=245 errors=0`. The Hamlet probe also removes the
  writing table to test report output after the table is gone.
* `#include "tools\map_audit\hamlet_treasury_test.dm"` walks a Steward
  from spawn through the office and the vault and back, relocks doors,
  returns the key and deposits the withdrawal. The four service tests
  start on the south operator tile and use server handlers directly,
  including an unrelated role denied withdrawal. Require `CASH returned
  steps=196 locks=10` and four lines with `front=1`. The councillor then
  takes the manor keyring from their normal outfit through the east door
  to the bureau. Start with a test guild charter already agreed, check
  the resulting appointment, signet, addressed writ and guild key, then
  walk back. Check that a visitor beside the Steward takes the signed
  letter, gains citizenship and that the machine rejects an immediate reprint.
  The Goldface test uses a docked test ship with one unit of grain.
  The merchant pays while standing on the delivery tile. A shophand
  collects from the next seat and retries the sold-out order. A chest
  then blocks the counter and is removed to check the fallback tile.
  Require lines starting with `CASH letter signed=1` and `CASH bulk cost=`.
  The court checks operate the audience hatch and entrance
  winch twice. Require `CASH ministry active=1`, `CASH audience hatch=restored
  entrance=restored` and `CASH complete errors=0`.
  Use `audit_access.py` on the same map to check outbound and return
  paths from the service starts with the corresponding keyrings.
* `#include "tools\map_audit\hamlet_slots_test.dm"` tests both ready and
  latejoin limits from 0 to 100, a population drop and manual slot limits.
  Check the log for `SLOTS complete` with zero failures. Expect 19 scaled
  jobs on Hamlet and zero on Rockhill or with `HAMLET_STATIC_SLOTS` enabled.
  Verify `BACKUP enabled=1 success=1` for dynamic Hamlet and
  `BACKUP enabled=0 success=1` for both controls.
* `#include "tools\map_audit\hamlet_claims_test.dm"` exercises the standard
  controller and final seat assignment. Use a fresh, disposable dynamic
  Hamlet world with its own data directory. Connect exactly one local
  Dream Seeker to the lobby within 120 seconds and leave it unready.
  This test temporarily supplies preference lists, suspends the pregame
  countdown and saves test preferences in that world. Require eight
  `DISTRIBUTE` lines with `ok=1` and `CLAIM complete pairs=114 failures=0`.
  Each pair starts two requests on the same connection. Both observe the
  last free seat before either attempts assignment. Only one should succeed.
  A simulated spawn failure must release it. This covers the authoritative
  assignment check, not independent logins or network load.
  One lobby connection also checks eight `PROMPT` cases using a separate
  synthetic ballot. Require `ok=1` for every case. The test inspects menu
  HTML and calls the usual preference handler before checking that only the
  chosen backup changed. The synthetic voter leaves before role assignment.

  For a separate two-client test, create `tmp/production/two-clients` in
  the test world and connect two independent local clients before the
  timeout. Require distinct logins and preference records, three `DUAL ready`
  lines and a `DUAL split` line with `ok=1`. Each of the 114 pairs must
  then use both clients. Two windows with one login cannot pass this test.
* `#include "tools\map_audit\hamlet_outfit_test.dm"` equips two books
  without a bag. It deletes one before the delayed callback runs. Require
  `OVERFLOW complete rejected=1 pending=1 arrived=1 success=1` and check
  the runtime log. A valid book must still move to the starting floor.
  The same test schedules two character callbacks. One character is
  deleted before the timers fire. Require `CHOICE callbacks=1`.
* `#include "tools\map_audit\hamlet_gate_test.dm"` operates the two
  winches from the watch platforms in an empty Hamlet world. Require
  `GATE complete errors=0` and an empty runtime error log. Check all three
  lanes of the inner bridge after retracting and restoring its nine panels
  from the east post. Walk both ways across the upper watch platform.
  At the market gate, check all three
  lanes on foot and test both directions using the Blink and Shadowstep
  path checks and actual teleport calls. The culvert trials cover both
  bars, diagonal crossings and longer casts. The road and the inner
  service path must still allow both spells. Casting cost, line of sight
  from the player's client and spell interruptions need live testing.
* `#include "tools\map_audit\hamlet_walk_test.dm"` uses a local copy of
  `tmp/production/cases.json` in an isolated empty world. Generate the file
  from the two UTF-8 work report exports, with map-local coordinates.
  Run each command for a **separate** fresh server. The second command
  also needs mapmerge2's bidict dependency and the Hamlet map before and
  after the tree moves. The before file is from revision 501603cabe.

  ```powershell
  python tools/map_audit/export_hamlet_walks.py starts-current.csv work-current.csv tmp/production/cases.json
  python tools/map_audit/export_hamlet_walks.py starts-current.csv work-current.csv tmp/production/cases.json --crossings before.dmm after.dmm
  ```

  For the first run require `WALK complete cases=64 errors=0`. One short
  trip per job checks actual movement, stairs, ladders, adjacent targets,
  supply containers and locking doors behind the actor. The prisoner
  must stop at the first dungeon lock. Keys come from the role inventory
  export. This checks travel independently of equipping, client timing
  and skill checks. The second run probes only the affected stretches of
  outdoor paths, in both directions. Expect 24 tiles across 47 routes
  and `WALK complete cases=21 errors=0`. Review the runtime log in both.

  To test supplies, append `--supplies` to the first export command and
  use a fresh server. Expect `WALK complete cases=10 errors=0`. Eight trips
  begin at job starts. The last two test access to the bucket and water
  barrel from the street outside the clinic. Check that the woodcutting
  crate and the veteran's wardrobe both open and close. A water check
  can have zero steps when the item is already within reach.

  For another fresh server, append `--tower` to the first export command.
  Expect `WALK complete cases=4 errors=0`. Both tower starts visit the
  cauldron and contract ledger. Each actor starts with no keys, takes
  the spare from the wardrobe, relocks both ways, puts the key back and
  returns to the start. Check for two locks and two container visits per trip.
* `#include "tools\map_audit\hamlet_tailor_test.dm"` tests a tailoring
  commission in a disposable, unoccupied Hamlet world. Require three
  `TAILOR refit` lines and `TAILOR complete success=1 stage=wear`.
  The tailor starts at the job landmark, receives the class outfit, job
  traits and sewing skill, and uses the stairs to the window and workshop.
  The customer brings the exact price in copper. Check refusal of an unpaid
  order, a claim without keys, premature payment and collection by the wrong
  party. Verify two strands yield two pieces of cloth, the same sewn tunic
  goes from the table to the mannequin, through the dye station at
  (48,100,3) and on to the paying customer. Require a `TAILOR dyed` line
  with `color=#7894BB` and check that the coins dispensed match the price.
  The test supplies the colour picker result to the tailor's own swatchbook
  and checks that the buyer wears the dyed tunic. Browser controls still
  need a client check. Keep the camera and survey separate.
* `#include "tools\map_audit\hamlet_clinic_test.dm"` tests a Head Physician
  and an Apothecary in consecutive shifts in one disposable Hamlet world.
  Keep the world empty and separate from any camera or survey runs.
  Each shift starts from a job landmark with the role's outfit and its
  medicine and alchemy ranks. A patient walks from the street down one
  of the two chapel stairs. Verify the staff key unlocks and relocks the
  office, water passage and, for the Apothecary, the second lab.
  Both batches use placed buckets, a shared water barrel, herbs and
  empty vials from different cupboards. The test advances the machine
  process and applies a fixed injury to check one blood processing tick.
  The patient brings 20 coins of value. The staff member stocks the
  remaining 20 drams in the dispenser and sets a test price. Check for
  five in change and 15 in withdrawn proceeds, then a return to the
  original street tile with the purchase. The shop uses server-side TGUI
  actions. Require two `success=1 stage=discharge` lines and
  `CLINIC complete failures=0`. The two actors are not network clients.
* `#include "tools\map_audit\hamlet_workshop_test.dm"` uses the real map
  supplies and consumes them. Run it in a fresh world separate from any
  capture. It checks milling, weaving, herb processing, vial purchases,
  merchant stock and pricing, plus rental and entry for every guest room.
  The merchant collects the desk keys, leaves the office, uses the stairs,
  locks the office and staff doors behind them and walks to the stock and
  counter. The merchant opens both public doors and secures the staff gate. An
  unkeyed customer walks from the farm to the vendor and back with a
  purchased pouch. Require `farm customer paid=1 returned=1`. The merchant is
  moved to each of four market entrances with that desk ring, walks through
  the locked door, opens the iron chest, checks its key against all four
  tills, operates the matching one and returns to the street. An unkeyed
  shopper approaches from the other side. Require four distinct
  `WORKSHOP stall=` lines with `chest=1 till=1`. Customers
  bring test coins. The test calls server-side TGUI actions directly and
  moves actors between other sites. Check the client screens separately.
  The law book check picks up the book diagonally from the aisle without
  climbing over the rack. Check drink service, access to the mortar, spare
  satchels on both levels, yard storage and the open rack by the paddock.
  The archivist walks past the quill on the reading table, checks reach,
  takes two scrolls from the chest, combines them,
  returns and binds a book. Text is supplied in place of client editor input.
  Neither the title dialog nor persistent publishing is exercised.
  Starting at the public counter, the guest buys each of seven keys,
  walks to the room, locks the door, lies down, gets up and returns.
  Each entry must log `returned=1 locked=1`. The Innkeeper withdraws all
  seven payments from the staff side and deposits 220 downstairs.
  The Bathmaster checks withdrawal access, collects soap and closes the
  chest. Both workers return to their start tiles with their job keys.
  Require twenty-one success lines, seven distinct rentals,
  `WORKSHOP complete errors=0` and an empty runtime error log.
* `#include "tools\map_audit\hamlet_farm_test.dm"` starts an empty-handed
  test farmer with Soilson skills. In a fresh world the farmer walks from
  the kitchen to the mill, takes the wheat from the east aisle, puts it back
  on the table and opens the crate at the ladder. Check for
  `FARM east aisle grain=1 crate=1`. The farmer climbs to the tally and the
  top landing, then returns to the kitchen. The test selects the ladder
  direction directly.
  The farmer plants, waters, harvests, mills, bakes and serves a loaf using
  map supplies. Extra crop and oven ticks accelerate the process. Check
  `FARM mill returned=1`, `FARM complete success=1 stage=serve` and the
  runtime error log. Time a full harvest separately during playtesting.
* `#include "tools\map_audit\hamlet_market_test.dm"` runs a queue of
  50 sequential buyers in a fresh offline world. Use it alone, once on
  Rogue Hamlet and once on Rockhill. Each buyer walks up to the public
  stockpile, pays the current quote with test coins, takes one item and
  walks away. Once local wheat runs out, an attempted local purchase must
  preserve the full payment. The buyer then imports wheat if available
  and affordable for the treasury, falling back to local oats or rice.
  Check the four `MARKET served=` lines at 25, 40, 45 and 50 and require
  `MARKET complete served=50 balance=0` with no runtime errors. These
  checkpoints share the same stock. This tests single purchases without
  farm deliveries, excluding household income and concurrent clients.
* `#include "tools\map_audit\hamlet_grain_test.dm"` exercises the grain
  economy. Run once in each fresh, offline world (Hamlet and Rockhill).
  The farmer starts with the Soilson farming rank and keyring, no money
  and no supplies. The test advances crop processing, walks to the public
  stockpile, checks the credited sale price, withdraws coins, buys seed
  and sows a second plot. In Hamlet a separate customer walks through the
  farm gate without a farm key, buys the spare seed for two coins and
  walks back to the market carrying it. Require the log entry
  `GRAIN market customer returned=1` at (65,72). A Cook walks to the bank
  and stockpile with a tavern key, buys two units from the pool with
  the Cook's starting funds and bakes a loaf in the inn. The test checks
  both units for the withdrawal flag before milling. It allows up to five
  farm deliveries as prices and yields vary by world. Crop and oven ticks
  are accelerated. The test invokes server actions directly without a
  client. Require `GRAIN complete` with `success=1`, stage `serve` on Hamlet
  and `replant` on Rockhill, and no runtime errors.
* `#include "tools\map_audit\hamlet_camp_test.dm"` checks reciprocal
  ladder links from the city through the arrival hall. It also walks a
  character onto the camp ladder and through the passage both ways without
  moving the washbin. Run it in an empty disposable Hamlet world.
* `#include "tools\map_audit\hamlet_transition_test.dm"` loads two copies of
  each affected procedural room and moves test characters between floors.
  To reserve space in this test world only, omit directional helpers in
  the test copy of hamlet_dungeon.dmm. Keep the other full-generation runs
  independent of this fixture. Check for `LINK complete errors=0`.

Run from the root with Pillow and the mapmerge2 dependencies installed.

```powershell
$survey = "tmp/production/capture"
python tools/map_audit/climb_routes.py "$survey/city.jsonl"
python tools/map_audit/audit_access.py "$survey/city.jsonl"
python tools/map_audit/audit_fixtures.py "$survey/city.jsonl" --csv "$survey/fixtures.csv"
python tools/map_audit/audit_hamlet_landings.py "$survey/city.jsonl" "$survey/forest.jsonl" "$survey/dungeon.jsonl" "$survey/dream.jsonl"
python tools/map_audit/audit_barriers.py $survey
python tools/map_audit/audit_hamlet_layout.py --world "$survey/city.jsonl"
foreach ($map in 'city','forest','dungeon','dream') {
    python tools/map_audit/render_survey.py "$survey/$map.jsonl" "$survey/renders" --light
}
python tools/map_audit/audit_surface_visibility.py "$survey/city.jsonl" --csv "$survey/surfaces.csv" --sheets "$survey/surface-sheets"
python tools/map_audit/audit_hamlet_spawns.py --baseline 4b539afaad
```

The spawn audit also accepts `--worlds before.jsonl after.jsonl` for two
offline spawn probes. The regular map survey does not create spawn probes.
Keep the results private since they include hidden sites and key locations.

### Dream Seeker screenshots

In a disposable local Hamlet test world, append
`#include "tools\map_audit\hamlet_camera.dm"` to a separate DME copy
and compile it. Keep the camera out of the game DME. In the test world's
working directory, supply an ordered list of local [x, y, z] positions
before starting DreamDaemon. These six views cover the cell threshold,
writing desk, service hatch, bunks, pantry and linen store.

```powershell
New-Item -ItemType Directory -Force tmp/production | Out-Null
'[[54,154,1],[73,153,1],[73,149,1],[51,148,1],[59,145,1],[74,145,1]]' |
    Set-Content -Encoding ascii -LiteralPath tmp/production/photos.json
```

For a Rockhill reference, create an empty `tmp/production/rockhill-reference`
in a separate local test world and supply explicit Rockhill coordinates.
The automatic dungeon tour is specific to Hamlet.

Connect one local Dream Seeker client to the empty test world within
three minutes of initialization. Stay in the lobby. The camera moves
the local lobby viewer through the list with a 21 × 17 view and requests
one PNG per position in the BYOND screenshots folder. Match files in
time order with `PHOTO` lines in the server log. Wait for `PHOTO done`,
then disconnect and stop the test world. This is a review viewpoint with
enhanced sight, so also try normal characters for reachability and lighting.

To catch a black client before moving to the next position, launch this
helper from the repository root before starting the isolated server.
Use a fresh world and wait for `Ready for DreamDaemon`.

```powershell
python tools/map_audit/check_hamlet_camera.py $world "$HOME/Documents/BYOND/screenshots"
```

The optional check requires Pillow. The default pattern is `RATWOOD KEEP *.png`.
Use `--pattern` to match a different game title. Keep this the only client
saving matching images. For each requested position the helper checks the
dimensions and RGB pixels, then copies the original PNG bytes to
`$world/tmp/production/capture/frame-NNN.png`. A completely black image triggers
another capture at the same position, up to five attempts. A missing reply,
ambiguous files, or a size mismatch fails the run. Require both `PHOTO done`
and a matching verified count. Read `capture/frames.jsonl` for rejected frames.
For close-ups of occupied rooms add `--check-center` to retry even when the
surroundings are visible but the central 32 × 32 tile is solid RGB black.
Leave this off when touring voids or deliberate darkness. Use the panorama
audit for the remaining tiles and confirm the contents visually.

### Visibility on furniture

The surface audit combines each atom's DMI layers, shifts them onto the
map and measures how much of each sprite is still visible. It reports
closed shutters separately. Empty furniture sprites fail the check.
Random item offsets and overlap are prompts for visual review. Inspect
the flagged cells in `surface-sheets` and compare against a client screenshot.
The survey retains every occupied tile of a multi-tile gate for collision
checks and exports its sprite once, at the origin.

Use the regular PNGs for alignment and the light pass for approximate
brightness. Check the missing-state CSVs together with the actual layers.
Smoothed walls often have blank base states and visible corner overlays.
The barrier audit checks the combined set of sprite layers for nonempty
pixels. Client clipping, occlusion, animated frames, shaders and player
vision still need visual inspection in Dream Seeker.

## Hamlet role demand

Keep the baseline Hamlet survey (`jobs.jsonl`) and the server log containing
the 19 `SLOTS /datum/job/roguetown/...` lines from the slot test. To compare
the previous thresholds with the current checkout, use captures from the
previous build (e.g. f372634e7c). Both builds must have the same roster and
maximum positions. Captures from the same version give a reproducibility check.

```powershell
python tools/map_audit/simulate_hamlet_slots.py jobs.jsonl slots.log roles.csv --rounds 1000 --seed 514
```

Each policy receives identical three-choice ballots at 40, 45 and 50 players.
The military scenario directs 55% of first picks to the six scaled garrison
jobs. The scarce scenario reduces the weights for care and craft to a quarter.
`guard_limit` counts those six jobs, `garrison` includes command and other
individual roles. `empty_*` is the fraction of trials without that service.
`all_staffed` counts rounds with all seven services represented, as a
fraction of trials. `unlisted_*` is the fraction with no candidate listing
that service on any tier. A listed preference may still go unassigned.
`no_pick` is the mean number of players without a chosen job before fallback.
The simulation assumes eligibility and does not model lobby choices in
response to suggestions. Check live caps and service hints separately with
`hamlet_slots_test.dm`.

For ties, use a current dynamic Hamlet server log and a survey of the same
roster. Give each applicant one high pick, two medium picks and two low
picks. All three runs share the shuffled voter order, occupation order
and limits. Compare the original shuffle, the previous 28-job service
preference and the current 52-job town rule. With only town choices at
the same medium or low level, try unstaffed services first, then empty
professions, then repeat seats. Preserve the shuffle within each group.
Required assignments and first choices must be identical across all runs.
The model assumes eligibility and stops before fallback.

The possible column gives an optimistic ceiling. Fix required and high
assignments. Match each missing service to a different remaining candidate
who listed it at either backup level. This diagnostic ignores the order of
the two backup levels. It never feeds back into the server or the replay.

```powershell
python tools/map_audit/simulate_hamlet_backups.py jobs.jsonl slots.log backups.csv --rounds 10000 --seed 514 --replay ballots.json
```

The optional replay file contains the first ten draws per population and
scenario. Copy it to `tmp/production/ballots.json` in the empty dynamic Hamlet
slot test world before starting DreamDaemon. Check three `BALLOT` summaries
for 30 rounds at each population and zero differences. The replay uses
the actual server's job types, limits and ordering helper on eligible
ballots. It does not create thousands of network connections. The claims
test separately checks the actual controller with one connected player.

To test lobby demand, run the slot and claims tests. Expect 7,676 preview
and ready checks on dynamic Hamlet and no active suggestions on Rockhill
or static Hamlet. The claims test opens Class Selection before and after
Ready. Its SIGNAL lines should show two stars for the farm in both cases.
A Medium pick for Physician changes both medical roles from two stars to
one. The player's own High pick warns of competition only when projected
votes exceed the projected cap for one of the 19 scaled roles. This check
counts the viewer once, including a seat their Ready would unlock. It
does not predict eligibility or reserve a place.

```powershell
python tools/map_audit/simulate_hamlet_demand.py jobs.jsonl slots.log demand.csv --rounds 10000 --seed 514
```

This sensitivity test reuses the tied ballots and the town policy above.
Assume all voters are ready and revisit their preferences in random order.
In two hypothetical scenarios, 20% of those with a contested scaled High
pick are willing to consider one Medium backup. Prefer services without
High or Medium picks, then those with Medium but no High. In promote mode
only move a Low pick up. In volunteer mode also allow a new choice, preferring
existing Low picks among equally marked services. Exclude mandatory jobs
from the proposed changes. Responses use a separate random stream. The
server never edits a ballot. The model assumes eligibility and does not
estimate real willingness to volunteer. On unchanged ballots, blocked_*
counts the fraction of all rounds in which that service is empty and no
remaining voter listed it after required and High assignments.

To test the specific Medium offer shown by the Hamlet lobby, run:

```powershell
python tools/map_audit/simulate_hamlet_offers.py jobs.jsonl slots.log offers.csv --rounds 10000 --seed 514 --replay ballots.json
```

This model uses the same votes and assumes 20% of players with contested
scaled High picks consider one suggestion. Compare a shared snapshot
(`together`) with players reopening the menu in sequence (`sequential`).
The `low_only` group accepts only an existing Low choice. Count both
gains and losses of full coverage against identical unedited ballots.
The simulation assumes all roles are selectable. It omits server checks
such as age and access restrictions. The job menu filters these in game.
Copy the replay to `tmp/production/ballots.json` in a fresh slot test world.
Check `OFFER selection ok=1`, three `OFFER population` lines and three
`BALLOT population` lines. Require zero errors in all six lines.

To measure how much voluntary latejoin choices could change coverage, use
the current Hamlet server captures for both inputs.

```powershell
python tools/map_audit/simulate_hamlet_latejoin.py jobs.jsonl slots.log latejoin.csv --rounds 1000 --seed 514
```

Of 40, 45 or 50 applicants, five arrive in sequence after the initial
assignment. The late cap counts assigned players. For the same preferences,
0%, 50% or 100% of arrivals favour the first available highlighted job on
their own list. Otherwise they take their first available preference.
No choice outside that list is assigned. `joined` and `changed` are averages
per five arrivals. These rates are assumptions for comparison. To test the
UI, refresh the latejoin menu with a vacant service, then with one member
assigned. All other jobs in that service should lose the gold asterisk.
Verify that unavailable jobs never receive it and administrator priorities
and the ordinary join links remain intact.

## Hamlet dungeon and lighting checks

Use a separate test DME with `#include "tools\map_audit\hamlet_dungeon_test.dm"`.
Leave all six directional helpers in place for this test. On a regular Hamlet
boot, check for `BRANCH Rogue Hamlet checked=2 errors=0`. The city starts in the archive
or ossuary and the forest starts in the spring or workshop. North of the
opening, the carillon or causeway connects it to the other local room.
Both aisles and the second cache must be accessible without swimming or
climbing. Check the west and east distances separately. The cistern is
optional on both sides. After the reserved opening, all five cache templates
are deferred until the next socket is beyond 24 tiles. Each template can
appear only once per branch. Within 24 tiles of each ladder (Chebyshev
distance to the connecting socket), exclude footprints of 900 or more tiles
and templates with four or more mapped mobs, including corridors. The log
includes per-template `ROOM` counts and distinct `CACHES` circuits.
The same check on Rockhill must report zero errors with its original room pool.
The five Hamlet rooms are runtime templates. Do not include their DMMs in
the game DME. Run `audit_roguehamlet.py` for their exit positions, walking
routes, item supports, both two-sided secret doors and crowding exclusions.

Hamlet has two fixed return ladders and reserves a compact room north of each
staging area. The other four initial sockets stay random. After a normal
generation with `hamlet_survey.dm`, check the exported dungeon with

```powershell
python tools/map_audit/audit_dungeon_routes.py tmp/production/capture/dungeon.jsonl
```

This checks the two return points, the central aisle, three onward sockets,
at least one dry connection past each room and separation of the two branches.
When an archive exists, its three reading room shelves must contain nine
distinct books. `within35` counts tiles with a dry return and an approach of
at most 35 steps. `mobs35` includes animals and bodies on or within one
unobstructed cardinal step of those tiles. It ignores combat. Both counts
describe that run only.

To exercise the three forest levels, append
`#include "tools\map_audit\hamlet_forest_test.dm"` to a separate disposable
Hamlet DME and launch it alone offline without `photos.json`. Expect sixteen
`GROVE` successes, two `GROVE caravan` lines with `party=3 returned=1`,
three with `party=5 returned=1` at the bridge, dyehouse and church,
and `GROVE complete errors=0`. The test climbs to the bed, retrieves cloth,
visits the tower cache, takes the outpost key, relocks the cell and toggles
all four paired-lever walls from both sides. At the ford it wades through two shallow tiles,
checks the drover's note on the east bank and returns. In the observatory it
checks the desks and the ferryman's letter, climbs to the telescope, descends to the library, tries
both an incomplete and a complete phrase, retrieves the bronze keepsake
and tests the inside release. At the dyehouse two explorers take opposite
sides of the counterweighted grilles, recover the silk and rejoin each other.
The eastern quarters connect the carpeted hall to the forge. The test walks
between them and opens the laundry hamper. It walks the eastern scriptorium with
the choir grille closed, opens the grille at the south winch, crosses in both
directions and closes it from the desk. At the bridge it takes the toll coin,
uses the freight winch and walks out through the ruined tollhouse. A visitor
from the road can also turn back when the gate is down.

At the church, `knell` walks to the pier and back, tests the bell cooldown,
a wrong sequence and a 30-second lapse, then plays the full sequence,
retrieves the amulet and tests the inside lever. `crypt` crosses both pairs
of grilles from both sides. `steward` takes the key from a drawer, walks to
the nave, unlocks and relocks the treasure chest and walks back. Each
caravan returns up the same forest stairs. The church caravan turns around
at the first grille (15, 96) while the other groups reach the public caves.
Combat difficulty still needs a playtest.

To test the two approaches between the cloister and dyehouse, create
`tmp/production/wash-road` in a fresh test world with no other route flags.
The two visitors walk from opposite ends. While one stops at the open
scroll beside the stream, the other passes the green lamp and sign. They
swap routes and return. Require `GROVE wash crossed=1 returned=1` and
`GROVE complete wash errors=0`. These walks run without combat.

Create `tmp/production/marsh-road` in a fresh test world for a continuous
walk from the south ford to the observatory. Leave other route flags absent.
The traveller passes the shrine sign and crosses three swamp tiles on the
61-step approach. The observatory check visits both stairs, tests the seal
and takes the bronze moon. The same traveller must bring it back to the ford.
Require `GROVE marsh ai=0` with `success=1` and `GROVE complete marsh ai=0`.
Add `forest-rewards` on a separate load to observe interruptions with active
AI. Check position, contacts and the result separately from the idle walk.

To walk the same road in a group, add `tmp/production/marsh-party` alongside
`marsh-road`. The leader visits the new dock and approaches the bookcase
from inside. All three climb to the telescope, descend to the library and
cross the voice seal. One controls the door while two visitors walk opposite
banks of the reflecting pool. Require `GROVE stars both banks, door closed`,
three `returned=1` entries, one `carried=1` and `success=1` on
`GROVE complete marsh party=3 ai=0`. The leader must return the original
bronze moon to the ford. Repeat with `forest-rewards` to observe contacts
and interruptions. The walkers do not fight or choose another path.

For one continuous church trip, create `tmp/production/church-run` in a
fresh test world. Leave `forest-rewards` absent for the idle walk. Require
`GROVE church ai=0` with `carried=1 returned=1` and `success=1`. The visitor
must take the ferryman's letter, relock the chest and walk back to the
forest entrance with the same scroll. Repeat in a second world with both
files present to observe pursuit. Check the last position and contacts
in `GROVE church ai=1` even if the visitor fails to return.

Add `tmp/production/church-party` alongside `church-run` to replace the
solo visitor with five walkers. They descend in single file and split
into two rows at the first grille. The last person through closes each
gate. Four wait at the east exit while one walks to the cells and nave.
On the way back they pass the recessed chest via the shallow water.
With idle AI require four `closed behind five` lines, five distinct
`member` lines with `returned=1`, one `carried=1` and `success=1` on
`GROVE complete church party=5 ai=0`. Add `forest-rewards` to observe
the group with active AI. The walkers do not fight or change course.

To check first contact separately, include only
`#include "tools\map_audit\hamlet_scout_test.dm"` in a disposable Hamlet
DME. Use two empty offline worlds. Leave `tmp/production/cave-approach`
absent in the first and create this empty file in the second. Keep clients
disconnected. This harness enables life, NPC and AI ticks in the test lobby.
It registers the scout for the same spatial wakeups as a connected player.

Expect five `SCOUT` summaries with `pass=1` per world and
`GROVE complete scout cave=0 errors=0` or `cave=1 errors=0`. The scout
waits up to five seconds per step for the first five steps, then one second
per step. The first underground step must be quiet. A later step must
provoke a response and the scout must return conscious to the starting
tile. `awake` counts nearby active AI, while `engaged` records a target or
enemy reference to this scout. A moving creature may change the first
contact point. Check the runtime log even when the scout returns.
These observations do not measure party survival or net loot.

For a separate trip, run `hamlet_forest_test.dm` alone in a fresh offline
world with an empty `tmp/production/river-bank` file. This enables lobby AI.
Expect `GROVE river bank=1 bait=1` after the 47-step trail and a return via
the same path. The detour checks the note, the bait basket and both fishing
spots without rolling for a catch. The scout then approaches the bridge and
allows one second per step underground. Check `entry=1`, a positive `awake`
count and `GROVE complete bank errors=0`. Record targeting (`contacts`), the
toll token (`coin`), passage through the gate (`through`) and arrival at the
ford (`returned`) separately. A guard may interrupt the scout. The regular
forest test still checks the entire route with the NPCs idle.

The `vespers` trip starts on the road at (109,59,2). Walk to the prayer,
the sexton's account and the green passage. Close the hidden wall from the
inside before approaching the register and taking the silver from the basket.
Open the wall again, leave the alcove, close it and return to the road.

In a separate empty test world, use the same test DME with an empty
`tmp/production/forest-rewards` file and no `river-bank` file. Wait for
four `GROVE trip` lines and `GROVE complete rewards`. This is an observation
run with AI ticks enabled. Check the runtime log and each trip separately.
The completion marker only says all attempts ended. A conscious return
to the starting tile, carrying the original reward, with the basket closed
and the interaction sequence finished is a success. The dyehouse has an
additional visitor on the cave side of the grilles, with a separate return
line. Contacts are sampled during movement and include targeting either
visitor. They do not measure damage. The travellers follow fixed routes,
pause for one second per underground step and do not fight. Check whether
an interruption also occurs with idle AI before diagnosing a blocked path.

For matching bridge and cloister shots use the following station-relative
`photos.json` in a fresh camera world. The entrances are on local forest
level 2. Both interiors and both tunnel mouths are on level 1.

```json
[[23,79,9],[18,76,9],[25,79,8],[17,80,8],[14,76,8],[108,59,9],[108,60,8],[117,60,8],[32,69,8],[98,49,8]]
```

For the raised deck above the forest causeway, append
`#include "tools\map_audit\hamlet_ferry_test.dm"` to a separate disposable
DME. Create `tmp/production/ferry-test` before starting an empty Hamlet
world. Wait for `FERRY complete success=1 stage=home ladders=4`.
Two visitors read the signs and bell, try the spoken phrase at a distance
and in reverse order, open the passage, shut it from outside, use the
release inside, check closure while occupied, take one ration and switch
sides. Run the party, balance and camera checks in separate worlds.
The route audit also checks the deck in both directions from each ladder,
with the lower paths excluded and the pantry closed, then open.

For movement testing, append `#include "tools\map_audit\hamlet_party_test.dm"`
to a disposable Hamlet test DME. Run the server offline without clients. Wait for
`PARTY complete checked=2 errors=0` and six returns before stopping it.
Each group enters in single file and gathers inside both generated rooms.
All three use the western aisle on the way in and the eastern aisle on
return. The leader retrieves an item in each room and brings both through
the portal. In town the leader operates both hidden walls from both sides,
leaving them closed. Check six `second=` lines, two `brought back` lines and
four distinct `PARTY cache` lines. Run camera captures and Rockhill checks
separately without the party test.

Repeat in a new world with an empty file named `tmp/production/party-market`.
The leaders now collect salt, cured hide, honey and silk. They walk to the
city stockpile after returning through their respective portals. The forest
leader uses the west road's normal travel action. The script supplies the
interaction timestamp and creates a test bank account for each seller.
Require four `PARTY sale` lines with positive, matching payouts and one
additional unit in stock per sale. These checks use server movement and
interaction handlers. They do not measure client speed or combat outcomes.

For separate price and population snapshots, include only the survey
in an isolated world. Create `tmp/production/dungeon-balance` before
launch. This exports just the two dungeon levels. Appraising objects may
initialize randomized prices, so keep this out of play and camera runs.
Save each dungeon.jsonl in a distinct directory named for that run.

```powershell
python tools/map_audit/audit_dungeon_balance.py "$out" "$hamlet/dungeon.jsonl" "$rockhill/dungeon.jsonl"
```

Use `--baseline path/to/old/dungeon.jsonl` for pre-change Hamlet surveys
that lack the new trade goods. The checker verifies the paired cache
contents separately from the approach counts. The latter use dry, returnable
paths to the tile or a cardinal neighbor within 15, 35 or 55 steps.
Secret mechanisms are not operated. Overlapping entrances must not be added
together. Conscious creatures include wildlife. Appraisals are nominal, and
quotes assume unchanged stocks and treasury funds. Only the party run
exercises sales.

For a camera run in a new random dungeon, put `["dungeon"]` in
`tmp/production/photos.json` before launch. The camera locates the actual
caches after generation. It visits both forks, the four local caches, any additional
Hamlet rooms, both approaches and both ladders. For each upper dining
passage, check the six red table sections, the two facing chairs, the
separate wine bottle and cup, and the clear aisle to the south. The number
of these passages varies by round. Use the `NEWROOM supper` log to find
their coordinates. Use the full `NEWROOM` log
to compare the same templates even when the coordinates change.

For all five city and three forest levels, run
`python tools/map_audit/plan_hamlet_views.py --panorama --out tmp/production/photos.json`
in an isolated test copy. Expect 168 full-visibility shots at 1312×1120.
There are 24 views per city level and 16 per forest level, ordered from
northwest to southeast within each floor. Subtract seven from the forest
camera z for local coordinates. For a smaller repeat pass provide
`["wide", [20, 112, 8], [20, 80, 8]]` or another list of triples with
the same initial marker. Only use this mode without game-lighting.

Use `["dungeon-atlas"]` alone in `photos.json` for a complete two-level
survey in one round. The camera alternates lower and upper views, working
west to east and north to south. Expect 60 full-visibility images of 41×35
tiles. The edge rows and columns overlap. Compare with `dungeon.jsonl`
from this same run, since room locations change on restart.

Check either complete panoramic run with Pillow installed. Pass the
directory of survey JSONL files, a directory containing only the original
PNGs in capture order (lexicographically sorted, e.g. 001.png, 002.png)
and DreamDaemon stderr from that run.

```sh
python tools/map_audit/audit_hamlet_panorama.py survey/ screenshots/ daemon.err
```

The check requires a full-visibility camera log and complete tile coverage.
It flags a map cell if all 1024 pixels are RGB black in every overlapping
shot, except where the server identified a closed void. It cannot verify
the chronological order of renamed images or detect partly obscured
objects. Inspect the screenshots as well.

Append fixed town shots to the generated tour in `photos.json`, for example
`["dungeon", [52,140,3], [66,150,1]]`. Check the per-frame `PHOTO` lines
for ordering since a different world can generate different rooms.

The camera now defaults to full visibility. The local lobby viewer has
`see_in_dark = 100` and lighting plane alpha zero. Check the `CAMERA` log
and the actual PNGs. The camera enables the usual icon-update subsystem
in the test lobby. NPC outfit timers run there, but the game normally
draws queued clothing layers only from round setup onward. Retake old
frames showing undressed NPCs before judging their equipment.
For tours entirely within Hamlet city and smallforest, the camera also
uses an RGB multiplier of 1.6 in Dream Seeker. Check for `INSPECTION shadows=1`.
Black pixels stay black. Keep `--check-center` enabled and recapture
missing tiles. Use `tmp/production/native-colors` for the original
sprite palette. The explicit `tmp/production/inspect-shadows` flag still
uses 2.0 for particularly dark sprites, including on mixed tours. For normal lighting, create an empty
`tmp/production/game-lighting` file before connecting. It overrides both
inspection flags. Keep these images in a separate set. Only this pass
can be used to judge placement and light levels of candles and torches.

### Find gaps in the city, forest or shared maps

Use a fresh survey to make `surfaces.csv` with `audit_surface_visibility.py`
and `fixtures.csv` with `audit_fixtures.py`. Keep the camera coordinates
of verified, current city screenshots as a JSON array of [x,y,z] triples.
Omit `--seen` to start a new inspection. Do not include outdated views of
edited rooms in the list. From the repository root, for example,

```powershell
python tools/map_audit/plan_hamlet_views.py tmp/survey/surfaces.csv tmp/survey/fixtures.csv --seen tmp/survey/verified.json --out tmp/survey/photos.json
```

For the three forest levels use the loaded forest survey. This mode targets
interiors, dungeon floors, camps, machinery and structures outside the
wild scenery. It skips scattered dirt caches, rocks, webs and vegetation.
Pass station-relative camera coordinates (Z8–10) in `--seen`. The output
also uses Z8–10, corresponding to local forest Z1–3.

```powershell
python tools/map_audit/plan_hamlet_views.py --forest tmp/survey/forest.jsonl --out tmp/survey/forest-photos.json
```

For a packed map use its local survey file, the matching `packed.json`
described below and the actual first station Z from the SURVEY log.
Keep the survey filename unchanged. For example, when the station starts
on world level two, run

```powershell
python tools/map_audit/plan_hamlet_views.py --packed tmp/survey/vl_manor.jsonl --bounds tmp/survey/packed.json --station-start 2 --seen tmp/survey/manor-seen.json --out tmp/survey/manor-photos.json
```

The planner checks for repeated, missing and out-of-bounds cells. It
targets indoor floors and mapped sites including furniture, lights,
living mobs and loose items. It ignores scenery such as trees and rocks.
Both `--seen` and the output use world X/Y and station-relative Z.
Check the loader offsets again before using the plan in another round.

The planner creates a new file without overwriting an existing queue.
Copy the resulting file to `tmp/production/photos.json` in a separate
camera test world. It reserves a one-tile margin on each side of the
21×17 view for shifted sprites. Check the source PNGs and any changed
rooms again. Geometric coverage alone says nothing about occlusion,
areas without fixtures, other maps, or playability.

### Vigil and cistern

Hamlet uses a separate 15×15 hall in the existing skeleton room slot.
Check a natural generation with `hamlet_dungeon_test.dm` and
`audit_dungeon_routes.py`. Each generated hall should have four accessible
entrances and a connected upper gallery. Rockhill keeps its own template.

To reproduce the door problem without rerolling worlds, use the following
command from the repository root with a **fresh separate test copy** of
the server and maps. It places the hall and cistern in sequence beyond
the city ladder in that copy, replacing the normal random opening.

```powershell
python -m tools.map_audit.prepare_hamlet_gallery $testRoot
```

Include `tools\map_audit\hamlet_gallery_test.dm` only in this test DME.
Do not include the ordinary opening test. Run offline without clients.
Require `GALLERY retrieved`, `GALLERY returned 99,115`, both side exits,
an upper landing at 99,127, and `GALLERY complete` with zero errors.
The test moves a server character and uses the door and container handlers.
It does not simulate combat.

For comparison photos, use two other test copies with the camera include
instead of the movement test. Run the same preparation command with
`--camera --original` for the shared layout and `--camera` for the Hamlet
version. These passes use the same seven views.

Check every non-void tile in a set of full-visibility frames against
the survey from the same run. Start the watcher before the daemon. Retain
the capture directory including `frames.jsonl`, original PNGs, survey
JSONL files and the packed bounds used at startup. For example, with
station start 2 and a wide series covering the six linked maps, run

```sh
python tools/map_audit/check_hamlet_coverage.py tmp/production/capture --packed tmp/production/packed.json --station-start 2 --maps dream vl_manor banditmountain lichlair wretchfort centcom --out tmp/coverage.csv
```

For a dungeon atlas use `--maps dungeon` and omit `--packed`. Use the
station start reported in the survey log. The checker reads every accepted
frame and picks a nonblack 32 px tile with the largest available margin.
It reports local coordinates and fails if a non-void tile is absent or
black in every shot. Only `/turf/closed/void` is excluded. Open space,
walls and grilles are checked. Inspect failures in Dream Seeker before
taking more photos. A visible background can still hide a missing object.
The check does not change player vision or modify the PNGs.

The survey can also capture shared maps. Supply `tmp/production/packed.json`
in the test world with entries of the form
`"map_name": [x_offset, y_offset, first_world_z, width, height, levels]`
inside a JSON object. Use the actual loader offsets from that boot, subtracting
one from each world x and y origin. World z starts at one. Allowed names are
`banditmountain`, `vl_manor`, `lichlair`, `wretchfort` and `centcom`. The
output coordinates start at (1,1,1) for each map. Camera z instead uses
the offset from the first station level plus one, including zero for CentCom
when the station starts on world level two.
