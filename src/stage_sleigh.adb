--  Sleigh Dash - a top down racer on a winding forest road.
with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;
with Gfx;     use Gfx;
with Input;   use Input;
with Effects;
with Session; use Session;
with Util;    use Util;
with Sound;

package body Stage_Sleigh is

   Goal       : Natural := 15;
   Time_Max   : Float := 80.0;
   Lvl        : Positive := 1;
   Max_Time   : constant array (1 .. 4) of Float := (75.0, 80.0, 85.0, 90.0);
   Goals      : constant array (1 .. 4) of Natural := (12, 15, 18, 20);
   Obst_Gap   : constant array (1 .. 4) of Float := (320.0, 280.0, 250.0, 220.0);
   Road_W     : constant array (1 .. 4) of Float := (150.0, 140.0, 130.0, 120.0);
   Sleigh_Y   : constant Float := 470.0;
   Base_Speed : constant Float := 280.0;

   type Obj_Kind is (Tree, Rock, Bad_Snowman, Gift, Cart, Ice_Patch);
   type Obj is record
      Active  : Boolean := False;
      Kind    : Obj_Kind := Tree;
      Dist, X : Float := 0.0;
      Vx      : Float := 0.0;
      Var     : Natural := 0;
   end record;
   Objs : array (1 .. 220) of Obj;

   D, Speed, SX, Slide_V : Float := 0.0;
   Ice_T, Invuln, Timer  : Float := 0.0;
   Shake, T              : Float := 0.0;
   Next_Tree, Next_Obst, Next_Gift : Float := 0.0;
   Got   : Natural := 0;
   Stat  : Stage_Status := Running;
   Off_Road : Boolean := False;

   function Center (Dd : Float) return Float is
     (400.0 + 150.0 * Sin (Dd / 700.0) + 45.0 * Sin (Dd / 260.0 + 1.0));
   function Half_W (Dd : Float) return Float is
     (Road_W (Lvl) + 35.0 * Sin (Dd / 1300.0));
   function Screen_Y (Dd : Float) return Float is (600.0 - (Dd - D));
   function Dist_At (Y : Float) return Float is (D + 600.0 - Y);

   Box_Colors : constant array (0 .. 3) of Color :=
     (Red, Green, Rgb (0.2, 0.4, 0.9), Rgb (0.7, 0.2, 0.8));

   procedure Spawn (K : Obj_Kind; Dd, X : Float) is
   begin
      for O of Objs loop
         if not O.Active then
            O := (Active => True, Kind => K, Dist => Dd, X => X,
                  Vx => (if K = Cart then Rnd (-60.0, 60.0) else 0.0),
                  Var => Rnd_Int (0, 3));
            return;
         end if;
      end loop;
   end Spawn;

   procedure Spawn_Ahead is
      C, H : Float;
      K    : Obj_Kind;
      Gap  : Float;
   begin
      while Next_Tree < D + 760.0 loop
         C := Center (Next_Tree);
         H := Half_W (Next_Tree);
         Spawn (Tree, Next_Tree, C - H - 30.0 - Rnd * 180.0);
         Spawn (Tree, Next_Tree + Rnd * 20.0, C + H + 30.0 + Rnd * 180.0);
         Next_Tree := Next_Tree + 35.0 + Rnd * 30.0;
      end loop;
      while Next_Obst < D + 760.0 loop
         C := Center (Next_Obst);
         H := Half_W (Next_Obst);
         case Rnd_Int (1, 5) is
            when 1 | 2 => K := Rock;
            when 3     => K := Bad_Snowman;
            when 4     => K := Cart;
            when others => K := Ice_Patch;
         end case;
         Spawn (K, Next_Obst, C + Rnd (-1.0, 1.0) * (H - 35.0));
         Gap := (Obst_Gap (Lvl) - Float (Got) * 6.0) / Speed_Factor;
         Next_Obst := Next_Obst + Gap + Rnd * 160.0;
      end loop;
      while Next_Gift < D + 760.0 loop
         C := Center (Next_Gift);
         H := Half_W (Next_Gift);
         Spawn (Gift, Next_Gift, C + Rnd (-1.0, 1.0) * (H - 35.0));
         Next_Gift := Next_Gift + 230.0 + Rnd * 200.0;
      end loop;
   end Spawn_Ahead;

   procedure Reset_Sleigh is
   begin
      Speed := Base_Speed;
      SX := Center (Dist_At (Sleigh_Y));
      Slide_V := 0.0;
      Ice_T := 0.0;
      Invuln := 2.0;
   end Reset_Sleigh;

   procedure Start (Level : Positive) is
   begin
      Lvl := Positive'Min (Level, 4);
      Goal := Quota (Goals (Lvl));
      Time_Max := Max_Time (Lvl) * Time_Factor;
      for O of Objs loop
         O.Active := False;
      end loop;
      D := 0.0;
      T := 0.0;
      Got := 0;
      Timer := Time_Max;
      Next_Tree := 0.0;
      Next_Obst := 500.0;
      Next_Gift := 300.0;
      Stat := Running;
      Reset_Sleigh;
      Invuln := 0.0;
      Spawn_Ahead;
   end Start;

   procedure Respawn is
   begin
      --  clear hazards near the sleigh so the restart is fair
      for O of Objs loop
         if O.Active and then O.Kind /= Tree and then O.Kind /= Gift
           and then Screen_Y (O.Dist) > 150.0
         then
            O.Active := False;
         end if;
      end loop;
      Reset_Sleigh;
      Timer := Float'Max (Timer, 40.0);
      Stat := Running;
   end Respawn;

   function Status return Stage_Status is (Stat);

   function Progress return String is
     ("Presents " & Img (Got) & "/" & Img (Goal) & "   Time "
      & Img (Integer (Float'Ceiling (Float'Max (0.0, Timer)))));

   function Goal_Text return String is
     ("Grab " & Img (Goal) & " presents in " & Img (Integer (Time_Max))
      & " seconds - mind the trees!");

   function Perfect return Boolean is (Timer >= 0.3 * Time_Max);
   function Perfect_Text return String is
     ("Finish with " & Img (Integer (0.3 * Time_Max)) & " seconds to spare");

   procedure Crash is
   begin
      if Stat = Running then
         Stat := Died;
         Shake := 0.5;
         Sound.Play (Sound.Crash);
         Effects.Burst (SX, Sleigh_Y - 10.0, Red, 25);
         Effects.Burst (SX, Sleigh_Y - 10.0, Snow, 30, 220.0);
      end if;
   end Crash;

   procedure Update (Dt : Float) is
      Steer, Pd, Sy : Float;
      Hx, Hy, Hw, Hh : Float;
   begin
      T := T + Dt;
      if Shake > 0.0 then
         Shake := Shake - Dt;
      end if;
      if Stat /= Running then
         return;
      end if;
      if Invuln > 0.0 then
         Invuln := Invuln - Dt;
      end if;
      Timer := Timer - Dt;
      if Timer <= 0.0 then
         Effects.Popup (400.0, 300.0, "OUT OF TIME!", White);
         Crash;
         return;
      end if;

      --  throttle
      if Held (K_Up) then
         Speed := Float'Min (500.0, Speed + 260.0 * Dt);
      elsif Held (K_Down) then
         Speed := Float'Max (120.0, Speed - 420.0 * Dt);
      else
         Speed := Speed + (Base_Speed - Speed) * Float'Min (1.0, Dt * 1.5);
      end if;

      --  steering (slippery on ice)
      Steer := 0.0;
      if Held (K_Left) then
         Steer := Steer - 1.0;
      end if;
      if Held (K_Right) then
         Steer := Steer + 1.0;
      end if;
      if Ice_T > 0.0 then
         Ice_T := Ice_T - Dt;
         Slide_V := Slide_V + Steer * 500.0 * Dt;
      else
         Slide_V := Slide_V + (Steer * 330.0 - Slide_V) * Float'Min (1.0, Dt * 12.0);
      end if;
      SX := Clamp (SX + Slide_V * Dt, 20.0, 780.0);

      --  off road = deep snow
      Pd := Dist_At (Sleigh_Y);
      Off_Road := abs (SX - Center (Pd)) > Half_W (Pd) - 12.0;
      if Off_Road then
         Speed := Float'Max (130.0, Speed - 600.0 * Dt);
         if Rnd < 0.5 then
            Effects.Burst (SX + Rnd (-15.0, 15.0), Sleigh_Y + 15.0, Snow, 1,
                           60.0, 50.0);
         end if;
      end if;

      D := D + Speed * Dt;
      Spawn_Ahead;

      --  objects
      for O of Objs loop
         if O.Active then
            if O.Kind = Cart then
               O.Dist := O.Dist + 140.0 * Dt;
               O.X := O.X + O.Vx * Dt;
               if abs (O.X - Center (O.Dist)) > Half_W (O.Dist) - 25.0 then
                  O.X := Center (O.Dist)
                    + Sign (O.X - Center (O.Dist)) * (Half_W (O.Dist) - 25.0);
                  O.Vx := -O.Vx;
               end if;
            end if;
            Sy := Screen_Y (O.Dist);
            if Sy > 680.0 then
               O.Active := False;
            else
               case O.Kind is
                  when Tree        => Hx := O.X - 13.0; Hy := Sy - 18.0; Hw := 26.0; Hh := 20.0;
                  when Rock        => Hx := O.X - 17.0; Hy := Sy - 12.0; Hw := 34.0; Hh := 22.0;
                  when Bad_Snowman => Hx := O.X - 13.0; Hy := Sy - 28.0; Hw := 26.0; Hh := 30.0;
                  when Gift        => Hx := O.X - 15.0; Hy := Sy - 15.0; Hw := 30.0; Hh := 30.0;
                  when Cart        => Hx := O.X - 17.0; Hy := Sy - 26.0; Hw := 34.0; Hh := 52.0;
                  when Ice_Patch   => Hx := O.X - 40.0; Hy := Sy - 14.0; Hw := 80.0; Hh := 28.0;
               end case;
               if Overlap (SX - 14.0, Sleigh_Y - 46.0, 28.0, 64.0, Hx, Hy, Hw, Hh) then
                  case O.Kind is
                     when Gift =>
                        O.Active := False;
                        Got := Got + 1;
                        Add_Score (300);
                        Sound.Play (Sound.Pickup);
                        Effects.Burst (O.X, Sy, Box_Colors (O.Var), 20);
                        Effects.Popup (O.X, Sy - 20.0, "+300");
                        if Got >= Goal then
                           Stat := Cleared;
                           Effects.Burst (SX, Sleigh_Y, Gold, 60, 260.0);
                           return;
                        end if;
                     when Ice_Patch =>
                        if Ice_T <= 0.0 then
                           Sound.Play (Sound.Slip);
                           Effects.Popup (SX, Sleigh_Y - 60.0, "SLIPPERY!", Ice);
                        end if;
                        Ice_T := 1.0;
                     when others =>
                        if Invuln <= 0.0 then
                           Crash;
                           return;
                        end if;
                  end case;
               end if;
            end if;
         end if;
      end loop;
   end Update;

   ---------------------------------------------------------------------

   procedure Draw_Obj (Cr : Ctx; O : Obj) is
      Sy : constant Float := Screen_Y (O.Dist);
   begin
      case O.Kind is
         when Tree =>
            Ellipse (Cr, O.X + 6.0, Sy + 2.0, 26.0, 9.0, Rgb (0.6, 0.65, 0.8, 0.4));
            Tree (Cr, O.X, Sy, 70.0 + Float (O.Var) * 12.0, False, 0.0);
         when Rock =>
            Ellipse (Cr, O.X, Sy, 19.0, 12.0, Rgb (0.4, 0.42, 0.48));
            Ellipse (Cr, O.X - 3.0, Sy - 6.0, 14.0, 6.0, Snow);
         when Bad_Snowman =>
            Snowman (Cr, O.X, Sy + 4.0, 0.6, T * 3.0);
         when Gift =>
            Glow (Cr, O.X, Sy, 26.0, Rgb (1.0, 0.9, 0.5, 0.4));
            Present (Cr, O.X, Sy + 2.0, 26.0, Box_Colors (O.Var), Gold);
         when Cart =>
            --  goblin cart (top down)
            Round_Rect (Cr, O.X - 17.0, Sy - 24.0, 34.0, 48.0, 6.0,
                        Rgb (0.25, 0.45, 0.25));
            Rect (Cr, O.X - 19.0, Sy - 18.0, 4.0, 36.0, Grey);
            Rect (Cr, O.X + 15.0, Sy - 18.0, 4.0, 36.0, Grey);
            Circle (Cr, O.X, Sy - 4.0, 9.0, Rgb (0.35, 0.75, 0.3));
            Triangle (Cr, O.X - 6.0, Sy - 8.0, O.X - 14.0, Sy - 14.0,
                      O.X - 4.0, Sy - 12.0, Rgb (0.35, 0.75, 0.3));
            Triangle (Cr, O.X + 6.0, Sy - 8.0, O.X + 14.0, Sy - 14.0,
                      O.X + 4.0, Sy - 12.0, Rgb (0.35, 0.75, 0.3));
            Circle (Cr, O.X - 3.0, Sy + 12.0, 4.0, Ice);
            Circle (Cr, O.X + 4.0, Sy + 14.0, 4.0, Ice);
         when Ice_Patch =>
            Ellipse (Cr, O.X, Sy, 42.0, 15.0, Rgb (0.55, 0.85, 1.0, 0.75));
            Ellipse (Cr, O.X - 12.0, Sy - 4.0, 14.0, 4.0, Alpha (White, 0.7));
      end case;
   end Draw_Obj;

   procedure Draw (Cr : Ctx) is
      Dd, C, H, Y : Float;
      Order : array (Objs'Range) of Natural := (others => 0);
      N     : Natural := 0;
      Sh    : constant Float := (if Shake > 0.0 then Rnd (-6.0, 6.0) else 0.0);
   begin
      Push (Cr, Sh, 0.0);
      Rect (Cr, -10.0, 0.0, 820.0, 600.0, Rgb (0.86, 0.9, 0.97));
      for I in 1 .. 70 loop
         Circle (Cr, Float ((I * 97) mod 800),
                 Wrap (Float (I * 53) + D, 600.0), 2.0,
                 Rgb (0.75, 0.8, 0.9));
      end loop;
      --  road, drawn as horizontal strips
      for Row in 0 .. 99 loop
         Y := Float (Row) * 6.0;
         Dd := Dist_At (Y);
         C := Center (Dd);
         H := Half_W (Dd);
         Rect (Cr, C - H, Y, 2.0 * H, 6.5, Rgb (0.7, 0.76, 0.88));
         if Integer (Float'Floor (Dd / 26.0)) mod 2 = 0 then
            Rect (Cr, C - H - 9.0, Y, 9.0, 6.5, Red);
            Rect (Cr, C + H, Y, 9.0, 6.5, Red);
         else
            Rect (Cr, C - H - 9.0, Y, 9.0, 6.5, White);
            Rect (Cr, C + H, Y, 9.0, 6.5, White);
         end if;
         if Integer (Float'Floor (Dd / 40.0)) mod 2 = 0 then
            Rect (Cr, C - 2.0, Y, 4.0, 6.5, Rgb (1.0, 0.85, 0.3, 0.6));
         end if;
         Rect (Cr, C - H * 0.5 - 2.0, Y, 3.0, 6.5, Rgb (0.6, 0.66, 0.8));
         Rect (Cr, C + H * 0.5, Y, 3.0, 6.5, Rgb (0.6, 0.66, 0.8));
      end loop;

      --  ground items first, then sort the rest by screen Y
      for I in Objs'Range loop
         if Objs (I).Active then
            if Objs (I).Kind = Ice_Patch then
               Draw_Obj (Cr, Objs (I));
            else
               N := N + 1;
               Order (N) := I;
            end if;
         end if;
      end loop;
      for I in 2 .. N loop
         declare
            K : constant Natural := Order (I);
            J : Natural := I - 1;
         begin
            while J >= 1 and then Objs (Order (J)).Dist < Objs (K).Dist loop
               Order (J + 1) := Order (J);
               J := J - 1;
            end loop;
            Order (J + 1) := K;
         end;
      end loop;
      declare
         Sleigh_Drawn : Boolean := False;
         Pd           : constant Float := Dist_At (Sleigh_Y);
      begin
         for I in 1 .. N loop
            if not Sleigh_Drawn and then Objs (Order (I)).Dist < Pd then
               Sleigh_Drawn := True;
               if Stat /= Died and then (Invuln <= 0.0 or else Sin (T * 30.0) > 0.0) then
                  Sleigh_Top (Cr, SX, Sleigh_Y, T);
               end if;
            end if;
            Draw_Obj (Cr, Objs (Order (I)));
         end loop;
         if not Sleigh_Drawn and then Stat /= Died
           and then (Invuln <= 0.0 or else Sin (T * 30.0) > 0.0)
         then
            Sleigh_Top (Cr, SX, Sleigh_Y, T);
         end if;
      end;
      Effects.Draw (Cr);
      Pop (Cr);
      --  lighting themes: 1 day, 2 sunset, 3 night, 4 whiteout
      case Lvl is
         when 2 =>
            Rect (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (1.0, 0.45, 0.2, 0.18));
         when 3 =>
            Rect (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.02, 0.03, 0.15, 0.55));
            Glow (Cr, SX, Sleigh_Y - 120.0, 190.0, Rgb (1.0, 0.9, 0.6, 0.35));
            Glow (Cr, SX, Sleigh_Y, 70.0, Rgb (1.0, 0.85, 0.5, 0.25));
         when 4 =>
            V_Gradient (Cr, 0.0, 0.0, 800.0, 330.0, Rgb (0.95, 0.97, 1.0, 0.85),
                        Rgb (0.95, 0.97, 1.0, 0.0));
         when others =>
            null;
      end case;
      Effects.Snow_Draw (Cr, (if Lvl = 4 then 1.0 else 0.6));

      --  speedometer
      Round_Rect (Cr, 690.0, 545.0, 100.0, 40.0, 8.0, Rgb (0.0, 0.0, 0.0, 0.5));
      Text (Cr, Img (Integer (Speed / 4.0)) & " km/h", 740.0, 571.0, 15.0,
            White, Center);
      if Timer < 10.0 and then Stat = Running and then Sin (T * 10.0) > 0.0 then
         Text_Outlined (Cr, "HURRY!", 400.0, 120.0, 30.0, Red, Center, White);
      end if;
   end Draw;

end Stage_Sleigh;
