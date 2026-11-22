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
with Stage_Maze;
with Stage_Ice;
with Stage_Sky;
with Sound;

package body Game is

   type Phase_T is (Title, Options, Story, Calendar, Intro, Playing, Paused,
                    Dying, Clear, Game_Over, Victory);

   Phase      : Phase_T := Title;
   Day        : Day_Num := 1;
   Timer      : Float := 0.0;
   Quit       : Boolean := False;
   Extra_T    : Float := 0.0;
   Msg_T      : Float := 0.0;
   Story_Seen : Boolean := False;
   Want_Pause : Boolean := False;   --  pause requested during a death
   Opt_Row    : Natural := 0;       --  0 music, 1 sound effects
   Opt_Dirty  : Boolean := False;   --  settings changed, save on leaving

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
      Maze    => (new String'("Frost sprites haunt the gingerbread workshop."),
                  new String'("ARROWS/WASD move")),
      Breaker     => (new String'("Comet the reindeer is frozen inside an ice wall."),
                  new String'("LEFT/RIGHT move   SPACE launch the snowball")),
      Sky     => (new String'("Frostbite's goblin drones fill the night sky."),
                  new String'("ARROWS move   hold SPACE to fire candy canes")));

   Genre_Tune : constant array (Genre) of Sound.Tune :=
     (Rooftop => Sound.Rooftop, Sleigh => Sound.Sleigh, Drop => Sound.Drop,
      Maze => Sound.Maze, Breaker => Sound.Ice, Sky => Sound.Sky);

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
         when Maze    => Stage_Maze.Start (L);
         when Breaker     => Stage_Ice.Start (L);
         when Sky     => Stage_Sky.Start (L);
      end case;
   end S_Start;

   procedure S_Respawn is
   begin
      case G is
         when Rooftop => Stage_Rooftop.Respawn;
         when Sleigh  => Stage_Sleigh.Respawn;
         when Drop    => Stage_Drop.Respawn;
         when Maze    => Stage_Maze.Respawn;
         when Breaker     => Stage_Ice.Respawn;
         when Sky     => Stage_Sky.Respawn;
      end case;
   end S_Respawn;

   procedure S_Update (Dt : Float) is
   begin
      case G is
         when Rooftop => Stage_Rooftop.Update (Dt);
         when Sleigh  => Stage_Sleigh.Update (Dt);
         when Drop    => Stage_Drop.Update (Dt);
         when Maze    => Stage_Maze.Update (Dt);
         when Breaker     => Stage_Ice.Update (Dt);
         when Sky     => Stage_Sky.Update (Dt);
      end case;
   end S_Update;

   procedure S_Draw (Cr : Ctx) is
   begin
      case G is
         when Rooftop => Stage_Rooftop.Draw (Cr);
         when Sleigh  => Stage_Sleigh.Draw (Cr);
         when Drop    => Stage_Drop.Draw (Cr);
         when Maze    => Stage_Maze.Draw (Cr);
         when Breaker     => Stage_Ice.Draw (Cr);
         when Sky     => Stage_Sky.Draw (Cr);
      end case;
   end S_Draw;

   function S_Status return Stage_Status is
     (case G is
         when Rooftop => Stage_Rooftop.Status,
         when Sleigh  => Stage_Sleigh.Status,
         when Drop    => Stage_Drop.Status,
         when Maze    => Stage_Maze.Status,
         when Breaker     => Stage_Ice.Status,
         when Sky     => Stage_Sky.Status);

   function S_Progress return String is
     (case G is
         when Rooftop => Stage_Rooftop.Progress,
         when Sleigh  => Stage_Sleigh.Progress,
         when Drop    => Stage_Drop.Progress,
         when Maze    => Stage_Maze.Progress,
         when Breaker     => Stage_Ice.Progress,
         when Sky     => Stage_Sky.Progress);

   function S_Goal return String is
     (case G is
         when Rooftop => Stage_Rooftop.Goal_Text,
         when Sleigh  => Stage_Sleigh.Goal_Text,
         when Drop    => Stage_Drop.Goal_Text,
         when Maze    => Stage_Maze.Goal_Text,
         when Breaker     => Stage_Ice.Goal_Text,
         when Sky     => Stage_Sky.Goal_Text);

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

   function Go return Boolean is
     (Pressed (K_Start) or else Pressed (K_Action));

   --  Up/Down picks music or sound effects, Left/Right changes the level.
   procedure Update_Volume is
      use Sound;
      Step : Integer := 0;
   begin
      if Pressed (K_Up) or else Pressed (K_Down) then
         Opt_Row := 1 - Opt_Row;
         Sound.Play (Sound.Bounce);
      end if;
      if Pressed (K_Left) then
         Step := -1;
      elsif Pressed (K_Right) then
         Step := 1;
      end if;
      if Step /= 0 then
         if Opt_Row = 0 then
            Set_Music_Volume (Integer'Max (0, Integer'Min (10, Music_Volume + Step)));
         else
            Set_Effects_Volume (Integer'Max (0, Integer'Min (10, Effects_Volume + Step)));
            Sound.Play (Sound.Pickup);   --  let the player hear the new level
         end if;
         Opt_Dirty := True;
      end if;
   end Update_Volume;

   procedure Save_Options is
   begin
      if Opt_Dirty then
         Sound.Save_Settings;
         Opt_Dirty := False;
      end if;
   end Save_Options;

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
         Phase := Title;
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

   procedure Update (Dt : Float) is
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
      if Pressed (K_Mute) then
         Sound.Toggle_Mute;
         Opt_Dirty := True;
      end if;

      case Phase is
         when Title =>
            if Pressed (K_Escape) then
               Quit := True;
            elsif Pressed (K_Options) then
               Phase := Options;
               Opt_Row := 0;
               Sound.Play (Sound.Menu);
            elsif Go then
               Sound.Play (Sound.Menu);
               if not Story_Seen and then Done_Count = 0 then
                  Phase := Story;
                  Timer := 0.0;
               else
                  To_Calendar;
               end if;
            end if;

         when Options =>
            Update_Volume;
            if Pressed (K_Escape) or else Pressed (K_Options) or else Go then
               Save_Options;
               Phase := Title;
               Sound.Play (Sound.Menu);
            end if;

         when Story =>
            if Pressed (K_Escape) then
               Phase := Title;
            elsif Timer > 0.5 and then Go then
               Story_Seen := True;
               Sound.Play (Sound.Menu);
               To_Calendar;
            end if;

         when Calendar =>
            Update_Calendar;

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
               Sound.Play (Sound.Pause);
            else
               S_Update (Dt);
               case S_Status is
                  when Cleared =>
                     Phase := Clear;
                     Timer := 0.0;
                     Add_Score (5000);
                     Advent.Record_Clear (Day, Score);
                     Sound.Music (Sound.Silence);
                     Sound.Play (Sound.Clear);
                  when Died =>
                     Phase := Dying;
                     Timer := 0.0;
                     Sound.Play (Sound.Hurt);
                  when Running =>
                     null;
               end case;
            end if;

         when Paused =>
            Update_Volume;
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
                  Want_Pause := False;
               end if;
               Timer := 0.0;
            end if;

         when Clear =>
            S_Update (Dt);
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
         when Maze =>
            Santa_Face (Cr, X - 6.0 * K, Y + 2.0 * K, 12.0 * K, 1.0, 0.0, 0.7);
            Cookie (Cr, X + 12.0 * K, Y + 4.0 * K, 5.0 * K);
         when Breaker =>
            Round_Rect (Cr, X - 18.0 * K, Y - 14.0 * K, 36.0 * K, 30.0 * K, 5.0 * K,
                        Rgb (0.6, 0.85, 1.0, 0.8));
            Reindeer_Face (Cr, X, Y + 6.0 * K, 0.17 * K, False);
         when Sky =>
            Bell (Cr, X - 8.0 * K, Y, 10.0 * K, -0.3);
            Star (Cr, X + 11.0 * K, Y - 6.0 * K, 9.0 * K, 4.0 * K, 5, 0.0, Gold);
      end case;
   end Genre_Icon;

   procedure Draw_Hills (Cr : Ctx; T : Float) is
   begin
      Ellipse (Cr, 180.0, 640.0, 420.0, 160.0, Rgb (0.82, 0.88, 0.98));
      Ellipse (Cr, 680.0, 660.0, 440.0, 170.0, Snow);
      Tree (Cr, 70.0, 540.0, 120.0, True, T);
      Tree (Cr, 160.0, 560.0, 80.0, True, T + 0.5);
      Tree (Cr, 720.0, 560.0, 140.0, True, T + 1.0);
      Tree (Cr, 620.0, 580.0, 70.0, True, T + 1.5);
   end Draw_Hills;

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
         Genre_Icon (Cr, Gn, 175.0 + Float (Genre'Pos (Gn)) * 90.0,
                     340.0 + Sin (T * 2.0 + Float (Genre'Pos (Gn))) * 4.0, 38.0);
      end loop;
      if Sin (T * 5.0) > -0.3 then
         Text_Outlined (Cr, "PRESS ENTER", 400.0, 420.0, 26.0, White);
      end if;
      Text_Outlined (Cr, "DOORS COMPLETED " & Img (Done_Count) & "/24     HI SCORE "
                     & Pad (Hi_Score, 7), 400.0, 455.0, 16.0, Gold);
      Text_Outlined (Cr, "O options     M sound on/off     ESC quits",
                     400.0, 585.0, 13.0, Rgb (0.8, 0.85, 1.0));
   end Draw_Title;

   procedure Panel (Cr : Ctx; X, Y, W, H : Float);

   --  The two volume sliders, used on the options and pause screens.
   procedure Draw_Volume (Cr : Ctx; Y : Float) is
      T : constant Float := Session.Clock;

      procedure Row (Idx : Natural; Label : String; Level : Natural; Yy : Float) is
         Sel : constant Boolean := Opt_Row = Idx;
      begin
         if Sel then
            Round_Rect (Cr, 190.0, Yy - 24.0, 420.0, 36.0, 10.0,
                        Rgb (1.0, 0.85, 0.3, 0.15 + 0.08 * Sin (T * 5.0)));
            Text (Cr, ">", 200.0, Yy, 18.0, Gold);
         end if;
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
      if Sound.Muted then
         Text (Cr, "All sound is muted - press M to unmute", 400.0, Y + 84.0, 14.0,
               Rgb (1.0, 0.5, 0.5), Center);
      end if;
   end Draw_Volume;

   procedure Draw_Options (Cr : Ctx) is
   begin
      Draw_Title (Cr);
      Rect (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.0, 0.0, 0.08, 0.8));
      Panel (Cr, 160.0, 180.0, 480.0, 250.0);
      Text_Outlined (Cr, "OPTIONS", 400.0, 230.0, 34.0, Gold);
      Draw_Volume (Cr, 290.0);
      Text (Cr, "UP/DOWN choose   LEFT/RIGHT adjust   M mute   ENTER done",
            400.0, 412.0, 13.0, Ice, Center);
   end Draw_Options;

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
         Genre_Icon (Cr, Gn, 175.0 + Float (Genre'Pos (Gn)) * 90.0, 505.0, 36.0);
      end loop;
      if Timer > 0.5 and then Sin (T * 5.0) > -0.3 then
         Text_Outlined (Cr, "PRESS ENTER", 400.0, 575.0, 22.0, Gold);
      end if;
   end Draw_Story;

   procedure Draw_Door (Cr : Ctx; P : Natural) is
      D      : constant Day_Num := Perm (P);
      X      : constant Float := Door_X (P);
      Y      : constant Float := Door_Y (P);
      T      : constant Float := Session.Clock;
      Open   : constant Boolean := Is_Open (D);
      Panel  : constant Color :=
        (if (P + P / Grid_Cols) mod 2 = 0 then Rgb (0.62, 0.08, 0.1)
         else Rgb (0.06, 0.38, 0.18));
      Selected : constant Boolean := P = Cursor;
   begin
      if Done (D) then
         --  an opened door: the picture inside plus a star
         Round_Rect (Cr, X, Y, Door_W, Door_H, 10.0, Rgb (0.1, 0.08, 0.2));
         Glow (Cr, X + Door_W / 2.0, Y + 40.0, 50.0, Rgb (1.0, 0.85, 0.4, 0.25));
         Genre_Icon (Cr, Genre_Of (D), X + Door_W / 2.0, Y + 40.0, 40.0);
         Triangle (Cr, X, Y, X + 14.0, Y + 8.0, X, Y + Door_H, Mix (Panel, White, 0.15));
         Triangle (Cr, X + 14.0, Y + 8.0, X + 14.0, Y + Door_H - 8.0, X, Y + Door_H,
                   Mix (Panel, White, 0.15));
         Star (Cr, X + Door_W - 16.0, Y + 16.0, 10.0, 4.5, 5, 0.0, Gold);
         Text (Cr, Img (D), X + 20.0, Y + 22.0, 16.0, Gold);
         Text (Cr, Img (Best (D)), X + Door_W / 2.0, Y + Door_H - 10.0, 12.0,
               Rgb (0.9, 0.9, 1.0), Center);
      else
         Round_Rect (Cr, X, Y, Door_W, Door_H, 10.0, Panel);
         Round_Rect (Cr, X + 6.0, Y + 6.0, Door_W - 12.0, Door_H - 12.0, 7.0,
                     Mix (Panel, Black, 0.2));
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
         Set (Cr, Gold);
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
      Star (Cr, 40.0, 40.0, 16.0, 7.0, 5, T * 0.5, Gold);
      Text (Cr, Img (Done_Count) & "/24", 62.0, 47.0, 18.0, Gold);

      --  info line for the selected door
      Round_Rect (Cr, 40.0, 553.0, 720.0, 40.0, 10.0, Rgb (0.0, 0.0, 0.0, 0.5));
      if Is_Open (D) then
         Genre_Icon (Cr, Genre_Of (D), 66.0, 572.0, 26.0);
         Text (Cr, "Day " & Img (D) & ": " & Name_Of (D), 90.0, 579.0, 17.0, White);
         Text (Cr, (if Done (D) then "Best " & Img (Best (D)) else "Not completed yet"),
               745.0, 579.0, 14.0, Gold, Right);
      elsif Msg_T > 0.0 then
         Text (Cr, "This door opens on December " & Img (D) & "!", 400.0, 579.0,
               17.0, Rgb (1.0, 0.5, 0.5), Center);
      else
         Text (Cr, "Day " & Img (D) & " - opens on December " & Img (D),
               400.0, 579.0, 17.0, Rgb (0.75, 0.8, 0.95), Center);
      end if;
   end Draw_Calendar;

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

   procedure Panel (Cr : Ctx; X, Y, W, H : Float) is
   begin
      Round_Rect (Cr, X, Y, W, H, 16.0, Rgb (0.05, 0.05, 0.15, 0.88));
      Round_Rect (Cr, X + 4.0, Y + 4.0, W - 8.0, 4.0, 2.0, Red);
      Round_Rect (Cr, X + 4.0, Y + H - 8.0, W - 8.0, 4.0, 2.0, Green);
   end Panel;

   procedure Draw_Intro (Cr : Ctx) is
      T : constant Float := Session.Clock;
   begin
      S_Draw (Cr);
      Draw_HUD (Cr);
      Rect (Cr, 0.0, 40.0, 800.0, 560.0, Rgb (0.0, 0.0, 0.1, 0.45));
      Panel (Cr, 70.0, 165.0, 660.0, 275.0);
      Text_Outlined (Cr, "DECEMBER " & Img (Day), 400.0, 210.0, 22.0, Gold);
      Text_Outlined (Cr, Name_Of (Day), 400.0, 255.0, 38.0, Red, Center, White);
      Text (Cr, Genre_Text (G) (1).all, 400.0, 295.0, 17.0, White, Center);
      Text (Cr, S_Goal, 400.0, 322.0, 16.0, White, Center);
      Text (Cr, Genre_Text (G) (2).all, 400.0, 362.0, 14.0, Ice, Center);
      if Timer > 0.5 and then Sin (T * 5.0) > -0.3 then
         Text (Cr, "Press SPACE or ENTER to begin    ESC back to the calendar",
               400.0, 410.0, 15.0, Gold, Center);
      end if;
   end Draw_Intro;

   procedure Draw_Clear (Cr : Ctx) is
      T : constant Float := Session.Clock;
   begin
      Rect (Cr, 0.0, 40.0, 800.0, 560.0, Rgb (0.0, 0.0, 0.1, 0.45));
      Panel (Cr, 130.0, 150.0, 540.0, 300.0);
      Text_Outlined (Cr, "DAY " & Img (Day) & " COMPLETE!", 400.0, 205.0, 38.0, Gold);
      Glow (Cr, 400.0, 270.0, 60.0, Rgb (1.0, 0.85, 0.4, 0.35));
      Genre_Icon (Cr, G, 400.0, 270.0 + Sin (T * 3.0) * 4.0, 60.0);
      Star (Cr, 455.0, 245.0, 14.0, 6.0, 5, T, Gold);
      Text (Cr, "Score " & Img (Score) & "   (stage bonus +5000)", 400.0, 345.0,
            17.0, White, Center);
      Text (Cr, "Best for this day: " & Img (Best (Day)), 400.0, 372.0, 15.0,
            Gold, Center);
      Text (Cr, "Doors completed " & Img (Done_Count) & "/24", 400.0, 398.0, 15.0,
            Ice, Center);
      if Timer > 1.2 and then Sin (T * 5.0) > -0.3 then
         Text (Cr, "Press SPACE or ENTER", 400.0, 430.0, 15.0, Ice, Center);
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
         Genre_Icon (Cr, Gn, 175.0 + Float (Genre'Pos (Gn)) * 90.0,
                     430.0 + Sin (T * 3.0 + Float (Genre'Pos (Gn))) * 5.0, 40.0);
      end loop;
      Text_Outlined (Cr, "DOORS COMPLETED " & Img (Done_Count) & "/24     TOTAL "
                     & Img (Total_Best), 400.0, 495.0, 22.0, Gold);
      Text_Outlined (Cr, "Merry Christmas!", 400.0, 560.0, 24.0, White, Center, Red);
   end Draw_Victory;

   procedure Draw (Cr : Ctx) is
   begin
      case Phase is
         when Title =>
            Draw_Title (Cr);
         when Options =>
            Draw_Options (Cr);
         when Story =>
            Draw_Story (Cr);
         when Calendar =>
            Draw_Calendar (Cr);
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
            Draw_Volume (Cr, 285.0);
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
   end Draw;

end Game;
