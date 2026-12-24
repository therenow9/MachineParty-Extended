# Machine Party: Extended

[![Eight players in the wheat field, in More Cosmetics' hats and glasses, under the Machine Party: Extended logo](images/thumb_1280.jpg)](https://youtu.be/rwQyxxX0Bdo)

### [⬇ Download Machine Party: Extended](https://github.com/therenow9/MachineParty-Extended/releases/download/v1.4.0/Machine-Party-Extended-1.4.0.zip) (7.4 MB)
### [⬇ Download with GameCube Controller Support](https://github.com/therenow9/MachineParty-Extended/releases/download/v1.4.0/Machine-Party-Extended-1.4.0-with-GameCube.zip) (7.6 MB)

**[▶ Watch the trailer](https://youtu.be/rwQyxxX0Bdo)** · **[How every minigame scores](https://therenow9.github.io/machine-party-scoring/)**

[All downloads](https://github.com/therenow9/MachineParty-Extended/releases/latest), including each mod on its own.

Up to 8 players in Machine Party, on one couch or online, with fixes aimed at local split-screen play. **Version 1.4.0,** built for [MachinePartyModLoader](https://github.com/Krunk-theduck/MachinePartyModLoader) (MPML).

It comes with [Better Couch Lobby](mods/README.md#better-couch-lobby) and [More Cosmetics](mods/README.md#more-cosmetics), so you don't need to install either one separately. Each is also on Nexus Mods on its own: [Better Couch Lobby](https://www.nexusmods.com/machineparty/mods/15), [More Cosmetics](https://www.nexusmods.com/machineparty/mods/16). [Offline Bots](#playing-with-bots) isn't included, but it's fully supported: add bots to a couch game, or try Extended with nobody else around.

AI assisted: written with Claude (Anthropic's AI model) under my direction and tested by me in the game.

## Screenshots

<img src="images/shot_chairs.png" width="49%" alt="All eight players in the waiting room, in More Cosmetics' hats">
<img src="images/shot_lobby.png" width="49%" alt="The local lobby with 8 seats and a Polaroid of each player">
<img src="images/shot_online.png" width="49%" alt="The online lobby at 8 players: your Polaroid large at the top left with the hat, glasses and suit rows, everyone else's down the right">
<img src="images/shot_firearm_factory.png" width="49%" alt="Firearm Factory at 8 players, with workbenches along the walls">
<img src="images/shot_wheat_field.png" width="49%" alt="Eight players in a row in the wheat field">
<img src="images/shot_names.png" width="49%" alt="The couch lobby's name screens with saved names under the pencil">
<img src="images/shot_chinese.png" width="49%" alt="The couch lobby with the game set to Simplified Chinese">

## What it adds

- **All 15 minigames at up to 8 players:** [the full list](#the-minigames) of what changes in each is below. With 1 to 4 players, on the couch or online, every minigame plays as in the game.
- **Layouts for 5 or 6 players,** not only for 8: [Debris Platforms](#debris-platforms) has six decks, [Firearm Factory](#firearm-factory) six workbenches and [Table Manners](#table-manners) six places, three a side. On the couch the split screen is 3 columns at 5 or 6 players, and 4 at 7 or 8.
- **An outfit picker in the online lobby,** from the Better Couch Lobby it comes with: your character large at the top left with hat, glasses and suit rows under it, everyone else's down the right, so a big room needn't wear the same thing twice. Players with Better Couch Lobby see each change at once; players without it see them a moment later when the host has Better Couch Lobby, and otherwise the outfit you joined in.
- **8 seats in the local lobby,** in a wider room that fills the screen, and eight player cards side by side along the bottom.
- **An 8-slot session intro.** With 5 to 8 players, every player's tube goes into its own socket and every name lights on its own bar.
- **The wheat field with 5 to 8 players.** Players 5 to 8 start in a second row, in the gaps, so everyone stays in view.
- **A cleaner split-screen HUD.** No device list, and at 5 to 8 in Chisel Gauntlet, The Filter and Inside Job each screen's tag is just the player's name.
- **Faster split screen.** Views nobody could see are no longer drawn, and at 5 to 8 Chisel Gauntlet's and Inside Job's split-screen shadows cost about half the work. In Inside Job's split screen at 5 to 8, each flashlight's glow around the hand casts no shadow; the beam still does.
- **EXTENDED on the title screen,** in green down the right edge of the logo.
- **Chinese, Simplified and Traditional, and Spanish, Spain's and Latin America's:** with the game set to any of them, Extended's own text is in that language too: the lobby cards, The Filter's scoreboard, Duck Hunt's hunter lines and HUD, and the online refusal messages.
- **Six of the game's own bugs fixed.** In every room, also one with players without Extended: leaving Debris Platforms while a deck is blinking no longer freezes the game, leaving any minigame as its 3-2-1 countdown ticks no longer crashes it, a Spine Breaker spider thrown into a pillar no longer stalls the round, and a double press of Host, Local or Customization in the main menu no longer crashes it. When the host runs Extended, a player who rejoins the online lobby quickly, or whose join reaches the host twice, no longer gets a second seat. And on the couch, Duck Hunt's round counter no longer reads "Round 2/1".
- **One more of the game's bugs fixed at every player count, while every player runs Extended:** in Table Manners, a caught player who empties their plate before the coach pulls the trigger is safe, and his gun jams. Otherwise they're shot and fall. In the game a player who finished in that moment scored, but was shot anyway, and could be left sitting up under the blood.

## Playing with bots

[Offline Bots](https://github.com/Ghostx10742/MachineParty-Bots) by Ghostx10742 isn't in the zips, but Machine Party: Extended fully supports it. Install it from its own page, beside `machine_party_extended` in `<game>/mods/`, to fill the couch lobby's empty seats with bots, up to 8 players in all: extra players for a smaller group, or a whole match to try Extended with nobody else around. Every couch test of ours runs with its bots in the seats (Offline Bots 2.0.0). It plays on the couch only.

- **Its BOTS screen works with a controller:** the first player's pad, GameCube pads included, moves on it, A presses and B closes it. While it's open the lobby waits behind it.
- **Bots keep their seat's place** in every minigame, as players do.
- **On the split screen,** a bot's view follows it in The Filter and Inside Job, and a bot hunter's view in Duck Hunt follows its aim and zooms when it scopes in.
- **A controller that disconnects during a couch minigame** plays again with Offline Bots installed too: plug it back in, then press and release A.
- Bots wear the game's own hats and glasses, not More Cosmetics'.

## The minigames

Each change is measured against the game's own minigame, and applies at 5 to 8 players unless a line says otherwise. **With 1 to 4 players, on the couch or online, every minigame is the game's own,** apart from the bug fixes above, Chisel Gauntlet's stick steering and Duck Hunt's smaller look-speed prompt. Couch and online games play the same versions, unless a line says otherwise. [Machine Party scoring](https://therenow9.github.io/machine-party-scoring/) has every minigame's points at 1 to 4 and at 5 to 8, with examples. While anyone in the room lacks Extended, every minigame is the game's own, apart from the bug fixes above ([Online play](#online-play)). In any minigame, a player who leaves before a round starts no longer ends it.

### Chisel Gauntlet

- **5 to 8 players:** extra seats between the game's four, at 45 degrees, each with its own desk and sign. The shotgun checks the seats in order around the circle.
- **On the couch at 5 to 8:** the split screen is 3 columns at 5 or 6 players, and 4 at 7 or 8. Each player's name sits at the top left of their screen at two-thirds of the game's size, clear of the cube.
- **The memorise phase at 5 to 8:** the other players are hidden while you memorise, and the camera at an added seat swings toward its screen.
- **Cubes follow the stick on screen,** diagonals included, at any player count: a controller press moves to the nearest uncut cube that way as your screen shows it. Mouse and keyboard are unchanged.
- **Scoring:** the game's own.

### Debris Platforms

- **Eight decks at 7 or 8 players.** They stand on one ring, and each player has a deck of their own. Debris drops over each player's deck. 1 to 4 players keep the game's four.
- **Six decks at 5 or 6 players.**
- **On the couch at 5 to 8: a fairer view from the back seats.** The decks spread out sideways in a flatter oval, with the crushers above the camera.
- **A crusher that slams down over a deck whose player is still in fades,** half a second later, to 30% opacity, and still blocks debris and players. Whether it hides a deck is judged from the camera (online, each player's own). Half a second after the last player it hides is out, it turns solid again.
- **Rocks reach the far side at 5 to 8.** A throw at an opponent you face is made stronger, up to 1.75 times, when the game's throw would fall short. Its direction never changes, and short throws stay as they were.
- **Debris keeps coming to the end of the round.** The game has 40 cubes for its 4 decks; Extended has 10 for each player, so 50 at 5 players and 80 at 8. As in the game, a cube comes back only once it falls off the decks, so cubes left on a deck whose player is out stay there, and late in a long round the drops slow down as the game's do.
- **Every deck gets its turn.** Each drop starts at the next deck along, so when the cubes run short no deck is always the one left out.
- **Online, fewer cube updates:** the host sends a resting cube again only every half second, not every frame, while every player runs Extended.
- **Scoring:** the game's own, unless someone leaves mid-round: the survivor then still scores two more than the last out.

### Duck Hunt

- **The round counter reads Round 1/2, then Round 2/2,** at every player count. The game's reads "Round 2/1" on the couch: it shows Duck Hunt as 1 round, then plays 2.
- **Hunters:** 2 at 6 to 8 players, standing 4 m apart; 1 below that. Each player hunts once, so 6 players play 3 rounds, and 7 or 8 play 4.
- **7 players' last round** has a lone hunter with 18 rounds and faster fire; the countdown's "1" warns HUNTER GREATLY BUFFED.
- **Ducks:** the game's 3 start points, then up to 4 more just behind them, as many as the round needs.
- **The hunter's gun by player count** (2 to 4 players keep the game's):

  | Players | Magazine | Time between shots |
  | --- | --- | --- |
  | 5 | 12 | 0.92 s |
  | 6 | 7 | 1.88 s |
  | 7 | 8 | 1.30 s |
  | 8 | 10 | 1.30 s |

- **Aim:** a shot from the hip spreads within an 8-degree cone; a scoped shot is exact.
- **The countdown** is the game's own. Online, the reveal is the game's own line, or "X AND Y ARE THE HUNTERS." for two.
- **On the couch:** ducks on the left half of the screen, hunters on the right, two hunters in quarters, each view tagged with its players' names. The hunters' prompts fit inside their own screens, at any player count. With Offline Bots installed, a bot hunter's view follows its aim and zooms when it scopes in, at any player count.
- **A stuck duck** that holds a direction for 3 seconds without moving is put back 1 m.
- **Scoring: changed.** Ducks that escape score by order, 2 apart, with the first highest. Ducks that are shot score by order too, 2 apart, with the first shot scoring 0. Hunters score 2 per duck shot, plus the damage on any duck that escaped, and 2 more each when every duck is shot, as the game's +1 does at 1 to 4. The minigame's scores count half towards the session total (0.4 at 5 players, 0.6 at 6), so it weighs as much against the other minigames as the game's own does at 4.

### Firearm Factory

- **Eight workbenches at 7 or 8 players.** Each player has a bench of their own and starts in front of it. 2 to 4 players keep the game's room.
- **Six workbenches at 5 or 6 players.**
- **The workbenches stand along the walls at 5 to 8,** so it is clear whose is whose. Some props make way.
- **Twice the parts at 5 to 8:** 52, not 26.
- **A part can't be dropped onto another player's workbench.** A neighbour's bench no longer gets in the way of using yours.
- **Nobody starts stuck:** a player who starts inside a desk or wall is moved out.
- **Scoring:** the game's own.

### Forklift Certified

- **8 bays at 5 to 8 players,** one each: the game's four, and four at the middle of the edges.
- **A bigger yard at 5 to 8.** The warehouse grows 1.3 times in width and depth, and the camera pulls back. The bays, forklifts and crates keep their size. 2 to 4 players keep the game's yard.
- **Every counter is in front of its bay, facing the camera,** with bigger digits at 5 to 8.
- **Crates:** as many as in the game, two per player up to 10, placed in the free space in the middle, clear of the counters.
- **Scoring:** the game's own at one player per bay.

### Inside Job

- **8 starting spots.** The game shuffles them among the players.
- **The syringe can always be found.** One syringe, as in the game; but it now turns up with at least two reachable containers still unsearched, and the two in the sealed room are no longer searchable.
- **Eight "alive" icons** in place of four.
- **Before the hunt, no one can stab.** Online, a search's result goes only to the player who searched.
- **A shorter hunt:** the countdown after the syringe is found is 45 seconds at 5 or 6 players and 30 at 7 or 8, in place of the game's minute.
- **On the couch:** each screen has its player's name tag; the split screen is 3 columns at 5 or 6 players, and 4 at 7 or 8. The hunt hides every name over a head, the syringe holders' too, as it does online.
- **Scoring:** the game's own totals.

### Lethal Rebound

- **8 starting spots:** the game's four, and four between them on the same circle.
- **Unchanged:** the roombas and how often they come.
- **Scoring:** the game's own, unless someone leaves mid-round: the survivor then still scores two more than the last out.

### Minefield

- **Starts for each player at 5 to 8,** worked out from the game's four.
- **A corridor 1.2 times wider at 5 to 8,** with its walls and art. The mined area grows with it, 16 m to 19.2 m, at the same density.
- **Scoring: changed.** Everyone scores by order: the first to die 0, the next 1, and so on, then the finishers, with the first to finish highest. Finishing at full health adds 1. The game's points for halfway and for finishing first are gone. The minigame's scores count 0.9 towards the session total.

### Smoke Break

- **Up to 8 seats at 5 to 8 players,** the same 8 seats at every count with gaps where players are missing, each on the bench, the round seat in the corner or a crate, with the revolver, deaths, blood and crates to match.
- **Name tags at 80% of their size** at 5 to 8 players, so long names don't overlap.
- **Players 5 to 8 toss their cigarette butt** when they finish, as players 1 to 4 always did, looking the way the nearest of the game's four seats looks.
- **Unchanged:** the 30-second countdown, and how the revolver picks its target.
- **Scoring: changed.** Finishers score by order: the first as many points as there are players, plus 1; the second one less than the number of players, the third two less, and so on. Anyone who doesn't finish scores 0. The minigame's scores count 0.45 towards the session total, so it weighs as little as the game's own 2, 1 and 1 at 4.

### Spine Breaker

- **More places to start:** a pool of up to 25 points, with players at least 4 m apart where they can be.
- **A second spider at 6 to 8: a black widow.** It is near black with a faint red hourglass on its back, so you can tell the two apart at a glance, on the floor and on a victim's back. It is 1.2 times as fast, has a 15-second fuse (the first spider's is 20), and waits 2 seconds after a kill (the first waits 3). The kill that leaves two players alive retires that spider.
- **Prey:** each spider prefers someone no other spider is hunting, and skips anyone holding a spider. While chasing, a spider switches to a player who comes 3 m nearer than its target; its first target is still picked at random. When a player gets a spider on their back, the other spider leaves them at once, and for 1 second after they throw it off, the other can't chase or grab them (a spider thrown at them still latches on).
- **Throws:** only walls block a throw, not a player or spider in front of you. A spider stuck inside a pillar after a throw drops to the floor, at any player count.
- **Scoring:** the game's own, unless someone leaves mid-round: the survivor then still scores two more than the last out.

### Stable Footing

- **Spawns only.** At 5 to 8 players the extra starts sit on tile centres, the eight filling the central block. The grid is the game's own.
- **Scoring:** the game's own.

### Table Manners

- **Eight places at 7 or 8 players,** four a side. At 7 one place stays empty with its chair, as the game's fourth does at 3. 1 to 4 players keep the game's table.
- **Six places at 5 or 6 players,** three a side. At 5 one place stays empty with its chair.
- **The places are spaced evenly along the table at 5 to 8,** the game's four and their chairs moved too, with the plates across from each other as in the game, so no player's hands reach a neighbour's knees and a player who falls face down doesn't hide the next plate (a wide brim, such as the sombrero's, still covers part of it at 8).
- **No stray peas on the table at 5 to 8.** The game's are laid for its four places, and some showed under the moved plates. 1 to 4 players keep them.
- **Empty your plate in time and the coach's gun jams,** at every player count while every player runs Extended. A caught player can keep eating while he draws. If their plate is empty when he pulls the trigger, or their last bite is on its way to their mouth, it clicks, he racks the slide, and they're safe. This follows the game's own scoring, where a plate emptied before the shot counts even if the coach then shoots.
- **The coach can catch two in one glance** in a round that starts with 6 or more players, however many are still eating. He takes both, back to back, in one motion, each with their own shot or jam: his arm swings straight from the first player to the second. At seats 5 to 8 he aims at the player in that seat, and where a player sits within his reach he draws the gun back. A round that starts with 5 or fewer keeps the game's own rule.
- **Scoring: changed.** Everyone scores by rank: players shot before halfway lowest, in the order they were shot, then players shot after it, then the finishers, with the first to finish highest and 1 more. The game's points for halfway are gone. The minigame's scores count three quarters towards the session total, as the game's top score of 3 is three quarters of a normal minigame's.

### The Filter

- **Eight stations at 5 to 8 players,** 45 degrees apart, every second one 2 m further out, with shorter conveyors. The room's walls and the incinerator are hidden. 2 to 4 players play the game's stations and rounds.
- **Four rounds at 5 to 8.** Up to two players go out in a round: at 8 players 2, 2, 2, 1; at 7 players 2, 2, 1, 1; at 6 players 2, 1, 1, 1; at 5 players one a round. A tie at the cut goes by that round's wrong sorts: whoever sorted more parts wrong goes out. Players tied on wrong sorts too are all saved, so the match runs a round longer, and players who scored zero go out at random, as in the game. A line under the board names the tie and each tied player's wrong sorts. Each crush gets its own camera shot, and every screen turns to the right console.
- **A parts board at 5 to 8:** one small line across the top at each round's end ("SCORE", with "OUT" for players knocked out), since each player sees only their own station's screen.
- **On the couch at 5 to 8:** each station has its own light, all alike. The split screen is 3 columns at 5 or 6 players, and 4 at 7 or 8. Each view slides sideways to bring the counter in from the tile's edge, and at 5 or 6 it is framed as at 8, so no neighbour stands beside your console.
- **Scoring:** the game's own, the lower score of a pair placing lower.

### Tunnel Hazard

- **Starts for each player at 5 to 8:** the game's four, with more between them.
- **Unchanged:** the nooks.
- **Scoring:** the game's own, unless someone leaves mid-round: the survivor then still scores two more than the last out.

### Wrong Way

- **Eight lanes at 5 to 8 players,** in one room: narrow strips either side of the game's lanes, with the screens split per lane.
- **A divider between every two lanes at 5 to 8:** the game's steel side, a black handrail in the game's style, and dirty glass between them. The rail is knee-high, so nobody is hidden behind it.
- **Climbers run with their arms free at 5 to 8:** the low rails are out of their reach. 2 to 4 players keep the game's handrails and the grip.
- **Unchanged:** the escalators' speed.
- **Scoring:** the game's own.

## Requirements

- A legitimate Steam copy of Machine Party, v2.1.2 (Steam app 4108000). Pirated copies are not supported, and piracy is strictly prohibited.
- [MachinePartyModLoader](https://github.com/Krunk-theduck/MachinePartyModLoader) v3 or newer, installed and run once.

## Install

1. Download `Machine-Party-Extended-<version>.zip` from the [Releases page](https://github.com/therenow9/MachineParty-Extended/releases). If you use GameCube controllers on a USB adapter, get `Machine-Party-Extended-<version>-with-GameCube.zip`, which also has [GameCube Controller Support](mods/README.md#gamecube-controller-support).
2. Extract the zip into `<game>/mods/` (`<game>` is the folder with `Machine Party.exe`), so its one folder, `machine_party_extended`, sits directly in `mods/`.
3. **GameCube controllers:** set the adapter to PC mode, and don't install Mayflash's own Windows driver: it crashes Steam. If the adapter shows up as extra controllers, see [Adapter setup](mods/README.md#adapter-setup).
4. **Optional, for bots: [Offline Bots](https://github.com/Ghostx10742/MachineParty-Bots).** It isn't in the zips: install it from its own page, so its folder sits in `mods/` beside `machine_party_extended`. It fills the couch lobby's empty seats with bots, up to 8 players in all ([Playing with bots](#playing-with-bots)).

To check it loaded, look for `mp8_support: [READY]` in the game log; if it doesn't load, the game log says why. To update, replace the folder with the new zip's; your outfits, saved names and settings are kept. To uninstall, delete `mods/machine_party_extended`.

## Online play

Machine Party: Extended players need the same version as each other. The main menu shows it after the game version in the bottom corner (`v2.1.2+mp-extended-1.4`); a player on another version is refused, and the game says which versions differ, so update together.

Players without the mod can join a Machine Party: Extended room, and Extended players a room without it, while it has 4 players or fewer. Rooms of 5 to 8 need Extended for everyone. While anyone in the room lacks Extended, every minigame plays as the game's own (apart from Extended's fixes for five of the game's own bugs), the lobby has the game's 4 seats, and a 5th player is refused. A player joining or leaving counts from the next minigame.

## Known limitations

Most of these come from mixed lobbies, where some players have Extended and some play the vanilla game. Extended is built to work with vanilla players in lobbies of up to 4, but for the best experience we highly recommend that everyone installs it, even with 4 players or fewer.

- **5 to 8 players need Extended for everyone.** While anyone in the room lacks it, the room holds 4 and a 5th player is refused.
- **Extended's improvements at 4 players or fewer need it too.** A player without it sees the vanilla game, and some fixes, such as the coach's gun jamming in Table Manners, are off for the whole room until everyone has Extended.
- **Players without the mod can't see the new cosmetics.** They see More Cosmetics' items as no hat, no glasses and a blue suit, so to them everyone in one of the mod's suit colours is blue. The game's own hats, glasses and colours show as usual, the Rubik's cube included.
- **When a vanilla player hosts, vanilla players, the host included, see your outfit as you joined.** Changes you make in the online lobby's outfit picker reach them only through a host with the mod. Players with the mod see every change either way.
- **When an Extended player hosts, vanilla players do see outfit changes,** a moment later, but each change puts their controller's cursor back on the lobby's Back button.

## Known issues

- **The game freezes when a controller is unplugged,** on some PCs, and stays frozen until it's closed. It happens on the game without any mods too, so it isn't Extended's: on the PC we found it on (with an 8BitDo receiver), removing Windows' registration of that controller fixed it. To try it, close the game, open the Registry Editor and go to `HKEY_CURRENT_USER\System\CurrentControlSet\Control\MediaProperties\PrivateProperties\Joystick\OEM`. Delete the key named after the controller, `VID_xxxx&PID_yyyy` (its IDs are under the controller's Hardware Ids in Device Manager; an 8BitDo receiver's start `VID_2DC8`). Right-click it and Export first if you want a copy. If the same key is under `HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\MediaProperties\PrivateProperties\Joystick\OEM`, delete it there too (that needs an administrator account). Then plug the controller in again: Windows makes a fresh key.

## Building from source

Machine Party: Extended's part of the repository, `extended/`, holds `.patch` files, not game code. You need your own copy of the game. From `extended/`:

1. Recover the game's scripts into `src/` with GDRE Tools 2.6.4 ([`extended/docs/BUILD.md`](extended/docs/BUILD.md)).
2. `pwsh -File tools\apply_patches.ps1 -Force`
3. `pwsh -File tools\build.ps1 -CompileOnly` (needs the Godot 4.7.2 editor)
4. `pwsh -File tools\build_mpml_mod.ps1 -Out dist\<build>\mp8_support -Godot <Godot console exe> -OriginalPack <vanilla Machine Party.pck>`

`src/`, `patch/` and `patch_gdc/` contain game code and are never committed.

## License and credits

The project's own work is under the MIT license (`extended/LICENSE`). `extended/NOTICE` says what that covers and what it can't. Machine Party: Extended is built on [Machine Party Overtime](https://github.com/DarkJadeStone/MachineParty-Overtime) 1.7 by DarkJadeStone, and its versions of Wrong Way, Forklift Certified, Inside Job and Firearm Factory on [machine-party-8p](https://github.com/Binary1936/machine-party-8p) by Binary1936 and contributors; `extended/NOTICE` has the full credit.

Special thanks to DarkJadeStone, for Machine Party Overtime and its Chinese translations, which Extended's Chinese builds on; Binary1936, for machine-party-8p; and Mike Klubnika and GDeavid, for Machine Party. Thanks also to Krunk-theduck, for [MachinePartyModLoader](https://github.com/Krunk-theduck/MachinePartyModLoader), and Ghostx10742, for [Offline Bots](https://github.com/Ghostx10742/MachineParty-Bots).

This is an unofficial community mod. It is not affiliated with or endorsed by the developer or publisher of Machine Party.
