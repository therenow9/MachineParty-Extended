# Changelog

## 1.4.0 (2026-12-24)

Extended 1.4.0 comes with Better Couch Lobby 1.3.2, More Cosmetics 1.2.2 and, in the `-with-GameCube` zip, GameCube Controller Support 1.2.0 (unchanged).

- **The version is `mp-extended-1.4`.** Players on 1.3.5 and 1.4 can't join each other; players without Extended still can, at 4 or fewer.

**Changed:**

- **Wrong Way at 5 to 8: eight real escalators.** Every lane now has a divider on both sides, with the game's own steel side, a black handrail that loops round at the end like the game's, and dirty glass between them. The walls between the game's four escalators no longer show between the steps, and the fence and rock on both sides moved out to make room. The lanes, the camera and the scoring are unchanged, and 2 to 4 players keep the game's own escalators.
- **Forklift Certified at 5 to 8: eight matching bays, every counter in front.** The four added bays are now the game's own sunken bay, and the game's four are back at their real size. The left and right middle bays' counters no longer lie sideways at the edge: every counter is in front of its bay, facing the camera, with bigger digits. Crates start clear of the counters. The yard, the camera and the scoring are unchanged, and 2 to 4 players keep the game's own yard.
- **A wider lobby room, on the couch and online.** The walls and floor now fill the screen, with no black at the sides and bottom, and the seats are spread out so every player can be seen. Online, the seats stay clear of the outfit picker and the Polaroids. A room with a player who doesn't have Extended keeps the game's own room.
- **Online, players without Better Couch Lobby see outfit changes too, when the host has it.** A change made in the online lobby's outfit picker, by the host or by any player with Better Couch Lobby, now reaches players without the mod a moment later, in the room and in the match: the host passes it on through the game's own calls. Before, they kept seeing the outfit you joined in. In a room whose host doesn't have Better Couch Lobby, they still do.

**Fixed:**

- **Debris Platforms at 5 to 8: no more freeze when a crusher first turns see-through.** The graphics driver prepared the see-through crusher the first time one was drawn, half a second after a slam, which could stop the game for a second or two. That now happens while the minigame loads, before the round card. A load that has to prepare it takes about that much longer; every other load is as quick as before.
- **Minefield: the "Round x of y" card appears with its sound when players wear More Cosmetics' suit colours** (More Cosmetics 1.2.2). Minefield uses a suit texture of its own, and each colour was painted onto it as the card started, about 0.3 s a colour, so with seven colours the card came 2 seconds late. The colours are now painted in the background when they are picked.
- **No more short stall in the lobby the first time each of More Cosmetics' suit colours is picked** (More Cosmetics 1.2.2). Each new colour stopped the game for about 0.3 s, online for everyone in the room with the mod. All seven are now painted in the background as the lobby opens.

## 1.3.5 (2026-12-21)

Extended 1.3.5 follows 1.3.4 on the same day, to fix Debris Platforms at 5 to 8. It comes with Better Couch Lobby 1.3.1, More Cosmetics 1.2.1 and, in the `-with-GameCube` zip, GameCube Controller Support 1.2.0 (all three unchanged).

- **The version is `mp-extended-1.3.5`.** Players on 1.3.4 and 1.3.5 can't join each other; players without Extended still can, at 4 or fewer.

**Fixed:**

- **Debris Platforms at 5 to 8: cubes keep dropping on every player still in, to the end of the round.** 1.3.4's cap counted the cubes left on the decks of players who were out, so the last players of a round could go several seconds with nothing dropped on them. Debris now follows the game's own rule, scaled to the decks: the game has 40 cubes for its 4 decks, so 5 players get 50 and 8 players 80. As in the game, a cube comes back only once it falls off the decks, so cubes left on a deck whose player is out stay there, and late in a long round the drops slow down as the game's do. The cap and 1.3.0's refill of resting cubes are gone.
- **Duck Hunt's round counter on the couch reads Round 1/2, then Round 2/2,** a bug in the game itself. On the couch, the game shows Duck Hunt as 1 round, then plays a second one as "Round 2/1", and Extended did the same. The counter now shows the 2 rounds Duck Hunt plays, at every player count; online already did.

