--  Chiptune sound engine: synthesized sound effects and music, mixed in a
--  background task and played through PulseAudio. If no audio device is
--  available the game simply stays silent.
package Sound is

   type Effect is
     (Jump, Pickup, Stomp, Throw, Shoot, Explode, Big_Explode, Hurt, Crash,
      Slip, Power, Bell, Brick, Ice_Crack, Bounce, Launch, Chomp, Eat_Sprite,
      Boss_Hit, Clear, Extra_Life, Menu, Pause, Deliver, Splat, Locked,
      Door_Open, Hop, Splash, Swoop, Free_Toy);

   type Tune is
     (Silence, Title, Rooftop, Sleigh, Sky, Boss, Maze, Ice, Drop, Climb, Crossing,
      Rescue, Victory,
      Game_Over);

   procedure Init;       --  start the audio task (safe to call once)
   procedure Shutdown;   --  stop the audio task

   procedure Play (E : Effect);
   procedure Music (T : Tune);   --  no-op if T is already playing

   procedure Toggle_Mute;
   function Muted return Boolean;

   --  Volume levels 0 (off) .. 10 (full), stored in ~/.xmas_arcade_settings
   subtype Volume_Level is Integer range 0 .. 10;
   procedure Set_Music_Volume (L : Volume_Level);
   procedure Set_Effects_Volume (L : Volume_Level);
   function Music_Volume return Volume_Level;
   function Effects_Volume return Volume_Level;
   procedure Load_Settings;
   procedure Save_Settings;

end Sound;
