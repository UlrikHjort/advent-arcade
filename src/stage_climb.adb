--  Tree Climb - a single screen climbing platformer up a giant Christmas
--  tree. A villain sits at the top rolling snowballs down the sloping
--  branches; Santa jumps over them, climbs the candy-cane ladders and puts
--  the star on top of the tree. Each villain has his own trick:
--    Frostbite - plain snowballs (ice balls on the last day)
--    Grumble   - bouncing snowballs
--    Krampus   - big snowballs, often two at a time, that love ladders
with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;
with Gfx;     use Gfx;
with Input;   use Input;
with Effects;
with Session; use Session;
with Util;    use Util;
with Sound;

package body Stage_Climb is

   Gravity    : constant Float := 900.0;
   Jump_V     : constant Float := -290.0;
   Walk_Speed : constant Float := 120.0;
   Climb_Speed : constant Float := 75.0;
   Ground_Y   : constant Float := 560.0;
   Star_X     : constant Float := 400.0;
   Boss_X     : constant Float := 105.0;
   Max_Fall   : constant Float := 125.0;   --  falling further than this hurts

   Intervals  : constant array (1 .. 4) of Float := (2.8, 2.4, 2.1, 1.8);
   Ladder_P   : constant array (1 .. 4) of Float := (0.2, 0.3, 0.35, 0.4);

   --  branches 0 (ground) .. Top (Frostbite's branch)
   Max_Branch : constant := 6;
   subtype Branch_Idx is Natural range 0 .. Max_Branch;

   Lvl  : Positive := 1;

   type Villain is (Frostbite_V, Grumble_V, Krampus_V);
   Vil  : Villain := Frostbite_V;
   Top  : Branch_Idx := 5;
   Gap  : Float := 90.0;

   type Ladder is record
      X : Float := 0.0;
      G : Branch_Idx := 0;   --  connects branch G (bottom) to G + 1 (top)
   end record;
   Ladders   : array (1 .. 16) of Ladder;
   N_Ladders : Natural := 0;

   type Orn is record
      X, Y  : Float := 0.0;
      Taken : Boolean := False;
      Col   : Natural := 0;
   end record;
   Ornaments : array (1 .. 12) of Orn;
   N_Orn     : Natural := 0;
   Got_Orn   : Natural := 0;

   type Pickup is record
      X, Y  : Float := 0.0;
      Taken : Boolean := True;
   end record;
   Hammers : array (1 .. 2) of Pickup;

   type Ball_State is (Roll, Down_Ladder, Fall);
   type Ball is record
      Active   : Boolean := False;
      State    : Ball_State := Roll;
      B        : Branch_Idx := 0;
      X, Y, Vy : Float := 0.0;
      Dir      : Float := 1.0;
      Dist     : Float := 0.0;
      Lad_Y    : Float := 0.0;     --  bottom of the ladder being descended
      Scored   : Boolean := False; --  already jumped over
      Fast     : Boolean := False;
   end record;
   Balls : array (1 .. 24) of Ball;

   type Icicle_State is (Hanging, Falling);
   type Icicle is record
      Active : Boolean := False;
      State  : Icicle_State := Hanging;
      From   : Branch_Idx := 0;
      X, Y, Vy, T : Float := 0.0;
   end record;
   Icicles : array (1 .. 6) of Icicle;

   type Player_State is (On_Branch, In_Air, Climbing);
   P_State  : Player_State := On_Branch;
   PB       : Branch_Idx := 0;       --  branch stood on
   PX, PY   : Float := 0.0;          --  feet position
   Vx, Vy   : Float := 0.0;
   Fall_From : Float := 0.0;
   Lad      : Natural := 0;          --  ladder being climbed
   Facing   : Integer := 1;
   Walk     : Float := 0.0;
   Hammer_T : Float := 0.0;
   Invuln   : Float := 0.0;

   Spawn_T, Icicle_T, Throw_Anim : Float := 0.0;
   Bonus    : Natural := 0;
   Bonus_T  : Float := 0.0;
   T        : Float := 0.0;
   Stat     : Stage_Status := Running;

   Orn_Colors : constant array (0 .. 3) of Color :=
     (Red, Gold, Rgb (0.3, 0.55, 1.0), Rgb (0.75, 0.3, 0.9));

   ---------------------------------------------------------------------
   --  Geometry
   ---------------------------------------------------------------------

   function Base (I : Branch_Idx) return Float is (Ground_Y - Float (I) * Gap);

   --  Which way snowballs roll on a branch (+1 right, -1 left). The branch
   --  under Frostbite rolls right, and they alternate going down.
   function Dir (I : Branch_Idx) return Float is
     (if I = 0 then -1.0 elsif (Top - 1 - I) mod 2 = 0 then 1.0 else -1.0);

   function X1 (I : Branch_Idx) return Float is
     (if I = 0 then 0.0 elsif I = Top then 40.0 elsif Dir (I) > 0.0 then 20.0 else 100.0);
   function X2 (I : Branch_Idx) return Float is
     (if I = 0 then 800.0 elsif I = Top then 460.0 elsif Dir (I) > 0.0 then 700.0 else 780.0);

   function On (I : Branch_Idx; X : Float) return Boolean is
     (X >= X1 (I) and then X <= X2 (I));

   --  Surface height of a branch at X: sloping down in its rolling direction.
   function Y_At (I : Branch_Idx; X : Float) return Float is
      Tt : constant Float := Clamp ((X - X1 (I)) / (X2 (I) - X1 (I)), 0.0, 1.0);
   begin
      if I = 0 or else I = Top then
         return Base (I);
      elsif Dir (I) > 0.0 then
         return Base (I) - 8.0 + 16.0 * Tt;
      else
         return Base (I) + 8.0 - 16.0 * Tt;
      end if;
   end Y_At;

   function Bottom_Y (L : Ladder) return Float is (Y_At (L.G, L.X));
   function Top_Y (L : Ladder) return Float is (Y_At (L.G + 1, L.X));

   --  The highest branch below Y0 (feet going down to Y1) that X lands on.
   function Landing (X, Y0, Y1 : Float; Found : out Branch_Idx) return Boolean is
   begin
      for J in reverse 0 .. Top loop
         if On (J, X) and then Y0 <= Y_At (J, X) + 2.0 and then Y1 >= Y_At (J, X) then
            Found := J;
            return True;
         end if;
      end loop;
      Found := 0;
      return False;
   end Landing;

   ---------------------------------------------------------------------
   --  Level layout
   ---------------------------------------------------------------------

   procedure Build (Level : Positive) is
      G    : Seeded;
      X    : Float;
      Ok   : Boolean;
      Tries : Natural;
   begin
      Seed (G, Level * 4241 + 7);
      Top := (if Level = 1 then 5 else 6);
      Gap := (Ground_Y - 110.0) / Float (Top);
      N_Ladders := 0;

      --  two ladders per gap, not lined up with the ladders below
      for Gp in 0 .. Top - 2 loop
         for K in 1 .. 2 loop
            Tries := 0;
            loop
               Tries := Tries + 1;
               X := Next (G, 140.0, 660.0);
               Ok := True;
               for I in 1 .. N_Ladders loop
                  if (Ladders (I).G = Gp and then abs (Ladders (I).X - X) < 160.0)
                    or else (Ladders (I).G + 1 = Gp and then abs (Ladders (I).X - X) < 70.0)
                  then
                     Ok := False;
                  end if;
               end loop;
               exit when Ok or else Tries > 60;
            end loop;
            N_Ladders := N_Ladders + 1;
            Ladders (N_Ladders) := (X, Gp);
         end loop;
      end loop;
      --  the last ladder up to Frostbite's branch, next to the star
      N_Ladders := N_Ladders + 1;
      Ladders (N_Ladders) := (Star_X + 22.0, Top - 1);

      --  one ornament per branch (plus one on the ground), away from ladders
      N_Orn := 0;
      for B in 0 .. Top - 1 loop
         Tries := 0;
         loop
            Tries := Tries + 1;
            X := Next (G, X1 (B) + 60.0, X2 (B) - 60.0);
            Ok := True;
            for I in 1 .. N_Ladders loop
               if (Ladders (I).G = B or else Ladders (I).G + 1 = B)
                 and then abs (Ladders (I).X - X) < 35.0
               then
                  Ok := False;
               end if;
            end loop;
            exit when Ok or else Tries > 60;
         end loop;
         if B /= 0 or else X > 200.0 then
            N_Orn := N_Orn + 1;
            Ornaments (N_Orn) := (X, Y_At (B, X) - 30.0, False, N_Orn mod 4);
         end if;
      end loop;

      --  two candy-cane hammers
      X := Next (G, X1 (1) + 80.0, X2 (1) - 80.0);
      Hammers (1) := (X, Y_At (1, X) - 34.0, False);
      X := Next (G, X1 (Top - 2) + 80.0, X2 (Top - 2) - 80.0);
      Hammers (2) := (X, Y_At (Top - 2, X) - 34.0, False);
   end Build;

   ---------------------------------------------------------------------

   procedure Reset_Player is
   begin
      P_State := On_Branch;
      PB := 0;
      PX := 140.0;
      PY := Ground_Y;
      Vx := 0.0;
      Vy := 0.0;
      Facing := 1;
      Hammer_T := 0.0;
      Invuln := 1.5;
      for B of Balls loop
         B.Active := False;
      end loop;
      for I of Icicles loop
         I.Active := False;
      end loop;
      Spawn_T := 1.5;
      Icicle_T := 3.0;
   end Reset_Player;

   procedure Start (Level : Positive) is
   begin
      Lvl := Positive'Min (Level, 4);
      Vil := (case Lvl is when 2 => Grumble_V, when 3 => Krampus_V,
                          when others => Frostbite_V);
      Build (Lvl);
      Got_Orn := 0;
      Bonus := 2000 + 1000 * Lvl;
      Bonus_T := 0.0;
      T := 0.0;
      Reset_Player;
      Invuln := 0.0;
      Stat := Running;
   end Start;

   procedure Respawn is
   begin
      Reset_Player;
      Stat := Running;
   end Respawn;

   function Status return Stage_Status is (Stat);

   function Progress return String is
     ("Ornaments " & Img (Got_Orn) & "/" & Img (N_Orn) & "   Bonus " & Img (Bonus));

   function Goal_Text return String is
     (case Vil is
         when Frostbite_V => "Frostbite rolls snowballs down - jump them and reach the star!",
         when Grumble_V   => "Grumble the holly troll throws BOUNCING snowballs - time your jumps!",
         when Krampus_V   => "Krampus rolls big snowballs, two at a time - and they love ladders!");

   function Perfect return Boolean is (Got_Orn = N_Orn);
   function Perfect_Text return String is
     ("Collect all " & Img (N_Orn) & " ornaments");

   procedure Die is
   begin
      if Stat = Running then
         Stat := Died;
         Effects.Burst (PX, PY - 20.0, Red, 30);
         Effects.Burst (PX, PY - 20.0, White, 20);
      end if;
   end Die;

   ---------------------------------------------------------------------
   --  Update
   ---------------------------------------------------------------------

   procedure Spawn_Ball is
   begin
      for B of Balls loop
         if not B.Active then
            B := (Active => True, State => Roll, B => Top - 1, X => 60.0,
                  Y => Y_At (Top - 1, 60.0), Vy => 0.0, Dir => 1.0, Dist => 0.0,
                  Lad_Y => 0.0, Scored => False,
                  Fast => Lvl = 4 and then Rnd < 0.25);
            Throw_Anim := 0.4;
            Sound.Play (Sound.Throw);
            return;
         end if;
      end loop;
   end Spawn_Ball;

   function Radius (B : Ball) return Float is
     (if B.Fast then 8.0
      else 9.0 + Float'Min (5.0, B.Dist / 300.0) + (if Vil = Krampus_V then 3.0 else 0.0));

   --  Grumble's snowballs hop along as they roll.
   function Hop (B : Ball) return Float is
     (if Vil = Grumble_V and then B.State = Roll and then B.B > 0
      then abs (Sin (B.Dist / 38.0)) * 18.0 else 0.0);

   procedure Update_Player (Dt : Float) is
      Move  : Float := 0.0;
      Land  : Branch_Idx;
      New_Y : Float;
      Armed : constant Boolean := Hammer_T > 0.0;
   begin
      if Held (K_Left) then
         Move := Move - 1.0;
      end if;
      if Held (K_Right) then
         Move := Move + 1.0;
      end if;
      if Move /= 0.0 and then P_State /= Climbing then
         Facing := (if Move > 0.0 then 1 else -1);
      end if;

      case P_State is
         when On_Branch =>
            --  start climbing?
            if not Armed then
               for I in 1 .. N_Ladders loop
                  if abs (PX - Ladders (I).X) < 10.0 then
                     if Held (K_Up) and then Ladders (I).G = PB then
                        P_State := Climbing;
                        Lad := I;
                     elsif Held (K_Down) and then Ladders (I).G + 1 = PB then
                        P_State := Climbing;
                        Lad := I;
                     end if;
                  end if;
                  exit when P_State = Climbing;
               end loop;
               if P_State = Climbing then
                  PX := Ladders (Lad).X;
                  return;
               end if;
            end if;
            if Pressed (K_Action) and then not Armed then
               P_State := In_Air;
               Vy := Jump_V;
               Vx := Move * Walk_Speed;
               Fall_From := PY;
               Sound.Play (Sound.Jump);
               return;
            end if;
            PX := Clamp (PX + Move * Walk_Speed * Dt, 8.0, 792.0);
            if Move /= 0.0 then
               Walk := Walk + Dt * 9.0;
            end if;
            if On (PB, PX) then
               PY := Y_At (PB, PX);
            else
               P_State := In_Air;   --  walked off the end of a branch
               Vy := 0.0;
               Vx := Move * 60.0;
               Fall_From := PY;
            end if;

         when In_Air =>
            Vy := Vy + Gravity * Dt;
            PX := Clamp (PX + Vx * Dt, 8.0, 792.0);
            New_Y := PY + Vy * Dt;
            if Vy > 0.0 and then Landing (PX, PY, New_Y, Land) then
               PB := Land;
               PY := Y_At (Land, PX);
               P_State := On_Branch;
               if PY - Fall_From > Max_Fall then
                  Die;
               end if;
            else
               PY := New_Y;
               if PY > 640.0 then
                  Die;
               end if;
            end if;

         when Climbing =>
            declare
               L : Ladder renames Ladders (Lad);
            begin
               if Held (K_Up) then
                  PY := PY - Climb_Speed * Dt;
                  Walk := Walk + Dt * 8.0;
               elsif Held (K_Down) then
                  PY := PY + Climb_Speed * Dt;
                  Walk := Walk + Dt * 8.0;
               end if;
               if PY <= Top_Y (L) then
                  PY := Top_Y (L);
                  PB := L.G + 1;
                  P_State := On_Branch;
               elsif PY >= Bottom_Y (L) then
                  PY := Bottom_Y (L);
                  PB := L.G;
                  P_State := On_Branch;
               end if;
            end;
      end case;
   end Update_Player;

   procedure Update_Balls (Dt : Float) is
      Speed, Old_X, New_Y, R : Float;
      Land : Branch_Idx;
   begin
      for B of Balls loop
         if B.Active then
            Speed := (95.0 + 12.0 * Float (Lvl)) * Speed_Factor
              * (if B.Fast then 1.5 else 1.0);
            case B.State is
               when Roll =>
                  Old_X := B.X;
                  B.X := B.X + B.Dir * Speed * Dt;
                  B.Dist := B.Dist + Speed * Dt;
                  if B.B = 0 then
                     if B.X < 48.0 then
                        --  melts in the fireplace
                        B.Active := False;
                        Effects.Burst (30.0, Ground_Y - 25.0, Rgb (0.85, 0.85, 0.9, 0.8),
                                       10, 70.0, -60.0);
                     elsif B.X > 830.0 then
                        B.Active := False;
                     else
                        B.Y := Ground_Y;
                     end if;
                  elsif not On (B.B, B.X) then
                     B.State := Fall;
                     B.Vy := 0.0;
                  else
                     B.Y := Y_At (B.B, B.X);
                     --  sometimes take a ladder down
                     for L of Ladders (1 .. N_Ladders) loop
                        if L.G + 1 = B.B
                          and then (Old_X - L.X) * (B.X - L.X) <= 0.0
                          and then Rnd < Ladder_P (Lvl) + (if Vil = Krampus_V then 0.25 else 0.0)
                        then
                           B.State := Down_Ladder;
                           B.X := L.X;
                           B.Lad_Y := Bottom_Y (L);
                           B.B := L.G;
                           exit;
                        end if;
                     end loop;
                  end if;
               when Down_Ladder =>
                  B.Y := B.Y + 110.0 * Dt;
                  if B.Y >= B.Lad_Y then
                     B.Y := B.Lad_Y;
                     B.State := Roll;
                     B.Dir := Dir (B.B);
                  end if;
               when Fall =>
                  B.Vy := B.Vy + Gravity * Dt;
                  New_Y := B.Y + B.Vy * Dt;
                  if Landing (B.X, B.Y, New_Y, Land) then
                     B.B := Land;
                     B.Y := Y_At (Land, B.X);
                     B.State := Roll;
                     B.Dir := Dir (Land);
                     Effects.Burst (B.X, B.Y, Snow, 4, 60.0);
                  else
                     B.Y := New_Y;
                     if B.Y > 650.0 then
                        B.Active := False;
                     end if;
                  end if;
            end case;

            --  meet Santa
            if B.Active and then Stat = Running then
               R := Radius (B);
               if abs (B.X - PX) < R + 9.0
                 and then abs ((B.Y - Hop (B) - R) - (PY - 20.0)) < R + 17.0
               then
                  if Hammer_T > 0.0 then
                     B.Active := False;
                     Add_Score (300);
                     Sound.Play (Sound.Brick);
                     Effects.Burst (B.X, B.Y - R, Snow, 25, 180.0);
                     Effects.Popup (B.X, B.Y - 40.0, "+300");
                  elsif Invuln <= 0.0 then
                     Die;
                  end if;
               elsif not B.Scored and then P_State = In_Air
                 and then abs (B.X - PX) < 14.0 and then PY < B.Y - Hop (B) - 2.0 * R
                 and then B.State = Roll
               then
                  B.Scored := True;
                  Add_Score (100);
                  Sound.Play (Sound.Bounce);
                  Effects.Popup (PX, PY - 50.0, "+100");
               end if;
            end if;
         end if;
      end loop;
   end Update_Balls;

   procedure Update_Icicles (Dt : Float) is
      Land : Branch_Idx;
      New_Y : Float;
      Br : Branch_Idx;
   begin
      if Lvl >= 3 then
         Icicle_T := Icicle_T - Dt;
         if Icicle_T <= 0.0 then
            Icicle_T := Rnd (2.5, 4.5) / Speed_Factor;
            Br := Rnd_Int (2, Top - 1);
            for I of Icicles loop
               if not I.Active then
                  I.Active := True;
                  I.State := Hanging;
                  I.From := Br;
                  I.X := Rnd (X1 (Br) + 30.0, X2 (Br) - 30.0);
                  I.Y := Y_At (Br, I.X) + 8.0;
                  I.Vy := 0.0;
                  I.T := 0.0;
                  exit;
               end if;
            end loop;
         end if;
      end if;
      for I of Icicles loop
         if I.Active then
            I.T := I.T + Dt;
            case I.State is
               when Hanging =>
                  if I.T > 0.9 then
                     I.State := Falling;
                  end if;
               when Falling =>
                  I.Vy := I.Vy + Gravity * 0.8 * Dt;
                  New_Y := I.Y + I.Vy * Dt;
                  if Landing (I.X, I.Y + 18.0, New_Y + 18.0, Land) and then Land < I.From then
                     I.Active := False;
                     Sound.Play (Sound.Ice_Crack);
                     Effects.Burst (I.X, Y_At (Land, I.X), Ice, 14, 140.0);
                  else
                     I.Y := New_Y;
                     if I.Y > 620.0 then
                        I.Active := False;
                     end if;
                  end if;
                  if I.Active and then Invuln <= 0.0 and then Stat = Running
                    and then abs (I.X - PX) < 12.0 and then I.Y + 18.0 > PY - 40.0
                    and then I.Y < PY
                  then
                     I.Active := False;
                     Die;
                  end if;
            end case;
         end if;
      end loop;
   end Update_Icicles;

   procedure Update (Dt : Float) is
   begin
      T := T + Dt;
      if Throw_Anim > 0.0 then
         Throw_Anim := Throw_Anim - Dt;
      end if;
      if Stat /= Running then
         return;
      end if;
      if Invuln > 0.0 then
         Invuln := Invuln - Dt;
      end if;
      if Hammer_T > 0.0 then
         Hammer_T := Hammer_T - Dt;
      end if;

      Bonus_T := Bonus_T + Dt;
      if Bonus_T >= 2.0 then
         Bonus_T := Bonus_T - 2.0;
         Bonus := (if Bonus >= 100 then Bonus - 100 else 0);
      end if;

      Spawn_T := Spawn_T - Dt;
      if Spawn_T <= 0.0 then
         Spawn_Ball;
         Spawn_T := Intervals (Lvl) / Speed_Factor * Rnd (0.7, 1.3);
         if Vil = Krampus_V and then Rnd < 0.35 then
            Spawn_T := 0.45;   --  a quick second snowball
         end if;
      end if;

      Update_Player (Dt);
      if Stat /= Running then
         return;
      end if;

      --  ornaments and hammers
      for O of Ornaments (1 .. N_Orn) loop
         if not O.Taken and then abs (O.X - PX) < 18.0 and then abs (O.Y - (PY - 22.0)) < 28.0 then
            O.Taken := True;
            Got_Orn := Got_Orn + 1;
            Add_Score (200);
            Sound.Play (Sound.Pickup);
            Effects.Burst (O.X, O.Y, Orn_Colors (O.Col), 16);
            Effects.Popup (O.X, O.Y - 20.0, "+200");
         end if;
      end loop;
      for H of Hammers loop
         if not H.Taken and then abs (H.X - PX) < 18.0 and then abs (H.Y - (PY - 22.0)) < 30.0 then
            H.Taken := True;
            Hammer_T := 8.0 * Time_Factor;
            Sound.Play (Sound.Power);
            Effects.Popup (H.X, H.Y - 20.0, "CANDY HAMMER!", White);
         end if;
      end loop;

      Update_Balls (Dt);
      Update_Icicles (Dt);
      if Stat /= Running then
         return;
      end if;

      --  Frostbite himself guards the top
      if PB = Top and then P_State = On_Branch and then abs (PX - Boss_X) < 30.0
        and then Invuln <= 0.0
      then
         Die;
         return;
      end if;

      --  the star!
      if PB = Top and then P_State = On_Branch and then abs (PX - Star_X) < 30.0 then
         Stat := Cleared;
         Add_Score (Bonus);
         Effects.Popup (Star_X, Base (Top) - 70.0, "BONUS +" & Img (Bonus));
         Effects.Burst (Star_X, Base (Top) - 40.0, Gold, 70, 280.0);
         Sound.Play (Sound.Deliver);
      end if;
   end Update;

   ---------------------------------------------------------------------
   --  Drawing
   ---------------------------------------------------------------------

   procedure Draw_Branch (Cr : Ctx; I : Branch_Idx) is
      Ax : constant Float := X1 (I);
      Bx : constant Float := X2 (I);
      Ay : constant Float := Y_At (I, Ax);
      By : constant Float := Y_At (I, Bx);
   begin
      Line (Cr, Ax, Ay + 6.0, Bx, By + 6.0, 12.0, Rgb (0.3, 0.18, 0.08));
      Line (Cr, Ax, Ay + 3.0, Bx, By + 3.0, 7.0, Rgb (0.08, 0.42, 0.18));
      Line (Cr, Ax, Ay, Bx, By, 3.5, Snow);
      --  needles hanging under the branch
      for K in 0 .. Integer ((Bx - Ax) / 26.0) loop
         declare
            Nx : constant Float := Ax + Float (K) * 26.0 + 8.0;
            Ny : constant Float := Y_At (I, Nx);
         begin
            Triangle (Cr, Nx - 9.0, Ny + 9.0, Nx + 9.0, Ny + 9.0, Nx, Ny + 20.0,
                      Rgb (0.05, 0.32, 0.14));
            if (K + I) mod 4 = 0 then
               Circle (Cr, Nx, Ny + 15.0, 2.5,
                       Orn_Colors ((K + Integer (Float'Floor (T * 2.0))) mod 4));
            end if;
         end;
      end loop;
   end Draw_Branch;

   procedure Draw_Ladder (Cr : Ctx; L : Ladder) is
      Y0 : constant Float := Top_Y (L);
      Y1 : constant Float := Bottom_Y (L);
      Y  : Float := Y0 + 6.0;
      K  : Natural := 0;
   begin
      Line (Cr, L.X - 9.0, Y0 - 2.0, L.X - 9.0, Y1, 3.0, White);
      Line (Cr, L.X + 9.0, Y0 - 2.0, L.X + 9.0, Y1, 3.0, White);
      while Y < Y1 loop
         Line (Cr, L.X - 9.0, Y, L.X + 9.0, Y, 3.0, (if K mod 2 = 0 then Red else Green));
         Y := Y + 11.0;
         K := K + 1;
      end loop;
   end Draw_Ladder;

   procedure Draw (Cr : Ctx) is
      Tx, Ty : Float;
   begin
      Theme_Sky (Cr, Lvl, T);
      --  the giant tree behind everything
      Triangle (Cr, 400.0, 30.0, -80.0, 600.0, 880.0, 600.0, Rgb (0.03, 0.22, 0.1));
      Triangle (Cr, 400.0, 30.0, 400.0, 600.0, 880.0, 600.0, Rgb (0.02, 0.17, 0.08));
      for I in 1 .. 60 loop
         Tx := Float ((I * 137) mod 760) + 20.0;
         Ty := Float ((I * 89) mod 500) + 70.0;
         if abs (Tx - 400.0) < (Ty - 30.0) * 0.82 then
            Circle (Cr, Tx, Ty, 2.0,
                    Alpha (Orn_Colors (I mod 4), 0.4 + 0.4 * Sin (T * 3.0 + Float (I))));
         end if;
      end loop;
      Rect (Cr, 0.0, Ground_Y, 800.0, 40.0, Snow);

      --  fireplace that melts the snowballs
      Rect (Cr, 0.0, Ground_Y - 52.0, 52.0, 52.0, Rgb (0.55, 0.2, 0.15));
      Rect (Cr, 6.0, Ground_Y - 36.0, 34.0, 36.0, Rgb (0.1, 0.05, 0.03));
      Glow (Cr, 23.0, Ground_Y - 12.0, 26.0,
            Rgb (1.0, 0.55, 0.1, 0.6 + 0.2 * Sin (T * 13.0)));
      Triangle (Cr, 12.0, Ground_Y, 34.0, Ground_Y,
                23.0, Ground_Y - 22.0 - 5.0 * Sin (T * 11.0), Orange);
      Rect (Cr, -2.0, Ground_Y - 58.0, 56.0, 8.0, Rgb (0.4, 0.14, 0.1));

      for L of Ladders (1 .. N_Ladders) loop
         Draw_Ladder (Cr, L);
      end loop;
      for I in 1 .. Top loop
         Draw_Branch (Cr, I);
      end loop;

      for O of Ornaments (1 .. N_Orn) loop
         if not O.Taken then
            Circle (Cr, O.X, O.Y + Sin (T * 3.0 + O.X) * 2.0, 8.0, Orn_Colors (O.Col));
            Rect (Cr, O.X - 3.0, O.Y - 11.0, 6.0, 4.0, Gold);
            Ellipse (Cr, O.X - 3.0, O.Y - 3.0, 2.0, 3.0, Alpha (White, 0.6));
         end if;
      end loop;
      for H of Hammers loop
         if not H.Taken then
            Glow (Cr, H.X, H.Y, 22.0, Rgb (1.0, 0.5, 0.5, 0.45));
            Candy_Cane (Cr, H.X, H.Y, 26.0, Sin (T * 3.0) * 0.4);
         end if;
      end loop;

      --  Frostbite, his snowball pile, and the star
      Circle (Cr, 160.0, Base (Top) - 9.0, 9.0, Snow);
      Circle (Cr, 178.0, Base (Top) - 9.0, 9.0, Snow);
      Circle (Cr, 169.0, Base (Top) - 24.0, 9.0, Snow);
      case Vil is
         when Frostbite_V =>
            Frostbite (Cr, Boss_X, Base (Top) - 32.0 - (if Throw_Anim > 0.0 then 6.0 else 0.0),
                       0.42, T, False);
         when Grumble_V =>
            Grumble (Cr, Boss_X, Base (Top), 0.85, T, Throw_Anim > 0.0);
         when Krampus_V =>
            Krampus (Cr, Boss_X, Base (Top), 0.8, T, Throw_Anim > 0.0);
      end case;
      Glow (Cr, Star_X, Base (Top) - 32.0, 40.0, Rgb (1.0, 0.85, 0.3, 0.5));
      Star (Cr, Star_X, Base (Top) - 32.0 + Sin (T * 3.0) * 3.0, 17.0, 7.0, 5, T * 0.7, Gold);

      for B of Balls loop
         if B.Active then
            declare
               R : constant Float := Radius (B);
               A : constant Float := B.Dist / R;
               Y : constant Float := B.Y - Hop (B);
            begin
               if Hop (B) > 2.0 then
                  Ellipse (Cr, B.X, B.Y - 1.0, R * 0.8, 2.5, Rgb (0.0, 0.0, 0.0, 0.25));
               end if;
               Circle (Cr, B.X, Y - R, R, (if B.Fast then Ice else Snow));
               Circle (Cr, B.X + R * 0.25, Y - R * 0.75, R * 0.55,
                       Rgb (0.8, 0.85, 0.95, 0.6));
               Circle (Cr, B.X + R * 0.55 * Cos (A), Y - R + R * 0.55 * Sin (A),
                       R * 0.18, Rgb (0.6, 0.65, 0.8));
            end;
         end if;
      end loop;

      for I of Icicles loop
         if I.Active then
            declare
               Wob : constant Float :=
                 (if I.State = Hanging then Sin (I.T * 40.0) * 1.5 else 0.0);
            begin
               Triangle (Cr, I.X - 5.0 + Wob, I.Y, I.X + 5.0 + Wob, I.Y,
                         I.X + Wob, I.Y + 22.0, Rgb (0.75, 0.92, 1.0));
            end;
         end if;
      end loop;

      if Stat /= Died and then (Invuln <= 0.0 or else Sin (T * 30.0) > 0.0) then
         Santa (Cr, PX, PY, Facing, Walk, P_State = In_Air);
         if Hammer_T > 0.0 and then (Hammer_T > 2.0 or else Sin (T * 20.0) > 0.0) then
            Candy_Cane (Cr, PX + Float (Facing) * 17.0, PY - 32.0, 26.0,
                        Float (Facing) * (0.5 + 0.7 * Sin (T * 18.0)));
         end if;
      end if;
      Effects.Draw (Cr);
      Effects.Snow_Draw (Cr, (if Lvl = 3 then 1.0 else 0.5));
   end Draw;

end Stage_Climb;