## 1.3.4 (2026-12-21)

Extended 1.3.4 comes with Better Couch Lobby 1.3.1, More Cosmetics 1.2.1 and, in the `-with-GameCube` zip, GameCube Controller Support 1.2.0 (all three unchanged).

- **The version is `mp-extended-1.3.4`.** Players on 1.3.3 and 1.3.4 can't join each other; players without Extended still can, at 4 or fewer.

**Changed:**

- **Smoke Break at 5 to 8: nobody sits on air.** Every player count now uses the 8-player seats, with gaps where players are missing, so everyone sits on the bench, the round seat in the corner or a crate. In 1.3.3 two players hovered beside the crates at 5 and at 7, and one at 8.
  - The player on the round seat sits in its middle, where the game seats him at 1 to 4. He was perched on its front edge.
  - The crates at the two ends are centred under their players, and at 8 a third crate holds the seat that had none.
  - A shot player's blood shows at their seat. The game's own four seats move at 5 to 8, and their blood stayed where the game has them, up to 1.7 m from the player; each seat now dies and bleeds as the game's seat nearest it does.
- **Debris Platforms at 5 to 8: no cube storm late in a round.** Cubes in play are capped at 10 per living player, the game's 40 over its 4 decks, and a cube resting on a living player's deck stays there rather than being taken back and dropped again. 7 and 8 players keep the refill from 1.3.0. (1.3.5 replaces this cap: it also held back cubes from the last players of a round.)
- **Duck Hunt at 5 to 8: shooting every duck pays the hunters a bonus,** as the game's +1 does at 1 to 4: 2 points to each hunter, before Duck Hunt's scale. So that Duck Hunt still counts as much as the game's, it counts 0.6 of its points at 6 players (was 0.7); 5, 7 and 8 are unchanged.
- **The online lobby no longer lists a player twice,** a bug in the game itself. In the game's own lobby, a player who rejoined quickly, or whose join reached the host twice, got a second seat until the host dropped the old connection. When the host runs Extended, at any player count, a joining player who already holds a seat takes that seat.

Thanks to Joe the Butcher from the Machine Party Discord server, for reporting the duplicate player in the online lobby.

## 1.3.3 (2026-12-16)

Extended 1.3.3 comes with Better Couch Lobby 1.3.1, More Cosmetics 1.2.1 and, in the `-with-GameCube` zip, GameCube Controller Support 1.2.0 (the last two unchanged).

- **The version is `mp-extended-1.3.3`.** Players on 1.3.2 and 1.3.3 can't join each other; players without Extended still can, at 4 or fewer.

**Changed:**

- **Table Manners: empty your plate in time and the coach's gun jams.** If a caught player's plate is empty when he pulls the trigger, the gun clicks, he racks the slide, and they're safe. Otherwise they're shot as normal. This is built around the game's own scoring, where a plate emptied before the shot counts even if the coach then shoots you, so it's only a visual change, for an edge case that wasn't accounted for. The one exception: a last bite already on its way to your mouth at that moment now counts as finishing too. It applies at every player count while every player runs Extended.
  - In 1.3.2 the coach still fired at 1 to 5 players, with the bang and the flash, and hit nobody. At 6 to 8 he skipped a player who had finished, so there could be no shot at all.
  - A bite that lands just after the shot counts towards halfway again, as in the game. In 1.3.2 it didn't.
- **Table Manners at 6 to 8: a caught player is no longer frozen,** and can keep eating until the trigger is pulled, as at 1 to 5. With two caught in one glance, each gets their own click or shot. 1.3.2's note below said a caught player's bites count at every player count; at 6 to 8 they were in fact frozen by the catch.

**In the lobby:**

- **Glasses come back after a hat that blocks them** (Better Couch Lobby 1.3.1): scroll past a hat that can't be worn with glasses, such as the Maska helmet, and the glasses you had picked return, in the couch lobby and the online one. The next player to take that seat doesn't get them.

