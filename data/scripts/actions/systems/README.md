# Boss room with instances

This README explains the example boss room in `boss_room.lua`.

The script exists to test and demonstrate the server's instance system. It is not a generic boss room that you can copy without reviewing the positions.

## What this room does

This boss room creates a separate instance for each entry through the lever.

That means:

- players inside the same `instanceId` can see each other;
- players in a different `instanceId` cannot see each other;
- every valid use of the lever creates a new instance;
- the boss spawns inside the instance that was created;
- the exit teleport with the correct `EXIT_AID` cleans up the instance and resets the player's `instanceId` to zero.

If a player cannot see another player who is in a different instance, that is not a bug. It is the correct behaviour of the system.

## How entry works

To enter, the player must stand on one of the `PLAYER_TILES` and use the lever with the `LEVER_AID`.

Entry flow:

- the script checks that the player who used the lever is on one of the `PLAYER_TILES`;
- it blocks entry if the player is already inside an instance;
- it collects every player standing on the `PLAYER_TILES`;
- it checks the boss cooldown for each player;
- it creates a new `instanceId` using `instanceCounter`;
- it registers the instance area with `Game.registerInstanceArea(instanceId, INSTANCE_FROM, INSTANCE_TO)`;
- it sets the same `instanceId` on every player found on the tiles;
- it teleports the players to `PLAYER_DEST`;
- it creates the boss at `BOSS_POS` using the same `instanceId`;
- it registers the `BossRoomBossDeath` death event on the boss it created.

The boss belongs only to that instance. Players outside it, or in another instance, must not see this boss.

## How exit works

The exit teleport must have the `EXIT_AID` set on the map.

When a player steps on the exit teleport:

- the script reads the player's current `instanceId`;
- it calls `cleanupPlayerInstance(player)`;
- it removes the monsters and summons of that instance;
- it calls `Game.unregisterInstanceArea(instanceId)`;
- it teleports the player to `Position(1054, 1000, 7)`;
- it sets the player's `instanceId` to `0`.

This flow is important. If the `EXIT_AID` is wrong, the player can leave the room visually without the instance being cleaned up correctly.

## Logout and login inside the area

The script also registers logout and login events.

If a player logs out inside the instance area, the logout event:

- cleans up the player's instance;
- teleports the player to the town temple;
- sets `instanceId` to `0`.

If a player logs in inside the instance area, the login event:

- registers the `BossRoomLogout` event again;
- sends the player to the temple;
- makes sure `instanceId` goes back to `0`.

This prevents a player from being stuck inside an old instance.

## How to create another boss room

It is not enough to change `LEVER_AID`, `EXIT_AID` and `instanceCounter`.

For another boss, review all of these:

- `BOSS_NAME`: the exact name of the monster;
- `BOSS_POS`: the position where the boss spawns;
- `PLAYER_DEST`: the position where the players land inside the room;
- `INSTANCE_FROM`: the starting corner of the instance area;
- `INSTANCE_TO`: the ending corner of the instance area;
- `PLAYER_TILES`: the tile positions in front of the lever;
- `LEVER_AID`: the action id of the lever on the map;
- `EXIT_AID`: the action id of the exit teleport on the map;
- the exit teleport's destination inside the script;
- `COOLDOWN_TIME`, if you want a different cooldown;
- `instanceCounter`, or a unique starting range so it does not clash with another boss room.

If you copy the script and forget an old position, the boss room can look broken even though the instance system works correctly.

## Things to check in the map editor

Checklist for the map:

- [ ] put the correct `LEVER_AID` on the lever;
- [ ] put the correct `EXIT_AID` on the exit teleport;
- [ ] check the exit teleport's destination;
- [ ] do not put the destination on top of another teleport or movement;
- [ ] do not duplicate an action id on another lever or another script;
- [ ] check that `INSTANCE_FROM` and `INSTANCE_TO` cover the whole room;
- [ ] check that `BOSS_POS` is inside the instance area;
- [ ] check that `PLAYER_DEST` is inside the instance area;
- [ ] check that the `PLAYER_TILES` are outside the room or in the correct entry area;
- [ ] do not reuse the same `instanceCounter` or range in another copied script.

## Common false bugs

Some behaviours look like bugs but are usually configuration or expected instance behaviour:

- if the player leaves through the correct exit teleport, the instance is reset;
- if the player logs out inside the instance area, they are sent to the temple on logout/login;
- if a developer copies the script and forgets old positions, the player can end up in the wrong place;
- if the `EXIT_AID` is wrong, the instance may not be cleaned up;
- if the teleport destination is wrong, the player can seem stuck or broken;
- if two scripts use the same action id, the server may run the wrong flow;
- if two scripts use the same `instanceCounter` range, `instanceId` values can clash;
- if `INSTANCE_FROM` and `INSTANCE_TO` do not cover the whole room, part of the boss room can end up outside the instance;
- if `BOSS_POS` or `PLAYER_DEST` fall outside the registered area, the visual behaviour can confuse testing.

## Current configuration of the example

Current values in `boss_room.lua`:

```lua
local LEVER_AID = 8890
local EXIT_AID  = 1004

local BOSS_NAME = "Gaz'Haragoth"
local BOSS_POS  = Position(1058, 955, 13)

local PLAYER_DEST = Position(1064, 955, 13)

local INSTANCE_FROM = Position(1045, 947, 13)
local INSTANCE_TO   = Position(1068, 965, 13)

local COOLDOWN_TIME = 3600
local instanceCounter = 30000
```

Current entry tiles:

```lua
local PLAYER_TILES = {
    Position(1091, 955, 13),
    Position(1092, 955, 13),
    Position(1093, 955, 13),
    Position(1094, 955, 13),
    Position(1095, 955, 13),
    Position(1096, 955, 13),
    Position(1097, 955, 13),
    Position(1098, 955, 13),
    Position(1099, 955, 13),
    Position(1100, 955, 13),
}
```

Current destination of the exit teleport:

```lua
local dest = Position(1054, 1000, 7)
```

## Final checklist for a new boss

- [ ] I copied the script under a different name
- [ ] I changed `BOSS_NAME`
- [ ] I changed `BOSS_POS`
- [ ] I changed `PLAYER_DEST`
- [ ] I changed `INSTANCE_FROM` and `INSTANCE_TO`
- [ ] I changed `PLAYER_TILES`
- [ ] I changed `LEVER_AID`
- [ ] I changed `EXIT_AID`
- [ ] I set up the lever on the map
- [ ] I set up the exit teleport on the map
- [ ] I used a different `instanceCounter` or range
- [ ] I tested entry, exit, logout and cooldown
- [ ] I checked the console and `data/logs/server.log`
