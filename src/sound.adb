with Ada.Numerics;                      use Ada.Numerics;
with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;
with Interfaces;                        use Interfaces;
with Interfaces.C;                      use Interfaces.C;
with Interfaces.C.Strings;              use Interfaces.C.Strings;
with System;
with Ada.Text_IO;
with Ada.Environment_Variables;

package body Sound is

   use type System.Address;

   Rate  : constant := 44_100;
   Block : constant := 512;

   ---------------------------------------------------------------------
   --  Minimal PulseAudio "simple" API binding
   ---------------------------------------------------------------------

   PA_SAMPLE_S16LE    : constant int := 3;
   PA_STREAM_PLAYBACK : constant int := 1;

   type Sample_Spec is record
      Format   : int;
      Rate     : unsigned;
      Channels : unsigned_char;
   end record with Convention => C;

   type Buffer_Attr is record
      Maxlength, Tlength, Prebuf, Minreq, Fragsize : unsigned;
   end record with Convention => C;

   function Pa_Simple_New
     (Server      : chars_ptr;
      Name        : chars_ptr;
      Dir         : int;
      Dev         : chars_ptr;
      Stream_Name : chars_ptr;
      Spec        : access Sample_Spec;
      Map         : System.Address;
      Attr        : access Buffer_Attr;
      Error       : access int) return System.Address
     with Import, Convention => C, External_Name => "pa_simple_new";

   function Pa_Simple_Write
     (S     : System.Address;
      Data  : System.Address;
      Bytes : size_t;
      Error : access int) return int
     with Import, Convention => C, External_Name => "pa_simple_write";

   procedure Pa_Simple_Free (S : System.Address)
     with Import, Convention => C, External_Name => "pa_simple_free";

   ---------------------------------------------------------------------
   --  Sound effect definitions: each effect is a list of segments
   ---------------------------------------------------------------------

   type Wave_T is (Square, Triangle, Saw, Noise);

   type Seg is record
      W        : Wave_T;
      F0, F1   : Float;     --  start / end frequency (linear slide)
      Dur, Vol : Float;
      Duty     : Float;
      Decay    : Boolean;   --  fade out over the segment
   end record;

   function S (W : Wave_T; F0, F1, Dur : Float; Vol : Float := 0.5;
               Duty : Float := 0.5; Decay : Boolean := True) return Seg is
     ((W, F0, F1, Dur, Vol, Duty, Decay));

   type Seg_List is array (Positive range <>) of Seg;
   type Seg_Access is access constant Seg_List;

   Jump_S : aliased constant Seg_List :=
     (1 => S (Square, 280.0, 720.0, 0.13, 0.45));
   Pickup_S : aliased constant Seg_List :=
     (S (Square, 988.0, 988.0, 0.06, 0.4, 0.25, False),
      S (Square, 1319.0, 1319.0, 0.22, 0.4, 0.25));
   Stomp_S : aliased constant Seg_List :=
     (S (Square, 420.0, 90.0, 0.12, 0.6),
      S (Noise, 1500.0, 400.0, 0.08, 0.3));
   Throw_S : aliased constant Seg_List :=
     (1 => S (Noise, 3000.0, 1200.0, 0.1, 0.18));
   Shoot_S : aliased constant Seg_List :=
     (1 => S (Square, 1400.0, 500.0, 0.06, 0.16, 0.25));
   Explode_S : aliased constant Seg_List :=
     (1 => S (Noise, 1600.0, 120.0, 0.35, 0.5));
   Big_Explode_S : aliased constant Seg_List :=
     (S (Noise, 900.0, 60.0, 0.6, 0.8),
      S (Noise, 300.0, 40.0, 0.8, 0.6));
   Hurt_S : aliased constant Seg_List :=
     (S (Square, 700.0, 500.0, 0.08, 0.5, 0.5, False),
      S (Square, 500.0, 70.0, 0.55, 0.5));
   Crash_S : aliased constant Seg_List :=
     (S (Noise, 1200.0, 80.0, 0.45, 0.7),
      S (Square, 160.0, 40.0, 0.3, 0.4));
   Slip_S : aliased constant Seg_List :=
     (1 => S (Triangle, 1400.0, 300.0, 0.35, 0.4));
   Power_S : aliased constant Seg_List :=
     (S (Square, 523.0, 523.0, 0.06, 0.4, 0.25, False),
      S (Square, 659.0, 659.0, 0.06, 0.4, 0.25, False),
      S (Square, 784.0, 784.0, 0.06, 0.4, 0.25, False),
      S (Square, 1047.0, 1047.0, 0.2, 0.4, 0.25));
   Bell_S : aliased constant Seg_List :=
     (S (Triangle, 1568.0, 1568.0, 0.04, 0.6, 0.5, False),
      S (Triangle, 2093.0, 2093.0, 0.5, 0.6));
   Brick_S : aliased constant Seg_List :=
     (S (Triangle, 1200.0, 900.0, 0.04, 0.5, 0.5, False),
      S (Noise, 7000.0, 4000.0, 0.12, 0.3));
   Ice_Crack_S : aliased constant Seg_List :=
     (1 => S (Noise, 5000.0, 3000.0, 0.06, 0.3));
   Bounce_S : aliased constant Seg_List :=
     (1 => S (Square, 440.0, 520.0, 0.06, 0.35, 0.25));
   Launch_S : aliased constant Seg_List :=
     (1 => S (Square, 300.0, 1000.0, 0.12, 0.35, 0.25));
   Chomp_S : aliased constant Seg_List :=
     (1 => S (Triangle, 520.0, 260.0, 0.07, 0.45));
   Eat_Sprite_S : aliased constant Seg_List :=
     (1 => S (Square, 200.0, 1400.0, 0.28, 0.4, 0.25));
   Boss_Hit_S : aliased constant Seg_List :=
     (1 => S (Noise, 2500.0, 1500.0, 0.035, 0.25));
   Clear_S : aliased constant Seg_List :=
     (S (Square, 523.0, 523.0, 0.1, 0.4, 0.5, False),
      S (Square, 659.0, 659.0, 0.1, 0.4, 0.5, False),
      S (Square, 784.0, 784.0, 0.1, 0.4, 0.5, False),
      S (Square, 1047.0, 1047.0, 0.15, 0.4, 0.5, False),
      S (Square, 784.0, 784.0, 0.08, 0.4, 0.5, False),
      S (Square, 1047.0, 1047.0, 0.6, 0.4, 0.5));
   Extra_Life_S : aliased constant Seg_List :=
     (S (Square, 1319.0, 1319.0, 0.07, 0.35, 0.25, False),
      S (Square, 1568.0, 1568.0, 0.07, 0.35, 0.25, False),
      S (Square, 2637.0, 2637.0, 0.07, 0.35, 0.25, False),
      S (Square, 2093.0, 2093.0, 0.07, 0.35, 0.25, False),
      S (Square, 2349.0, 2349.0, 0.07, 0.35, 0.25, False),
      S (Square, 3136.0, 3136.0, 0.15, 0.35, 0.25));
   Menu_S : aliased constant Seg_List :=
     (S (Square, 880.0, 880.0, 0.05, 0.35, 0.25, False),
      S (Square, 1320.0, 1320.0, 0.12, 0.35, 0.25));
   Pause_S : aliased constant Seg_List :=
     (S (Square, 1320.0, 1320.0, 0.05, 0.3, 0.5, False),
      S (Square, 880.0, 880.0, 0.1, 0.3, 0.5));

   Deliver_S : aliased constant Seg_List :=
     (S (Square, 784.0, 784.0, 0.07, 0.4, 0.25, False),
      S (Square, 1047.0, 1047.0, 0.07, 0.4, 0.25, False),
      S (Triangle, 1568.0, 1568.0, 0.3, 0.6));
   Splat_S : aliased constant Seg_List :=
     (1 => S (Noise, 900.0, 200.0, 0.18, 0.4));
   Locked_S : aliased constant Seg_List :=
     (S (Square, 150.0, 150.0, 0.08, 0.4, 0.5, False),
      S (Square, 110.0, 110.0, 0.15, 0.4));
   Door_Open_S : aliased constant Seg_List :=
     (S (Triangle, 220.0, 660.0, 0.15, 0.5, 0.5, False),
      S (Square, 1319.0, 1319.0, 0.08, 0.3, 0.25, False),
      S (Square, 1760.0, 1760.0, 0.2, 0.3, 0.25));

   Hop_S : aliased constant Seg_List :=
     (1 => S (Square, 520.0, 780.0, 0.05, 0.25, 0.25));
   Splash_S : aliased constant Seg_List :=
     (S (Noise, 2500.0, 600.0, 0.25, 0.5),
      S (Triangle, 300.0, 120.0, 0.25, 0.35));

   Swoop_S : aliased constant Seg_List :=
     (1 => S (Triangle, 1100.0, 350.0, 0.35, 0.22));
   Free_Toy_S : aliased constant Seg_List :=
     (S (Noise, 6000.0, 3000.0, 0.06, 0.25),
      S (Square, 880.0, 880.0, 0.05, 0.3, 0.25, False),
      S (Square, 1320.0, 1320.0, 0.12, 0.3, 0.25));

   Effect_Def : constant array (Effect) of Seg_Access :=
     (Jump => Jump_S'Access, Pickup => Pickup_S'Access,
      Stomp => Stomp_S'Access, Throw => Throw_S'Access,
      Shoot => Shoot_S'Access, Explode => Explode_S'Access,
      Big_Explode => Big_Explode_S'Access, Hurt => Hurt_S'Access,
      Crash => Crash_S'Access, Slip => Slip_S'Access,
      Power => Power_S'Access, Bell => Bell_S'Access,
      Brick => Brick_S'Access, Ice_Crack => Ice_Crack_S'Access,
      Bounce => Bounce_S'Access, Launch => Launch_S'Access,
      Chomp => Chomp_S'Access, Eat_Sprite => Eat_Sprite_S'Access,
      Boss_Hit => Boss_Hit_S'Access, Clear => Clear_S'Access,
      Extra_Life => Extra_Life_S'Access, Menu => Menu_S'Access,
      Pause => Pause_S'Access, Deliver => Deliver_S'Access,
      Splat => Splat_S'Access, Locked => Locked_S'Access,
      Door_Open => Door_Open_S'Access, Hop => Hop_S'Access,
      Splash => Splash_S'Access, Swoop => Swoop_S'Access,
      Free_Toy => Free_Toy_S'Access);

   ---------------------------------------------------------------------
   --  Music: public domain carols written as "Note/sixteenths" strings
   ---------------------------------------------------------------------

   subtype Song_Tune is Tune range Title .. Game_Over;

   type Str_Access is access constant String;
   type Song_Def is record
      Mel, Bass : Str_Access;
      BPM       : Float;
      Transpose : Integer;   --  semitones, melody only
      Drums     : Boolean;
      Looping   : Boolean;
   end record;

   --  Title
   Title_Mel : aliased constant String :=
         "D5/4 G5/4 G5/2 A5/2 G5/2 F#5/2 E5/4 E5/4 E5/4 A5/4 A5/2 B5/2 "
         & "A5/2 G5/2 F#5/4 D5/4 D5/4 B5/4 B5/2 C6/2 B5/2 A5/2 G5/4 E5/4 "
         & "D5/2 D5/2 E5/4 A5/4 F#5/4 G5/8 D5/4 G5/4 G5/4 G5/4 F#5/8 F#5/4 "
         & "G5/4 F#5/4 E5/4 D5/8 A5/4 B5/4 A5/4 G5/4 D6/4 D5/4 D5/2 D5/2 "
         & "E5/4 A5/4 F#5/4 G5/8";
   Title_Bass : aliased constant String :=
         "R/4 G3/4 D4/4 D4/4 C3/4 G3/4 G3/4 A3/4 E4/4 E4/4 D3/4 A3/4 "
         & "A3/4 E3/4 B3/4 B3/4 C3/4 G3/4 G3/4 D3/4 A3/4 A3/4 G3/4 D4/4 "
         & "D4/4 G3/4 D4/4 D4/4 D3/4 A3/4 A3/4 E3/4 B3/4 B3/4 D3/4 A3/4 "
         & "A3/4 G3/4 D4/4 D4/4 D3/4 A3/4 A3/4 C3/4 G3/4 G3/4 G3/4 D4/4";

   --  Rooftop
   Rooftop_Mel : aliased constant String :=
         "G5/6 F5/2 E5/4 D5/4 C5/4 D5/4 E5/4 C5/4 D5/2 E5/2 F5/2 D5/2 "
         & "E5/6 D5/2 C5/4 B4/4 C5/8 G5/6 F5/2 E5/4 D5/4 C5/4 D5/4 E5/4 "
         & "C5/4 D5/2 E5/2 F5/2 D5/2 E5/6 D5/2 C5/4 B4/4 C5/8 D5/6 E5/2 "
         & "F5/4 D5/4 E5/6 F5/2 G5/4 D5/4 E5/2 F#5/2 G5/4 A5/2 B5/2 C6/4 "
         & "B5/4 A5/4 G5/8 G5/6 F5/2 E5/4 D5/4 C5/4 D5/4 E5/4 C5/4 A5/2 "
         & "A5/2 A5/2 A5/2 G5/6 F5/2 E5/4 D5/4 C5/8";
   Rooftop_Bass : aliased constant String :=
         "C3/4 C4/4 C3/4 C4/4 F3/4 F4/4 F3/4 F4/4 G3/4 G4/4 G3/4 G4/4 "
         & "C3/4 C4/4 C3/4 C4/4 C3/4 C4/4 C3/4 C4/4 F3/4 F4/4 F3/4 F4/4 "
         & "G3/4 G4/4 G3/4 G4/4 C3/4 C4/4 C3/4 C4/4 G3/4 G4/4 G3/4 G4/4 "
         & "C3/4 C4/4 C3/4 C4/4 D3/4 D4/4 D3/4 D4/4 G3/4 G4/4 G3/4 G4/4 "
         & "C3/4 C4/4 C3/4 C4/4 F3/4 F4/4 F3/4 F4/4 F3/4 F4/4 F3/4 F4/4 "
         & "C3/4 C4/4 C3/4 C4/4";

   --  Sleigh
   Sleigh_Mel : aliased constant String :=
         "G4/4 E5/4 D5/4 C5/4 G4/12 G4/2 G4/2 G4/4 E5/4 D5/4 C5/4 A4/16 "
         & "A4/4 F5/4 E5/4 D5/4 B4/16 G5/4 G5/4 F5/4 D5/4 E5/16 G4/4 E5/4 "
         & "D5/4 C5/4 G4/16 G4/4 E5/4 D5/4 C5/4 A4/12 A4/4 A4/4 F5/4 E5/4 "
         & "D5/4 G5/4 G5/4 G5/4 G5/4 A5/4 G5/4 F5/4 D5/4 C5/8 G5/8 E5/4 "
         & "E5/4 E5/8 E5/4 E5/4 E5/8 E5/4 G5/4 C5/6 D5/2 E5/16 F5/4 F5/4 "
         & "F5/6 F5/2 F5/4 E5/4 E5/4 E5/2 E5/2 E5/4 D5/4 D5/4 E5/4 D5/8 "
         & "G5/8 E5/4 E5/4 E5/8 E5/4 E5/4 E5/8 E5/4 G5/4 C5/6 D5/2 E5/16 "
         & "F5/4 F5/4 F5/6 F5/2 F5/4 E5/4 E5/4 E5/2 E5/2 G5/4 G5/4 F5/4 "
         & "D5/4 C5/16";
   Sleigh_Bass : aliased constant String :=
         "C3/8 G3/8 C3/8 G3/8 C3/8 G3/8 F3/8 C4/8 F3/8 C4/8 G3/8 D4/8 "
         & "G3/8 D4/8 C3/8 G3/8 C3/8 G3/8 C3/8 G3/8 C3/8 G3/8 F3/8 C4/8 "
         & "F3/8 C4/8 G3/8 D4/8 G3/8 D4/8 C3/8 G3/8 C3/8 G3/8 C3/8 G3/8 "
         & "C3/8 G3/8 C3/8 G3/8 F3/8 C4/8 C3/8 G3/8 D3/8 A3/8 G3/8 D4/8 "
         & "C3/8 G3/8 C3/8 G3/8 C3/8 G3/8 C3/8 G3/8 F3/8 C4/8 C3/8 G3/8 "
         & "G3/8 D4/8 C3/8 G3/8";

   --  Sky
   Sky_Mel : aliased constant String :=
         "E4/4 E4/4 B4/4 B4/4 A4/4 G4/4 F#4/4 E4/4 D4/4 E4/4 F#4/4 G4/4 "
         & "A4/4 B4/12 E4/4 E4/4 B4/4 B4/4 A4/4 G4/4 F#4/4 E4/4 D4/4 E4/4 "
         & "F#4/4 G4/4 A4/4 B4/12 B4/4 C5/4 A4/4 B4/4 C5/4 D5/4 E5/4 B4/4 "
         & "A4/4 G4/4 E4/4 F#4/4 G4/4 A4/8 G4/4 A4/4 B4/4 C5/4 B4/4 A4/4 "
         & "G4/4 F#4/4 E4/4 G4/4 F#4/4 E4/4 D4/4 G4/4 E4/12";
   Sky_Bass : aliased constant String :=
         "R/4 E2/2 E2/2 E3/2 E2/2 E2/2 E2/2 E3/2 E2/2 D2/2 D2/2 D3/2 "
         & "D2/2 D2/2 D2/2 D3/2 D2/2 E2/2 E2/2 E3/2 E2/2 E2/2 E2/2 E3/2 "
         & "E2/2 B2/2 B2/2 B3/2 B2/2 B2/2 B2/2 B3/2 B2/2 E2/2 E2/2 E3/2 "
         & "E2/2 E2/2 E2/2 E3/2 E2/2 D2/2 D2/2 D3/2 D2/2 D2/2 D2/2 D3/2 "
         & "D2/2 E2/2 E2/2 E3/2 E2/2 E2/2 E2/2 E3/2 E2/2 B2/2 B2/2 B3/2 "
         & "B2/2 B2/2 B2/2 B3/2 B2/2 A2/2 A2/2 A3/2 A2/2 A2/2 A2/2 A3/2 "
         & "A2/2 G2/2 G2/2 G3/2 G2/2 G2/2 G2/2 G3/2 G2/2 E2/2 E2/2 E3/2 "
         & "E2/2 E2/2 E2/2 E3/2 E2/2 D2/2 D2/2 D3/2 D2/2 D2/2 D2/2 D3/2 "
         & "D2/2 G2/2 G2/2 G3/2 G2/2 G2/2 G2/2 G3/2 G2/2 E2/2 E2/2 E3/2 "
         & "E2/2 E2/2 E2/2 E3/2 E2/2 D2/2 D2/2 D3/2 D2/2 D2/2 D2/2 D3/2 "
         & "D2/2 E2/2 E2/2 E3/2 E2/2 E2/2 E2/2";

   --  Boss
   Boss_Mel : aliased constant String :=
         "A4/2 A4/2 C5/2 A4/2 E5/2 A4/2 D5/2 C5/2 A4/2 A4/2 C5/2 A4/2 "
         & "G5/2 E5/2 D5/2 C5/2 F4/2 F4/2 A4/2 F4/2 E5/2 F4/2 D5/2 C5/2 "
         & "G4/2 G4/2 B4/2 G4/2 D5/2 B4/2 G#4/4 A4/2 A4/2 C5/2 A4/2 E5/2 "
         & "A4/2 D5/2 C5/2 A4/2 A4/2 C5/2 A4/2 G5/2 E5/2 D5/2 C5/2 F4/2 "
         & "F4/2 A4/2 F4/2 E5/2 F4/2 D5/2 C5/2 E5/4 G#5/4 B5/4 E6/4";
   Boss_Bass : aliased constant String :=
         "A2/2 A2/2 A3/2 A2/2 A2/2 A2/2 A3/2 A2/2 A2/2 A2/2 A3/2 A2/2 "
         & "A2/2 A2/2 A3/2 A2/2 F2/2 F2/2 F3/2 F2/2 F2/2 F2/2 F3/2 F2/2 "
         & "G2/2 G2/2 G3/2 G2/2 G2/2 G2/2 G3/2 G2/2 A2/2 A2/2 A3/2 A2/2 "
         & "A2/2 A2/2 A3/2 A2/2 A2/2 A2/2 A3/2 A2/2 A2/2 A2/2 A3/2 A2/2 "
         & "F2/2 F2/2 F3/2 F2/2 F2/2 F2/2 F3/2 F2/2 E2/2 E2/2 E3/2 E2/2 "
         & "E2/2 E2/2 E3/2 E2/2";

   --  Maze
   Maze_Mel : aliased constant String :=
         "C5/4 F5/3 F5/1 F5/6 G5/2 A5/3 A5/1 A5/6 A5/2 G5/2 A5/2 Bb5/4 "
         & "E5/4 G5/4 F5/4 C5/4 F5/3 F5/1 F5/6 G5/2 A5/3 A5/1 A5/6 A5/2 "
         & "G5/2 A5/2 Bb5/4 E5/4 G5/4 F5/4 C5/4 C6/2 C6/2 A5/2 D6/6 C6/2 "
         & "C6/2 Bb5/2 Bb5/6 Bb5/2 Bb5/2 G5/2 C6/6 Bb5/2 Bb5/2 A5/2 A5/4 "
         & "C5/2 F5/3 F5/1 F5/6 G5/2 A5/3 A5/1 A5/6 A5/2 G5/2 A5/2 Bb5/4 "
         & "E5/4 G5/4 F5/4";
   Maze_Bass : aliased constant String :=
         "R/4 F3/4 C4/4 C4/4 F3/4 C4/4 C4/4 C3/4 G3/4 G3/4 F3/4 C4/4 "
         & "C4/4 F3/4 C4/4 C4/4 F3/4 C4/4 C4/4 C3/4 G3/4 G3/4 F3/4 C4/4 "
         & "C4/4 F3/4 C4/4 C4/4 Bb3/4 F3/4 F3/4 C3/4 G3/4 G3/4 F3/4 C4/4 "
         & "C4/4 F3/4 C4/4 C4/4 F3/4 C4/4 C4/4 C3/4 G3/4 G3/4 F3/4 C4/4";

   --  Ice
   Ice_Mel : aliased constant String :=
         "G4/4 G4/4 G4/4 A4/4 G4/4 G4/4 D4/8 E4/4 D4/4 E4/4 F#4/4 G4/8 "
         & "G4/8 G4/4 G4/4 G4/4 A4/4 G4/4 G4/4 D4/8 E4/4 D4/4 E4/4 F#4/4 "
         & "G4/8 G4/8 D5/4 C5/4 B4/4 A4/4 B4/4 A4/4 G4/8 E4/4 D4/4 E4/4 "
         & "F#4/4 G4/8 G4/8 D4/4 D4/4 E4/4 F#4/4 G4/4 G4/4 A4/8 D5/4 C5/4 "
         & "B4/4 A4/4 G4/8 C5/8 G4/16";
   Ice_Bass : aliased constant String :=
         "G3/4 G4/4 G3/4 G4/4 G3/4 G4/4 G3/4 G4/4 C3/4 C4/4 C3/4 C4/4 "
         & "G3/4 G4/4 G3/4 G4/4 G3/4 G4/4 G3/4 G4/4 G3/4 G4/4 G3/4 G4/4 "
         & "C3/4 C4/4 C3/4 C4/4 G3/4 G4/4 G3/4 G4/4 D3/4 D4/4 D3/4 D4/4 "
         & "G3/4 G4/4 G3/4 G4/4 C3/4 C4/4 C3/4 C4/4 G3/4 G4/4 G3/4 G4/4 "
         & "G3/4 G4/4 G3/4 G4/4 D3/4 D4/4 D3/4 D4/4 D3/4 D4/4 D3/4 D4/4 "
         & "G3/4 G4/4 G3/4 G4/4 G3/4 G4/4 G3/4 G4/4";

   --  Victory
   Victory_Mel : aliased constant String :=
         "C6/4 B5/3 A5/1 G5/6 F5/2 E5/4 D5/4 C5/8 R/4 G5/4 A5/4 A5/4 "
         & "B5/4 B5/4 C6/8 C6/2 C6/2 B5/2 A5/2 G5/3 F5/1 E5/4 C6/2 C6/2 "
         & "B5/2 A5/2 G5/3 F5/1 E5/4 E5/2 E5/2 E5/2 E5/2 E5/2 F5/2 G5/4 "
         & "F5/2 E5/2 D5/2 D5/2 D5/2 E5/2 F5/4 E5/2 C6/6 A5/2 G5/3 F5/1 "
         & "E5/2 E5/4 D5/4 C5/8 R/16";
   Victory_Bass : aliased constant String :=
         "C3/8 G3/8 G3/8 C3/8 G3/8 D4/8 G3/8 D4/8 C3/8 G3/8 C3/8 G3/8 "
         & "C3/8 G3/8 G3/8 D4/8 C3/8 G3/8 G3/8 C3/8 C3/8 G3/8";

   --  Game_Over
   Game_Over_Mel : aliased constant String :=
         "G4/6 A4/2 G4/4 E4/12 G4/6 A4/2 G4/4 E4/12 D5/8 D5/4 B4/12 C5/8 "
         & "C5/4 G4/12 R/8";
   Game_Over_Bass : aliased constant String :=
         "C3/24 C3/24 G3/24 C3/32";

   --  Drop
   Drop_Mel : aliased constant String :=
         "D4/4 G4/4 G4/6 F#4/2 G4/4 B4/4 B4/4 A4/4 D5/4 D5/4 D5/6 C5/2 "
         & "B4/4 A4/4 B4/8 D4/4 G4/4 G4/6 F#4/2 G4/4 B4/4 B4/4 A4/4 D5/4 "
         & "A4/4 A4/6 F#4/2 F#4/4 E4/4 D4/8 D5/4 D5/4 D5/4 G4/4 C5/4 B4/4 "
         & "B4/4 A4/4 D5/4 D5/4 D5/4 G4/4 C5/4 B4/4 B4/4 A4/4 E5/4 E5/4 "
         & "E5/4 D5/4 C5/4 B4/4 C5/8 A4/4 B4/2 C5/2 D5/4 G4/4 G4/4 A4/4 "
         & "B4/8";
   Drop_Bass : aliased constant String :=
         "G3/4 G4/4 G3/4 G4/4 G3/4 G4/4 G3/4 G4/4 G3/4 G4/4 G3/4 G4/4 "
         & "G3/4 G4/4 G3/4 G4/4 G3/4 G4/4 G3/4 G4/4 D3/4 D4/4 D3/4 D4/4 "
         & "G3/4 G4/4 G3/4 G4/4 D3/4 D4/4 D3/4 D4/4 G3/4 G4/4 G3/4 G4/4 "
         & "C3/4 C4/4 C3/4 C4/4 G3/4 G4/4 G3/4 G4/4 C3/4 C4/4 C3/4 C4/4 "
         & "C3/4 C4/4 C3/4 C4/4 G3/4 G4/4 G3/4 G4/4 D3/4 D4/4 D3/4 D4/4 "
         & "G3/4 G4/4 G3/4 G4/4";

   --  Climb
   Climb_Mel : aliased constant String :=
         "G4/4 G4/8 D4/4 G4/4 A4/8 D4/8 B4/4 A4/4 B4/4 C5/4 B4/8 A4/4 "
         & "G4/4 G4/8 F#4/4 E4/4 F#4/4 G4/4 A4/4 B4/4 F#4/8 E4/6 D4/2 "
         & "D4/12 D5/4 D5/4 C5/4 B4/4 C5/4 B4/8 A4/4 B4/4 G4/4 A4/4 F#4/6 "
         & "E4/2 D4/12 G4/4 G4/4 G4/4 F#4/4 G4/4 A4/8 G4/4 D4/4 B4/4 B4/4 "
         & "A4/4 B4/4 C5/8 B4/4 A4/4 B4/4 C5/4 B4/4 A4/4 G4/8 F#4/4 G4/4 "
         & "C5/8 B4/6 A4/2 G4/12";
   Climb_Bass : aliased constant String :=
         "R/4 G3/4 D4/4 G3/4 D4/4 D3/4 A4/4 D3/4 A4/4 G3/4 D4/4 G3/4 "
         & "D4/4 D3/4 A4/4 D3/4 A4/4 G3/4 D4/4 G3/4 D4/4 D3/4 A4/4 D3/4 "
         & "A4/4 D3/4 A4/4 D3/4 A4/4 D3/4 A4/4 D3/4 A4/4 G3/4 D4/4 G3/4 "
         & "D4/4 D3/4 A4/4 D3/4 A4/4 D3/4 A4/4 D3/4 A4/4 D3/4 A4/4 D3/4 "
         & "A4/4 G3/4 D4/4 G3/4 D4/4 D3/4 A4/4 D3/4 A4/4 G3/4 D4/4 G3/4 "
         & "D4/4 C3/4 G3/4 C3/4 G3/4 G3/4 D4/4 G3/4 D4/4 D3/4 A4/4 D3/4 "
         & "A4/4 D3/4 A4/4 D3/4 A4/4 G3/4 D4/4 G3/4";

   --  Crossing
   Crossing_Mel : aliased constant String :=
         "G4/4 G4/4 A4/2 G4/2 F#4/2 E4/2 D4/8 D4/4 E4/4 G4/4 G4/4 F#4/4 "
         & "G4/4 G4/8 G4/8 G4/4 G4/4 A4/2 G4/2 F#4/2 E4/2 D4/8 D4/4 E4/4 "
         & "G4/4 G4/4 F#4/4 G4/4 G4/8 G4/8 D5/2 C5/2 B4/2 C5/2 D5/2 B4/2 "
         & "C5/2 B4/2 A4/2 B4/2 C5/2 A4/2 B4/2 A4/2 G4/2 A4/2 B4/2 G4/2 "
         & "A4/2 G4/2 F#4/2 E4/2 D4/4 G4/4 A4/4 G4/2 F#4/2 G4/4 G4/12 R/4 "
         & "D5/2 C5/2 B4/2 C5/2 D5/2 B4/2 C5/2 B4/2 A4/2 B4/2 C5/2 A4/2 "
         & "B4/2 A4/2 G4/2 A4/2 B4/2 G4/2 A4/2 G4/2 F#4/2 E4/2 D4/4 G4/4 "
         & "A4/4 G4/2 F#4/2 G4/4 G4/12 R/4";
   Crossing_Bass : aliased constant String :=
         "G3/4 D4/4 G3/4 D4/4 D3/4 A3/4 D3/4 A3/4 G3/4 D4/4 G3/4 D4/4 "
         & "G3/4 D4/4 G3/4 D4/4 G3/4 D4/4 G3/4 D4/4 D3/4 A3/4 D3/4 A3/4 "
         & "G3/4 D4/4 G3/4 D4/4 G3/4 D4/4 G3/4 D4/4 G3/4 D4/4 G3/4 D4/4 "
         & "C3/4 G3/4 C3/4 G3/4 G3/4 D4/4 G3/4 D4/4 D3/4 A3/4 D3/4 A3/4 "
         & "G3/4 D4/4 G3/4 D4/4 G3/4 D4/4 G3/4 D4/4 C3/4 G3/4 C3/4 G3/4 "
         & "G3/4 D4/4 G3/4 D4/4 D3/4 A3/4 D3/4 A3/4 G3/4 D4/4 G3/4 D4/4";

   --  Rescue
   Rescue_Mel : aliased constant String :=
         "B4/4 A4/2 G4/4 E4/2 F#4/2 G4/2 F#4/2 E4/6 B4/4 A4/2 G4/4 E4/2 "
         & "F#4/2 G4/2 F#4/2 E4/6 G4/4 G4/2 A4/4 A4/2 B4/4 B4/2 D5/2 C5/2 "
         & "B4/2 A4/2 B4/2 A4/2 G4/4 F#4/2 E4/12 F#4/4 A4/2 G4/4 G4/2 G4/4 "
         & "D4/2 G4/4 E4/2 G4/6 G4/4 G4/2 G4/4 D4/2 G4/4 E4/2 G4/6 G4/4 "
         & "A4/2 B4/4 C5/2 B4/4 A4/2 B4/4 G4/2 G4/4 D4/2 G4/4 E4/2 G4/6";
   Rescue_Bass : aliased constant String :=
         "E2/4 E3/4 B3/4 B2/4 B3/4 F#3/4 E2/4 E3/4 B3/4 B2/4 B3/4 F#3/4 "
         & "G2/4 G3/4 D3/4 D2/4 D3/4 A3/4 B2/4 B3/4 F#3/4 E2/4 E3/4 B3/4 "
         & "D2/4 D3/4 A3/4 G2/4 G3/4 D3/4 G2/4 G3/4 D3/4 G2/4 G3/4 D3/4 "
         & "G2/4 G3/4 D3/4 C2/4 C3/4 G2/4 G2/4 G3/4 D3/4 G2/4 G3/4 D3/4";

   Defs : constant array (Song_Tune) of Song_Def :=
     (Title => (Title_Mel'Access, Title_Bass'Access, 150.0, 0, False, True),
      Rooftop => (Rooftop_Mel'Access, Rooftop_Bass'Access, 140.0, 0, True, True),
      Sleigh => (Sleigh_Mel'Access, Sleigh_Bass'Access, 176.0, 0, True, True),
      Sky => (Sky_Mel'Access, Sky_Bass'Access, 160.0, 12, True, True),
      Boss => (Boss_Mel'Access, Boss_Bass'Access, 184.0, 12, True, True),
      Maze => (Maze_Mel'Access, Maze_Bass'Access, 170.0, 0, True, True),
      Ice => (Ice_Mel'Access, Ice_Bass'Access, 150.0, 12, True, True),
      Drop => (Drop_Mel'Access, Drop_Bass'Access, 132.0, 12, True, True),
      Climb => (Climb_Mel'Access, Climb_Bass'Access, 132.0, 12, True, True),
      Crossing => (Crossing_Mel'Access, Crossing_Bass'Access, 150.0, 12, True, True),
      Rescue => (Rescue_Mel'Access, Rescue_Bass'Access, 138.0, 12, True, True),
      Victory => (Victory_Mel'Access, Victory_Bass'Access, 116.0, 0, False, True),
      Game_Over => (Game_Over_Mel'Access, Game_Over_Bass'Access, 96.0, 12, False, False));

   type Note is record
      Freq  : Float := 0.0;   --  0 = rest
      Steps : Positive := 1;
   end record;
   type Note_Array is array (Positive range <>) of Note;
   type Note_Access is access Note_Array;

   function Count_Tokens (Src : String) return Natural is
      N : Natural := 0;
   begin
      for I in Src'Range loop
         if Src (I) /= ' ' and then (I = Src'First or else Src (I - 1) = ' ') then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Count_Tokens;

   function Parse (Src : String; Transpose : Integer) return Note_Access is
      Result : constant Note_Access := new Note_Array (1 .. Count_Tokens (Src));
      N      : Natural := 0;
      I      : Positive := Src'First;
      Semi, Octave, Len : Integer;
   begin
      while I <= Src'Last loop
         if Src (I) = ' ' then
            I := I + 1;
         else
            N := N + 1;
            if Src (I) = 'R' then
               Semi := -1;
               I := I + 1;
            else
               Semi := (case Src (I) is
                           when 'C' => 0, when 'D' => 2, when 'E' => 4,
                           when 'F' => 5, when 'G' => 7, when 'A' => 9,
                           when others => 11);
               I := I + 1;
               if Src (I) = '#' then
                  Semi := Semi + 1;
                  I := I + 1;
               elsif Src (I) = 'b' then
                  Semi := Semi - 1;
                  I := I + 1;
               end if;
               Octave := Character'Pos (Src (I)) - Character'Pos ('0');
               I := I + 1;
               Semi := Semi + 12 * (Octave + 1) + Transpose;   --  MIDI number
            end if;
            I := I + 1;   --  skip '/'
            Len := 0;
            while I <= Src'Last and then Src (I) in '0' .. '9' loop
               Len := Len * 10 + Character'Pos (Src (I)) - Character'Pos ('0');
               I := I + 1;
            end loop;
            Result (N) :=
              (Freq  => (if Semi < 0 then 0.0
                         else 440.0 * 2.0 ** (Float (Semi - 69) / 12.0)),
               Steps => Positive'Max (1, Len));
         end if;
      end loop;
      return Result;
   end Parse;

   Melodies, Basses : array (Song_Tune) of Note_Access;

   ---------------------------------------------------------------------
   --  Communication between the game thread and the mixer task
   ---------------------------------------------------------------------

   Max_Queue : constant := 16;
   type Effect_Queue is array (1 .. Max_Queue) of Effect;

   protected Control is
      procedure Post (E : Effect);
      procedure Set_Tune (T : Tune);
      procedure Fetch (Q : out Effect_Queue; N : out Natural;
                       T : out Tune; Changed : out Boolean);
      procedure Set_Mute (M : Boolean);
      function Is_Muted return Boolean;
      procedure Set_Gains (Music, Effects : Float);
      function Music_Gain return Float;
      function Effects_Gain return Float;
      procedure Stop;
      function Stopping return Boolean;
   private
      Queue        : Effect_Queue;
      Count        : Natural := 0;
      Want         : Tune := Silence;
      Tune_Changed : Boolean := False;
      Mute         : Boolean := False;
      M_Gain       : Float := 0.64;
      E_Gain       : Float := 0.81;
      Halt         : Boolean := False;
   end Control;

   protected body Control is
      procedure Post (E : Effect) is
      begin
         if Count < Max_Queue then
            Count := Count + 1;
            Queue (Count) := E;
         end if;
      end Post;

      procedure Set_Tune (T : Tune) is
      begin
         Want := T;
         Tune_Changed := True;
      end Set_Tune;

      procedure Fetch (Q : out Effect_Queue; N : out Natural;
                       T : out Tune; Changed : out Boolean) is
      begin
         Q := Queue;
         N := Count;
         Count := 0;
         T := Want;
         Changed := Tune_Changed;
         Tune_Changed := False;
      end Fetch;

      procedure Set_Mute (M : Boolean) is
      begin
         Mute := M;
      end Set_Mute;

      function Is_Muted return Boolean is (Mute);

      procedure Set_Gains (Music, Effects : Float) is
      begin
         M_Gain := Music;
         E_Gain := Effects;
      end Set_Gains;

      function Music_Gain return Float is (M_Gain);
      function Effects_Gain return Float is (E_Gain);

      procedure Stop is
      begin
         Halt := True;
      end Stop;

      function Stopping return Boolean is (Halt);
   end Control;

   ---------------------------------------------------------------------
   --  The mixer task
   ---------------------------------------------------------------------

   task type Mixer;
   type Mixer_Access is access Mixer;
   The_Mixer : Mixer_Access;

   task body Mixer is

      type Voice is record
         Active : Boolean := False;
         List   : Seg_Access;
         Idx    : Positive := 1;
         Pos    : Natural := 0;
         Len    : Positive := 1;
         Phase  : Float := 0.0;
      end record;
      Voices    : array (1 .. 8) of Voice;
      Next_V    : Positive := 1;

      type Channel is record
         Idx      : Natural := 0;
         Left     : Natural := 0;    --  steps left of current note
         Freq     : Float := 0.0;
         Phase    : Float := 0.0;
         Pos, Len : Natural := 0;    --  samples into / length of note
      end record;
      Mel_C, Bass_C : Channel;

      Current     : Tune := Silence;
      Step_Len    : Positive := 1;
      Step_Pos    : Natural := 0;
      Step_Count  : Natural := 0;
      Kick_Pos, Hat_Pos, Snare_Pos : Natural := Natural'Last;

      Lfsr        : Unsigned_16 := 16#ACE1#;
      Noise_Val   : Float := 1.0;
      Drum_Noise  : Float := 1.0;

      Queue   : Effect_Queue;
      N_Queue : Natural;
      Want    : Tune;
      Changed : Boolean;

      Spec   : aliased Sample_Spec := (PA_SAMPLE_S16LE, Rate, 1);
      Attr   : aliased Buffer_Attr :=
        (Maxlength => unsigned'Last, Tlength => 4096, Prebuf => unsigned'Last,
         Minreq => unsigned'Last, Fragsize => unsigned'Last);
      Err    : aliased int := 0;
      Handle : System.Address;
      App_Name    : chars_ptr := New_String ("Save Christmas");
      Stream_Name : chars_ptr := New_String ("Game audio");

      type Sample_Buf is array (1 .. Block) of Integer_16;
      Buf : aliased Sample_Buf;
      Ok  : int;
      pragma Unreferenced (Ok);

      Inv_Rate : constant Float := 1.0 / Float (Rate);

      function Next_Noise return Float is
         Bit : constant Unsigned_16 := (Lfsr xor Shift_Right (Lfsr, 1)) and 1;
      begin
         Lfsr := Shift_Right (Lfsr, 1) or Shift_Left (Bit, 14);
         return (if (Lfsr and 1) = 1 then 1.0 else -1.0);
      end Next_Noise;

      procedure Start_Effect (E : Effect) is
         V : Voice renames Voices (Next_V);
      begin
         V := (Active => True, List => Effect_Def (E), Idx => 1, Pos => 0,
               Len => Positive'Max (1, Integer (Effect_Def (E) (1).Dur * Float (Rate))),
               Phase => 0.0);
         Next_V := (if Next_V = Voices'Last then 1 else Next_V + 1);
      end Start_Effect;

      procedure Start_Tune (T : Tune) is
      begin
         Current := T;
         Mel_C := (others => <>);
         Bass_C := (others => <>);
         Step_Pos := 0;
         Step_Count := 0;
         if T in Song_Tune then
            Step_Len := Positive (Float (Rate) * 60.0 / (Defs (T).BPM * 4.0));
         end if;
      end Start_Tune;

      procedure Advance (C : in out Channel; Notes : Note_Access;
                         Looping : Boolean; Ended : out Boolean) is
      begin
         Ended := False;
         if C.Left = 0 then
            C.Idx := C.Idx + 1;
            if C.Idx > Notes'Last then
               if not Looping then
                  Ended := True;
                  return;
               end if;
               C.Idx := 1;
            end if;
            C.Left := Notes (C.Idx).Steps;
            C.Freq := Notes (C.Idx).Freq;
            C.Pos := 0;
            C.Len := C.Left * Step_Len;
         end if;
         C.Left := C.Left - 1;
      end Advance;

      function Effects_Sample return Float is
         Sum, Frac, F, Env, V_Out : Float;
      begin
         Sum := 0.0;
         for V of Voices loop
            if V.Active then
               declare
                  Sg : Seg renames V.List (V.Idx);
               begin
                  Frac := Float (V.Pos) / Float (V.Len);
                  F := Sg.F0 + (Sg.F1 - Sg.F0) * Frac;
                  V.Phase := V.Phase + F * Inv_Rate;
                  if V.Phase >= 1.0 then
                     V.Phase := V.Phase - Float'Floor (V.Phase);
                     if Sg.W = Noise then
                        Noise_Val := Next_Noise;
                     end if;
                  end if;
                  V_Out := (case Sg.W is
                               when Square   => (if V.Phase < Sg.Duty then 1.0 else -1.0),
                               when Triangle => 4.0 * abs (V.Phase - 0.5) - 1.0,
                               when Saw      => 2.0 * V.Phase - 1.0,
                               when Noise    => Noise_Val);
                  Env := Sg.Vol * (if Sg.Decay then (1.0 - Frac) else 1.0);
                  Sum := Sum + V_Out * Env * 0.35;
                  V.Pos := V.Pos + 1;
                  if V.Pos >= V.Len then
                     if V.Idx < V.List'Last then
                        V.Idx := V.Idx + 1;
                        V.Pos := 0;
                        V.Len := Positive'Max
                          (1, Integer (V.List (V.Idx).Dur * Float (Rate)));
                     else
                        V.Active := False;
                     end if;
                  end if;
               end;
            end if;
         end loop;
         return Sum;
      end Effects_Sample;

      function Note_Env (C : Channel) return Float is
         T   : constant Float := Float (C.Pos) * Inv_Rate;
         Rel : constant Float := Float (C.Len) * 0.85;
         E   : Float;
      begin
         if T < 0.004 then
            E := T / 0.004;
         else
            E := 0.65 + 0.35 * Float'Max (0.0, 1.0 - (T - 0.004) / 0.12);
         end if;
         if Float (C.Pos) > Rel then
            E := E * Float'Max (0.0, 1.0 - (Float (C.Pos) - Rel) / (Float (C.Len) * 0.15 + 1.0));
         end if;
         return E;
      end Note_Env;

      function Music_Sample return Float is
         Sum, T, F : Float := 0.0;
         Ended     : Boolean;
      begin
         if Current not in Song_Tune then
            return 0.0;
         end if;
         --  step boundary: advance notes and trigger drums
         if Step_Pos = 0 then
            Advance (Mel_C, Melodies (Current), Defs (Current).Looping, Ended);
            if Ended then
               Current := Silence;
               return 0.0;
            end if;
            Advance (Bass_C, Basses (Current), True, Ended);
            if Defs (Current).Drums then
               if Step_Count mod 8 = 0 then
                  Kick_Pos := 0;
               elsif Step_Count mod 8 = 4 then
                  Snare_Pos := 0;
               end if;
               if Step_Count mod 2 = 0 then
                  Hat_Pos := 0;
               end if;
            end if;
            Step_Count := Step_Count + 1;
         end if;
         Step_Pos := (Step_Pos + 1) mod Step_Len;

         --  melody: 25% square with a little vibrato
         if Mel_C.Freq > 0.0 then
            T := Float (Mel_C.Pos) * Inv_Rate;
            F := Mel_C.Freq;
            if T > 0.15 then
               F := F * (1.0 + 0.005 * Sin (2.0 * Pi * 5.5 * T));
            end if;
            Mel_C.Phase := Mel_C.Phase + F * Inv_Rate;
            Mel_C.Phase := Mel_C.Phase - Float'Floor (Mel_C.Phase);
            Sum := Sum + (if Mel_C.Phase < 0.25 then 1.0 else -1.0)
              * Note_Env (Mel_C) * 0.085;
         end if;
         Mel_C.Pos := Mel_C.Pos + 1;

         --  bass: triangle
         if Bass_C.Freq > 0.0 then
            Bass_C.Phase := Bass_C.Phase + Bass_C.Freq * Inv_Rate;
            Bass_C.Phase := Bass_C.Phase - Float'Floor (Bass_C.Phase);
            Sum := Sum + (4.0 * abs (Bass_C.Phase - 0.5) - 1.0)
              * Note_Env (Bass_C) * 0.2;
         end if;
         Bass_C.Pos := Bass_C.Pos + 1;

         --  drums
         if Kick_Pos < 4000 then
            T := Float (Kick_Pos) * Inv_Rate;
            --  pitch sweeps from 150 Hz down to 45 Hz
            Sum := Sum + Sin (2.0 * Pi * (45.0 * T + 105.0 * (1.0 - Exp (-T * 25.0)) / 25.0))
              * (1.0 - Float (Kick_Pos) / 4000.0) * 0.3;
            Kick_Pos := Kick_Pos + 1;
         end if;
         if Hat_Pos < 1500 or else Snare_Pos < 5000 then
            if Step_Pos mod 2 = 0 then
               Drum_Noise := Next_Noise;
            end if;
         end if;
         if Hat_Pos < 1500 then
            Sum := Sum + Drum_Noise * (1.0 - Float (Hat_Pos) / 1500.0) * 0.03;
            Hat_Pos := Hat_Pos + 1;
         end if;
         if Snare_Pos < 5000 then
            Sum := Sum + Drum_Noise * (1.0 - Float (Snare_Pos) / 5000.0) * 0.08;
            Snare_Pos := Snare_Pos + 1;
         end if;
         return Sum;
      end Music_Sample;

      Mix    : Float;
      M_Gain : Float := 1.0;
      E_Gain : Float := 1.0;

   begin
      Handle := Pa_Simple_New
        (Null_Ptr, App_Name, PA_STREAM_PLAYBACK, Null_Ptr, Stream_Name,
         Spec'Access, System.Null_Address, Attr'Access, Err'Access);
      Free (App_Name);
      Free (Stream_Name);
      --  with no audio device the task simply ends and the game stays silent
      while Handle /= System.Null_Address and then not Control.Stopping loop
         Control.Fetch (Queue, N_Queue, Want, Changed);
         for I in 1 .. N_Queue loop
            Start_Effect (Queue (I));
         end loop;
         if Changed and then Want /= Current then
            Start_Tune (Want);
         end if;

         M_Gain := Control.Music_Gain;
         E_Gain := Control.Effects_Gain;
         if Control.Is_Muted then
            Buf := (others => 0);
            --  keep music position moving so un-muting resumes the song
            for I in Buf'Range loop
               Mix := Music_Sample + Effects_Sample;
            end loop;
         else
            for I in Buf'Range loop
               Mix := Music_Sample * M_Gain + Effects_Sample * E_Gain;
               --  soft clip
               Mix := Mix / (1.0 + abs Mix * 0.5);
               Buf (I) := Integer_16 (Float'Max (-1.0, Float'Min (1.0, Mix)) * 30_000.0);
            end loop;
         end if;
         Ok := Pa_Simple_Write (Handle, Buf'Address, size_t (Block * 2), Err'Access);
      end loop;
      if Handle /= System.Null_Address then
         Pa_Simple_Free (Handle);
      end if;
   exception
      when others =>
         null;   --  never let audio problems take down the game
   end Mixer;

   ---------------------------------------------------------------------

   Requested : Tune := Silence;

   procedure Init is
   begin
      if The_Mixer = null then
         The_Mixer := new Mixer;
      end if;
   end Init;

   procedure Shutdown is
   begin
      Control.Stop;
   end Shutdown;

   procedure Play (E : Effect) is
   begin
      Control.Post (E);
   end Play;

   procedure Music (T : Tune) is
   begin
      if T /= Requested then
         Requested := T;
         Control.Set_Tune (T);
      end if;
   end Music;

   procedure Toggle_Mute is
   begin
      Control.Set_Mute (not Control.Is_Muted);
   end Toggle_Mute;

   function Muted return Boolean is (Control.Is_Muted);

   ---------------------------------------------------------------------
   --  Volume settings
   ---------------------------------------------------------------------

   Music_Level   : Volume_Level := 8;
   Effects_Level : Volume_Level := 9;

   --  Perceived loudness is roughly logarithmic, so square the level.
   function Gain (L : Volume_Level) return Float is ((Float (L) / 10.0) ** 2);

   procedure Apply is
   begin
      Control.Set_Gains (Gain (Music_Level), Gain (Effects_Level));
   end Apply;

   procedure Set_Music_Volume (L : Volume_Level) is
   begin
      Music_Level := L;
      Apply;
   end Set_Music_Volume;

   procedure Set_Effects_Volume (L : Volume_Level) is
   begin
      Effects_Level := L;
      Apply;
   end Set_Effects_Volume;

   function Music_Volume return Volume_Level is (Music_Level);
   function Effects_Volume return Volume_Level is (Effects_Level);

   function Settings_File return String is
   begin
      if Ada.Environment_Variables.Exists ("HOME") then
         return Ada.Environment_Variables.Value ("HOME")
           & "/.xmas_arcade_settings";
      end if;
      return ".xmas_arcade_settings";
   end Settings_File;

   procedure Load_Settings is
      F : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Open (F, Ada.Text_IO.In_File, Settings_File);
      while not Ada.Text_IO.End_Of_File (F) loop
         declare
            Line : constant String := Ada.Text_IO.Get_Line (F);
            Sp   : Natural := 0;
         begin
            for I in Line'Range loop
               if Line (I) = ' ' then
                  Sp := I;
                  exit;
               end if;
            end loop;
            if Sp > 0 then
               declare
                  Key : constant String := Line (Line'First .. Sp - 1);
                  Val : constant Integer := Integer'Value (Line (Sp + 1 .. Line'Last));
               begin
                  if Key = "music" and then Val in Volume_Level then
                     Music_Level := Val;
                  elsif Key = "sound" and then Val in Volume_Level then
                     Effects_Level := Val;
                  elsif Key = "muted" then
                     Control.Set_Mute (Val /= 0);
                  end if;
               end;
            end if;
         exception
            when others =>
               null;   --  ignore a damaged line
         end;
      end loop;
      Ada.Text_IO.Close (F);
      Apply;
   exception
      when others =>
         if Ada.Text_IO.Is_Open (F) then
            Ada.Text_IO.Close (F);
         end if;
         Apply;
   end Load_Settings;

   procedure Save_Settings is
      F : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, Settings_File);
      Ada.Text_IO.Put_Line (F, "music" & Integer'Image (Music_Level));
      Ada.Text_IO.Put_Line (F, "sound" & Integer'Image (Effects_Level));
      Ada.Text_IO.Put_Line (F, "muted" & (if Control.Is_Muted then " 1" else " 0"));
      Ada.Text_IO.Close (F);
   exception
      when others =>
         null;
   end Save_Settings;

begin
   for T in Song_Tune loop
      Melodies (T) := Parse (Defs (T).Mel.all, Defs (T).Transpose);
      Basses (T) := Parse (Defs (T).Bass.all, 0);
   end loop;
end Sound;
