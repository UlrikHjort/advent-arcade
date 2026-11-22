--  Sky Patrol - a vertical shooter with a boss fight against Frostbite.
with Ada.Numerics;                      use Ada.Numerics;
with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;
with Gfx;     use Gfx;
with Input;   use Input;
with Effects;
with Session; use Session;
with Util;    use Util;
with Sound;

package body Stage_Sky is

   Lvl        : Positive := 1;
   Bell_Goals : constant array (1 .. 4) of Natural := (8, 10, 12, 14);
   Boss_HPs   : constant array (1 .. 4) of Integer := (50, 70, 90, 140);
   Bell_Goal  : Natural := 12;
   Boss_Max   : Integer := 90;

   type Bullet is record
      Active       : Boolean := False;
      X, Y, Vx, Vy : Float := 0.0;
   end record;
   PB : array (1 .. 60) of Bullet;
   EB : array (1 .. 200) of Bullet;

   type Enemy_Kind is (Drone, Mine, Swooper);
   type Enemy is record
      Active  : Boolean := False;
      Kind    : Enemy_Kind := Drone;
      X, Y, Vx, Vy, T, Base_X, Shoot_T, Flash : Float := 0.0;
      HP      : Integer := 1;
   end record;
   En : array (1 .. 40) of Enemy;

   type Drop is record
      Active  : Boolean := False;
      X, Y, T : Float := 0.0;
   end record;
   Drops : array (1 .. 16) of Drop;

   PX, PY, Fire_T, Invuln, T, Wave_T : Float := 0.0;
   Bells, Pity : Natural := 0;
   Stat        : Stage_Status := Running;

   Boss_On, Boss_Dead : Boolean := False;
   Boss_X, Boss_Y, Boss_T, Boss_Flash, Boss_Shot_T, Boss_Dead_T, Spiral : Float := 0.0;
   Boss_HP : Integer := 0;
   Boss_Time : Float := 0.0;   --  seconds the fight took (for the third star)

   function Radius (K : Enemy_Kind) return Float is
     (case K is when Drone => 16.0, when Mine => 18.0, when Swooper => 15.0);

   procedure Enemy_Shot (X, Y, Vx, Vy : Float) is
   begin
      for B of EB loop
         if not B.Active then
            B := (True, X, Y, Vx, Vy);
            return;
         end if;
      end loop;
   end Enemy_Shot;

   procedure Aimed_Shot (X, Y, Speed : Float; Spread : Float := 0.0) is
      A : constant Float := Arctan (PY - Y, PX - X) + Spread;
   begin
      Enemy_Shot (X, Y, Speed * Cos (A), Speed * Sin (A));
   end Aimed_Shot;

   procedure Spawn (K : Enemy_Kind; X, Y, Vx, Vy : Float) is
   begin
      for E of En loop
         if not E.Active then
            E := (Active => True, Kind => K, X => X, Y => Y, Vx => Vx, Vy => Vy,
                  T => Rnd * 3.0, Base_X => X, Shoot_T => Rnd (1.0, 2.5),
                  Flash => 0.0,
                  HP => (case K is when Mine => 4, when others => 1));
            return;
         end if;
      end loop;
   end Spawn;

   procedure Spawn_Wave is
      Bx   : Float;
      Left : Boolean;
   begin
      case Rnd_Int (1, 4) is
         when 1 =>
            Bx := Rnd (130.0, 670.0);
            for I in 0 .. 4 loop
               Spawn (Drone, Bx, -30.0 - Float (I) * 45.0, 0.0, 110.0);
            end loop;
         when 2 =>
            for I in 0 .. 4 loop
               Spawn (Drone, 100.0 + Float (I) * 150.0,
                      -30.0 - Float (I mod 2) * 40.0, 0.0, 85.0);
            end loop;
         when 3 =>
            Spawn (Mine, Rnd (80.0, 380.0), -30.0, Rnd (-30.0, 30.0), 70.0);
            Spawn (Mine, Rnd (420.0, 720.0), -80.0, Rnd (-30.0, 30.0), 70.0);
         when others =>
            Left := Rnd < 0.5;
            for I in 0 .. 3 loop
               Spawn (Swooper,
                      (if Left then -30.0 - Float (I) * 50.0
                       else 830.0 + Float (I) * 50.0),
                      70.0 + Rnd * 50.0,
                      (if Left then 230.0 else -230.0), 25.0);
            end loop;
      end case;
   end Spawn_Wave;

   procedure Start (Level : Positive) is
   begin
      Lvl := Positive'Min (Level, 4);
      Bell_Goal := Quota (Bell_Goals (Lvl));
      Boss_Max := Integer (Float (Boss_HPs (Lvl))
        * (case Difficulty is when Easy => 0.7, when Normal => 1.0, when Hard => 1.2));
      Boss_Time := 0.0;
      for B of PB loop
         B.Active := False;
      end loop;
      for B of EB loop
         B.Active := False;
      end loop;
      for E of En loop
         E.Active := False;
      end loop;
      for Dr of Drops loop
         Dr.Active := False;
      end loop;
      PX := 400.0;
      PY := 520.0;
      Fire_T := 0.0;
      Invuln := 0.0;
      T := 0.0;
      Wave_T := 1.5;
      Bells := 0;
      Pity := 0;
      Boss_On := False;
      Boss_Dead := False;
      Stat := Running;
   end Start;

   procedure Respawn is
   begin
      for B of EB loop
         B.Active := False;
      end loop;
      PX := 400.0;
      PY := 520.0;
      Invuln := 2.5;
      Stat := Running;
   end Respawn;

   function Status return Stage_Status is (Stat);

   function Progress return String is
   begin
      if Boss_On then
         return "Defeat Frostbite!";
      end if;
      return "Bells " & Img (Bells) & "/" & Img (Bell_Goal);
   end Progress;

   function Goal_Text return String is
     (if Lvl = 4
      then "Christmas Eve! Catch " & Img (Bell_Goal) & " bells and defeat Frostbite for good!"
      else "Catch " & Img (Bell_Goal) & " golden bells, then drive Frostbite away!");

   function Perfect return Boolean is (Boss_Dead and then Boss_Time <= 45.0);
   function Perfect_Text return String is ("Defeat Frostbite within 45 seconds");

   procedure Die is
   begin
      if Stat = Running then
         Stat := Died;
         Effects.Burst (PX, PY, Red, 30, 220.0);
         Effects.Burst (PX, PY, Gold, 20, 180.0);
      end if;
   end Die;

   procedure Kill (E : in out Enemy) is
   begin
      E.Active := False;
      Effects.Burst (E.X, E.Y, Ice, 22, 200.0, 0.0);
      Sound.Play (Sound.Explode);
      case E.Kind is
         when Drone   => Add_Score (100);
         when Swooper => Add_Score (150);
         when Mine    =>
            Add_Score (250);
            for K in 0 .. 7 loop
               Enemy_Shot (E.X, E.Y, 140.0 * Cos (Float (K) * Pi / 4.0),
                           140.0 * Sin (Float (K) * Pi / 4.0));
            end loop;
      end case;
      if not Boss_On and then (Rnd < 0.3 or else Pity >= 4) then
         Pity := 0;
         for Dr of Drops loop
            if not Dr.Active then
               Dr := (True, E.X, E.Y, 0.0);
               exit;
            end if;
         end loop;
      else
         Pity := Pity + 1;
      end if;
   end Kill;

   procedure Start_Boss is
   begin
      Boss_On := True;
      Boss_X := 400.0;
      Boss_Y := -120.0;
      Boss_HP := Boss_Max;
      Boss_T := 0.0;
      Boss_Shot_T := 2.5;
      Effects.Popup (400.0, 300.0, "FROSTBITE APPEARS!", Ice);
      Sound.Music (Sound.Boss);
   end Start_Boss;

   procedure Update_Boss (Dt : Float) is
      Pattern : Natural;
      Rate    : Float;
   begin
      Boss_T := Boss_T + Dt;
      if Boss_Flash > 0.0 then
         Boss_Flash := Boss_Flash - Dt;
      end if;
      if Boss_Dead then
         Boss_Dead_T := Boss_Dead_T + Dt;
         if Rnd < 0.4 then
            if Rnd < 0.15 then
               Sound.Play (Sound.Explode);
            end if;
            Effects.Burst (Boss_X + Rnd (-60.0, 60.0), Boss_Y + Rnd (-45.0, 45.0),
                           (if Rnd < 0.5 then Ice else White), 15, 220.0, 0.0);
         end if;
         if Boss_Dead_T > 2.5 then
            Stat := Cleared;
         end if;
         return;
      end if;
      if Boss_Y < 140.0 then
         Boss_Y := Boss_Y + 70.0 * Dt;
         return;
      end if;
      Boss_X := 400.0 + 250.0 * Sin (Boss_T * 0.6);
      Rate := (0.6 + 0.4 * Float (Boss_HP) / Float (Boss_Max))
        * (1.15 - 0.1 * Float (Lvl)) / Speed_Factor;
      Boss_Shot_T := Boss_Shot_T - Dt;
      if Boss_Shot_T <= 0.0 then
         Pattern := Natural (Float'Floor (Boss_T / 4.0)) mod 3;
         case Pattern is
            when 0 =>
               for K in -3 .. 3 loop
                  Enemy_Shot (Boss_X, Boss_Y + 40.0,
                              200.0 * Cos (Pi / 2.0 + Float (K) * 0.22),
                              200.0 * Sin (Pi / 2.0 + Float (K) * 0.22));
               end loop;
               Boss_Shot_T := 1.1 * Rate;
            when 1 =>
               for K in -1 .. 1 loop
                  Aimed_Shot (Boss_X, Boss_Y + 40.0, 260.0, Float (K) * 0.15);
               end loop;
               Boss_Shot_T := 0.7 * Rate;
            when others =>
               Spiral := Spiral + 0.45;
               for K in 0 .. 9 loop
                  Enemy_Shot (Boss_X, Boss_Y,
                              150.0 * Cos (Spiral + Float (K) * Pi / 5.0),
                              150.0 * Sin (Spiral + Float (K) * Pi / 5.0));
               end loop;
               Boss_Shot_T := 0.9 * Rate;
         end case;
      end if;
      if Rnd < Dt * 0.35 then
         Spawn (Drone, Rnd (100.0, 700.0), -30.0, 0.0, 100.0);
      end if;
   end Update_Boss;

   procedure Update (Dt : Float) is
      Mx, My : Float := 0.0;
   begin
      T := T + Dt;
      if Boss_On then
         Update_Boss (Dt);
      end if;
      if Stat /= Running then
         return;
      end if;
      if Invuln > 0.0 then
         Invuln := Invuln - Dt;
      end if;

      --  player movement
      if Held (K_Left) then
         Mx := Mx - 1.0;
      end if;
      if Held (K_Right) then
         Mx := Mx + 1.0;
      end if;
      if Held (K_Up) then
         My := My - 1.0;
      end if;
      if Held (K_Down) then
         My := My + 1.0;
      end if;
      if Mx /= 0.0 and then My /= 0.0 then
         Mx := Mx * 0.707;
         My := My * 0.707;
      end if;
      PX := Clamp (PX + Mx * 310.0 * Dt, 20.0, 780.0);
      PY := Clamp (PY + My * 310.0 * Dt, 110.0, 575.0);

      --  firing candy canes
      Fire_T := Fire_T - Dt;
      if Held (K_Action) and then Fire_T <= 0.0 then
         Fire_T := 0.13;
         Sound.Play (Sound.Shoot);
         for Side in 0 .. 1 loop
            for B of PB loop
               if not B.Active then
                  B := (True, PX + (if Side = 0 then -9.0 else 9.0), PY - 45.0,
                        0.0, -640.0);
                  exit;
               end if;
            end loop;
         end loop;
      end if;

      --  waves
      if not Boss_On then
         Wave_T := Wave_T - Dt;
         if Wave_T <= 0.0 then
            Spawn_Wave;
            Wave_T := (Float'Max (0.8, 2.5 - 0.15 * Float (Lvl) - Float (Bells) * 0.07) + Rnd)
              / Speed_Factor;
         end if;
      end if;

      --  player bullets
      for B of PB loop
         if B.Active then
            B.Y := B.Y + B.Vy * Dt;
            if B.Y < 30.0 then
               B.Active := False;
            else
               for E of En loop
                  if E.Active and then Dist (B.X, B.Y, E.X, E.Y) < Radius (E.Kind) + 4.0 then
                     B.Active := False;
                     E.HP := E.HP - 1;
                     E.Flash := 0.08;
                     if E.HP <= 0 then
                        Kill (E);
                     end if;
                     exit;
                  end if;
               end loop;
               if B.Active and then Boss_On and then not Boss_Dead
                 and then abs (B.X - Boss_X) < 60.0 and then abs (B.Y - Boss_Y) < 48.0
               then
                  B.Active := False;
                  Boss_HP := Boss_HP - 1;
                  Boss_Flash := 0.06;
                  Sound.Play (Sound.Boss_Hit);
                  Add_Score (20);
                  Effects.Burst (B.X, B.Y, White, 3, 100.0, 0.0);
                  if Boss_HP <= 0 then
                     Boss_Dead := True;
                     Boss_Time := Boss_T;
                     Sound.Play (Sound.Big_Explode);
                     Sound.Music (Sound.Silence);
                     Boss_Dead_T := 0.0;
                     Add_Score (5000);
                     Effects.Popup (Boss_X, Boss_Y, "+5000");
                     Effects.Popup (Boss_X, Boss_Y + 40.0,
                                    (if Lvl = 4 then "FROSTBITE IS DEFEATED!"
                                     else "FROSTBITE FLEES!"), Ice);
                     for Shot of EB loop
                        Shot.Active := False;
                     end loop;
                     for E of En loop
                        if E.Active then
                           Kill (E);
                        end if;
                     end loop;
                  end if;
               end if;
            end if;
         end if;
      end loop;

      --  enemies
      for E of En loop
         if E.Active then
            E.T := E.T + Dt;
            if E.Flash > 0.0 then
               E.Flash := E.Flash - Dt;
            end if;
            case E.Kind is
               when Drone =>
                  E.Y := E.Y + E.Vy * Dt;
                  E.X := E.Base_X + 70.0 * Sin (E.T * 2.5);
               when Mine =>
                  E.X := E.X + E.Vx * Dt;
                  E.Y := E.Y + E.Vy * Dt;
               when Swooper =>
                  E.X := E.X + E.Vx * Dt;
                  E.Vy := E.Vy + 22.0 * Dt;
                  E.Y := E.Y + E.Vy * Dt + Sin (E.T * 3.0) * 60.0 * Dt;
            end case;
            if E.Kind /= Mine then
               E.Shoot_T := E.Shoot_T - Dt;
               if E.Shoot_T <= 0.0 and then E.Y > 0.0 and then E.Y < 420.0 then
                  E.Shoot_T := Rnd (1.8, 3.2);
                  if E.Kind = Drone then
                     Aimed_Shot (E.X, E.Y + 10.0, 210.0);
                  else
                     Enemy_Shot (E.X, E.Y + 10.0, 0.0, 230.0);
                  end if;
               end if;
            end if;
            if E.Y > 660.0 or else E.X < -260.0 or else E.X > 1060.0 then
               E.Active := False;
            elsif Invuln <= 0.0
              and then Dist (E.X, E.Y, PX, PY) < Radius (E.Kind) + 12.0
            then
               Kill (E);
               Die;
               return;
            end if;
         end if;
      end loop;

      --  enemy bullets
      for B of EB loop
         if B.Active then
            B.X := B.X + B.Vx * Dt;
            B.Y := B.Y + B.Vy * Dt;
            if B.Y > 620.0 or else B.Y < -20.0 or else B.X < -20.0 or else B.X > 820.0 then
               B.Active := False;
            elsif Invuln <= 0.0 and then Dist (B.X, B.Y, PX, PY - 5.0) < 10.0 then
               B.Active := False;
               Die;
               return;
            end if;
         end if;
      end loop;

      --  boss body contact
      if Boss_On and then not Boss_Dead and then Invuln <= 0.0
        and then abs (PX - Boss_X) < 55.0 and then abs (PY - Boss_Y) < 45.0
      then
         Die;
         return;
      end if;

      --  bells
      for Dr of Drops loop
         if Dr.Active then
            Dr.T := Dr.T + Dt;
            Dr.Y := Dr.Y + 75.0 * Dt;
            Dr.X := Dr.X + Sin (Dr.T * 3.0) * 40.0 * Dt;
            if Dr.Y > 640.0 then
               Dr.Active := False;
            elsif Dist (Dr.X, Dr.Y, PX, PY - 10.0) < 32.0 then
               Dr.Active := False;
               Add_Score (500);
               Sound.Play (Sound.Bell);
               Effects.Burst (Dr.X, Dr.Y, Gold, 20);
               if not Boss_On then
                  Bells := Bells + 1;
                  Effects.Popup (Dr.X, Dr.Y - 20.0, "BELL!");
                  if Bells >= Bell_Goal then
                     Start_Boss;
                  end if;
               end if;
            end if;
         end if;
      end loop;
   end Update;

   ---------------------------------------------------------------------

   procedure Draw (Cr : Ctx) is
      Y : Float;
   begin
      case Lvl is
         when 2 =>
            V_Gradient (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.08, 0.08, 0.12),
                        Rgb (0.25, 0.25, 0.35));
         when 3 =>
            Theme_Sky (Cr, 4, T);
         when 4 =>
            V_Gradient (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.1, 0.0, 0.12),
                        Rgb (0.35, 0.05, 0.15));
         when others =>
            V_Gradient (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.02, 0.02, 0.1),
                        Rgb (0.12, 0.1, 0.32));
      end case;
      if Lvl = 2 and then Wrap (T, 5.0) < 0.08 then
         Rect (Cr, 0.0, 0.0, 800.0, 600.0, Alpha (White, 0.25));   --  lightning
      end if;
      for I in 1 .. 100 loop
         Y := Wrap (Float ((I * 97) mod 600) + T * (20.0 + Float (I mod 3) * 25.0), 600.0);
         Circle (Cr, Float ((I * 173) mod 800), Y, 0.8 + Float (I mod 3) * 0.5,
                 Alpha (White, 0.4 + Float (I mod 3) * 0.2));
      end loop;
      for I in 1 .. 7 loop
         Y := Wrap (Float (I * 130) + T * 70.0, 900.0) - 150.0;
         Ellipse (Cr, Float ((I * 211) mod 800), Y, 160.0, 55.0,
                  Alpha (White, 0.07));
         Ellipse (Cr, Float ((I * 211) mod 800) + 60.0, Y + 20.0, 110.0, 40.0,
                  Alpha (White, 0.06));
      end loop;

      for Dr of Drops loop
         if Dr.Active then
            Glow (Cr, Dr.X, Dr.Y, 30.0, Rgb (1.0, 0.9, 0.4, 0.5));
            Bell (Cr, Dr.X, Dr.Y, 13.0, Sin (Dr.T * 6.0) * 0.4);
         end if;
      end loop;

      if Boss_On then
         if not Boss_Dead or else Sin (T * 40.0) > 0.0 then
            Frostbite (Cr, Boss_X, Boss_Y, 1.0, Boss_T, Boss_Flash > 0.0);
         end if;
      end if;

      for E of En loop
         if E.Active then
            case E.Kind is
               when Drone | Swooper =>
                  Goblin_Drone (Cr, E.X, E.Y, Radius (E.Kind), E.T, E.Flash > 0.0);
               when Mine =>
                  Ice_Mine (Cr, E.X, E.Y, Radius (E.Kind), E.T, E.Flash > 0.0);
            end case;
         end if;
      end loop;

      for B of PB loop
         if B.Active then
            Line (Cr, B.X, B.Y - 8.0, B.X, B.Y + 8.0, 5.0, White);
            Line (Cr, B.X - 2.0, B.Y - 5.0, B.X + 2.0, B.Y - 2.0, 2.0, Red);
            Line (Cr, B.X - 2.0, B.Y + 1.0, B.X + 2.0, B.Y + 4.0, 2.0, Red);
         end if;
      end loop;

      if Stat /= Died and then (Invuln <= 0.0 or else Sin (T * 30.0) > 0.0) then
         Sleigh_Top (Cr, PX, PY, T);
      end if;

      for B of EB loop
         if B.Active then
            Glow (Cr, B.X, B.Y, 9.0, Rgb (0.5, 0.8, 1.0, 0.6));
            Snowflake (Cr, B.X, B.Y, 5.5, T * 5.0, Rgb (0.85, 0.95, 1.0));
         end if;
      end loop;

      Effects.Draw (Cr);

      if Boss_On and then not Boss_Dead then
         Round_Rect (Cr, 200.0, 48.0, 400.0, 14.0, 7.0, Rgb (0.0, 0.0, 0.0, 0.6));
         Round_Rect (Cr, 202.0, 50.0, 396.0 * Float (Boss_HP) / Float (Boss_Max),
                     10.0, 5.0, Ice);
         Text_Outlined (Cr, "FROSTBITE", 400.0, 78.0, 13.0, White);
      end if;
   end Draw;

end Stage_Sky;