Thanks again to Jerry from the Machine Party Discord server, for Bug Hunting.

## 1.3.2 (2026-12-15)

Extended 1.3.2 comes with More Cosmetics 1.2.1, Better Couch Lobby 1.3.0 and, in the `-with-GameCube` zip, GameCube Controller Support 1.2.0 (both unchanged). There was no public 1.3.1.

- **The version is `mp-extended-1.3.2`.** Players on 1.3.0 and 1.3.2 can't join each other; players without Extended still can, at 4 or fewer.
- **How each minigame scores is now on one page:** [Machine Party scoring](https://therenow9.github.io/machine-party-scoring/), at 1 to 4 and at 5 to 8.

**Changed:**

- **Table Manners: the race to the last bite is back, as in the game.** A caught player's bites still count while the coach draws his gun: whoever lands first wins. A player whose plate is empty before the bullet lands is finished and safe, and scores as a finisher; if the coach still fires, he hits nobody. If the bullet lands first, the player is shot and falls, and a bite that lands after it no longer counts. The game's own bug stays fixed both ways: a player is never left sitting up under the blood. At every player count while every player runs Extended; with a player on the game alone, the room plays the game's own Table Manners. In 1.3.0 a caught player's bites didn't count at all.

**Scoring** (5 to 8 scaled from the game's 1 to 4, and two of the game's double counts):

- **Four minigames now count towards the session total at 5 to 8 about as much as the game's own do at 4,** measured against a last-one-standing minigame at the same player count:
  - **Smoke Break counts 0.45 of its points.** Its ladder (9, 7, 6, 5… at 8) made it count more than twice what the game's 2, 1, 1 does at 4.
  - **Table Manners counts three quarters,** as the game's top score of 3 is three quarters of a normal minigame's 4. Its ranking had made it count as a full one.
  - **Minefield counts 0.9, up from three quarters.** It counted less than the game's.
  - **Duck Hunt counts 0.4 at 5 players (was half) and 0.7 at 6 (was 0.8).** At 7 and 8 it stays at half, which already matches the game.
  - Inside Job and Firearm Factory keep the game's own points: a catch, a hide or a kill is worth 1 at every player count.
- **The last player standing leads the last one out by 2 points in every last-one-standing minigame,** as the game does at 1 to 4. Debris Platforms and Spine Breaker gave 1.
- **Duck Hunt on the couch is 2 plays at 5 to 8,** as at 1 to 4 and online. It was 1.
- **The final screen lists every player who didn't win,** as many to a line as fit, with very long names shortened only when three lines can't hold everyone. It stopped at 4th.
- **Wrong Way online: a round's scores count once.** Two players leaving the escalator within 2 seconds of each other could add the whole round's scores twice. The couch already counted them once.
- **Firearm Factory: one kill per player shot.** Two shots hitting one player at once gave both shooters the kill.
- These two are fixes of the game's own code, at every player count while every player runs Extended.

**Cosmetics** (More Cosmetics 1.2.1):

- **The pirate hat's brim is 15% wider side to side,** so it reads as a tricorne in game and in the lobby's photos. The crown, the skull and the plume are unchanged.
- **Beat Glasses: no dark outline round the frames.** The deeper lenses and the thicker beat line stay.

## 1.3.0 (2026-12-15)

Extended 1.3.0 comes with Better Couch Lobby 1.3.0, More Cosmetics 1.2.0 and, in the `-with-GameCube` zip, GameCube Controller Support 1.2.0 (unchanged).

- **The version is `mp-extended-1.3`.** Players on 1.2.x and 1.3 can't join each other; players without Extended still can, at 4 or fewer.

**In the minigames:**

- **Inside Job: a shorter hunt at 5 to 8.** The countdown after the syringe is found is 45 seconds at 5 or 6 players and 30 at 7 or 8, in place of the game's minute, so a hunt with more hunters joining doesn't drag. 1 to 4 keep the game's minute.
- **Duck Hunt: the countdown ends in the game's own "GO!" for everyone,** in place of "HUNT!" and "RUN!", and no longer shakes. In a lone hunter round the "1" is still a red HUNTER GREATLY BUFFED.
- **Duck Hunt at 5 to 8: the extra ducks start right behind the game's three starting points,** 3.2 m back, the first behind the middle one, instead of spread along the row between them. Before Play, a hunter can't see a duck behind the middle one (the pillar hides it), and sees about as much of one behind a side point as of the game's own duck there; spread along the row, more than half a duck could show.
- **Smoke Break at 5 to 8: the seats are spaced evenly along the bench,** each player count with its own layout and the crates at the bench's two ends, so neighbours' feet no longer touch. At 8 they sit 1.33 m apart; before, the closest two were 1.09 m apart.
- **Smoke Break at 5 to 8: the name tags are 80% of their size,** so 7-letter names no longer overlap at 7 and 8.
- **Spine Breaker at 5 to 8: the spider goes for a player who comes 3 m nearer than its target.** Its first target is still picked at random, but it no longer chases a far player across the room past everyone closer. 1 to 4 keep the game's spider.
- **Debris Platforms at 5 to 8: debris keeps falling on every deck.** Each drop starts at the next deck in turn, so when the cubes run short no deck is always the one left out. A cube resting away from the living players' decks (on an emptied deck, the spare deck at 7 players, or a ledge) goes back to drop again after 5 seconds; on a living deck a cube still rests the game's 30 seconds. The game's 40 cubes are kept.
- **Debris Platforms online at 5 to 8: the host sends fewer cube updates.** A cube that hasn't moved 1 cm or turned 1 degree is sent again only every half second, so a resting cube no longer costs upload every frame; in our short test rounds the host sent about 40% fewer updates. Only when every player runs Extended.

**Fixed:**

- **Table Manners: a player the coach has caught is shot and falls, even if their last bite lands before the shot.** Before, a bite that cleared the plate in the moment before the shot counted as finished: the blood showed, and the player stayed sitting up. This is a bug in the game itself, at 1 to 4 players too; it is fixed at every player count while every player runs Extended, and with a player on the game alone, the room plays the game's own Table Manners.
- **The Filter at 5 to 8 online: the board shows the counts that decided the round.** It still shows as the round ends, and is sent again when the players out are picked, with the sorts that reached the host after the round's end; a far player's count may go up by one or two. Who went out was always decided on the full counts.

**In the lobby** (Better Couch Lobby 1.3.0):

- **Names can have spaces:** a blank letter between letters becomes a space, kept in the saved names list (single spaces, never at the start or end).
- **The saved names list's up arrow no longer touches the row under it,** and the list stays clear of the Polaroids on every card.
- **With More Cosmetics, the online outfit picker also offers the cube hat.**

**Cosmetics** (More Cosmetics 1.2.0):

- **Four new items:** a clown afro, a Santa hat, a pirate hat (a black tricorne with a skull and crossbones and green, red and yellow feathers) and Beat Glasses (white goggles).
- **The game's cube hat,** which none of the game's own pickers offers, is in the hat list, local and online. Players without the mod see it too.

Thanks to Jerry from the Machine Party Discord community for bug reports and balancing suggestions.

## 1.2.6 (2026-12-07)

Extended 1.2.6 comes with Better Couch Lobby 1.2.6, More Cosmetics 1.1.0 and, in the `-with-GameCube` zip, GameCube Controller Support 1.2.0 (both unchanged).

- **The version is `mp-extended-1.2.6`.** Players on 1.2.5 and 1.2.6 can't join each other; players without Extended still can, at 4 or fewer.

**In the lobby** (Better Couch Lobby 1.2.6):

- **A keyboard player can scroll the saved names.** The arrow keys or W/S move down and up the list and scroll it, Enter picks the highlighted name, and the mouse wheel scrolls; pointing and clicking still work. Before, a keyboard player could reach only the names shown when the list opened.
- **The list shows seven rows at a time** (NO NAME, the pencil and five names; it was five rows in all), on a faint dark panel so it reads over the room. Where it would reach the Polaroids along the bottom, as on Extended's 8-seat lobby, it starts higher instead.

## 1.2.5 (2026-12-07)

Extended 1.2.5 comes with Better Couch Lobby 1.2.5, More Cosmetics 1.1.0 and, in the `-with-GameCube` zip, GameCube Controller Support 1.2.0 (both unchanged).

- **An outfit picker in the online lobby** (Better Couch Lobby 1.2.5). In an online room your character's Polaroid sits large at the top left, with the couch lobby's hat, glasses and suit rows under it, and the other players' Polaroids sit smaller down the right, in two columns past four. Up and down move between the rows, left and right change one, and the arrows take a click. Change your outfit while the room waits for the host to start, so a big room needn't wear the same thing twice. Players who have Better Couch Lobby see each change at once, on your Polaroid, on your character in the room and in the match; players without it see the outfit you joined in, or the one you wore when someone last joined the room if the host has Better Couch Lobby. Your pick is saved as your outfit, as the Customize screen saves it. A long name ends in "…".
- **The version is `mp-extended-1.2.5`.** Players on 1.2.0 and 1.2.5 can't join each other; players without Extended still can, at 4 or fewer.

**In the minigames:**

- **Chisel Gauntlet on the couch at 5 to 8: each player's name sits at the top left of their screen,** at two-thirds of the game's size, so it no longer covers much of the cube. 1 to 4 keep the game's.
- **Table Manners at 5 to 8: the peas scattered on the table are gone.** They were laid for the game's four places, and some showed under the new places' plates. 1 to 4 keep them.

**In the lobby** (Better Couch Lobby 1.2.5):

- **No name:** the saved names list has a NO NAME row above the pencil (ANÓNIMO in Spanish). It gives you the seat's P1 to P8 and is never saved. The list still opens on the pencil.
- **Deleting a saved name asks first.** In Options, Saved names, Y (Delete on a keyboard, or a click on the row's mark) opens a box, "Delete NAME?", with Yes and No, opening on No; Back answers No. The list no longer grows wider after the first press.

## 1.2.0 (2026-12-02)

Extended 1.2.0 comes with Better Couch Lobby 1.2.0, More Cosmetics 1.1.0 (unchanged) and, in the `-with-GameCube` zip, GameCube Controller Support 1.2.0.

- **Spanish, Spain's and Latin America's.** With the game set to Español (España) or Español (Latinoamérica), Extended's own text follows it: the couch lobby cards, The Filter's scoreboard, Duck Hunt's two-hunter reveal, split-screen labels, GO shouts and hunter HUD, and the online refusal and room messages. The two differ where the game's own Spanish does. GameCube Controller Support's on-screen notes and adapter warning, and Better Couch Lobby's Saved names page in Options, are in Spanish too.
- **The version is `mp-extended-1.2`.** Players on 1.1.x and 1.2 can't join each other; players without Extended still can, at 4 or fewer.

**In the minigames:**

- **The Filter at 5 to 8: a tie at the cut goes by wrong sorts.** When tied players straddle the last place out, the one who sorted more parts wrong that round goes out. Players tied on wrong sorts too are all saved, and the match runs a round longer, as every tie did before. A line under the board names the tie and each tied player's wrong sorts ("TIE AT 7 · MATE 4 WRONG · ROBE 1 WRONG"). Players who scored zero still go out at random, as in the game.
- **Table Manners at 5 to 8: the seats are spaced evenly along the table,** the game's four and their chairs too, with the plates across from each other as in the game, so a player's hands no longer go through a neighbour's knees, and a player who falls face down no longer hides the next plate (a wide brim, such as the sombrero's, still covers part of it at 8). 5 or 6 players get six places, 7 or 8 get eight; at 5 and 7 one place stays empty with its chair, as the game's fourth does at 3. The coach's shots are aimed at the new places. 1 to 4 keep the game's table.
- **Debris Platforms at 5 to 8: a crusher that slams down fades only if it hides a deck whose player is still in,** from the camera's view (online, each player's own), and turns solid again half a second after the last of those players is out. Until now every crusher that slammed down faded.

