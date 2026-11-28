# Save Christmas! 🎄

![Save Christmas! - an arcade advent calendar written in Ada](assets/social-preview.png)

A festive arcade game written in **Ada** with **GtkAda** (GTK 3 + Cairo),
developed with the help of Claude Opus 5.5 (see [Acknowledgements](#acknowledgements)).

Frostbite the Ice Goblin has frozen Santa's advent calendar - and with it,
Christmas! This is an **arcade advent calendar**: 24 doors, one for every day
from December 1st to 24th. Each door unlocks on its date and stays playable
afterwards, so you can go back and beat your best score. On Christmas Eve you
face Frostbite one last time.

The 24 days rotate through nine games, getting harder each time they come
back, with their own layouts and themes (night, dusk, blizzard, northern
lights...):

| Game         | Style                  | Goal                                                     | Days        |
|--------------|------------------------|----------------------------------------------------------|-------------|
| Rooftop Run  | Platformer             | Collect presents, reach the golden chimney               | 1, 13, 17   |
| Sleigh Dash  | Top-down racer         | Grab presents on a winding road before time runs out     | 2, 16       |
| Chimney Drop | Delivery / bomber      | Drop presents down chimneys (not the smoking ones!)      | 3, 21       |
| Tree Climb   | Climbing platformer    | Climb the tree past the snowballs, place the star        | 4, 11, 18   |
| Elf Crossing | Road & river crossing  | Hop an elf with presents over the road and icy river     | 5, 10, 20   |
| Cookie Maze  | Maze chase             | Eat every cookie; candy canes scare the frost sprites    | 6, 15, 23   |
| Toy Rescue   | Formation shooter      | Thaw the frozen toys and catch the presents they become  | 7, 12, 22   |
| Ice Breaker  | Brick breaker          | Break the ice wall to free Comet the reindeer            | 9, 19       |
| Sky Patrol   | Vertical shooter       | Catch bells, then battle Frostbite                       | 8, 14, 24   |

In **Tree Climb**, a villain sits at the top of a giant Christmas tree and
rolls snowballs down its sloping branches - each with his own trick:
**Frostbite** (day 4) rolls plain snowballs; **Grumble** the grumpy holly
troll (day 11) throws bouncing snowballs, so jumps must be timed; and
**Krampus** from Alpine folklore (day 18) rolls big snowballs, often two at
a time, that take the ladders much more often. All snowballs grow as they
roll, sometimes take a ladder down, and melt in the fireplace at the bottom. Jump over them
(+100), collect the ornaments, grab a candy-cane hammer to smash snowballs
for a while (no climbing or jumping meanwhile), and put the star on top of
the tree. A bonus counter ticks down while you climb. Later days have more
branches and falling icicles.

In **Elf Crossing**, an elf carries presents from the toy workshop across a
busy snowy road (toy trucks, snowmobiles, goblin carts, snowplows and
toboggans) and a half-frozen river, riding logs and ice floes, then hops
into Santa's sleigh as it glides along the far bank - miss it and you fall
in. Cracked floes sink for a moment, and each trip has a time limit.
Candy canes on the median and sidewalk are worth grabbing.

In **Toy Rescue**, Frostbite has frozen the workshop toys - tin soldiers,
rocking horses, teddy bears and toy planes, guarded by ice crystals that
take two hits. They hover in a swaying formation and break off to swoop at
Santa's toy-cannon sled, dropping icicles. Every snowball hit thaws a toy
back into a present that floats down; catch them for bonus points (and the
third star). Two or three waves per day.

### Players, difficulty and stars

Several people can share the calendar: on the **Who is playing?** screen,
pick your name or add a new player (up to 6; DEL twice removes one). The
list doubles as a family leaderboard - the player with the most stars wears
the crown.

Each player chooses a difficulty in the options (**O**):

| Difficulty | Lives | Enemies     | Time limits | Things to collect |
|------------|-------|-------------|-------------|-------------------|
| Easy       | 5     | 20% slower  | +30%        | 25% fewer         |
| Normal     | 3     | -           | -           | -                 |
| Hard       | 2     | 15% faster  | -10%        | 12% more          |

Every door can earn up to **3 stars**: one for clearing it, one for not
losing a life, and one for the stage's own challenge (collect every
present, catch 4 frost sprites, beat Frostbite within 45 seconds, ...).
Replay a door any time to improve its stars and best score. Press **T** on
the calendar for the **trophy shelf** with your ornaments and 17 badges.
Every cleared door also reveals a Christmas joke.

An extra life is awarded every 30,000 points. Progress for all players is
saved in `~/.xmas_arcade_calendar` (an older single-player save is imported
as "Player 1"), the high score in `~/.xmas_arcade_hiscore`.

### Testing outside December

Doors open by the real date (December 1-24; all open in January). To try
the game at other times:

```sh
./bin/xmas_arcade --day 10   # pretend it is December 10th
./bin/xmas_arcade --all      # open all 24 doors
./bin/xmas_arcade --debug    # all doors + debug keys, see below
```

### Debug mode (for balancing)

With `--debug`, **F3** shows an overlay (FPS, stage, level, difficulty,
lives lost, star-challenge status, connected controllers). While playing,
**N** clears the current day instantly and **K** costs a life - handy for
checking star rules, the clear screens and the Christmas Eve ending.

Stage tuning lives at the top of each `src/stage_*.adb` (per-level tables
such as goals, time limits and speeds) and in the difficulty factors in
`src/session.ads`.

## Download and play

Grab the latest `xmas-arcade-...-linux-x86_64.tar.gz` from the
[Releases](../../releases) page. It runs on 64-bit Linux with GTK 3 and
PulseAudio/PipeWire (Ubuntu 22.04 / Linux Mint 21 / Debian 12 or newer and
similar); the Ada runtime libraries it needs are included.

```sh
tar xzf xmas-arcade-*-linux-x86_64.tar.gz
cd xmas-arcade-*-linux-x86_64
./xmas-arcade            # play right away
./install.sh             # or install it into your applications menu
./install.sh --uninstall
```

## Build, run & install

Requires GNAT, GtkAda and the PulseAudio client library. On Ubuntu 22.04 /
Linux Mint 21: `sudo apt install gnat gprbuild libgtkada20-dev libpulse-dev`
(on other distributions the GtkAda package may be called `libgtkada-dev`).

```sh
make                # build bin/xmas_arcade
./bin/xmas_arcade
make install        # install for your user, with an applications-menu entry
make uninstall
```

The GitHub social preview (`assets/social-preview.png`, 1280x640) is drawn
by the game itself; regenerate it after changing the graphics with
`bin/xmas_arcade --write-preview assets/social-preview.png`.

`make dist` builds the same release tarball as the download (in `dist/`),
and `make reset` deletes your own saved progress, high score and settings -
handy for seeing the game exactly as a new player will.

`make install` puts the game in `~/.local/bin`, a menu entry in
`~/.local/share/applications` and an icon (drawn by the game itself with
`xmas_arcade --write-icon`) in `~/.local/share/icons`. Use `PREFIX=...` to
install elsewhere.

## Controls

| Key                     | Action                                       |
|-------------------------|----------------------------------------------|
| Arrows / WASD           | Move / steer                                 |
| Space (or Z / X)        | Jump, fire, launch                           |
| Up / Down               | Jump (Rooftop), speed (Sleigh), climb (Tree Climb), hop (Elf Crossing) |
| Enter                   | Start / open the selected door               |
| P                       | Pause                                        |
| M                       | Sound on / off                               |
| Arrows (calendar)       | Choose a door                                |
| Esc                     | Pause → calendar → players → title → quit    |
| T (calendar)            | Trophy shelf                                 |
| O (title / calendar)    | Options: volume and difficulty               |
| F11                     | Fullscreen on / off                          |

## Controllers

Gamepads and joysticks work alongside the keyboard - several at once, and
they can be plugged in while the game runs (Linux joystick devices
`/dev/input/js0`-`js3`). Left stick or d-pad moves, the face buttons are
action/jump/fire, **Start** is Enter/pause and **Back** is Esc. Axes that
rest at an extreme (pedals, analog triggers) are ignored, so a racing wheel
steers nicely in Sleigh Dash without its pedals getting in the way.

## Sound

All audio is synthesized in real time by a small chiptune engine
(`src/sound.adb`): square, triangle and noise voices, mixed in a background
Ada task and played through PulseAudio. No sound files are needed. Each
genre has its own 8-bit arrangement of a public domain carol:

| Screen          | Tune                                   |
|-----------------|----------------------------------------|
| Title, calendar | We Wish You a Merry Christmas          |
| Rooftop Run     | Deck the Halls                         |
| Sleigh Dash     | Jingle Bells (verse + chorus)          |
| Chimney Drop    | Hark! The Herald Angels Sing           |
| Cookie Maze     | O Christmas Tree                       |
| Ice Breaker     | Good King Wenceslas                    |
| Tree Climb      | O Come, All Ye Faithful                |
| Elf Crossing    | Ding Dong Merrily on High              |
| Toy Rescue      | We Three Kings                         |
| Sky Patrol      | God Rest Ye Merry Gentlemen            |
| Boss fight      | original minor-key boss theme          |
| Victory         | Joy to the World                       |
| Game over       | Silent Night (short)                   |

Songs are written as plain text (`"E5/4 G5/4 C5/6 D5/2 ..."`, note/octave
and length in sixteenths) in `sound.adb`, so they are easy to edit. If no
audio device is available the game runs silently.

Music and sound effects have separate volume levels (0-10). Change them on
the options screen (**O** on the title screen) or on the pause screen while
playing (UP/DOWN to choose, LEFT/RIGHT to adjust). They are saved in
`~/.xmas_arcade_settings` together with the mute setting.

## Source layout

```
src/
  xmas_arcade.adb   main procedure
  app.*             GTK window, key events, 60 Hz fixed-step game loop
  game.*            game flow: title, players, calendar, trophies, HUD, victory
  advent.*          the calendar: day -> stage table, door unlocking, profiles, save file
  session.*         score, lives, high score file
  input.*           keyboard, text entry and gamepads (background reader task)
  gfx.*             Cairo helpers and all hand-drawn sprites
  effects.*         particles, score popups, falling snow
  sound.*           chiptune synthesizer, sound effects and music
  util.*            random numbers and small math helpers
  stage_rooftop.*   platformer (levels generated from a fixed seed per day)
  stage_sleigh.*    racer
  stage_drop.*      chimney drop
  stage_climb.*     tree climb (branch/ladder layouts, three villains)
  stage_crossing.*  elf crossing (road and river lanes, cracking floes)
  stage_rescue.*    toy rescue (formation, swooping dives, waves)
  stage_maze.*      maze chase (four maze layouts)
  stage_ice.*       brick breaker (four brick layouts)
  stage_sky.*       shooter + Frostbite boss
```

The game renders into a fixed 800×600 logical canvas that is scaled to fit
the window, so you can resize the window or go full screen freely.

## Releases

Pushing a version tag builds the Linux tarball on GitHub Actions
(`.github/workflows/release.yml`, Ubuntu 22.04) and publishes it as a
GitHub release, with `RELEASE_NOTES.md` as the description. To make a new
release:

1. set the version in `src/version.ads` (shown on the title screen),
2. update `RELEASE_NOTES.md`,
3. commit, then tag and push - the tag must match the version, or the
   workflow refuses to publish:

```sh
git tag v1.0.0
git push origin v1.0.0
```

## Acknowledgements

This project was developed with the help of **Claude Opus 5.5**, an AI model
by Anthropic, working together in Claude Code: from the game design and the
nine games to the chiptune synthesizer, the carol arrangements, the
hand-drawn Cairo graphics and the release packaging.

## License

Save Christmas! is released under the [MIT License](LICENSE). The release
tarball also bundles the GNAT runtime and GtkAda libraries, which are GPL v3
with the GCC Runtime Library Exception (see `dist-files/THIRD-PARTY.txt`).

All music is the game's own chiptune arrangements of public domain carols,
all graphics are drawn in code, and Krampus comes from Alpine folklore.

