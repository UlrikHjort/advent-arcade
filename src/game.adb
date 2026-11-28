with Ada.Calendar;
with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;
with Gfx;     use Gfx;
with Input;   use Input;
with Effects;
with Session; use Session;
with Util;    use Util;
with Advent;  use Advent;
with Stage_Rooftop;
with Stage_Sleigh;
with Stage_Drop;
with Stage_Climb;
with Stage_Crossing;
with Stage_Rescue;
with Stage_Maze;
with Stage_Ice;
with Stage_Sky;
with Sound;
with Version;

package body Game is

   type Phase_T is (Title, Profiles, Options, Story, Calendar, Trophies,
                    Intro, Playing, Paused, Dying, Clear, Game_Over, Victory);

   Phase      : Phase_T := Title;
   Day        : Day_Num := 1;
   Timer      : Float := 0.0;
   Quit       : Boolean := False;
   Extra_T    : Float := 0.0;
   Msg_T      : Float := 0.0;
   Story_Seen : Boolean := False;
   Want_Pause : Boolean := False;   --  pause requested during a death

   --  options screen
   Opt_Row    : Natural := 0;       --  0 music, 1 sound effects, 2 difficulty
   Opt_Dirty  : Boolean := False;   --  volume changed, save on leaving
   Opt_Back   : Phase_T := Title;   --  where the options screen returns to

   --  player profile screen
   Prof_Row    : Positive := 1;
   Entering    : Boolean := False;  --  typing a new name
   Name_Buf    : String (1 .. 4 * Max_Name);
   Name_Len    : Natural := 0;
   Del_Confirm : Natural := 0;      --  row waiting for a second DEL press

   --  result of the last cleared day
   Earned      : Star_Count := 0;
   Earn_Lives  : Boolean := False;
   Earn_Perf   : Boolean := False;
   Stars_Shown : Natural := 0;

   --  debug overlay (--debug)
   Show_Debug  : Boolean := False;
   Fps         : Float := 0.0;
   Fps_Frames  : Natural := 0;
   Fps_Since   : Ada.Calendar.Time := Ada.Calendar.Clock;

   --  Calendar layout: doors in a 6 x 4 grid, numbers scattered like a
   --  real advent calendar.
   Grid_Cols : constant := 6;
   Door_W    : constant Float := 112.0;
   Door_H    : constant Float := 100.0;
   Grid_X    : constant Float := 34.0;
   Grid_Y    : constant Float := 105.0;
   Perm : constant array (0 .. 23) of Day_Num :=
     (7, 15, 2, 21, 11, 18,
      4, 23, 13, 1, 20, 9,
      16, 6, 24, 10, 3, 14,
      22, 12, 5, 19, 8, 17);
   Cursor : Natural := 9;   --  grid position (0 .. 23)

   function Position_Of (D : Day_Num) return Natural is
   begin
      for P in Perm'Range loop
         if Perm (P) = D then
            return P;
         end if;
      end loop;
      return 0;
   end Position_Of;

   function Door_X (P : Natural) return Float is
     (Grid_X + Float (P mod Grid_Cols) * (Door_W + 12.0));
   function Door_Y (P : Natural) return Float is
     (Grid_Y + Float (P / Grid_Cols) * (Door_H + 10.0));

   type Str is access constant String;
   type Lines2 is array (1 .. 2) of Str;
   Genre_Text : constant array (Genre) of Lines2 :=
     (Rooftop => (new String'("Hop across the snowy rooftops of Frostbite Town."),
                  new String'("ARROWS/WASD move   SPACE/UP jump   stomp the snowmen")),
      Sleigh  => (new String'("Race the sleigh along the winding forest road."),
                  new String'("LEFT/RIGHT steer   UP faster   DOWN brake")),
      Drop    => (new String'("Fly over the village and deliver presents by chimney."),
                  new String'("SPACE drop   UP/DOWN altitude   LEFT/RIGHT speed")),
      Climb   => (new String'("Climb the giant Christmas tree and put the star on top."),
                  new String'("ARROWS move   UP/DOWN climb   SPACE jump   candy cane smashes")),
      Crossing => (new String'("Hop an elf from the toy workshop to Santa's sleigh."),
                   new String'("ARROWS hop   ride logs and ice floes   cracked floes sink!")),
      Maze    => (new String'("Frost sprites haunt the gingerbread workshop."),
                  new String'("ARROWS/WASD move")),
      Breaker => (new String'("Comet the reindeer is frozen inside an ice wall."),
                  new String'("LEFT/RIGHT move   SPACE launch the snowball")),
      Rescue  => (new String'("Frostbite froze the workshop toys - free them with snowballs!"),
                  new String'("LEFT/RIGHT move   hold SPACE to fire   catch the presents")),
      Sky     => (new String'("Frostbite's goblin drones fill the night sky."),
                  new String'("ARROWS move   hold SPACE to fire candy canes")));

   --  A joke (or greeting) behind every door, shown when the day is cleared.
   Jokes : constant array (Day_Num) of Lines2 :=
     ((new String'("What do snowmen eat for lunch?"), new String'("Iceberg-ers!")),
      (new String'("Why is Santa so good at karate?"), new String'("He has a black belt!")),
      (new String'("What do you call an elf who sings?"), new String'("A wrapper!")),
      (new String'("How do sheep say Merry Christmas?"), new String'("Fleece Navidad!")),
      (new String'("What does a snowman like to drink?"), new String'("Iced tea!")),
      (new String'("What do reindeer hang on their trees?"), new String'("Horn-aments!")),
      (new String'("Where do snowmen keep their money?"), new String'("In a snowbank!")),
      (new String'("What did one snowman say to the other?"),
       new String'("Can you smell carrots?")),
      (new String'("Why was the Christmas tree bad at knitting?"),
       new String'("It kept dropping its needles!")),
      (new String'("What do you get if you cross a snowman and a vampire?"),
       new String'("Frostbite!")),
      (new String'("What is every elf's favourite music?"), new String'("Wrap music!")),
      (new String'("Why does Santa go down the chimney?"),
       new String'("Because it soots him!")),
      (new String'("What did the gingerbread man put on his bed?"),
       new String'("A cookie sheet!")),
      (new String'("What falls at Christmas but never gets hurt?"), new String'("Snow!")),
      (new String'("How does a snowman get around?"), new String'("By riding an icicle!")),
      (new String'("What do you call a cat on the beach at Christmas?"),
       new String'("Sandy Claws!")),
      (new String'("What do elves learn at school?"), new String'("The elf-abet!")),
      (new String'("What do you call a snowman in July?"), new String'("A puddle!")),
      (new String'("What does Santa do in his garden?"), new String'("Hoe, hoe, hoe!")),
      (new String'("What do you call a reindeer with no eyes?"),
       new String'("No eye-deer!")),
      (new String'("Who delivers presents to cats?"), new String'("Santa Paws!")),
      (new String'("What is a snowman's favourite breakfast?"), new String'("Snowflakes!")),
      (new String'("What do you call a penguin in the desert?"), new String'("Lost!")),
      (new String'("Merry Christmas from Santa and all the elves!"),
       new String'("Thank you for saving Christmas!")));

   Genre_Tune : constant array (Genre) of Sound.Tune :=
     (Rooftop => Sound.Rooftop, Sleigh => Sound.Sleigh, Drop => Sound.Drop,
      Climb => Sound.Climb, Crossing => Sound.Crossing,
      Rescue => Sound.Rescue,
      Maze => Sound.Maze, Breaker => Sound.Ice, Sky => Sound.Sky);

   Diff_Names : constant array (Difficulty_T) of Str :=
     (new String'("EASY"), new String'("NORMAL"), new String'("HARD"));

   ---------------------------------------------------------------------
   --  Badges for the trophy shelf
   ---------------------------------------------------------------------

   type Badge is (First_Door, First_Week, Halfway, Star_Collector,
                  Frostbite_Fled, Christmas_Saved, All_Doors, Perfectionist,
                  Champ_Rooftop, Champ_Sleigh, Champ_Drop, Champ_Climb,
                  Champ_Crossing, Champ_Maze, Champ_Rescue,
                  Champ_Breaker, Champ_Sky);

   function Genre_Champion (Gn : Genre) return Boolean is
   begin
      for D in Day_Num loop
         if Genre_Of (D) = Gn and then Stars (D) < 3 then
            return False;
         end if;
      end loop;
      return True;
   end Genre_Champion;

   function Has (B : Badge) return Boolean is
     (case B is
         when First_Door      => Done_Count >= 1,
         when First_Week      => (for all D in 1 .. 7 => Done (D)),
         when Halfway         => Done_Count >= 12,
         when Star_Collector  => Star_Total >= 36,
         when Frostbite_Fled  =>
            (for all D in Day_Num =>
               Genre_Of (D) /= Sky or else D = 24 or else Done (D)),
         when Christmas_Saved => Done (24),
         when All_Doors       => Done_Count = 24,
         when Perfectionist   => Star_Total = 72,
         when Champ_Rooftop   => Genre_Champion (Rooftop),
         when Champ_Sleigh    => Genre_Champion (Sleigh),
         when Champ_Drop      => Genre_Champion (Drop),
         when Champ_Climb     => Genre_Champion (Climb),
         when Champ_Crossing  => Genre_Champion (Crossing),
         when Champ_Rescue    => Genre_Champion (Rescue),
         when Champ_Maze      => Genre_Champion (Maze),
         when Champ_Breaker   => Genre_Champion (Breaker),
         when Champ_Sky       => Genre_Champion (Sky));

   function Badge_Title (B : Badge) return String is
     (case B is
         when First_Door      => "First Door",
         when First_Week      => "First Week",
         when Halfway         => "Halfway There",
         when Star_Collector  => "Star Collector",
         when Frostbite_Fled  => "Frostbite Fled",
         when Christmas_Saved => "Christmas Saved",
         when All_Doors       => "Every Door",
         when Perfectionist   => "Perfectionist",
         when Champ_Rooftop   => "Rooftop Champion",
         when Champ_Sleigh    => "Sleigh Champion",
         when Champ_Drop      => "Delivery Champion",
         when Champ_Climb     => "Climbing Champion",
         when Champ_Crossing  => "Crossing Champion",
         when Champ_Rescue    => "Rescue Champion",
         when Champ_Maze      => "Maze Champion",
         when Champ_Breaker   => "Ice Champion",
         when Champ_Sky       => "Sky Champion");

   function Badge_Text (B : Badge) return String is
     (case B is
         when First_Door      => "Complete any door",
         when First_Week      => "Complete days 1 to 7",
         when Halfway         => "Complete 12 doors",
         when Star_Collector  => "Earn 36 stars",
         when Frostbite_Fled  => "Chase Frostbite off twice",
         when Christmas_Saved => "Win the Christmas Eve showdown",
         when All_Doors       => "Complete all 24 doors",
         when Perfectionist   => "Earn all 72 stars",
         when others          => "3 stars on every day of the genre");

   ---------------------------------------------------------------------
   --  Stage dispatch
   ---------------------------------------------------------------------

   function G return Genre is (Genre_Of (Day));

   procedure S_Start is
      L : constant Positive := Level_Of (Day);
   begin
      case G is
         when Rooftop => Stage_Rooftop.Start (L);
         when Sleigh  => Stage_Sleigh.Start (L);
         when Drop    => Stage_Drop.Start (L);
         when Climb   => Stage_Climb.Start (L);
         when Crossing => Stage_Crossing.Start (L);
         when Rescue  => Stage_Rescue.Start (L);
         when Maze    => Stage_Maze.Start (L);
         when Breaker => Stage_Ice.Start (L);
         when Sky     => Stage_Sky.Start (L);
      end case;
   end S_Start;

   procedure S_Respawn is
   begin
      case G is
         when Rooftop => Stage_Rooftop.Respawn;
         when Sleigh  => Stage_Sleigh.Respawn;
         when Drop    => Stage_Drop.Respawn;
         when Climb   => Stage_Climb.Respawn;
         when Crossing => Stage_Crossing.Respawn;
         when Rescue  => Stage_Rescue.Respawn;
         when Maze    => Stage_Maze.Respawn;
         when Breaker => Stage_Ice.Respawn;
         when Sky     => Stage_Sky.Respawn;
      end case;
   end S_Respawn;

   procedure S_Update (Dt : Float) is
   begin
      case G is
         when Rooftop => Stage_Rooftop.Update (Dt);
         when Sleigh  => Stage_Sleigh.Update (Dt);
         when Drop    => Stage_Drop.Update (Dt);
         when Climb   => Stage_Climb.Update (Dt);
         when Crossing => Stage_Crossing.Update (Dt);
         when Rescue  => Stage_Rescue.Update (Dt);
         when Maze    => Stage_Maze.Update (Dt);
         when Breaker => Stage_Ice.Update (Dt);
         when Sky     => Stage_Sky.Update (Dt);
      end case;
   end S_Update;

   procedure S_Draw (Cr : Ctx) is
   begin
      case G is
         when Rooftop => Stage_Rooftop.Draw (Cr);
         when Sleigh  => Stage_Sleigh.Draw (Cr);
         when Drop    => Stage_Drop.Draw (Cr);
         when Climb   => Stage_Climb.Draw (Cr);
         when Crossing => Stage_Crossing.Draw (Cr);
         when Rescue  => Stage_Rescue.Draw (Cr);
         when Maze    => Stage_Maze.Draw (Cr);
         when Breaker => Stage_Ice.Draw (Cr);
         when Sky     => Stage_Sky.Draw (Cr);
      end case;
   end S_Draw;

   function S_Status return Stage_Status is
     (case G is
         when Rooftop => Stage_Rooftop.Status,
         when Sleigh  => Stage_Sleigh.Status,
         when Drop    => Stage_Drop.Status,
         when Climb   => Stage_Climb.Status,
         when Crossing => Stage_Crossing.Status,
         when Rescue  => Stage_Rescue.Status,
         when Maze    => Stage_Maze.Status,
         when Breaker => Stage_Ice.Status,
         when Sky     => Stage_Sky.Status);

   function S_Progress return String is
     (case G is
         when Rooftop => Stage_Rooftop.Progress,
         when Sleigh  => Stage_Sleigh.Progress,
         when Drop    => Stage_Drop.Progress,
         when Climb   => Stage_Climb.Progress,
         when Crossing => Stage_Crossing.Progress,
         when Rescue  => Stage_Rescue.Progress,
         when Maze    => Stage_Maze.Progress,
         when Breaker => Stage_Ice.Progress,
         when Sky     => Stage_Sky.Progress);

   function S_Goal return String is
     (case G is
         when Rooftop => Stage_Rooftop.Goal_Text,
         when Sleigh  => Stage_Sleigh.Goal_Text,
         when Drop    => Stage_Drop.Goal_Text,
         when Climb   => Stage_Climb.Goal_Text,
         when Crossing => Stage_Crossing.Goal_Text,
         when Rescue  => Stage_Rescue.Goal_Text,
         when Maze    => Stage_Maze.Goal_Text,
         when Breaker => Stage_Ice.Goal_Text,
         when Sky     => Stage_Sky.Goal_Text);

   function S_Perfect return Boolean is
     (case G is
         when Rooftop => Stage_Rooftop.Perfect,
         when Sleigh  => Stage_Sleigh.Perfect,
         when Drop    => Stage_Drop.Perfect,
         when Climb   => Stage_Climb.Perfect,
         when Crossing => Stage_Crossing.Perfect,
         when Rescue  => Stage_Rescue.Perfect,
         when Maze    => Stage_Maze.Perfect,
         when Breaker => Stage_Ice.Perfect,
         when Sky     => Stage_Sky.Perfect);

   function S_Perfect_Text return String is
     (case G is
         when Rooftop => Stage_Rooftop.Perfect_Text,
         when Sleigh  => Stage_Sleigh.Perfect_Text,
         when Drop    => Stage_Drop.Perfect_Text,
         when Climb   => Stage_Climb.Perfect_Text,
         when Crossing => Stage_Crossing.Perfect_Text,
         when Rescue  => Stage_Rescue.Perfect_Text,
         when Maze    => Stage_Maze.Perfect_Text,
         when Breaker => Stage_Ice.Perfect_Text,
         when Sky     => Stage_Sky.Perfect_Text);

   ---------------------------------------------------------------------
   --  Flow helpers
   ---------------------------------------------------------------------

   procedure To_Calendar is
   begin
      Phase := Calendar;
      Timer := 0.0;
      Effects.Clear;
      Sound.Music (Sound.Title);
      Session.Save_Hi;
   end To_Calendar;

   procedure Begin_Day (D : Day_Num) is
   begin
      Day := D;
      Session.Reset;
      Effects.Clear;
      S_Start;
      Sound.Music (Genre_Tune (G));
      Phase := Intro;
      Timer := 0.0;
   end Begin_Day;

   procedure Profile_Chosen is
   begin
      Del_Confirm := 0;
      if not Story_Seen and then Done_Count = 0 then
         Phase := Story;
         Timer := 0.0;
      else
         To_Calendar;
      end if;
   end Profile_Chosen;

   procedure Open_Profiles is
   begin
      Phase := Profiles;
      Timer := 0.0;
      Del_Confirm := 0;
      Entering := Profile_Count = 0;
      Name_Len := 0;
      Prof_Row := (if Current > 0 then Current else 1);
      Sound.Music (Sound.Title);
   end Open_Profiles;

   procedure Init is
   begin
      Advent.Init;
      Session.Load_Hi;
      Sound.Load_Settings;
      Cursor := Position_Of (Day_Num'Max (1, Natural'Min (24, Open_Count)));
      Phase := Title;
      Sound.Music (Sound.Title);
   end Init;

   procedure Shutdown is
   begin
      Session.Save_Hi;
      if Opt_Dirty then
         Sound.Save_Settings;
      end if;
   end Shutdown;

   function Quit_Requested return Boolean is (Quit);

   procedure Focus_Lost is
   begin
      if Phase = Playing then
         Phase := Paused;
         Opt_Row := 0;
      elsif Phase = Dying then
         Want_Pause := True;
      end if;
   end Focus_Lost;

   function Go return Boolean is
     (Pressed (K_Start) or else Pressed (K_Action));

   ---------------------------------------------------------------------
   --  Options (volume + difficulty)
   ---------------------------------------------------------------------

   --  Up/Down picks a row, Left/Right changes it. Rows = 2 on the pause
   --  screen (no changing difficulty mid-game) and 3 on the options screen.
   procedure Update_Options (Rows : Positive) is
      use Sound;
      Step : Integer := 0;
   begin
      if Opt_Row >= Rows then
         Opt_Row := 0;
      end if;
      if Pressed (K_Up) then
         Opt_Row := (Opt_Row + Rows - 1) mod Rows;
         Sound.Play (Sound.Bounce);
      elsif Pressed (K_Down) then
         Opt_Row := (Opt_Row + 1) mod Rows;
         Sound.Play (Sound.Bounce);
      end if;
      if Pressed (K_Left) then
         Step := -1;
      elsif Pressed (K_Right) then
         Step := 1;
      end if;
      if Step /= 0 then
         case Opt_Row is
            when 0 =>
               Set_Music_Volume (Integer'Max (0, Integer'Min (10, Music_Volume + Step)));
               Opt_Dirty := True;
            when 1 =>
               Set_Effects_Volume (Integer'Max (0, Integer'Min (10, Effects_Volume + Step)));
               Sound.Play (Sound.Pickup);   --  let the player hear the new level
               Opt_Dirty := True;
            when others =>
               Advent.Set_Difficulty
                 (Difficulty_T'Val
                    (Integer'Max (0, Integer'Min (2, Difficulty_T'Pos (Difficulty) + Step))));
               Sound.Play (Sound.Menu);
         end case;
      end if;
   end Update_Options;

   procedure Save_Options is
   begin
      if Opt_Dirty then
         Sound.Save_Settings;
         Opt_Dirty := False;
      end if;
   end Save_Options;

   procedure Open_Options (Back : Phase_T) is
   begin
      Opt_Back := Back;
      Opt_Row := 0;
      Phase := Options;
      Sound.Play (Sound.Menu);
   end Open_Options;

   ---------------------------------------------------------------------
   --  Profiles screen
   ---------------------------------------------------------------------

   function Char_Count (S : String) return Natural is
      N : Natural := 0;
   begin
      for C of S loop
         if Character'Pos (C) / 64 /= 2 then   --  not a UTF-8 continuation byte
            N := N + 1;
         end if;
      end loop;
      return N;
   end Char_Count;

   procedure Update_Name_Entry is
      T : constant String := Typed;
   begin
      for C of T loop
         if Name_Len < Name_Buf'Last
           and then (Char_Count (Name_Buf (1 .. Name_Len)) < Max_Name
                     or else Character'Pos (C) / 64 = 2)
         then
            Name_Len := Name_Len + 1;
            Name_Buf (Name_Len) := C;
         end if;
      end loop;
      if Pressed (K_Backspace) and then Name_Len > 0 then
         --  remove one whole UTF-8 character
         while Name_Len > 1 and then Character'Pos (Name_Buf (Name_Len)) / 64 = 2 loop
            Name_Len := Name_Len - 1;
         end loop;
         Name_Len := Name_Len - 1;
      end if;
      if Pressed (K_Escape) then
         Entering := False;
         if Profile_Count = 0 then
            Phase := Title;
         end if;
      elsif Pressed (K_Start) and then Name_Len > 0 then
         declare
            P : constant Natural := Add_Profile (Name_Buf (1 .. Name_Len));
         begin
            if P > 0 then
               Select_Profile (P);
               Entering := False;
               Sound.Play (Sound.Door_Open);
               Profile_Chosen;
            end if;
         end;
      end if;
   end Update_Name_Entry;

   procedure Update_Profiles is
      Rows : constant Positive :=
        Profile_Count + (if Profile_Count < Max_Profiles then 1 else 0);
   begin
      if Entering then
         Update_Name_Entry;
         return;
      end if;
      if Prof_Row > Rows then
         Prof_Row := Rows;
      end if;
      if Pressed (K_Up) then
         Prof_Row := (if Prof_Row = 1 then Rows else Prof_Row - 1);
         Del_Confirm := 0;
         Sound.Play (Sound.Bounce);
      elsif Pressed (K_Down) then
         Prof_Row := (if Prof_Row = Rows then 1 else Prof_Row + 1);
         Del_Confirm := 0;
         Sound.Play (Sound.Bounce);
      end if;
      if Pressed (K_Escape) then
         Phase := Title;
      elsif Pressed (K_Delete) and then Prof_Row <= Profile_Count then
         if Del_Confirm = Prof_Row then
            Delete_Profile (Prof_Row);
            Del_Confirm := 0;
            Sound.Play (Sound.Explode);
         else
            Del_Confirm := Prof_Row;
            Sound.Play (Sound.Locked);
         end if;
      elsif Go then
         if Prof_Row <= Profile_Count then
            Select_Profile (Prof_Row);
            Sound.Play (Sound.Menu);
            Profile_Chosen;
         else
            Entering := True;
            Name_Len := 0;
            Sound.Play (Sound.Menu);
         end if;
      end if;
   end Update_Profiles;

   ---------------------------------------------------------------------

   procedure Update_Calendar is
      Col : Integer := Cursor mod Grid_Cols;
      Row : Integer := Cursor / Grid_Cols;
      D   : Day_Num;
   begin
      if Pressed (K_Left) then
         Col := (Col + Grid_Cols - 1) mod Grid_Cols;
      elsif Pressed (K_Right) then
         Col := (Col + 1) mod Grid_Cols;
      elsif Pressed (K_Up) then
         Row := (Row + 3) mod 4;
      elsif Pressed (K_Down) then
         Row := (Row + 1) mod 4;
      end if;
      if Row * Grid_Cols + Col /= Cursor then
         Cursor := Row * Grid_Cols + Col;
         Sound.Play (Sound.Bounce);
         Msg_T := 0.0;
      end if;
      D := Perm (Cursor);
      if Pressed (K_Escape) then
         Open_Profiles;
      elsif Pressed (K_Trophies) then
         Phase := Trophies;
         Sound.Play (Sound.Menu);
      elsif Pressed (K_Options) then
         Open_Options (Calendar);
      elsif Go then
         if Is_Open (D) then
            Sound.Play (Sound.Door_Open);
            Begin_Day (D);
         else
            Sound.Play (Sound.Locked);
            Msg_T := 2.0;
         end if;
      end if;
   end Update_Calendar;

   procedure Day_Cleared is
   begin
      Phase := Clear;
      Timer := 0.0;
      Add_Score (5000);
      Earn_Lives := Lives_Lost = 0;
      Earn_Perf := S_Perfect;
      Earned := 1 + (if Earn_Lives then 1 else 0) + (if Earn_Perf then 1 else 0);
      Stars_Shown := 0;
      Advent.Record_Clear (Day, Score, Earned);
      Sound.Music (Sound.Silence);
      Sound.Play (Sound.Clear);
   end Day_Cleared;

   procedure Update (Dt : Float) is
      Typing : constant Boolean := Phase = Profiles and then Entering;
   begin
      Session.Clock := Session.Clock + Dt;
      Timer := Timer + Dt;
      Effects.Update (Dt);
      Effects.Snow_Update (Dt);
      if Session.Got_Extra then
         Session.Got_Extra := False;
         Extra_T := 2.0;
         Sound.Play (Sound.Extra_Life);
      end if;
      if Extra_T > 0.0 then
         Extra_T := Extra_T - Dt;
      end if;
      if Msg_T > 0.0 then
         Msg_T := Msg_T - Dt;
      end if;
      if not Typing then
         if Pressed (K_Mute) then
            Sound.Toggle_Mute;
            Opt_Dirty := True;
         end if;
         if Debug_Mode and then Pressed (K_Debug) then
            Show_Debug := not Show_Debug;
         end if;
      end if;

      case Phase is
         when Title =>
            if Pressed (K_Escape) then
               Quit := True;
            elsif Pressed (K_Options) then
               Open_Options (Title);
            elsif Go then
               Sound.Play (Sound.Menu);
               Open_Profiles;
            end if;

         when Profiles =>
            Update_Profiles;

         when Options =>
            Update_Options ((if Current > 0 then 3 else 2));
            if Pressed (K_Escape) or else Pressed (K_Options) or else Pressed (K_Start) then
               Save_Options;
               Phase := Opt_Back;
               Sound.Play (Sound.Menu);
            end if;

         when Story =>
            if Pressed (K_Escape) then
               Open_Profiles;
            elsif Timer > 0.5 and then Go then
               Story_Seen := True;
               Sound.Play (Sound.Menu);
               To_Calendar;
            end if;

         when Calendar =>
            Update_Calendar;

         when Trophies =>
            if Pressed (K_Escape) or else Pressed (K_Trophies) or else Go then
               Phase := Calendar;
               Sound.Play (Sound.Menu);
            end if;

         when Intro =>
            if Pressed (K_Escape) then
               To_Calendar;
            elsif Timer > 0.5 and then Go then
               Sound.Play (Sound.Menu);
               Phase := Playing;
               Input.Clear;
            end if;

         when Playing =>
            if Pressed (K_Pause) or else Pressed (K_Escape) then
               Phase := Paused;
               Opt_Row := 0;
               Sound.Play (Sound.Pause);
            else
               S_Update (Dt);
               case (if Debug_Mode and then Pressed (K_Dbg_Clear) then Cleared
                     elsif Debug_Mode and then Pressed (K_Dbg_Kill) then Died
                     else S_Status) is
                  when Cleared =>
                     Day_Cleared;
                  when Died =>
                     Phase := Dying;
                     Timer := 0.0;
                     Lives_Lost := Lives_Lost + 1;
                     Sound.Play (Sound.Hurt);
                  when Running =>
                     null;
               end case;
            end if;

         when Paused =>
            Update_Options (2);
            if Pressed (K_Pause) or else Pressed (K_Start) then
               Save_Options;
               Phase := Playing;
               Sound.Play (Sound.Pause);
            elsif Pressed (K_Escape) then
               Save_Options;
               To_Calendar;
            end if;

         when Dying =>
            S_Update (Dt);
            if Pressed (K_Pause) or else Pressed (K_Escape) then
               Want_Pause := True;
            end if;
            if Timer > 1.6 then
               if Lives <= 1 then
                  Lives := 0;
                  Phase := Game_Over;
                  Session.Save_Hi;
                  Sound.Music (Sound.Game_Over);
               else
                  Lives := Lives - 1;
                  S_Respawn;
                  Phase := (if Want_Pause then Paused else Playing);
                  Opt_Row := 0;
               end if;
               Want_Pause := False;
               Timer := 0.0;
            end if;

         when Clear =>
            S_Update (Dt);
            --  stars pop in one by one
            if Stars_Shown < Earned and then Timer > 0.6 + 0.45 * Float (Stars_Shown) then
               Stars_Shown := Stars_Shown + 1;
               Sound.Play (Sound.Bell);
            end if;
            if Timer > 1.2 and then Go then
               if Day = 24 then
                  Phase := Victory;
                  Timer := 0.0;
                  Effects.Clear;
                  Sound.Music (Sound.Victory);
               else
                  To_Calendar;
               end if;
            end if;

         when Game_Over =>
            if Timer > 1.5 and then (Go or else Pressed (K_Escape)) then
               To_Calendar;
            end if;

         when Victory =>
            if Rnd < 0.08 then
               if Rnd < 0.5 then
                  Sound.Play (Sound.Explode);
               end if;
               Effects.Burst (Rnd (60.0, 740.0), Rnd (60.0, 300.0),
                              (case Rnd_Int (1, 4) is
                                  when 1 => Red, when 2 => Gold,
                                  when 3 => Green, when others => Ice),
                              40, 220.0, 60.0);
            end if;
            if Timer > 3.0 and then (Go or else Pressed (K_Escape)) then
               To_Calendar;
            end if;
      end case;
   end Update;

   ---------------------------------------------------------------------
   --  Screens
   ---------------------------------------------------------------------

   procedure Genre_Icon (Cr : Ctx; Gn : Genre; X, Y, S : Float) is
      --  S is roughly the icon size in pixels
      K : constant Float := S / 40.0;
   begin
      case Gn is
         when Rooftop =>
            Rect (Cr, X - 14.0 * K, Y + 2.0 * K, 28.0 * K, 16.0 * K, Rgb (0.55, 0.2, 0.15));
            Rect (Cr, X - 16.0 * K, Y, 32.0 * K, 5.0 * K, Snow);
            Push (Cr, X, Y + 2.0 * K, 0.0, K * 0.75, K * 0.75);
            Santa (Cr, 0.0, 0.0, 1, 0.0, False);
            Pop (Cr);
         when Sleigh =>
            Push (Cr, X, Y + 8.0 * K, 0.0, K * 0.75, K * 0.75);
            Sleigh_Top (Cr, 0.0, 0.0, Session.Clock);
            Pop (Cr);
         when Drop =>
            Present (Cr, X, Y - 4.0 * K, 22.0 * K, Red, Gold);
            Rect (Cr, X - 9.0 * K, Y + 10.0 * K, 18.0 * K, 12.0 * K, Rgb (0.55, 0.2, 0.15));
            Rect (Cr, X - 11.0 * K, Y + 8.0 * K, 22.0 * K, 4.0 * K, Snow);
         when Climb =>
            Triangle (Cr, X, Y - 18.0 * K, X - 16.0 * K, Y + 16.0 * K, X + 16.0 * K,
                      Y + 16.0 * K, Dark_Green);
            Line (Cr, X + 6.0 * K, Y - 4.0 * K, X + 6.0 * K, Y + 16.0 * K, 1.5 * K, White);
            Line (Cr, X + 12.0 * K, Y - 4.0 * K, X + 12.0 * K, Y + 16.0 * K, 1.5 * K, White);
            for R in 0 .. 3 loop
               Line (Cr, X + 6.0 * K, Y + Float (R) * 5.0 * K - 1.0 * K, X + 12.0 * K,
                     Y + Float (R) * 5.0 * K - 1.0 * K, 1.5 * K, Red);
            end loop;
            Star (Cr, X, Y - 18.0 * K, 7.0 * K, 3.0 * K, 5, 0.0, Gold);
            Circle (Cr, X - 6.0 * K, Y + 10.0 * K, 4.5 * K, Snow);
         when Crossing =>
            Rect (Cr, X - 18.0 * K, Y + 6.0 * K, 36.0 * K, 12.0 * K, Rgb (0.3, 0.3, 0.35));
            Rect (Cr, X - 14.0 * K, Y + 11.0 * K, 8.0 * K, 2.0 * K, White);
            Rect (Cr, X + 6.0 * K, Y + 11.0 * K, 8.0 * K, 2.0 * K, White);
            Elf (Cr, X, Y + 14.0 * K, 0.75 * K, 1, 0.0, True);
         when Maze =>
            Santa_Face (Cr, X - 6.0 * K, Y + 2.0 * K, 12.0 * K, 1.0, 0.0, 0.7);
            Cookie (Cr, X + 12.0 * K, Y + 4.0 * K, 5.0 * K);
         when Breaker =>
            Round_Rect (Cr, X - 18.0 * K, Y - 14.0 * K, 36.0 * K, 30.0 * K, 5.0 * K,
                        Rgb (0.6, 0.85, 1.0, 0.8));
            Reindeer_Face (Cr, X, Y + 6.0 * K, 0.17 * K, False);
         when Rescue =>
            Circle (Cr, X - 7.0 * K, Y - 12.0 * K, 4.0 * K, Rgb (0.6, 0.38, 0.18));
            Circle (Cr, X + 7.0 * K, Y - 12.0 * K, 4.0 * K, Rgb (0.6, 0.38, 0.18));
            Circle (Cr, X, Y - 5.0 * K, 9.0 * K, Rgb (0.6, 0.38, 0.18));
            Circle (Cr, X - 3.0 * K, Y - 7.0 * K, 1.3 * K, Black);
            Circle (Cr, X + 3.0 * K, Y - 7.0 * K, 1.3 * K, Black);
            Round_Rect (Cr, X - 14.0 * K, Y - 20.0 * K, 28.0 * K, 26.0 * K, 7.0 * K,
                        Rgb (0.6, 0.85, 1.0, 0.45));
            Round_Rect (Cr, X - 12.0 * K, Y + 8.0 * K, 24.0 * K, 8.0 * K, 3.0 * K, Red);
            Round_Rect (Cr, X - 2.0 * K, Y + 2.0 * K, 4.0 * K, 8.0 * K, 2.0 * K, White);
         when Sky =>
            Bell (Cr, X - 8.0 * K, Y, 10.0 * K, -0.3);
            Star (Cr, X + 11.0 * K, Y - 6.0 * K, 9.0 * K, 4.0 * K, 5, 0.0, Gold);
      end case;
   end Genre_Icon;

   --  A row of 3 stars, the first N filled.
   procedure Star_Row (Cr : Ctx; X, Y, R : Float; N : Natural) is
   begin
      for K in 1 .. 3 loop
         Star (Cr, X + Float (K - 2) * R * 2.3, Y, R, R * 0.45, 5, 0.0,
               (if K <= N then Gold else Rgb (1.0, 1.0, 1.0, 0.18)));
      end loop;
   end Star_Row;

   procedure Check_Mark (Cr : Ctx; X, Y : Float; Ok : Boolean) is
   begin
      if Ok then
         Line (Cr, X - 6.0, Y - 4.0, X - 1.0, Y + 2.0, 3.0, Green);
         Line (Cr, X - 1.0, Y + 2.0, X + 8.0, Y - 9.0, 3.0, Green);
      else
         Line (Cr, X - 5.0, Y - 8.0, X + 5.0, Y + 2.0, 3.0, Rgb (0.9, 0.3, 0.3));
         Line (Cr, X + 5.0, Y - 8.0, X - 5.0, Y + 2.0, 3.0, Rgb (0.9, 0.3, 0.3));
      end if;
   end Check_Mark;

   procedure Draw_Hills (Cr : Ctx; T : Float) is
   begin
      Ellipse (Cr, 180.0, 640.0, 420.0, 160.0, Rgb (0.82, 0.88, 0.98));
      Ellipse (Cr, 680.0, 660.0, 440.0, 170.0, Snow);
      Tree (Cr, 70.0, 540.0, 120.0, True, T);
      Tree (Cr, 160.0, 560.0, 80.0, True, T + 0.5);
      Tree (Cr, 720.0, 560.0, 140.0, True, T + 1.0);
      Tree (Cr, 620.0, 580.0, 70.0, True, T + 1.5);
   end Draw_Hills;

   procedure Panel (Cr : Ctx; X, Y, W, H : Float) is
   begin
      Round_Rect (Cr, X, Y, W, H, 16.0, Rgb (0.05, 0.05, 0.15, 0.88));
      Round_Rect (Cr, X + 4.0, Y + 4.0, W - 8.0, 4.0, 2.0, Red);
      Round_Rect (Cr, X + 4.0, Y + H - 8.0, W - 8.0, 4.0, 2.0, Green);
   end Panel;

   procedure Draw_Title (Cr : Ctx) is
      T  : constant Float := Session.Clock;
      Sx : constant Float := Wrap (T * 110.0, 1400.0) - 300.0;
   begin
      Night_Sky (Cr, T);
      Moon (Cr, 610.0, 140.0, 70.0);
      Sleigh_Side (Cr, Sx, 150.0 + Sin (T * 1.5) * 25.0, 0.8, T);
      Draw_Hills (Cr, T);
      Effects.Snow_Draw (Cr);
      Text_Outlined (Cr, "SAVE CHRISTMAS!", 400.0, 250.0, 66.0, Red, Center, White);
      Text_Outlined (Cr, "An arcade advent calendar - a new door every day in December",
                     400.0, 288.0, 19.0, Gold);
      for Gn in Genre loop
         Genre_Icon (Cr, Gn, 40.0 + Float (Genre'Pos (Gn)) * 90.0,
                     340.0 + Sin (T * 2.0 + Float (Genre'Pos (Gn))) * 4.0, 38.0);
      end loop;
      if Sin (T * 5.0) > -0.3 then
         Text_Outlined (Cr, "PRESS ENTER", 400.0, 420.0, 26.0, White);
      end if;
      if Current > 0 then
         Text_Outlined (Cr, "Welcome back, " & Profile_Name (Current) & "!     HI SCORE "
                        & Pad (Hi_Score, 7), 400.0, 455.0, 16.0, Gold);
      else
         Text_Outlined (Cr, "HI SCORE " & Pad (Hi_Score, 7), 400.0, 455.0, 16.0, Gold);
      end if;
      Text_Outlined (Cr, "O options     M sound on/off     F11 fullscreen     ESC quits",
                     400.0, 585.0, 13.0, Rgb (0.8, 0.85, 1.0));
      Text (Cr, "v" & Version.Version, 790.0, 594.0, 11.0, Rgb (0.35, 0.4, 0.6), Right);
   end Draw_Title;

   procedure Draw_Profiles (Cr : Ctx) is
      T    : constant Float := Session.Clock;
      Best_Stars : Natural := 0;
      Y    : Float;
   begin
      Night_Sky (Cr, T);
      Draw_Hills (Cr, T);
      Effects.Snow_Draw (Cr, 0.6);
      Text_Outlined (Cr, "WHO IS PLAYING?", 400.0, 70.0, 40.0, Red, Center, White);
      for P in 1 .. Profile_Count loop
         Best_Stars := Natural'Max (Best_Stars, Profile_Stars (P));
      end loop;
      Panel (Cr, 110.0, 100.0, 580.0, 400.0);
      Text (Cr, "PLAYER", 150.0, 132.0, 13.0, Ice);
      Text (Cr, "DOORS", 455.0, 132.0, 13.0, Ice, Center);
      Text (Cr, "STARS", 540.0, 132.0, 13.0, Ice, Center);
      Text (Cr, "SCORE", 640.0, 132.0, 13.0, Ice, Right);
      for P in 1 .. Profile_Count + (if Profile_Count < Max_Profiles then 1 else 0) loop
         Y := 150.0 + Float (P - 1) * 50.0;
         if P = Prof_Row and then not Entering then
            Round_Rect (Cr, 130.0, Y, 540.0, 42.0, 10.0,
                        Rgb (1.0, 0.85, 0.3, 0.15 + 0.08 * Sin (T * 5.0)));
         end if;
         if P <= Profile_Count then
            Santa_Face (Cr, 160.0, Y + 23.0, 13.0, 0.0, 0.0, 0.2);
            Text (Cr, Profile_Name (P), 185.0, Y + 28.0, 20.0,
                  (if P = Prof_Row then Gold else White));
            if Best_Stars > 0 and then Profile_Stars (P) = Best_Stars then
               --  a little crown for the family leader
               Triangle (Cr, 370.0, Y + 28.0, 394.0, Y + 28.0, 382.0, Y + 12.0, Gold);
               Triangle (Cr, 370.0, Y + 28.0, 376.0, Y + 14.0, 382.0, Y + 28.0, Gold);
               Triangle (Cr, 382.0, Y + 28.0, 388.0, Y + 14.0, 394.0, Y + 28.0, Gold);
            end if;
            Text (Cr, Img (Profile_Done (P)) & "/24", 455.0, Y + 28.0, 16.0, White, Center);
            Star (Cr, 518.0, Y + 22.0, 8.0, 3.6, 5, 0.0, Gold);
            Text (Cr, Img (Profile_Stars (P)), 532.0, Y + 28.0, 16.0, Gold);
            Text (Cr, Img (Profile_Score (P)), 640.0, Y + 28.0, 16.0, White, Right);
            if Del_Confirm = P then
               Round_Rect (Cr, 130.0, Y, 540.0, 42.0, 10.0, Rgb (0.6, 0.05, 0.05, 0.85));
               Text (Cr, "Press DEL again to delete " & Profile_Name (P), 400.0, Y + 27.0,
                     16.0, White, Center);
            end if;
         elsif Entering then
            Round_Rect (Cr, 130.0, Y, 540.0, 42.0, 10.0, Rgb (1.0, 1.0, 1.0, 0.12));
            Text (Cr, "Name: " & Name_Buf (1 .. Name_Len)
                  & (if Sin (T * 8.0) > 0.0 then "_" else ""),
                  150.0, Y + 28.0, 20.0, Gold);
         else
            Text (Cr, "+  New player", 185.0, Y + 28.0, 20.0,
                  (if P = Prof_Row then Gold else Rgb (0.7, 0.8, 1.0)));
         end if;
      end loop;
      if Entering then
         Text (Cr, "Type your name and press ENTER   (ESC cancel)", 400.0, 480.0, 14.0,
               Ice, Center);
      else
         Text (Cr, "ENTER play   UP/DOWN choose   DEL delete player   ESC back",
               400.0, 480.0, 14.0, Ice, Center);
      end if;
   end Draw_Profiles;

   procedure Draw_Story (Cr : Ctx) is
      T : constant Float := Session.Clock;
      Lines : constant array (1 .. 6) of Str :=
        (new String'("On the first of December, Frostbite the Ice Goblin froze"),
         new String'("Santa's advent calendar solid - and with it, Christmas!"),
         new String'("Each day one door thaws. Beat its challenge to help Santa"),
         new String'("get ready: presents, sleigh rides, cookies and more."),
         new String'("On Christmas Eve, face Frostbite one last time."),
         new String'("Doors you have opened can be played again any time."));
   begin
      Night_Sky (Cr, T);
      Effects.Snow_Draw (Cr, 0.6);
      Frostbite (Cr, 400.0, 150.0, 1.0, T, False);
      for I in Lines'Range loop
         Text_Outlined (Cr, Lines (I).all, 400.0, 260.0 + Float (I) * 30.0, 19.0, White);
      end loop;
      for Gn in Genre loop
         Genre_Icon (Cr, Gn, 40.0 + Float (Genre'Pos (Gn)) * 90.0, 505.0, 36.0);
      end loop;
      if Timer > 0.5 and then Sin (T * 5.0) > -0.3 then
         Text_Outlined (Cr, "PRESS ENTER", 400.0, 575.0, 22.0, Gold);
      end if;
   end Draw_Story;

   --  Volume sliders (and difficulty when Rows = 3).
   procedure Draw_Option_Rows (Cr : Ctx; Y : Float; Rows : Positive) is
      T : constant Float := Session.Clock;

      procedure Highlight (Idx : Natural; Yy : Float) is
      begin
         if Opt_Row = Idx then
            Round_Rect (Cr, 190.0, Yy - 24.0, 420.0, 36.0, 10.0,
                        Rgb (1.0, 0.85, 0.3, 0.15 + 0.08 * Sin (T * 5.0)));
            Text (Cr, ">", 200.0, Yy, 18.0, Gold);
         end if;
      end Highlight;

      procedure Row (Idx : Natural; Label : String; Level : Natural; Yy : Float) is
         Sel : constant Boolean := Opt_Row = Idx;
      begin
         Highlight (Idx, Yy);
         Text (Cr, Label, 220.0, Yy, 18.0, (if Sel then Gold else White));
         for K in 1 .. 10 loop
            Round_Rect (Cr, 370.0 + Float (K - 1) * 19.0, Yy - 16.0 - Float (K) * 0.8,
                        14.0, 18.0 + Float (K) * 0.8, 3.0,
                        (if K <= Level then Mix (Green, Gold, Float (K) / 10.0)
                         else Rgb (1.0, 1.0, 1.0, 0.15)));
         end loop;
         Text (Cr, Img (Level), 575.0, Yy, 18.0, (if Sel then Gold else White));
      end Row;
   begin
      Row (0, "Music", Sound.Music_Volume, Y);
      Row (1, "Sound effects", Sound.Effects_Volume, Y + 44.0);
      if Rows >= 3 then
         Highlight (2, Y + 88.0);
         Text (Cr, "Difficulty", 220.0, Y + 88.0, 18.0, (if Opt_Row = 2 then Gold else White));
         for D in Difficulty_T loop
            declare
               X : constant Float := 400.0 + Float (Difficulty_T'Pos (D)) * 70.0;
            begin
               if D = Difficulty then
                  Round_Rect (Cr, X - 32.0, Y + 70.0, 64.0, 26.0, 8.0,
                              (case D is when Easy => Green, when Normal => Gold,
                                         when Hard => Red));
               end if;
               Text (Cr, Diff_Names (D).all, X, Y + 88.0, 13.0,
                     (if D = Difficulty then Black else Rgb (1.0, 1.0, 1.0, 0.5)), Center);
            end;
         end loop;
      end if;
      if Sound.Muted then
         Text (Cr, "All sound is muted - press M to unmute", 400.0,
               Y + (if Rows >= 3 then 124.0 else 84.0), 14.0, Rgb (1.0, 0.5, 0.5), Center);
      end if;
   end Draw_Option_Rows;

   procedure Draw_Options (Cr : Ctx) is
      Rows : constant Positive := (if Current > 0 then 3 else 2);
   begin
      if Opt_Back = Calendar then
         V_Gradient (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.08, 0.04, 0.1),
                     Rgb (0.2, 0.08, 0.12));
      else
         Draw_Title (Cr);
      end if;
      Rect (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.0, 0.0, 0.08, 0.8));
      Panel (Cr, 160.0, 160.0, 480.0, 300.0);
      Text_Outlined (Cr, "OPTIONS", 400.0, 210.0, 34.0, Gold);
      Draw_Option_Rows (Cr, 265.0, Rows);
      if Rows >= 3 then
         Text (Cr, "Difficulty is saved for " & Profile_Name (Current)
               & ":  EASY 5 lives,  HARD 2 lives", 400.0, 412.0, 12.0, Grey, Center);
      end if;
      Text (Cr, "UP/DOWN choose   LEFT/RIGHT adjust   M mute   ENTER done",
            400.0, 440.0, 13.0, Ice, Center);
   end Draw_Options;

   procedure Draw_Door (Cr : Ctx; P : Natural) is
      D      : constant Day_Num := Perm (P);
      X      : constant Float := Door_X (P);
      Y      : constant Float := Door_Y (P);
      T      : constant Float := Session.Clock;
      Open   : constant Boolean := Is_Open (D);
      Panel_C : constant Color :=
        (if (P + P / Grid_Cols) mod 2 = 0 then Rgb (0.62, 0.08, 0.1)
         else Rgb (0.06, 0.38, 0.18));
      Selected : constant Boolean := P = Cursor;
   begin
      if Done (D) then
         --  an opened door: the picture inside plus the stars earned
         Round_Rect (Cr, X, Y, Door_W, Door_H, 10.0, Rgb (0.1, 0.08, 0.2));
         Glow (Cr, X + Door_W / 2.0, Y + 42.0, 50.0, Rgb (1.0, 0.85, 0.4, 0.25));
         Genre_Icon (Cr, Genre_Of (D), X + Door_W / 2.0, Y + 44.0, 38.0);
         Triangle (Cr, X, Y, X + 14.0, Y + 8.0, X, Y + Door_H, Mix (Panel_C, White, 0.15));
         Triangle (Cr, X + 14.0, Y + 8.0, X + 14.0, Y + Door_H - 8.0, X, Y + Door_H,
                   Mix (Panel_C, White, 0.15));
         Text (Cr, Img (D), X + 20.0, Y + 22.0, 16.0, Gold);
         Star_Row (Cr, X + Door_W - 30.0, Y + 15.0, 7.0, Stars (D));
         Text (Cr, Img (Best (D)), X + Door_W / 2.0 + 6.0, Y + Door_H - 9.0, 12.0,
               Rgb (0.9, 0.9, 1.0), Center);
      else
         Round_Rect (Cr, X, Y, Door_W, Door_H, 10.0, Panel_C);
         Round_Rect (Cr, X + 6.0, Y + 6.0, Door_W - 12.0, Door_H - 12.0, 7.0,
                     Mix (Panel_C, Black, 0.2));
         --  holly in the corner
         Ellipse (Cr, X + 16.0, Y + 14.0, 7.0, 3.5, Dark_Green);
         Ellipse (Cr, X + 26.0, Y + 14.0, 7.0, 3.5, Dark_Green);
         Circle (Cr, X + 21.0, Y + 17.0, 2.5, Red);
         if Open then
            Glow (Cr, X + Door_W / 2.0, Y + Door_H / 2.0, 55.0,
                  Rgb (1.0, 0.85, 0.4, 0.25 + 0.15 * Sin (T * 4.0)));
            Text_Outlined (Cr, Img (D), X + Door_W / 2.0, Y + 64.0, 40.0, Gold);
            Circle (Cr, X + Door_W - 14.0, Y + Door_H / 2.0, 4.0, Gold);
            Text (Cr, "OPEN ME!", X + Door_W / 2.0, Y + Door_H - 12.0, 10.0,
                  Alpha (White, 0.7 + 0.3 * Sin (T * 6.0)), Center);
         else
            Text (Cr, Img (D), X + Door_W / 2.0, Y + 64.0, 40.0,
                  Alpha (Gold, 0.45), Center);
            --  frost and a small padlock
            Round_Rect (Cr, X, Y, Door_W, Door_H, 10.0, Rgb (0.75, 0.88, 1.0, 0.28));
            Ring (Cr, X + Door_W - 18.0, Y + Door_H - 24.0, 5.0, 2.0, Grey);
            Rect (Cr, X + Door_W - 25.0, Y + Door_H - 22.0, 14.0, 11.0, Grey);
         end if;
      end if;
      if Selected then
         Round_Rect (Cr, X - 4.0, Y - 4.0, Door_W + 8.0, 4.0, 2.0, Gold);
         Round_Rect (Cr, X - 4.0, Y + Door_H, Door_W + 8.0, 4.0, 2.0, Gold);
         Round_Rect (Cr, X - 4.0, Y - 4.0, 4.0, Door_H + 8.0, 2.0, Gold);
         Round_Rect (Cr, X + Door_W, Y - 4.0, 4.0, Door_H + 8.0, 2.0, Gold);
      end if;
   end Draw_Door;

   procedure Draw_Calendar (Cr : Ctx) is
      T : constant Float := Session.Clock;
      D : constant Day_Num := Perm (Cursor);
   begin
      V_Gradient (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.08, 0.04, 0.1),
                  Rgb (0.2, 0.08, 0.12));
      Effects.Snow_Draw (Cr, 0.4);
      --  board
      Round_Rect (Cr, 18.0, 92.0, 764.0, 455.0, 16.0, Rgb (0.35, 0.2, 0.1));
      Round_Rect (Cr, 24.0, 98.0, 752.0, 443.0, 12.0, Rgb (0.45, 0.28, 0.14));
      Text_Outlined (Cr, "ADVENT CALENDAR", 400.0, 45.0, 36.0, Red, Center, White);
      declare
         Head : constant String :=
           (if Open_Count = 0 then
              "The first door opens on December 1st - "
              & Img (Days_To_Go) & (if Days_To_Go = 1 then " day" else " days")
              & " to go!"
            elsif Open_Count >= 24 then "All 24 doors are open!"
            else "Today is December " & Img (Open_Count) & " - "
              & Img (Open_Count) & " doors open");
      begin
         Text_Outlined (Cr, Head & (if Simulated then "  (test mode)" else ""),
                        400.0, 78.0, 16.0, Gold);
      end;
      for P in Perm'Range loop
         Draw_Door (Cr, P);
      end loop;
      Star (Cr, 34.0, 32.0, 14.0, 6.0, 5, T * 0.5, Gold);
      Text (Cr, Img (Star_Total) & "/72", 52.0, 39.0, 17.0, Gold);
      Text (Cr, "T trophies   O options", 20.0, 62.0, 11.0, Rgb (0.75, 0.8, 0.95));
      if Current > 0 then
         Text (Cr, Profile_Name (Current), 780.0, 36.0, 17.0, White, Right);
         Text (Cr, Diff_Names (Difficulty).all & "   ESC players", 780.0, 58.0, 11.0,
               Rgb (0.75, 0.8, 0.95), Right);
      end if;

      --  info line for the selected door
      Round_Rect (Cr, 40.0, 553.0, 720.0, 40.0, 10.0, Rgb (0.0, 0.0, 0.0, 0.5));
      if Is_Open (D) then
         Genre_Icon (Cr, Genre_Of (D), 66.0, 572.0, 26.0);
         Text (Cr, "Day " & Img (D) & ": " & Name_Of (D), 90.0, 579.0, 17.0, White);
         if Done (D) then
            Star_Row (Cr, 600.0, 573.0, 8.0, Stars (D));
            Text (Cr, "Best " & Img (Best (D)), 745.0, 579.0, 14.0, Gold, Right);
         else
            Text (Cr, "Not completed yet", 745.0, 579.0, 14.0, Gold, Right);
         end if;
      elsif Msg_T > 0.0 then
         Text (Cr, "This door opens on December " & Img (D) & "!", 400.0, 579.0,
               17.0, Rgb (1.0, 0.5, 0.5), Center);
      else
         Text (Cr, "Day " & Img (D) & " - opens on December " & Img (D),
               400.0, 579.0, 17.0, Rgb (0.75, 0.8, 0.95), Center);
      end if;
   end Draw_Calendar;

   procedure Draw_Trophies (Cr : Ctx) is
      T : constant Float := Session.Clock;
      Ornament : constant array (Genre) of Color :=
        (Red, Rgb (0.2, 0.5, 1.0), Green, Gold, Rgb (1.0, 0.45, 0.65),
         Rgb (0.9, 0.55, 0.2), Ice, Rgb (0.95, 0.95, 0.95), Rgb (0.75, 0.4, 0.95));
      Slot : Natural;
      Y, X : Float;
      D    : Day_Num;
      Got  : Natural := 0;
   begin
      V_Gradient (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.1, 0.05, 0.08),
                  Rgb (0.22, 0.1, 0.08));
      Text_Outlined (Cr, "TROPHY SHELF", 400.0, 45.0, 34.0, Gold);
      if Current > 0 then
         Text (Cr, Profile_Name (Current) & "   -   doors " & Img (Done_Count)
               & "/24   -   stars " & Img (Star_Total) & "/72   -   score "
               & Img (Total_Best), 400.0, 75.0, 15.0, White, Center);
      end if;

      --  the shelf: one row per genre, one ornament per level
      for Gn in Genre loop
         Y := 122.0 + Float (Genre'Pos (Gn)) * 50.0;
         Round_Rect (Cr, 24.0, Y + 26.0, 470.0, 8.0, 3.0, Rgb (0.45, 0.28, 0.14));
         Genre_Icon (Cr, Gn, 52.0, Y + 2.0, 26.0);
         Text (Cr, Genre_Name (Gn), 74.0, Y + 8.0, 13.0, White);
         Slot := 0;
         for Day_I in Day_Num loop
            if Genre_Of (Day_I) /= Gn then
               goto Next_Day;
            end if;
            D := Day_I;
            X := 230.0 + Float (Slot) * 68.0;
            Slot := Slot + 1;
            Line (Cr, X, Y - 20.0, X, Y - 12.0, 1.0, Grey);
            if Done (D) then
               Glow (Cr, X, Y, 26.0, Alpha (Ornament (Gn), 0.4));
               Circle (Cr, X, Y, 14.0, Ornament (Gn));
               Ellipse (Cr, X - 5.0, Y - 5.0, 4.0, 6.0, Alpha (White, 0.5));
               Rect (Cr, X - 4.0, Y - 18.0, 8.0, 5.0, Gold);
               Star_Row (Cr, X, Y + 19.0, 4.5, Stars (D));
            else
               Ring (Cr, X, Y, 14.0, 1.5, Rgb (1.0, 1.0, 1.0, 0.25));
               Text (Cr, Img (D), X, Y + 5.0, 12.0, Rgb (1.0, 1.0, 1.0, 0.35), Center);
            end if;
            <<Next_Day>>
         end loop;
      end loop;

      --  badges
      Text (Cr, "BADGES", 640.0, 108.0, 15.0, Ice, Center);
      for B in Badge loop
         Y := 124.0 + Float (Badge'Pos (B)) * 25.0;
         if Has (B) then
            Got := Got + 1;
            Circle (Cr, 520.0, Y, 10.0, Gold);
            Star (Cr, 520.0, Y, 6.0, 2.7, 5, T * 0.3, Rgb (1.0, 0.97, 0.8));
            Text (Cr, Badge_Title (B), 538.0, Y + 1.0, 13.0, Gold);
         else
            Ring (Cr, 520.0, Y, 9.0, 1.5, Rgb (1.0, 1.0, 1.0, 0.3));
            Text (Cr, Badge_Title (B), 538.0, Y + 1.0, 13.0, Rgb (1.0, 1.0, 1.0, 0.45));
         end if;
         Text (Cr, Badge_Text (B), 538.0, Y + 13.0, 9.0, Rgb (0.8, 0.8, 0.9, 0.7));
      end loop;
      Text (Cr, Img (Got) & " of " & Img (Badge'Pos (Badge'Last) + 1) & " badges",
            640.0, 572.0, 13.0, Gold, Center);
      Text (Cr, "ESC / ENTER back to the calendar", 250.0, 585.0, 13.0, Ice, Center);
   end Draw_Trophies;

   procedure Draw_HUD (Cr : Ctx) is
   begin
      Rect (Cr, 0.0, 0.0, 800.0, 40.0, Rgb (0.0, 0.0, 0.05, 0.65));
      Line (Cr, 0.0, 40.0, 800.0, 40.0, 2.0, Alpha (Gold, 0.6));
      Text (Cr, "SCORE " & Pad (Score, 7), 10.0, 18.0, 15.0, Gold);
      Text (Cr, "BEST " & Pad (Best (Day), 7), 10.0, 35.0, 12.0, Rgb (0.8, 0.8, 0.9));
      Text (Cr, "DAY " & Img (Day) & ": " & Name_Of (Day),
            400.0, 17.0, 14.0, White, Center);
      Text (Cr, S_Progress, 400.0, 35.0, 14.0, Gold, Center);
      for I in 1 .. Natural'Min (Lives, 6) loop
         declare
            X : constant Float := 790.0 - Float (I) * 20.0;
         begin
            Triangle (Cr, X - 7.0, 30.0, X + 7.0, 30.0, X + 6.0, 12.0, Red);
            Rect (Cr, X - 8.0, 28.0, 16.0, 5.0, White);
            Circle (Cr, X + 6.0, 12.0, 3.0, White);
         end;
      end loop;
      if Sound.Muted then
         Text (Cr, "MUTED", 640.0, 26.0, 10.0, Rgb (0.8, 0.8, 0.9), Center);
      end if;
      if Extra_T > 0.0 then
         Text_Outlined (Cr, "EXTRA LIFE!", 400.0, 80.0, 24.0, Green, Center, White);
      end if;
   end Draw_HUD;

   procedure Draw_Intro (Cr : Ctx) is
      T : constant Float := Session.Clock;
   begin
      S_Draw (Cr);
      Draw_HUD (Cr);
      Rect (Cr, 0.0, 40.0, 800.0, 560.0, Rgb (0.0, 0.0, 0.1, 0.45));
      Panel (Cr, 60.0, 150.0, 680.0, 300.0);
      Text_Outlined (Cr, "DECEMBER " & Img (Day) & "   -   " & Diff_Names (Difficulty).all,
                     400.0, 195.0, 20.0, Gold);
      Text_Outlined (Cr, Name_Of (Day), 400.0, 240.0, 38.0, Red, Center, White);
      Text (Cr, Genre_Text (G) (1).all, 400.0, 280.0, 17.0, White, Center);
      Text (Cr, S_Goal, 400.0, 307.0, 16.0, White, Center);
      Star_Row (Cr, 160.0, 337.0, 7.0, 3);
      Text (Cr, "Clear it  +  no lives lost  +  " & S_Perfect_Text, 190.0, 343.0, 14.0,
            Gold);
      Text (Cr, Genre_Text (G) (2).all, 400.0, 377.0, 14.0, Ice, Center);
      if Timer > 0.5 and then Sin (T * 5.0) > -0.3 then
         Text (Cr, "Press SPACE or ENTER to begin    ESC back to the calendar",
               400.0, 420.0, 15.0, Gold, Center);
      end if;
   end Draw_Intro;

   procedure Draw_Clear (Cr : Ctx) is
      T : constant Float := Session.Clock;
      Joke : Lines2 renames Jokes (Day);
   begin
      Rect (Cr, 0.0, 40.0, 800.0, 560.0, Rgb (0.0, 0.0, 0.1, 0.5));
      Panel (Cr, 100.0, 70.0, 600.0, 470.0);
      Text_Outlined (Cr, "DAY " & Img (Day) & " COMPLETE!", 400.0, 120.0, 36.0, Gold);
      --  the stars, popping in one by one
      for K in 1 .. 3 loop
         declare
            X   : constant Float := 400.0 + Float (K - 2) * 70.0;
            Pop : constant Boolean := K <= Stars_Shown;
            Sz  : constant Float :=
              (if Pop then 26.0 + 6.0 * Float'Max
                 (0.0, 1.0 - (Timer - 0.6 - 0.45 * Float (K - 1)) * 4.0)
               else 24.0);
         begin
            if Pop then
               Glow (Cr, X, 175.0, 45.0, Rgb (1.0, 0.85, 0.3, 0.4));
            end if;
            Star (Cr, X, 175.0, Sz, Sz * 0.45, 5, 0.0,
                  (if Pop then Gold else Rgb (1.0, 1.0, 1.0, 0.15)));
         end;
      end loop;
      Check_Mark (Cr, 230.0, 232.0, True);
      Text (Cr, "Day cleared", 250.0, 232.0, 16.0, White);
      Check_Mark (Cr, 230.0, 258.0, Earn_Lives);
      Text (Cr, "No lives lost", 250.0, 258.0, 16.0, White);
      Check_Mark (Cr, 230.0, 284.0, Earn_Perf);
      Text (Cr, S_Perfect_Text, 250.0, 284.0, 16.0, White);

      Text (Cr, "Score " & Img (Score) & "   (stage bonus +5000)", 400.0, 325.0,
            16.0, White, Center);
      Text (Cr, "Best for this day: " & Img (Best (Day)) & "     Stars: "
            & Img (Star_Total) & "/72", 400.0, 350.0, 14.0, Gold, Center);

      --  the surprise behind the door
      Round_Rect (Cr, 130.0, 372.0, 540.0, 100.0, 12.0, Rgb (1.0, 1.0, 1.0, 0.07));
      Text (Cr, (if Day = 24 then "A message for you:" else "Joke of the day:"),
            400.0, 396.0, 13.0, Ice, Center);
      Text (Cr, Joke (1).all, 400.0, 424.0, 16.0, White, Center);
      if Timer > 2.0 then
         Text (Cr, Joke (2).all, 400.0, 454.0, 18.0, Gold, Center);
      end if;
      if Timer > 1.2 and then Sin (T * 5.0) > -0.3 then
         Text (Cr, "Press SPACE or ENTER", 400.0, 515.0, 15.0, Ice, Center);
      end if;
   end Draw_Clear;

   procedure Draw_Victory (Cr : Ctx) is
      T  : constant Float := Session.Clock;
      Sx : constant Float := Wrap (T * 130.0, 1400.0) - 300.0;
   begin
      Night_Sky (Cr, T);
      Moon (Cr, 400.0, 170.0, 90.0);
      Sleigh_Side (Cr, Sx, 190.0 + Sin (T * 2.0) * 20.0, 1.0, T);
      Draw_Hills (Cr, T);
      Effects.Draw (Cr);
      Effects.Snow_Draw (Cr);
      Text_Outlined (Cr, "CHRISTMAS IS SAVED!", 400.0, 340.0, 50.0, Red, Center, White);
      Text_Outlined (Cr, "Frostbite is beaten and Santa's sleigh flies again!",
                     400.0, 380.0, 18.0, White);
      for Gn in Genre loop
         Genre_Icon (Cr, Gn, 40.0 + Float (Genre'Pos (Gn)) * 90.0,
                     430.0 + Sin (T * 3.0 + Float (Genre'Pos (Gn))) * 5.0, 40.0);
      end loop;
      Text_Outlined (Cr, "DOORS " & Img (Done_Count) & "/24     STARS " & Img (Star_Total)
                     & "/72     TOTAL " & Img (Total_Best), 400.0, 495.0, 20.0, Gold);
      Text_Outlined (Cr, "Merry Christmas!", 400.0, 560.0, 24.0, White, Center, Red);
   end Draw_Victory;

   procedure Draw_Debug (Cr : Ctx) is
      Now : constant Ada.Calendar.Time := Ada.Calendar.Clock;
      use type Ada.Calendar.Time;
   begin
      Fps_Frames := Fps_Frames + 1;
      if Now - Fps_Since >= 0.5 then
         Fps := Float (Fps_Frames) / Float (Now - Fps_Since);
         Fps_Frames := 0;
         Fps_Since := Now;
      end if;
      if not Show_Debug then
         return;
      end if;
      Round_Rect (Cr, 8.0, 470.0, 300.0, 122.0, 8.0, Rgb (0.0, 0.0, 0.0, 0.75));
      Text (Cr, "DEBUG  (F3 hide)", 18.0, 490.0, 12.0, Gold);
      Text (Cr, "FPS " & Img (Integer (Fps)) & "   phase " & Phase_T'Image (Phase),
            18.0, 508.0, 12.0, White);
      Text (Cr, "day " & Img (Day) & "  " & Genre'Image (G) & " level "
            & Img (Level_Of (Day)) & "  " & Difficulty_T'Image (Difficulty),
            18.0, 524.0, 12.0, White);
      Text (Cr, "lives lost " & Img (Lives_Lost) & "   perfect "
            & Boolean'Image (S_Perfect) & "   pads "
            & Img (Gamepad_Count), 18.0, 540.0, 12.0, White);
      Text (Cr, S_Progress, 18.0, 556.0, 12.0, White);
      Text (Cr, "N clear day   K lose a life", 18.0, 580.0, 12.0, Ice);
   end Draw_Debug;

   --  The GitHub social preview, laid out like an arcade game cover: a
   --  full-on battle between Santa's side and Frostbite's gang, with only a
   --  small logo in the corner.
   procedure Draw_Preview (Cr : Ctx) is
      W  : constant Float := 1280.0;
      H  : constant Float := 640.0;
      Cx : constant Float := 430.0;   --  centre of the sunburst
      Cy : constant Float := 420.0;
      A  : Float;

      procedure Snowball (X, Y, R, Dx, Dy : Float) is
      --  Dx, Dy: direction the streaks trail toward
      begin
         for K in -1 .. 1 loop
            Line (Cr, X + Dx * R * 0.6 - Dy * Float (K) * R * 0.45,
                  Y + Dy * R * 0.6 + Dx * Float (K) * R * 0.45,
                  X + Dx * R * 3.6 - Dy * Float (K) * R * 0.45,
                  Y + Dy * R * 3.6 + Dx * Float (K) * R * 0.45,
                  R * 0.32, Rgb (0.85, 0.93, 1.0, 0.35));
         end loop;
         Glow (Cr, X, Y, R * 2.0, Rgb (0.7, 0.9, 1.0, 0.4));
         Circle (Cr, X, Y, R, Snow);
         Circle (Cr, X + R * 0.3, Y + R * 0.3, R * 0.55, Rgb (0.78, 0.85, 0.96));
      end Snowball;

      procedure Cane_Shot (X, Y, Rot : Float) is
      begin
         Line (Cr, X - 40.0 * Cos (Rot - 1.2), Y - 40.0 * Sin (Rot - 1.2), X, Y, 8.0,
               Rgb (1.0, 0.7, 0.7, 0.3));
         Glow (Cr, X, Y, 26.0, Rgb (1.0, 0.55, 0.55, 0.55));
         Candy_Cane (Cr, X, Y, 40.0, Rot);
      end Cane_Shot;

      procedure Boom (X, Y, R : Float) is
      begin
         Glow (Cr, X, Y, R * 2.4, Rgb (1.0, 0.7, 0.3, 0.55));
         Star (Cr, X, Y, R * 1.3, R * 0.55, 12, 0.2, Rgb (1.0, 0.85, 0.35));
         Star (Cr, X, Y, R * 0.9, R * 0.4, 10, 0.5, Rgb (1.0, 1.0, 0.85));
         Circle (Cr, X, Y, R * 0.35, White);
         for K in 0 .. 9 loop
            A := Float (K) * 0.63 + 0.3;
            Circle (Cr, X + R * (1.6 + 0.3 * Float (K mod 3)) * Cos (A),
                    Y + R * (1.6 + 0.3 * Float (K mod 3)) * Sin (A),
                    R * (0.12 + 0.05 * Float (K mod 2)),
                    (if K mod 2 = 0 then Snow else Rgb (1.0, 0.8, 0.3)));
         end loop;
      end Boom;

      procedure Sparkle (X, Y, R : Float) is
      begin
         Star (Cr, X, Y, R, R * 0.25, 4, 0.0, Rgb (1.0, 1.0, 0.9));
         Glow (Cr, X, Y, R * 1.4, Rgb (1.0, 0.95, 0.6, 0.4));
      end Sparkle;
   begin
      --  stormy night sky with a sunburst behind the heroes
      V_Gradient (Cr, 0.0, 0.0, W, H, Rgb (0.05, 0.02, 0.2), Rgb (0.35, 0.07, 0.25));
      for K in 0 .. 27 loop
         A := Float (K) * 2.0 * 3.14159 / 28.0;
         if K mod 2 = 0 then
            Triangle (Cr, Cx, Cy,
                      Cx + 1600.0 * Cos (A), Cy + 1600.0 * Sin (A),
                      Cx + 1600.0 * Cos (A + 0.11), Cy + 1600.0 * Sin (A + 0.11),
                      Rgb (0.6, 0.3, 0.9, 0.17));
         end if;
      end loop;
      Glow (Cr, Cx, Cy, 420.0, Rgb (1.0, 0.7, 0.35, 0.4));
      Glow (Cr, 930.0, 220.0, 330.0, Rgb (0.35, 0.7, 1.0, 0.4));
      for I in 1 .. 110 loop
         Circle (Cr, Float ((I * 137) mod 1280), Float ((I * 71) mod 380),
                 0.8 + Float (I mod 3) * 0.6, Alpha (White, 0.3 + 0.15 * Float (I mod 4)));
      end loop;

      --  FROSTBITE, huge, filling the upper right
      Frostbite (Cr, 930.0, 225.0, 2.45, 0.0, False);

      --  his air force
      Frost_Sprite (Cr, 1225.0, 360.0, 36.0, Rgb (0.78, 0.58, 1.0), -1.0, 0.3, 0.3);
      Frost_Sprite (Cr, 1030.0, 405.0, 26.0, Rgb (0.4, 0.9, 1.0), -1.0, 0.2, 1.1);
      Goblin_Drone (Cr, 640.0, 175.0, 32.0, 0.2, False);
      Goblin_Drone (Cr, 520.0, 265.0, 24.0, 0.9, False);
      Ice_Mine (Cr, 700.0, 455.0, 26.0, 0.4, False);
      Ice_Mine (Cr, 1190.0, 70.0, 20.0, 1.3, False);

      --  Santa's sleigh diving in from the top
      Push (Cr, 395.0, 140.0, 0.22, 1.0, 1.0);
      for K in 1 .. 4 loop
         Line (Cr, -70.0 - Float (K) * 30.0, -10.0 + Float (K) * 3.0,
               -150.0 - Float (K) * 30.0, -14.0 + Float (K) * 3.0, 3.0,
               Rgb (1.0, 0.95, 0.7, 0.35));
      end loop;
      Sleigh_Side (Cr, 0.0, 0.0, 0.85, 0.8);
      Pop (Cr);

      --  the barrage: snowballs from Frostbite, candy canes from Santa,
      --  and explosions where they meet
      Snowball (760.0, 335.0, 28.0, 0.8, -0.6);
      Snowball (640.0, 390.0, 22.0, 0.85, -0.5);
      Snowball (565.0, 300.0, 17.0, 0.8, -0.6);
      Snowball (330.0, 255.0, 20.0, 0.9, -0.4);
      Cane_Shot (520.0, 380.0, 1.0);
      Cane_Shot (455.0, 300.0, 0.8);
      Cane_Shot (610.0, 250.0, 0.9);
      Boom (700.0, 260.0, 30.0);
      Boom (585.0, 470.0, 24.0);
      Boom (250.0, 330.0, 18.0);

      --  snowy ground
      Ellipse (Cr, 280.0, 712.0, 600.0, 130.0, Rgb (0.85, 0.9, 1.0));
      Ellipse (Cr, 1040.0, 715.0, 560.0, 125.0, Snow);
      Rect (Cr, 0.0, 628.0, W, 12.0, Snow);

      --  an evil snowman getting hit
      Snowman (Cr, 590.0, 630.0, 1.9, 0.6);
      Boom (548.0, 520.0, 18.0);

      --  the villains storming in from the right
      Grumble (Cr, 845.0, 628.0, 2.3, 0.2, True);
      Krampus (Cr, 1145.0, 630.0, 2.6, 0.4, True);

      --  the heroes: the elf charging with a present, Santa mid-leap
      for K in 1 .. 4 loop
         Line (Cr, 150.0 - Float (K) * 26.0, 440.0 + Float (K) * 24.0,
               50.0 - Float (K) * 26.0, 515.0 + Float (K) * 24.0, 5.0,
               Rgb (1.0, 1.0, 1.0, 0.25));
      end loop;
      Elf (Cr, 120.0, 612.0, 3.5, 1, 0.5, True);
      for K in 1 .. 6 loop
         Line (Cr, 300.0 - Float (K) * 24.0, 360.0 + Float (K) * 30.0,
               205.0 - Float (K) * 24.0, 420.0 + Float (K) * 30.0, 6.0,
               Rgb (1.0, 0.95, 0.8, 0.3));
      end loop;
      Push (Cr, 375.0, 612.0, 0.16, 4.7, 4.7);
      Santa (Cr, 0.0, 0.0, 1, 0.0, True);
      Pop (Cr);
      Sparkle (250.0, 160.0, 12.0);
      Sparkle (470.0, 520.0, 14.0);
      Sparkle (1065.0, 500.0, 16.0);
      Sparkle (780.0, 520.0, 12.0);

      --  a small logo in the corner
      Push (Cr, 26.0, 0.0, -0.035);
      Text (Cr, "SAVE CHRISTMAS!", 4.0, 74.0, 44.0, Rgb (0.1, 0.0, 0.15, 0.7));
      Text_Outlined (Cr, "SAVE CHRISTMAS!", 0.0, 70.0, 44.0, Red, Left, White);
      Pop (Cr);

      --  falling snow across the whole cover
      for I in 1 .. 90 loop
         Circle (Cr, Float ((I * 197) mod 1280), Float ((I * 113) mod 640),
                 1.2 + Float (I mod 4) * 0.7, Alpha (White, 0.75));
      end loop;
   end Draw_Preview;

   procedure Draw (Cr : Ctx) is
   begin
      case Phase is
         when Title =>
            Draw_Title (Cr);
         when Profiles =>
            Draw_Profiles (Cr);
         when Options =>
            Draw_Options (Cr);
         when Story =>
            Draw_Story (Cr);
         when Calendar =>
            Draw_Calendar (Cr);
         when Trophies =>
            Draw_Trophies (Cr);
         when Intro =>
            Draw_Intro (Cr);
         when Playing =>
            S_Draw (Cr);
            Draw_HUD (Cr);
         when Paused =>
            S_Draw (Cr);
            Draw_HUD (Cr);
            Rect (Cr, 0.0, 40.0, 800.0, 560.0, Rgb (0.0, 0.0, 0.1, 0.55));
            Panel (Cr, 160.0, 160.0, 480.0, 300.0);
            Text_Outlined (Cr, "PAUSED", 400.0, 215.0, 44.0, White);
            Draw_Option_Rows (Cr, 285.0, 2);
            Text (Cr, "UP/DOWN choose   LEFT/RIGHT adjust   M mute", 400.0, 395.0,
                  13.0, Ice, Center);
            Text (Cr, "P / ENTER resume     ESC back to the calendar", 400.0, 430.0,
                  15.0, Gold, Center);
         when Dying =>
            S_Draw (Cr);
            Draw_HUD (Cr);
            Text_Outlined (Cr, (if Lives > 1 then "OUCH!" else "OH NO..."),
                           400.0, 300.0, 44.0, Red, Center, White);
         when Clear =>
            S_Draw (Cr);
            Draw_HUD (Cr);
            Draw_Clear (Cr);
         when Game_Over =>
            S_Draw (Cr);
            Draw_HUD (Cr);
            Rect (Cr, 0.0, 40.0, 800.0, 560.0, Rgb (0.0, 0.0, 0.05, 0.7));
            Frostbite (Cr, 400.0, 200.0, 0.9, Session.Clock, False);
            Text_Outlined (Cr, "GAME OVER", 400.0, 330.0, 56.0, Red, Center, White);
            Text_Outlined (Cr, "The door stays open - try again any time!",
                           400.0, 370.0, 18.0, White);
            Text_Outlined (Cr, "SCORE " & Pad (Score, 7), 400.0, 410.0, 22.0, Gold);
            if Timer > 1.5 then
               Text_Outlined (Cr, "Press ENTER", 400.0, 460.0, 18.0, Ice);
            end if;
         when Victory =>
            Draw_Victory (Cr);
      end case;
      if Debug_Mode then
         Draw_Debug (Cr);
      end if;
   end Draw;

end Game;