**In the lobby:**

- **Saved names when you join** (Better Couch Lobby 1.2.0): names another seat is using move below the free ones, so the list opens on names you can pick. They move back up when that seat leaves. A name in use is still dimmed and skipped.
- **A hat that can't be worn with glasses** (the Maska helmet, or More Cosmetics' diving helmet) now also takes the dimmed glasses row out of the way: up and down skip it until you change to a hat that allows glasses.

**GameCube controllers** (GameCube Controller Support 1.2.0):

- **Every pad steers the menus,** GameCube pads included, not only the first pad to press a button. After a couch lobby, its host's pad has them, as in the game, until that pad disconnects; then every pad does again. The `menu_pad` setting is now `menus`, and a saved `first` becomes `any`.
- **The Custom game's list:** squeeze R all the way to add a game, or a round to a selected one; squeeze L all the way to take a round off; push the C-stick up or down to move a selected game. Z no longer adds there. While an adapter is plugged in, every press on the list counts once, on any pad: the game's list could count one press two or three times while a GameCube stick moved, and add the same game twice.
- **The extra-controller warning** now also shows for an adapter plugged in after the game has started.

**Fixed:**

- **Inside Job with 2 to 4 players on the couch: the syringe can be found again.** In 1.1.1 and 1.1.2 every search came up empty, so the round never reached the hunt. Online play and 5 to 8 players weren't affected.
- **A controller that disconnects during a couch minigame plays again with Offline Bots installed too:** plug it back in, then press and release A. Before, with Offline Bots, that player was out until the next lobby.
- **Offline Bots' BOTS screen works with a controller** (Better Couch Lobby 1.2.0): the first player's pad, GameCube pads included, moves on it, A presses and B closes it. While it's open nobody can ready up, join or change outfit behind it, and the countdown waits, so a match can no longer start with the screen stuck over it.

