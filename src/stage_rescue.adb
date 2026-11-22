--  Toy Rescue - a fixed-screen formation shooter. Frostbite has frozen the
--  workshop toys; they hover in a swaying formation and break off to swoop
--  at Santa's toy-cannon sled. A snowball hit thaws a toy back into a
--  present that floats down to be caught.
with Ada.Numerics;                      use Ada.Numerics;
with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;
with Gfx;     use Gfx;
with Input;   use Input;
with Effects;
with Session; use Session;
with Util;    use Util;
with Sound;

package body Stage_Rescue is

   Sled_Y    : constant Float := 560.0;
   Max_Cols  : constant := 9;
   Max_Rows  : constant := 5;
   Col_Gap   : constant Float := 62.0;
   Row_Gap   : constant Float := 44.0;
   Form_Top  : constant Float := 90.0;

   type Toy_Kind is (Crystal, Plane, Horse, Soldier, Teddy);
   type Toy_State is (Entering, In_Form, Diving, Returning, Gone);

   type Toy is record
      Kind   : Toy_Kind := Teddy;
      State  : Toy_State := Gone;
      Col    : Natural := 0;
      Row    : Natural := 0;
      X, Y   : Float := 0.0;
      T      : Float := 0.0;     --  time in the current state
      HP     : Natural := 1;
      X0, Y0 : Float := 0.0;     --  start of a dive
      Side   : Float := 1.0;
      Aim    : Float := 0.0;     --  x the dive heads for
      Shots  : Natural := 0;
      Flash  : Float := 0.0;
   end record;
   Toys   : array (1 .. Max_Cols * Max_Rows) of Toy;
   N_Toys : Natural := 0;

   type Bullet is record
      Active : Boolean := False;
      X, Y   : Float := 0.0;
   end record;
   Shots   : array (1 .. 3) of Bullet;
   Icicles : array (1 .. 24) of Bullet;

   type Gift is record
      Active : Boolean := False;
      X, Y, T : Float := 0.0;
      Col    : Natural := 0;
   end record;
   Gifts : array (1 .. 24) of Gift;

   Box_Colors : constant array (0 .. 3) of Color :=
     (Red, Green, Rgb (0.2, 0.4, 0.9), Rgb (0.7, 0.2, 0.8));

   Waves_Per : constant array (1 .. 4) of Positive := (2, 3, 3, 3);
   Dive_Gap  : constant array (1 .. 4) of Float := (1.9, 1.5, 1.25, 1.0);

   Lvl        : Positive := 1;
   Wave       : Natural := 0;
   Waves      : Positive := 2;
   Banner_T   : Float := 0.0;
   Done_T     : Float := 0.0;      --  short pause after the last toy
   SX         : Float := 400.0;
   Fire_T     : Float := 0.0;
   Invuln     : Float := 0.0;
   Dive_T     : Float := 2.0;
   Drop_T     : Float := 3.0;
   Sway       : Float := 0.0;
   Freed      : Natural := 0;
   Caught     : Natural := 0;
   T          : Float := 0.0;
   Stat       : Stage_Status := Running;

   function Slot_X (Tt : Toy) return Float is
     (400.0 + (Float (Tt.Col) - Float (Max_Cols - 1) / 2.0) * Col_Gap + Sway);
   function Slot_Y (Tt : Toy) return Float is
     (Form_Top + Float (Tt.Row) * Row_Gap + Sin (T * 2.0 + Float (Tt.Col)) * 3.0);

   ---------------------------------------------------------------------

   procedure Start_Wave is
      Rows : constant Positive := (if Lvl = 1 and then Wave = 1 then 3 else 4)
        + (if Lvl >= 3 and then Wave >= 2 then 1 else 0);
      Cols : constant Positive := (if Lvl = 4 then 9 else 8);
      Kind : Toy_Kind;
      First_Col : constant Natural := (Max_Cols - Cols) / 2;
   begin
      N_Toys := 0;
      for R in 0 .. Rows - 1 loop
         --  the top row is ice-crystal escorts from level 2, else toys
         Kind := (if R = 0 and then (Lvl >= 2 or else Wave >= 2) then Crystal
                  else Toy_Kind'Val (1 + (R + Wave) mod 4));
         for C in 0 .. Cols - 1 loop
            if Kind /= Crystal or else C mod 2 = 1 then
               N_Toys := N_Toys + 1;
               Toys (N_Toys) :=
                 (Kind => Kind, State => Entering, Col => First_Col + C, Row => R,
                  X => (if C mod 2 = 0 then -40.0 else 840.0),
                  Y => 300.0 + Float (R) * 30.0,
                  T => -Float (R * Cols + C) * 0.06, HP => (if Kind = Crystal then 2 else 1),
                  X0 => 0.0, Y0 => 0.0, Side => 1.0, Aim => 0.0, Shots => 0, Flash => 0.0);
            end if;
         end loop;
      end loop;
      Banner_T := 2.0;
      Dive_T := 3.5;
      Sound.Play (Sound.Power);
   end Start_Wave;

   procedure Start (Level : Positive) is
   begin
      Lvl := Positive'Min (Level, 4);
      Waves := Waves_Per (Lvl);
      Wave := 1;
      SX := 400.0;
      Invuln := 0.0;
      Freed := 0;
      Caught := 0;
      Done_T := 0.0;
      T := 0.0;
      for B of Shots loop
         B.Active := False;
      end loop;
      for B of Icicles loop
         B.Active := False;
      end loop;
      for G of Gifts loop
         G.Active := False;
      end loop;
      Start_Wave;
      Stat := Running;
   end Start;

   procedure Respawn is
   begin
      SX := 400.0;
      Invuln := 2.0;
      for B of Icicles loop
         B.Active := False;
      end loop;
      for Tt of Toys (1 .. N_Toys) loop
         if Tt.State = Diving then
            Tt.State := Returning;
            Tt.Y := -30.0;
         end if;
      end loop;
      Dive_T := 2.5;
      Stat := Running;
   end Respawn;

   function Status return Stage_Status is (Stat);

   function Progress return String is
     ("Wave " & Img (Wave) & "/" & Img (Waves) & "   Presents caught " & Img (Caught));

   function Goal_Text return String is
     ("Thaw " & Img (Waves) & " waves of frozen toys - and catch the presents they become!");

   function Perfect return Boolean is (Freed > 0 and then Caught * 4 >= Freed * 3);
   function Perfect_Text return String is ("Catch 3 out of 4 freed presents");

   procedure Die is
   begin
      if Stat = Running and then Invuln <= 0.0 then
         Stat := Died;
         Effects.Burst (SX, Sled_Y - 10.0, Red, 30, 220.0);
         Effects.Burst (SX, Sled_Y - 10.0, Gold, 20, 180.0);
      end if;
   end Die;

   procedure Drop_Icicle (X, Y : Float) is
   begin
      for B of Icicles loop
         if not B.Active then
            B := (True, X, Y);
            return;
         end if;
      end loop;
   end Drop_Icicle;

   procedure Free (Tt : in out Toy) is
      Pts : constant Natural :=
        (case Tt.Kind is
            when Crystal => 150, when Plane => 100, when Horse => 80,
            when Soldier => 60, when Teddy => 50)
        * (if Tt.State = Diving then 2 else 1);
   begin
      Tt.State := Gone;
      Freed := Freed + 1;
      Add_Score (Pts);
      Sound.Play (Sound.Free_Toy);
      Effects.Burst (Tt.X, Tt.Y, Ice, 18, 160.0, 60.0);
      Effects.Popup (Tt.X, Tt.Y - 18.0, "+" & Img (Pts));
      for G of Gifts loop
         if not G.Active then
            G := (True, Tt.X, Tt.Y, 0.0, Freed mod 4);
            exit;
         end if;
      end loop;
   end Free;

   procedure Start_Dive (I : Positive) is
      Tt : Toy renames Toys (I);
   begin
      Tt.State := Diving;
      Tt.T := 0.0;
      Tt.X0 := Tt.X;
      Tt.Y0 := Tt.Y;
      Tt.Side := (if Tt.X < 400.0 then -1.0 else 1.0);
      Tt.Aim := Clamp (SX + Rnd (-60.0, 60.0), 40.0, 760.0);
      Tt.Shots := 0;
      Sound.Play (Sound.Swoop);
   end Start_Dive;

   procedure Pick_Divers is
      Cand  : array (1 .. Toys'Length) of Natural;
      N     : Natural := 0;
      I     : Natural;
      Divers : Natural := 0;
   begin
      for K in 1 .. N_Toys loop
         if Toys (K).State = Diving then
            Divers := Divers + 1;
         elsif Toys (K).State = In_Form then
            N := N + 1;
            Cand (N) := K;
         end if;
      end loop;
      if N = 0 or else Divers >= 2 + Lvl / 2 then
         return;
      end if;
      I := Cand (Rnd_Int (1, N));
      Start_Dive (I);
      --  ice crystals bring a wingman along
      if Toys (I).Kind = Crystal then
         for K in 1 .. N loop
            if Cand (K) /= I and then Toys (Cand (K)).Row = Toys (I).Row + 1
              and then abs (Toys (Cand (K)).Col - Toys (I).Col) <= 1
            then
               Start_Dive (Cand (K));
               Toys (Cand (K)).Side := Toys (I).Side;
               Toys (Cand (K)).Aim := Toys (I).Aim + 40.0;
               exit;
            end if;
         end loop;
      end if;
   end Pick_Divers;

   procedure Update (Dt : Float) is
      Move  : Float := 0.0;
      Speed : constant Float := (150.0 + 25.0 * Float (Lvl)) * Speed_Factor;
      Alive : Natural := 0;
   begin
      T := T + Dt;
      Sway := 70.0 * Sin (T * 0.6);
      if Banner_T > 0.0 then
         Banner_T := Banner_T - Dt;
      end if;

      --  falling presents keep falling even while dying
      for G of Gifts loop
         if G.Active then
            G.T := G.T + Dt;
            G.Y := G.Y + 85.0 * Dt;
            G.X := G.X + Sin (G.T * 3.0) * 30.0 * Dt;
            if G.Y > 620.0 then
               G.Active := False;
            elsif Stat = Running and then abs (G.X - SX) < 36.0
              and then G.Y > Sled_Y - 34.0 and then G.Y < Sled_Y + 10.0
            then
               G.Active := False;
               Caught := Caught + 1;
               Add_Score (200);
               Sound.Play (Sound.Pickup);
               Effects.Burst (G.X, G.Y, Box_Colors (G.Col), 14);
               Effects.Popup (G.X, G.Y - 20.0, "+200");
            end if;
         end if;
      end loop;

      if Stat /= Running then
         return;
      end if;
      if Invuln > 0.0 then
         Invuln := Invuln - Dt;
      end if;

      --  the sled
      if Held (K_Left) then
         Move := Move - 1.0;
      end if;
      if Held (K_Right) then
         Move := Move + 1.0;
      end if;
      SX := Clamp (SX + Move * 330.0 * Dt, 34.0, 766.0);
      Fire_T := Fire_T - Dt;
      if Held (K_Action) and then Fire_T <= 0.0 then
         for B of Shots loop
            if not B.Active then
               B := (True, SX, Sled_Y - 44.0);
               Fire_T := 0.28;
               Sound.Play (Sound.Shoot);
               exit;
            end if;
         end loop;
      end if;

      --  snowballs
      for B of Shots loop
         if B.Active then
            B.Y := B.Y - 540.0 * Dt;
            if B.Y < 40.0 then
               B.Active := False;
            else
               for Tt of Toys (1 .. N_Toys) loop
                  if Tt.State /= Gone and then Tt.State /= Entering
                    and then abs (Tt.X - B.X) < 18.0 and then abs (Tt.Y - B.Y) < 18.0
                  then
                     B.Active := False;
                     Tt.HP := Tt.HP - 1;
                     Tt.Flash := 0.1;
                     if Tt.HP = 0 then
                        Free (Tt);
                     else
                        Sound.Play (Sound.Ice_Crack);
                        Effects.Burst (Tt.X, Tt.Y, White, 6, 100.0, 0.0);
                     end if;
                     exit;
                  end if;
               end loop;
            end if;
         end if;
      end loop;

      --  the toys
      for Tt of Toys (1 .. N_Toys) loop
         if Tt.State /= Gone then
            Alive := Alive + 1;
            Tt.T := Tt.T + Dt;
            if Tt.Flash > 0.0 then
               Tt.Flash := Tt.Flash - Dt;
            end if;
         end if;
         case Tt.State is
            when Entering =>
               if Tt.T > 0.0 then
                  --  swirl in along a curve to the formation slot
                  declare
                     F  : constant Float := Float'Min (1.0, Tt.T / 1.6);
                     Ex : constant Float := Tt.X + (Slot_X (Tt) - Tt.X) * F * F;
                     Ey : constant Float := Tt.Y + (Slot_Y (Tt) - Tt.Y) * F
                       - Sin (F * Pi) * 80.0;
                  begin
                     if F >= 1.0 then
                        Tt.State := In_Form;
                        Tt.X := Slot_X (Tt);
                        Tt.Y := Slot_Y (Tt);
                     else
                        Tt.X := Tt.X + (Ex - Tt.X) * Float'Min (1.0, Dt * 6.0);
                        Tt.Y := Tt.Y + (Ey - Tt.Y) * Float'Min (1.0, Dt * 6.0);
                     end if;
                  end;
               end if;
            when In_Form =>
               Tt.X := Slot_X (Tt);
               Tt.Y := Slot_Y (Tt);
            when Diving =>
               --  swoop out to one side, then curve down toward the sled
               declare
                  Dur : constant Float := 2.4 / Speed_Factor * (1.0 - 0.06 * Float (Lvl));
                  F   : constant Float := Tt.T / Dur;
               begin
                  Tt.X := Tt.X0 + Tt.Side * 110.0 * Sin (F * Pi * 1.5)
                    + (Tt.Aim - Tt.X0) * Float'Min (1.0, F * 1.2);
                  Tt.Y := Tt.Y0 - 40.0 * Sin (Float'Min (F, 0.3) * Pi / 0.3)
                    + (Sled_Y + 80.0 - Tt.Y0) * F * F;
                  if Tt.Shots < (if Lvl >= 3 then 2 else 1) and then Tt.Y > 200.0
                    and then Tt.Y < 420.0 and then Rnd < Dt * 2.0
                  then
                     Tt.Shots := Tt.Shots + 1;
                     Drop_Icicle (Tt.X, Tt.Y + 14.0);
                  end if;
                  if Tt.Y > 640.0 then
                     Tt.State := Returning;
                     Tt.Y := -30.0;
                     Tt.X := Slot_X (Tt);
                  end if;
               end;
            when Returning =>
               Tt.X := Tt.X + (Slot_X (Tt) - Tt.X) * Float'Min (1.0, Dt * 3.0);
               Tt.Y := Tt.Y + 160.0 * Dt;
               if Tt.Y >= Slot_Y (Tt) then
                  Tt.State := In_Form;
               end if;
            when Gone =>
               null;
         end case;
         --  bumping into the sled
         if Tt.State = Diving and then Invuln <= 0.0
           and then abs (Tt.X - SX) < 30.0 and then abs (Tt.Y - (Sled_Y - 14.0)) < 26.0
         then
            Free (Tt);
            Die;
         end if;
      end loop;

      --  attacks
      if Banner_T <= 0.0 then
         Dive_T := Dive_T - Dt;
         if Dive_T <= 0.0 then
            Pick_Divers;
            Dive_T := Dive_Gap (Lvl) / Speed_Factor * Rnd (0.7, 1.3);
         end if;
         if Lvl >= 3 then
            Drop_T := Drop_T - Dt;
            if Drop_T <= 0.0 then
               Drop_T := Rnd (2.0, 3.5) / Speed_Factor;
               for Tt of Toys (1 .. N_Toys) loop
                  if Tt.State = In_Form and then abs (Tt.X - SX) < 80.0 then
                     Drop_Icicle (Tt.X, Tt.Y + 14.0);
                     exit;
                  end if;
               end loop;
            end if;
         end if;
      end if;

      --  icicles
      for B of Icicles loop
         if B.Active then
            B.Y := B.Y + Speed * Dt;
            if B.Y > 620.0 then
               B.Active := False;
            elsif Invuln <= 0.0 and then abs (B.X - SX) < 20.0
              and then B.Y > Sled_Y - 30.0 and then B.Y < Sled_Y + 6.0
            then
               B.Active := False;
               Die;
            end if;
         end if;
      end loop;

      --  next wave / done
      if Stat = Running and then Alive = 0 then
         if Wave < Waves then
            Wave := Wave + 1;
            Start_Wave;
         else
            Done_T := Done_T + Dt;   --  give the last presents time to land
            if Done_T > 2.5 then
               Stat := Cleared;
            end if;
         end if;
      end if;
   end Update;

   ---------------------------------------------------------------------
   --  Drawing
   ---------------------------------------------------------------------

   procedure Draw_Toy (Cr : Ctx; Tt : Toy) is
      X : constant Float := Tt.X;
      Y : constant Float := Tt.Y;
      Flap : constant Float := Sin (T * 8.0 + Float (Tt.Col)) * 2.0;
   begin
      case Tt.Kind is
         when Crystal =>
            Star (Cr, X, Y, 17.0, 8.0, 6, T * 1.5,
                  (if Tt.HP = 1 then Rgb (0.7, 0.85, 1.0) else Rgb (0.55, 0.8, 1.0)));
            Circle (Cr, X, Y, 7.0, Rgb (0.15, 0.25, 0.6));
            Circle (Cr, X, Y, 3.0, Rgb (1.0, 0.3, 0.3));
            if Tt.HP = 1 then
               Line (Cr, X - 10.0, Y - 6.0, X + 4.0, Y + 8.0, 1.5, White);
            end if;
         when Plane =>
            Ellipse (Cr, X, Y, 15.0, 6.0, Rgb (0.85, 0.2, 0.2));
            Rect (Cr, X - 4.0, Y - 14.0, 8.0, 28.0, Rgb (0.95, 0.8, 0.2));
            Rect (Cr, X + 9.0, Y - 6.0, 4.0, 12.0, Rgb (0.95, 0.8, 0.2));
            Ellipse (Cr, X - 16.0, Y, 2.0, 7.0 + Flap, Rgb (0.8, 0.8, 0.8, 0.8));
         when Horse =>
            Line (Cr, X - 16.0, Y + 12.0, X + 16.0, Y + 12.0, 3.0, Rgb (0.5, 0.3, 0.12));
            Ellipse (Cr, X, Y + 2.0, 12.0, 7.0, Rgb (0.7, 0.45, 0.2));
            Line (Cr, X - 8.0, Y + 6.0, X - 10.0, Y + 12.0, 2.5, Rgb (0.7, 0.45, 0.2));
            Line (Cr, X + 8.0, Y + 6.0, X + 10.0, Y + 12.0, 2.5, Rgb (0.7, 0.45, 0.2));
            Ellipse (Cr, X + 12.0, Y - 8.0, 5.0, 8.0, Rgb (0.7, 0.45, 0.2));
            Line (Cr, X + 9.0, Y - 14.0, X + 7.0, Y - 2.0, 2.0, Red);
            Circle (Cr, X + 14.0, Y - 10.0, 1.5, Black);
         when Soldier =>
            Rect (Cr, X - 7.0, Y - 4.0, 14.0, 14.0, Red);
            Rect (Cr, X - 7.0, Y + 1.0, 14.0, 2.0, White);
            Rect (Cr, X - 6.0, Y + 10.0, 5.0, 6.0, Rgb (0.1, 0.1, 0.4));
            Rect (Cr, X + 1.0, Y + 10.0, 5.0, 6.0, Rgb (0.1, 0.1, 0.4));
            Circle (Cr, X, Y - 9.0, 5.0, Skin);
            Round_Rect (Cr, X - 6.0, Y - 22.0, 12.0, 11.0, 4.0, Black);
            Circle (Cr, X, Y - 18.0, 1.5, Gold);
            Circle (Cr, X - 2.0, Y - 8.0, 1.6, Rgb (1.0, 0.5, 0.5));
         when Teddy =>
            Circle (Cr, X - 8.0, Y - 12.0, 4.5, Rgb (0.6, 0.38, 0.18));
            Circle (Cr, X + 8.0, Y - 12.0, 4.5, Rgb (0.6, 0.38, 0.18));
            Circle (Cr, X, Y + 6.0, 10.0, Rgb (0.6, 0.38, 0.18));
            Circle (Cr, X, Y - 6.0, 9.0, Rgb (0.6, 0.38, 0.18));
            Ellipse (Cr, X, Y - 3.0, 4.0, 3.0, Rgb (0.85, 0.7, 0.5));
            Circle (Cr, X, Y - 4.0, 1.5, Black);
            Circle (Cr, X - 3.5, Y - 8.0, 1.3, Black);
            Circle (Cr, X + 3.5, Y - 8.0, 1.3, Black);
            Rect (Cr, X - 5.0, Y + 1.0, 10.0, 2.5, Red);
      end case;
      --  the frost that holds them
      if Tt.Kind /= Crystal then
         Round_Rect (Cr, X - 18.0, Y - 22.0, 36.0, 38.0, 10.0,
                     Rgb (0.6, 0.85, 1.0, (if Tt.Flash > 0.0 then 0.8 else 0.3)));
         Line (Cr, X - 13.0, Y - 17.0, X - 6.0, Y - 17.0, 2.0, Rgb (1.0, 1.0, 1.0, 0.6));
      end if;
   end Draw_Toy;

   procedure Draw (Cr : Ctx) is
   begin
      Theme_Sky (Cr, (case Lvl is when 3 => 4, when 4 => 3, when others => 1), T);
      --  the toy workshop rooftops at the bottom
      Rect (Cr, 0.0, 575.0, 800.0, 25.0, Snow);
      for I in 0 .. 7 loop
         Triangle (Cr, Float (I) * 110.0 - 10.0, 578.0, Float (I) * 110.0 + 100.0, 578.0,
                   Float (I) * 110.0 + 45.0, 548.0, Rgb (0.45, 0.15, 0.12, 0.6));
      end loop;

      for G of Gifts loop
         if G.Active then
            Glow (Cr, G.X, G.Y, 18.0, Rgb (1.0, 0.9, 0.5, 0.4));
            Present (Cr, G.X, G.Y, 18.0, Box_Colors (G.Col), Gold);
         end if;
      end loop;
      for Tt of Toys (1 .. N_Toys) loop
         if Tt.State /= Gone then
            Draw_Toy (Cr, Tt);
         end if;
      end loop;
      for B of Shots loop
         if B.Active then
            Circle (Cr, B.X, B.Y, 5.0, Snow);
         end if;
      end loop;
      for B of Icicles loop
         if B.Active then
            Triangle (Cr, B.X - 4.0, B.Y - 14.0, B.X + 4.0, B.Y - 14.0, B.X, B.Y,
                      Rgb (0.75, 0.92, 1.0));
         end if;
      end loop;

      --  Santa's toy-cannon sled
      if Stat /= Died and then (Invuln <= 0.0 or else Sin (T * 30.0) > 0.0) then
         Round_Rect (Cr, SX - 6.0, Sled_Y - 46.0, 12.0, 30.0, 4.0, White);
         for K in 0 .. 3 loop
            Line (Cr, SX - 6.0, Sled_Y - 42.0 + Float (K) * 7.0, SX + 6.0,
                  Sled_Y - 46.0 + Float (K) * 7.0, 2.5, Red);
         end loop;
         Round_Rect (Cr, SX - 32.0, Sled_Y - 20.0, 64.0, 18.0, 7.0, Red);
         Line (Cr, SX - 30.0, Sled_Y + 4.0, SX + 34.0, Sled_Y + 4.0, 3.0, Gold);
         Line (Cr, SX + 34.0, Sled_Y + 4.0, SX + 38.0, Sled_Y - 4.0, 3.0, Gold);
         Santa_Face (Cr, SX - 20.0, Sled_Y - 26.0, 10.0, 0.0, -1.0, 0.2);
      end if;

      Effects.Draw (Cr);
      Effects.Snow_Draw (Cr, (if Lvl = 4 then 1.0 else 0.4));
      if Banner_T > 0.0 then
         Text_Outlined (Cr, "WAVE " & Img (Wave) & " OF " & Img (Waves), 400.0, 330.0,
                        34.0, Gold);
      end if;
   end Draw;

end Stage_Rescue;
