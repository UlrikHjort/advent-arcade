--  Elf Crossing - hop an elf with a present from the toy workshop across a
--  busy snowy road and a half-frozen river, into Santa's sleigh as it
--  glides along the far bank. Some ice floes crack and sink.
with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;
with Gfx;     use Gfx;
with Input;   use Input;
with Effects;
with Session; use Session;
with Util;    use Util;
with Sound;

package body Stage_Crossing is

   Row_H     : constant Float := 40.0;
   Top_Y     : constant Float := 40.0;     --  y of row 0
   Rows      : constant := 14;             --  0 bank, 1-5 river, 6 median,
                                           --  7-11 road, 12-13 workshop
   Start_Row : constant := 13;
   Hop_Time  : constant Float := 0.11;
   Trip_Time : constant Float := 35.0;

   Trips_Per : constant array (1 .. 4) of Natural := (3, 4, 4, 5);
   Speed_Mul : constant array (1 .. 4) of Float := (1.0, 1.2, 1.35, 1.5);

   type Kind_T is (Truck, Snowmobile, Cart, Plow, Toboggan, Log, Floe);

   type Lane is record
      Kind     : Kind_T := Log;
      Dir      : Float := 1.0;
      Speed    : Float := 50.0;
      Count    : Positive := 1;
      Width    : Float := 60.0;
      Cracking : Boolean := False;
   end record;

   function Is_River (R : Integer) return Boolean is (R in 1 .. 5);
   function Is_Road (R : Integer) return Boolean is (R in 7 .. 11);

   Lanes : array (1 .. 11) of Lane;   --  rows 1-5 river, 7-11 road

   type Thing is record
      Active : Boolean := False;
      Row    : Natural := 0;
      X      : Float := 0.0;       --  left edge
      Phase  : Float := 0.0;       --  sinking cycle for cracking floes
   end record;
   Things : array (1 .. 40) of Thing;
   N_Things : Natural := 0;

   --  a cracking floe floats, cracks, sinks and comes back up
   Float_Time : constant Float := 3.5;
   Crack_Time : constant Float := 1.2;
   Sunk_Time  : constant Float := 1.6;
   Cycle      : constant Float := Float_Time + Crack_Time + Sunk_Time;

   function Sunk (Th : Thing) return Boolean is
     (Lanes (Th.Row).Cracking
      and then Wrap (Th.Phase, Cycle) >= Float_Time + Crack_Time);
   function Cracking_Now (Th : Thing) return Boolean is
     (Lanes (Th.Row).Cracking
      and then Wrap (Th.Phase, Cycle) in Float_Time .. Float_Time + Crack_Time);

   Lvl        : Positive := 1;
   Row        : Integer := Start_Row;
   EX         : Float := 400.0;    --  elf centre x
   Hop_T      : Float := 0.0;      --  > 0 while hopping
   Hop_From_X, Hop_From_Y : Float := 0.0;
   Hop_Cool   : Float := 0.0;
   Facing     : Integer := 1;
   Best_Row   : Integer := Start_Row;
   Invuln     : Float := 0.0;
   Trip_T     : Float := Trip_Time;
   Delivered  : Natural := 0;
   Goal       : Natural := 3;
   Canes      : Natural := 0;
   Cane_X     : Float := 0.0;
   Cane_Row   : Integer := -1;     --  -1 = no candy cane out
   Cane_Wait  : Float := 4.0;
   Sleigh_X   : Float := 400.0;
   Sleigh_Dir : Float := 1.0;
   T          : Float := 0.0;
   Stat       : Stage_Status := Running;

   function Row_Y (R : Integer) return Float is (Top_Y + Float (R) * Row_H + Row_H);
   --  y of the bottom of a row (where feet stand)

   function Sleigh_Speed return Float is ((45.0 + 10.0 * Float (Lvl)) * Speed_Factor);

   --  centre of the sleigh body (the reindeer pull ahead of it)
   function Seat_X return Float is (Sleigh_X - 4.0 * Sleigh_Dir);

   ---------------------------------------------------------------------

   procedure Set_Lanes is
      M : constant Float := Speed_Mul (Lvl) * Speed_Factor;
      procedure L (R : Positive; K : Kind_T; D, Sp : Float; N : Positive; W : Float;
                   Cr : Boolean := False) is
      begin
         Lanes (R) := (K, D, Sp * M, N, W, Cr);
      end L;
   begin
      --  river (row 1 is next to the far bank)
      L (1, Log,  1.0, 50.0, 3, 130.0);
      L (2, Floe, -1.0, 60.0, 4, 72.0, Cr => Lvl >= 2);
      L (3, Log,  1.0, 80.0, 3, 160.0);
      L (4, Floe, -1.0, 45.0, 3, 95.0, Cr => Lvl >= 4);
      L (5, Log,  1.0, 65.0, 3, 120.0);
      --  road
      L (7,  Truck,      -1.0, 60.0, 2, 110.0);
      L (8,  Snowmobile,  1.0, 115.0, 3, 46.0);
      L (9,  Cart,       -1.0, 70.0, 3 + (if Lvl >= 3 then 1 else 0), 52.0);
      L (10, Plow,        1.0, 50.0, 2, 84.0);
      L (11, Toboggan,   -1.0, 90.0, 3, 52.0);

      N_Things := 0;
      for R in Lanes'Range loop
         if Is_River (R) or else Is_Road (R) then
            declare
               Ln   : Lane renames Lanes (R);
               Loop_W : constant Float := 900.0 + Ln.Width;
            begin
               for K in 0 .. Ln.Count - 1 loop
                  N_Things := N_Things + 1;
                  Things (N_Things) :=
                    (True, R, Float (K) * Loop_W / Float (Ln.Count) + Float (R * 37 mod 90),
                     Float (K) * 1.7 + Float (R));
               end loop;
            end;
         end if;
      end loop;
   end Set_Lanes;

   procedure Reset_Elf is
   begin
      Row := Start_Row;
      EX := 400.0;
      Hop_T := 0.0;
      Hop_Cool := 0.0;
      Best_Row := Start_Row;
      Trip_T := Trip_Time * Time_Factor;
      Facing := 1;
   end Reset_Elf;

   procedure Start (Level : Positive) is
   begin
      Lvl := Positive'Min (Level, 4);
      Set_Lanes;
      Goal := Natural'Max (2, Quota (Trips_Per (Lvl)));
      Delivered := 0;
      Canes := 0;
      Cane_Row := -1;
      Cane_Wait := 4.0;
      Sleigh_X := 400.0;
      Sleigh_Dir := 1.0;
      T := 0.0;
      Reset_Elf;
      Invuln := 0.0;
      Stat := Running;
   end Start;

   procedure Respawn is
   begin
      Reset_Elf;
      Invuln := 1.0;
      Stat := Running;
   end Respawn;

   function Status return Stage_Status is (Stat);

   function Progress return String is
     ("Presents " & Img (Delivered) & "/" & Img (Goal) & "   Time "
      & Img (Integer (Float'Ceiling (Float'Max (0.0, Trip_T)))));

   function Goal_Text return String is
     ("Carry " & Img (Goal) & " presents over the road and the icy river into Santa's sleigh!");

   function Perfect return Boolean is (Canes >= 3);
   function Perfect_Text return String is ("Grab 3 candy canes on the way");

   procedure Die (Splash : Boolean) is
   begin
      if Stat = Running and then Invuln <= 0.0 then
         Stat := Died;
         if Splash then
            Sound.Play (Sound.Splash);
            Effects.Burst (EX, Row_Y (Row) - 10.0, Rgb (0.5, 0.75, 1.0), 30, 160.0);
         else
            Sound.Play (Sound.Crash);
            Effects.Burst (EX, Row_Y (Row) - 15.0, Red, 25);
            Effects.Burst (EX, Row_Y (Row) - 15.0, White, 15);
         end if;
      end if;
   end Die;

   function Thing_Under (R : Integer; X : Float) return Natural is
   begin
      for I in 1 .. N_Things loop
         if Things (I).Active and then Things (I).Row = R
           and then X >= Things (I).X - 4.0
           and then X <= Things (I).X + Lanes (R).Width + 4.0
         then
            return I;
         end if;
      end loop;
      return 0;
   end Thing_Under;

   procedure Hop (Dr, Dc : Integer) is
   begin
      Hop_From_X := EX;
      Hop_From_Y := Row_Y (Row);
      Row := Integer'Max (0, Integer'Min (Start_Row, Row + Dr));
      EX := EX + Float (Dc) * Row_H;
      if Dc /= 0 then
         Facing := Dc;
      end if;
      Hop_T := Hop_Time;
      Hop_Cool := 0.16;
      Sound.Play (Sound.Hop);
      if Row < Best_Row then
         Best_Row := Row;
         Add_Score (10);
      end if;
   end Hop;

   procedure Landed is
      Ti : Natural;
   begin
      if Row = 0 then
         if abs (EX - Seat_X) < 34.0 then
            --  into the sleigh!
            Delivered := Delivered + 1;
            Add_Score (500 + 10 * Natural (Float'Max (0.0, Trip_T)));
            Sound.Play (Sound.Deliver);
            Effects.Burst (Seat_X, Row_Y (0) - 20.0, Gold, 40, 200.0);
            Effects.Popup (Seat_X, Row_Y (0) - 30.0, "DELIVERED!");
            if Delivered >= Goal then
               Stat := Cleared;
            else
               Reset_Elf;
            end if;
         else
            Effects.Popup (EX, Row_Y (0) - 30.0, "MISSED THE SLEIGH!", White);
            Die (Splash => True);
         end if;
      elsif Is_River (Row) then
         Ti := Thing_Under (Row, EX);
         if Ti = 0 or else Sunk (Things (Ti)) then
            Die (Splash => True);
         end if;
      end if;
      if Stat = Running and then Cane_Row = Row and then abs (EX - Cane_X) < 26.0 then
         Cane_Row := -1;
         Canes := Canes + 1;
         Cane_Wait := Rnd (5.0, 9.0);
         Add_Score (200);
         Sound.Play (Sound.Pickup);
         Effects.Popup (EX, Row_Y (Row) - 40.0, "+200");
      end if;
   end Landed;

   procedure Update (Dt : Float) is
      Ti : Natural;
   begin
      T := T + Dt;

      --  traffic, floes and the sleigh keep moving even while dying
      for I in 1 .. N_Things loop
         declare
            Th : Thing renames Things (I);
            Ln : Lane renames Lanes (Th.Row);
            Loop_W : constant Float := 900.0 + Ln.Width;
         begin
            Th.X := Th.X + Ln.Dir * Ln.Speed * Dt;
            Th.Phase := Th.Phase + Dt;
            if Ln.Dir > 0.0 and then Th.X > 850.0 then
               Th.X := Th.X - Loop_W;
            elsif Ln.Dir < 0.0 and then Th.X + Ln.Width < -50.0 then
               Th.X := Th.X + Loop_W;
            end if;
         end;
      end loop;
      Sleigh_X := Sleigh_X + Sleigh_Dir * Sleigh_Speed * Dt;
      if Sleigh_X > 690.0 then
         Sleigh_Dir := -1.0;
      elsif Sleigh_X < 110.0 then
         Sleigh_Dir := 1.0;
      end if;

      if Stat /= Running then
         return;
      end if;
      if Invuln > 0.0 then
         Invuln := Invuln - Dt;
      end if;

      Trip_T := Trip_T - Dt;
      if Trip_T <= 0.0 then
         Effects.Popup (EX, Row_Y (Row) - 40.0, "TOO SLOW!", White);
         Invuln := 0.0;
         Die (Splash => False);
         return;
      end if;

      --  a candy cane appears now and then on the median or a log
      if Cane_Row < 0 then
         Cane_Wait := Cane_Wait - Dt;
         if Cane_Wait <= 0.0 then
            Cane_Row := (if Rnd < 0.5 then 6 else 12);
            Cane_X := Rnd (80.0, 720.0);
         end if;
      end if;

      --  hopping
      if Hop_T > 0.0 then
         Hop_T := Hop_T - Dt;
         if Hop_T <= 0.0 then
            Hop_T := 0.0;
            Landed;
            if Stat /= Running then
               return;
            end if;
         end if;
      else
         Hop_Cool := Hop_Cool - Dt;
         if Pressed (K_Up) or else (Held (K_Up) and then Hop_Cool <= 0.0) then
            Hop (-1, 0);
         elsif Pressed (K_Down) or else (Held (K_Down) and then Hop_Cool <= 0.0) then
            if Row < Start_Row then
               Hop (1, 0);
            end if;
         elsif Pressed (K_Left) or else (Held (K_Left) and then Hop_Cool <= 0.0) then
            Hop (0, -1);
         elsif Pressed (K_Right) or else (Held (K_Right) and then Hop_Cool <= 0.0) then
            Hop (0, 1);
         end if;
      end if;

      --  riding the river
      if Hop_T = 0.0 and then Is_River (Row) then
         Ti := Thing_Under (Row, EX);
         if Ti = 0 or else Sunk (Things (Ti)) then
            Die (Splash => True);
            return;
         end if;
         EX := EX + Lanes (Row).Dir * Lanes (Row).Speed * Dt;
         if Cracking_Now (Things (Ti)) and then Wrap (T, 0.5) < Dt then
            Sound.Play (Sound.Ice_Crack);
         end if;
      end if;
      if EX < 8.0 or else EX > 792.0 then
         if Is_River (Row) then
            Die (Splash => True);   --  carried off the screen
            return;
         end if;
         EX := Clamp (EX, 20.0, 780.0);
      end if;

      --  traffic
      if Hop_T = 0.0 and then Is_Road (Row) then
         for I in 1 .. N_Things loop
            if Things (I).Row = Row
              and then EX + 11.0 > Things (I).X + 4.0
              and then EX - 11.0 < Things (I).X + Lanes (Row).Width - 4.0
            then
               Die (Splash => False);
               return;
            end if;
         end loop;
      end if;
   end Update;

   ---------------------------------------------------------------------
   --  Drawing
   ---------------------------------------------------------------------

   procedure Draw_Thing (Cr : Ctx; Th : Thing) is
      Ln : Lane renames Lanes (Th.Row);
      X  : constant Float := Th.X;
      W  : constant Float := Ln.Width;
      Yb : constant Float := Row_Y (Th.Row);   --  bottom of the row
      Y  : constant Float := Yb - Row_H;
      F  : constant Float := Ln.Dir;
      Front : constant Float := (if F > 0.0 then X + W else X);
   begin
      case Ln.Kind is
         when Log =>
            Round_Rect (Cr, X, Y + 8.0, W, 26.0, 13.0, Rgb (0.45, 0.27, 0.12));
            for K in 1 .. Integer (W / 30.0) loop
               Line (Cr, X + Float (K) * 30.0, Y + 12.0, X + Float (K) * 30.0 - 6.0,
                     Y + 30.0, 1.5, Rgb (0.32, 0.18, 0.07));
            end loop;
            Ellipse (Cr, X + W - 6.0, Y + 21.0, 6.0, 12.0, Rgb (0.7, 0.5, 0.3));
            Ring (Cr, X + W - 6.0, Y + 21.0, 4.0, 1.0, Rgb (0.5, 0.33, 0.15));
            Round_Rect (Cr, X + 6.0, Y + 6.0, W - 12.0, 6.0, 3.0, Snow);
         when Floe =>
            declare
               Ph   : constant Float := Wrap (Th.Phase, Cycle);
               A    : Float := 1.0;
               Wob  : Float := 0.0;
            begin
               if Ln.Cracking then
                  if Ph >= Float_Time + Crack_Time then
                     A := 0.18;   --  under water
                  elsif Ph >= Float_Time then
                     Wob := Sin (T * 40.0) * 1.5;
                     A := 1.0 - (Ph - Float_Time) / Crack_Time * 0.5;
                  end if;
               end if;
               Round_Rect (Cr, X + Wob, Y + 7.0, W, 28.0, 8.0, Rgb (0.85, 0.94, 1.0, A));
               Round_Rect (Cr, X + 5.0 + Wob, Y + 10.0, W - 10.0, 8.0, 4.0,
                           Rgb (1.0, 1.0, 1.0, 0.8 * A));
               if Ln.Cracking and then Ph >= Float_Time and then A > 0.3 then
                  Line (Cr, X + W * 0.3, Y + 9.0, X + W * 0.5, Y + 22.0, 1.5, Rgb (0.3, 0.5, 0.8));
                  Line (Cr, X + W * 0.5, Y + 22.0, X + W * 0.7, Y + 33.0, 1.5, Rgb (0.3, 0.5, 0.8));
               end if;
            end;
         when Truck =>
            --  cargo box behind the cab
            Rect (Cr, X + (if F < 0.0 then 30.0 else 0.0), Y + 6.0, W - 30.0, 24.0,
                  Rgb (0.75, 0.1, 0.12));
            Text (Cr, "TOYS", X + (W - 30.0) / 2.0 + (if F < 0.0 then 30.0 else 0.0), Y + 24.0,
                  12.0, Gold, Center);
            Round_Rect (Cr, (if F > 0.0 then X + W - 30.0 else X), Y + 12.0, 30.0, 18.0, 4.0,
                        Rgb (0.85, 0.85, 0.9));
            Rect (Cr, (if F > 0.0 then X + W - 14.0 else X + 4.0), Y + 15.0, 10.0, 7.0,
                  Rgb (0.5, 0.7, 0.9));
            Circle (Cr, X + 16.0, Y + 32.0, 6.0, Black);
            Circle (Cr, X + W - 16.0, Y + 32.0, 6.0, Black);
         when Snowmobile =>
            Round_Rect (Cr, X + 4.0, Y + 16.0, W - 8.0, 12.0, 5.0, Rgb (0.15, 0.4, 0.85));
            Line (Cr, X, Y + 32.0, X + W, Y + 32.0, 3.0, Grey);
            Line (Cr, Front, Y + 32.0, Front + F * 5.0, Y + 27.0, 3.0, Grey);
            Circle (Cr, X + W / 2.0, Y + 10.0, 6.0, Rgb (0.9, 0.5, 0.1));
            Circle (Cr, X + W / 2.0 + F * 2.0, Y + 6.0, 4.0, Rgb (0.2, 0.2, 0.2));
         when Cart =>
            Round_Rect (Cr, X, Y + 12.0, W, 18.0, 4.0, Rgb (0.25, 0.45, 0.25));
            Circle (Cr, X + W / 2.0, Y + 9.0, 8.0, Rgb (0.35, 0.75, 0.3));
            Circle (Cr, X + W / 2.0 + F * 3.0 - 2.0, Y + 7.0, 1.8, Rgb (1.0, 0.2, 0.1));
            Circle (Cr, X + W / 2.0 + F * 3.0 + 2.0, Y + 7.0, 1.8, Rgb (1.0, 0.2, 0.1));
            Circle (Cr, X + 10.0, Y + 32.0, 5.0, Black);
            Circle (Cr, X + W - 10.0, Y + 32.0, 5.0, Black);
         when Plow =>
            Round_Rect (Cr, X + (if F > 0.0 then 0.0 else 16.0), Y + 6.0, W - 16.0, 24.0, 4.0,
                        Rgb (0.95, 0.75, 0.1));
            Rect (Cr, (if F > 0.0 then X + 12.0 else X + W - 34.0), Y + 9.0, 18.0, 9.0,
                  Rgb (0.5, 0.7, 0.9));
            Triangle (Cr, Front, Y + 8.0, Front, Y + 36.0, Front - F * 14.0, Y + 36.0,
                      Rgb (0.6, 0.6, 0.65));
            Circle (Cr, X + W / 2.0 - 14.0, Y + 32.0, 6.0, Black);
            Circle (Cr, X + W / 2.0 + 14.0, Y + 32.0, 6.0, Black);
            Circle (Cr, Front - F * 4.0, Y + 30.0, 5.0, Snow);
         when Toboggan =>
            Round_Rect (Cr, X, Y + 24.0, W, 8.0, 4.0, Rgb (0.6, 0.35, 0.15));
            Line (Cr, Front, Y + 28.0, Front + F * 4.0, Y + 18.0, 3.0, Rgb (0.6, 0.35, 0.15));
            Circle (Cr, X + W * 0.35, Y + 16.0, 7.0, Rgb (0.8, 0.15, 0.5));
            Circle (Cr, X + W * 0.35, Y + 7.0, 5.0, Skin);
            Circle (Cr, X + W * 0.7, Y + 16.0, 7.0, Rgb (0.2, 0.5, 0.9));
            Circle (Cr, X + W * 0.7, Y + 7.0, 5.0, Skin);
            Rect (Cr, X + W * 0.7 - 5.0, Y + 1.0, 10.0, 3.0, Red);
      end case;
   end Draw_Thing;

   procedure Draw (Cr : Ctx) is
      Y : Float;
      Hop_F : constant Float := (if Hop_T > 0.0 then 1.0 - Hop_T / Hop_Time else 0.0);
      Draw_X, Draw_Y : Float;
   begin
      --  far bank and sky
      Theme_Sky (Cr, (case Lvl is when 2 => 2, when 3 => 1, when 4 => 3, when others => 1), T);
      if Lvl = 1 then
         V_Gradient (Cr, 0.0, 0.0, 800.0, 80.0, Rgb (0.5, 0.7, 0.95), Rgb (0.75, 0.85, 1.0));
      end if;
      for I in 0 .. 12 loop
         Tree (Cr, Float (I) * 70.0 + 15.0, Row_Y (0) - 22.0, 34.0, I mod 3 = 0, T);
      end loop;
      Rect (Cr, 0.0, Row_Y (0) - 18.0, 800.0, 18.0, Snow);

      --  river
      V_Gradient (Cr, 0.0, Row_Y (0), 800.0, 5.0 * Row_H, Rgb (0.12, 0.3, 0.6),
                  Rgb (0.08, 0.22, 0.5));
      for I in 1 .. 30 loop
         Y := Row_Y (0) + Float ((I * 53) mod 200);
         Line (Cr, Wrap (Float (I * 97) + T * 30.0, 820.0) - 10.0, Y,
               Wrap (Float (I * 97) + T * 30.0, 820.0) + 14.0, Y, 1.5,
               Rgb (0.6, 0.8, 1.0, 0.35));
      end loop;

      --  median snowbank
      Rect (Cr, 0.0, Row_Y (5), 800.0, Row_H, Snow);
      for I in 0 .. 9 loop
         Ellipse (Cr, Float (I) * 90.0 + 30.0, Row_Y (6) - 6.0, 30.0, 8.0,
                  Rgb (0.85, 0.9, 0.98));
      end loop;

      --  road
      Rect (Cr, 0.0, Row_Y (6), 800.0, 5.0 * Row_H, Rgb (0.3, 0.3, 0.35));
      for R in 7 .. 10 loop
         for K in 0 .. 19 loop
            Rect (Cr, Float (K) * 42.0 + 6.0, Row_Y (R) - 1.5, 22.0, 3.0,
                  Rgb (0.95, 0.95, 0.85, 0.6));
         end loop;
      end loop;
      Rect (Cr, 0.0, Row_Y (6), 800.0, 3.0, Snow);
      Rect (Cr, 0.0, Row_Y (11) - 3.0, 800.0, 3.0, Snow);

      --  sidewalk and the toy workshop
      Rect (Cr, 0.0, Row_Y (11), 800.0, Row_H, Rgb (0.75, 0.78, 0.85));
      Rect (Cr, 0.0, Row_Y (12), 800.0, Row_H, Rgb (0.5, 0.22, 0.15));
      for K in 0 .. 7 loop
         Rect (Cr, Float (K) * 100.0 + 20.0, Row_Y (12) + 8.0, 22.0, 20.0,
               Rgb (1.0, 0.85, 0.4));
      end loop;
      Round_Rect (Cr, 360.0, Row_Y (12) + 2.0, 80.0, 38.0, 6.0, Rgb (0.35, 0.15, 0.08));
      Text (Cr, "TOY WORKSHOP", 400.0, Row_Y (12) + 26.0, 11.0, Gold, Center);

      --  things in the lanes
      for I in 1 .. N_Things loop
         Draw_Thing (Cr, Things (I));
      end loop;

      --  a candy cane to grab
      if Cane_Row >= 0 then
         Glow (Cr, Cane_X, Row_Y (Cane_Row) - 20.0, 20.0, Rgb (1.0, 0.5, 0.5, 0.5));
         Candy_Cane (Cr, Cane_X, Row_Y (Cane_Row) - 20.0, 24.0, Sin (T * 4.0) * 0.3);
      end if;

      --  Santa's sleigh gliding along the far bank (mirrored when going left)
      Push (Cr, Sleigh_X, 0.0, 0.0, Sleigh_Dir, 1.0);
      Sleigh_Side (Cr, 0.0, Row_Y (0) - 14.0, 0.5, T);
      Pop (Cr);
      Glow (Cr, Seat_X, Row_Y (0) - 18.0, 34.0, Rgb (1.0, 0.85, 0.3, 0.25));

      --  the elf
      if Stat /= Died and then (Invuln <= 0.0 or else Sin (T * 30.0) > 0.0) then
         Draw_X := EX;
         Draw_Y := Row_Y (Row) - 4.0;
         if Hop_T > 0.0 then
            Draw_X := Hop_From_X + (EX - Hop_From_X) * Hop_F;
            Draw_Y := Hop_From_Y - 4.0 + (Row_Y (Row) - Hop_From_Y) * Hop_F;
         end if;
         Elf (Cr, Draw_X, Draw_Y, 0.85, Facing, Hop_F, True);
      end if;

      Effects.Draw (Cr);
      --  themes: 3 night, 4 blizzard
      if Lvl = 3 then
         Rect (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.02, 0.03, 0.15, 0.45));
         Glow (Cr, EX, Row_Y (Row) - 20.0, 110.0, Rgb (1.0, 0.9, 0.6, 0.25));
      end if;
      Effects.Snow_Draw (Cr, (if Lvl = 4 then 1.0 else 0.4));
      if Lvl = 4 then
         Push (Cr, Wrap (T * 140.0, 800.0) - 800.0, 0.0);
         Effects.Snow_Draw (Cr, 0.8);
         Pop (Cr);
         Push (Cr, Wrap (T * 140.0, 800.0), 0.0);
         Effects.Snow_Draw (Cr, 0.8);
         Pop (Cr);
      end if;

      --  trip timer bar
      Rect (Cr, 600.0, 582.0, 180.0, 10.0, Rgb (0.0, 0.0, 0.0, 0.5));
      Rect (Cr, 600.0, 582.0, 180.0 * Clamp (Trip_T / (Trip_Time * Time_Factor), 0.0, 1.0),
            10.0, (if Trip_T < 8.0 then Red else Green));
   end Draw;

end Stage_Crossing;