## 1.1.2 (2026-11-16)

- **Back after readying up in the couch lobby** (Better Couch Lobby 1.1.2): back now unreadies you and keeps you on your outfit, so A readies you again; back a second time goes to the name screen, as before.
- **Drop out of the couch lobby and join again on the same pad, and you wear your outfit again** (Better Couch Lobby 1.1.2): the hat, glasses and suit colour you last wore in that lobby. A new lobby (after a match, or next time you play) starts fresh, so everyone can try something new.
- **The version is `mp-extended-1.1.2`.** Players on 1.1.1 and 1.1.2 can't join each other; players without Extended still can, at 4 or fewer.

## 1.1.1 (2026-11-15)

Extended 1.1.1 changes only Extended: Better Couch Lobby, More Cosmetics and GameCube Controller Support stay 1.1.0, in the bundles and on their own.

- **With 1 to 4 players, Extended plays the game as it is,** on the couch and online, from the intro to the closing cutscene: the game's decks, spawns, cameras, scoring, split screen and score screens. Only the lobby's 8 seats differ. Until now a game of 2 to 4 played some of the 5-to-8 rules: Debris Platforms' eight decks, the 8-row name and score screens, Spine Breaker's spider spawns and more. Kept at every count: Chisel Gauntlet's pad steps, Duck Hunt's smaller look-speed prompt in split screen, and the fixes for the game's own bugs.
- **Debris Platforms at 5 or 6 players has six decks,** on the couch and online. 7 and 8 keep the eight.
- **Inside Job at 5 to 8 players:** players 5 to 8 no longer start inside another player, or a chair. Their four start spots now stand 2.5 m from the game's own, away from the table.
- **Duck Hunt on the couch:** a duck's name over its head is just the name, never cut short (a seat number before it cut the last letter of a 7-letter name). At 5 to 8 the split-screen tags name the players without seat numbers ("Ducks · ANYA / KELBBE", "ANYA · Hunter"), and so does the two-hunter reveal.
- **The minigame picker no longer shows a leftover player list.** At 5 to 8, a quick ready on the briefing could leave one or more of its player rows over the next picker's grid.
- **The version is `mp-extended-1.1.1`.** Players on 1.1.0 and 1.1.1 can't join each other; players without Extended still can, at 4 or fewer.

