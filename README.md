# Save Christmas! 🎄

A festive arcade game written in **Ada** with **GtkAda** (GTK 3 + Cairo).

Frostbite the Ice Goblin has frozen Santa's advent calendar - and with it,
Christmas! This is an **arcade advent calendar**: 24 doors, one for every day
from December 1st to 24th. Each door unlocks on its date and stays playable
afterwards, so you can go back and beat your best score. On Christmas Eve you
face Frostbite one last time.

The 24 days rotate through six genres, each in four increasingly hard
variants with their own layouts and themes (night, dusk, blizzard, northern
lights...):

| Genre        | Style             | Goal                                                   | Days           |
|--------------|-------------------|--------------------------------------------------------|----------------|
| Rooftop Run  | Platformer        | Collect presents, reach the golden chimney             | 1, 7, 13, 19   |
| Sleigh Dash  | Top-down racer    | Grab presents on a winding road before time runs out   | 2, 8, 14, 20   |
| Chimney Drop | Delivery / bomber | Drop presents down chimneys (not the smoking ones!)    | 3, 9, 15, 21   |
| Cookie Maze  | Maze chase        | Eat every cookie; candy canes scare the frost sprites  | 4, 10, 16, 22  |
| Ice Breaker  | Brick breaker     | Break the ice wall to free Comet the reindeer          | 5, 11, 17, 23  |
| Sky Patrol   | Vertical shooter  | Catch bells, then battle Frostbite                     | 6, 12, 18, 24  |

Each attempt starts with 3 lives (Santa hats); an extra life every 30,000
points. Completed doors show a star and your best score. Progress is saved
in `~/.xmas_arcade_calendar`, the high score in `~/.xmas_arcade_hiscore`.

### Testing outside December

Doors open by the real date (December 1-24; all open in January). To try
the game at other times:

```sh
./bin/xmas_arcade --day 10   # pretend it is December 10th
./bin/xmas_arcade --all      # open all 24 doors
```

## Build & run

Requires GNAT, GtkAda and the PulseAudio client library
(on Debian/Ubuntu: `gnat gprbuild libgtkada-dev libpulse-dev`).

```sh
gprbuild -P xmas_arcade.gpr
./bin/xmas_arcade
```

## Controls

| Key                     | Action                                       |
|-------------------------|----------------------------------------------|
| Arrows / WASD           | Move / steer                                 |
| Space (or Z / X)        | Jump, fire, launch                           |
| Up                      | Jump (Rooftop), accelerate (Sleigh)          |
| Enter                   | Start / open the selected door               |
| P                       | Pause                                        |
| M                       | Sound on / off                               |
| O (title screen)        | Options: music and sound effect volume       |
| Arrows (calendar)       | Choose a door                                |
| Esc                     | Pause → back to calendar → title → quit      |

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
  game.*            game flow: title, story, calendar, intros, HUD, victory
  advent.*          the calendar: day -> stage table, door unlocking, save file
  session.*         score, lives, high score file
  input.*           keyboard state (held / just pressed)
  gfx.*             Cairo helpers and all hand-drawn sprites
  effects.*         particles, score popups, falling snow
  sound.*           chiptune synthesizer, sound effects and music
  util.*            random numbers and small math helpers
  stage_rooftop.*   platformer (levels generated from a fixed seed per day)
  stage_sleigh.*    racer
  stage_drop.*      chimney drop
  stage_maze.*      maze chase (four maze layouts)
  stage_ice.*       brick breaker (four brick layouts)
  stage_sky.*       shooter + Frostbite boss
```

The game renders into a fixed 800×600 logical canvas that is scaled to fit
the window, so you can resize the window or go full screen freely.
