## Save Christmas! 🎄 — an arcade advent calendar written in Ada

Frostbite the Ice Goblin has frozen Santa's advent calendar! Open a new door
every day from **December 1st to 24th**: 24 stages across **nine arcade
games**, getting harder as Christmas Eve approaches — where you face
Frostbite one last time.

**The games:** Rooftop Run (platformer) · Sleigh Dash (racer) · Chimney Drop
(present delivery) · Tree Climb (climbing platformer with Frostbite, Grumble
and Krampus) · Elf Crossing (road and river crossing) · Cookie Maze (maze
chase) · Toy Rescue (formation shooter) · Ice Breaker (brick breaker) · Sky
Patrol (vertical shooter with the Frostbite boss).

**Also inside:** up to 3 stars per door, a trophy shelf with 17 badges, a
Christmas joke behind every door, player profiles for the whole family
with a leaderboard, Easy / Normal / Hard, gamepad and joystick support,
and a chiptune soundtrack of public domain carols synthesized in real time.

### Download and play (64-bit Linux)

Download `xmas-arcade-v1.0.0-linux-x86_64.tar.gz` below, then:

```sh
tar xzf xmas-arcade-v1.0.0-linux-x86_64.tar.gz
cd xmas-arcade-v1.0.0-linux-x86_64
./xmas-arcade        # play right away
./install.sh         # or add it to your applications menu
```

Runs on Ubuntu 22.04 / Linux Mint 21 / Debian 12 or newer and similar
distributions with GTK 3 and PulseAudio or PipeWire. The Ada runtime
libraries it needs are included.

Doors open on their real December date. Can't wait? `./xmas-arcade --all`
opens all 24 doors (or `--day 10` pretends it is December 10th).

Made in Ada with GtkAda and Cairo, developed with the help of Claude Opus
5.5. MIT licensed.