## 1.1.0 (2026-11-13)

Extended 1.1.0 comes with Better Couch Lobby 1.1.0, More Cosmetics 1.1.0 and (in the `-with-GameCube` zip) GameCube Controller Support 1.1.0.

- **Saved names on the couch lobby's name screen** (Better Couch Lobby). A pencil for a new name, then your saved names, the most recently used first: pick one with up/down and A. Names can be up to 7 letters, and up to 50 are kept. Delete them in the main menu's Options, under Saved names.
- **Chinese, Simplified and Traditional.** With the game set to either, Extended's own text follows it: the couch lobby cards, The Filter's scoreboard, Duck Hunt's two-hunter reveal, split-screen labels, GO shouts and hunter HUD, and the online refusal and room messages. GameCube Controller Support's two on-screen notes too, and its adapter warning now wraps instead of running off the screen. The saved-names page in Options is in Chinese too. Thank you to DarkJadeStone, whose Chinese translations for Machine Party Overtime it reuses wherever the English is unchanged.
- **Seven new cosmetics and two suit colours** (More Cosmetics): a balloon party hat, a pharaoh's headdress, a turban and a royal crown, red and cyan 3D glasses, night-vision goggles and Inuit snow goggles, and lime and charcoal suits. The monocle is bigger, with a gold rim and a heavier chain, so it reads from a distance. 17 hats, 9 glasses and 7 suit colours in all; the online customization screen has a fifth row for them, and its colour swatches sit six to a row.
- **The version is `mp-extended-1.1`,** shown after the game version in the main menu's bottom corner (`v2.1.2+mp-extended-1.1`) and in the refusal messages. Players on 1.0 and 1.1 can't join each other; players without Extended still can, at 4 or fewer.

**In the minigames:**

- **Table Manners at 6 or more:** the coach's two shots in one motion, his arm swinging straight from the first player to the second, no longer back to the draw between them. At seats 5 to 8 he aims at the player in that seat, and where a player sits within his reach he draws the gun back.
- **Spine Breaker at 6 to 8:** a spider no longer trails a player who has the other spider on their back, and for a second after you throw a spider off, the other can't grab you (one thrown at you still can).
- **The Filter at 5 or 6 on the couch:** each split-screen view is framed as at 8 players, so no neighbour stands beside your console.
- **Inside Job in split screen:** each flashlight's glow around the hand casts no shadow (the beam still does), which keeps 6 and 8 players' frame rate up with every flashlight on.

**In the lobby:**

- **Bigger couch lobby cards.** The 8 player cards are drawn at 75% instead of 65%, still side by side on a 16:9 screen, and the hat, glasses and colour pickers and the ready box show their icons at 1.15 times their own size (they were drawn slightly smaller than that, which lost pixel rows).
- **Back on the name screen** (Better Couch Lobby): a pad's X, or a GameCube pad's B, takes the letters back to the saved names, and on the saved names drops you out. A keyboard player's Enter confirms the letters.
- **LEAVE with nobody past the name screen** (Better Couch Lobby): an unseated pad's back (GameCube B, other pads' X, the keyboard's X key) lights LEAVE, and back again or A presses it, so player 1 can leave without making a character first.

**Fixed:**

- **Pressing Host, Local or Customization twice in the main menu crashed the game.** It crashed as the screen faded to black, when the second press landed inside the fade (a quick double tap of A). This was the game's own bug; now only the first press counts.
- **In the couch and online lobbies, player 3's leg went into the chair of the second row's middle seat** (seat 6). That seat and its chair now sit a little nearer the camera.
- **More Cosmetics' colour swatches on the online customization screen were flat** (teal's most of all): they lacked the fabric texture the game's own swatches have. They have it now.

## 1.0.0 (2026-11-03)

First public release. The [README](README.md) lists what it adds and what changes in each minigame.
