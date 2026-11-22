--  Ice Breaker - smash the ice wall to free Comet the reindeer.
with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;
with Gfx;     use Gfx;
with Input;   use Input;
with Effects;
with Session; use Session;
with Util;    use Util;
with Sound;

package body Stage_Ice is

   Cols  : constant := 12;
   Rows  : constant := 8;
   BW    : constant Float := 58.0;
   BH    : constant Float := 22.0;
   Gap   : constant Float := 4.0;
   Left0 : constant Float := (800.0 - (Float (Cols) * (BW + Gap) - Gap)) / 2.0;
   Top0  : constant Float := 70.0;

   --  i ice, H hard ice, X steel (unbreakable), g gift, b bell,
   --  w wide sleigh, m multi ball, l life
   Layouts : constant array (1 .. 4, 1 .. Rows) of String (1 .. Cols) :=
     (1 => ("HHHiiiiiiHHH",
           "HgiiiwmiiigH",
           "iibiiHHiibii",
           "giiHiiiiHiig",
           "iiiiibbiiiii",
           "HiigiiiigiiH",
           "ibiiimliiibi",
           "............"),
      2 => ("....HHHH....",
           "...HiiiiH...",
           "..HibgwbiH..",
           ".HiiimliiiH.",
           "HigiiiiiigiH",
           ".HiibiibiiH.",
           "..HiiiiiiH..",
           "...HHHHHH..."),
      3 => ("XiiiHHHHiiiX",
           "igibiiiibigi",
           "iiXXiwmiXXii",
           "HiiiiHHiiiiH",
           "ibiigiigiibi",
           "iiXiiiiiiXii",
           "HHiilbbiiHHH",
           "iiiiiiiiiiii"),
      4 => ("H.H.H..H.H.H",
           "HHHHHiiHHHHH",
           "HbiigXXgiibH",
           "HiiXiiiiXiiH",
           "HiXbimwibXiH",
           "HiiiiiiiiiiH",
           "HiglHiiHgiiH",
           "XXiiXiiXiiXX"));

   type Brick is record
      Kind  : Character := '.';
      HP    : Integer := 0;
      Alive : Boolean := False;
      Flash : Float := 0.0;
   end record;
   Bricks : array (1 .. Rows, 1 .. Cols) of Brick;

   Paddle_Y : constant Float := 560.0;
   Ball_R   : constant Float := 8.0;

   type Ball is record
      Active       : Boolean := False;
      X, Y, Vx, Vy : Float := 0.0;
   end record;
   Balls : array (1 .. 6) of Ball;

   type Pick_Kind is (P_Gift, P_Bell, P_Wide, P_Multi, P_Life);
   type Pickup is record
      Active  : Boolean := False;
      Kind    : Pick_Kind := P_Gift;
      X, Y, T : Float := 0.0;
   end record;
   Picks : array (1 .. 20) of Pickup;

   Paddle_X, Paddle_W, Wide_T, Ball_Speed, T : Float := 0.0;
   Stuck       : Boolean := True;
   Left_Count  : Natural := 0;
   Total       : Natural := 0;
   Bells_Got   : Natural := 0;
   Stat        : Stage_Status := Running;
   Lvl         : Positive := 1;
   Max_Speed   : Float := 560.0;
   Base_Speed  : Float := 340.0;
   Base_W      : Float := 110.0;
   Bells_Total : Natural := 0;

   function BX (C : Positive) return Float is (Left0 + Float (C - 1) * (BW + Gap));
   function BY (R : Positive) return Float is (Top0 + Float (R - 1) * (BH + Gap));

   procedure Reset_Ball is
   begin
      for B of Balls loop
         B.Active := False;
      end loop;
      Balls (1).Active := True;
      Stuck := True;
      Ball_Speed := Float'Max (Base_Speed, Ball_Speed - 60.0);
   end Reset_Ball;

   procedure Start (Level : Positive) is
   begin
      Lvl := Positive'Min (Level, 4);
      Max_Speed := (520.0 + 20.0 * Float (Lvl)) * Speed_Factor;
      Base_Speed := (320.0 + 20.0 * Float (Lvl)) * Speed_Factor;
      Base_W := (case Difficulty is when Easy => 135.0, when Normal => 110.0,
                                    when Hard => 100.0);
      Bells_Total := 0;
      for R in 1 .. Rows loop
         for C in 1 .. Cols loop
            if Layouts (Lvl, R) (C) = 'b' then
               Bells_Total := Bells_Total + 1;
            end if;
         end loop;
      end loop;
      Left_Count := 0;
      for R in 1 .. Rows loop
         for C in 1 .. Cols loop
            Bricks (R, C) := (Kind => Layouts (Lvl, R) (C),
                              HP => (if Layouts (Lvl, R) (C) = 'H' then 2 else 1),
                              Alive => Layouts (Lvl, R) (C) /= '.',
                              Flash => 0.0);
            if Bricks (R, C).Alive and then Bricks (R, C).Kind /= 'X' then
               Left_Count := Left_Count + 1;
            end if;
         end loop;
      end loop;
      Total := Left_Count;
      for P of Picks loop
         P.Active := False;
      end loop;
      Paddle_X := 400.0;
      Paddle_W := Base_W;
      Wide_T := 0.0;
      Ball_Speed := Base_Speed;
      Bells_Got := 0;
      T := 0.0;
      Reset_Ball;
      Stat := Running;
   end Start;

   procedure Respawn is
   begin
      for P of Picks loop
         P.Active := False;
      end loop;
      Wide_T := 0.0;
      Reset_Ball;
      Stat := Running;
   end Respawn;

   function Status return Stage_Status is (Stat);

   function Progress return String is
     ("Ice blocks left " & Img (Left_Count) & "   Bells " & Img (Bells_Got));

   function Goal_Text return String is
     ("Break all " & Img (Left_Count) & " ice blocks to set Comet free!");

   function Perfect return Boolean is (Bells_Got >= Bells_Total);
   function Perfect_Text return String is
     ("Catch all " & Img (Bells_Total) & " bells");

   procedure Normalize (B : in out Ball) is
      L : Float := Sqrt (B.Vx * B.Vx + B.Vy * B.Vy);
   begin
      if L < 1.0 then
         B.Vx := 0.0;
         B.Vy := -1.0;
         L := 1.0;
      end if;
      B.Vx := B.Vx / L * Ball_Speed;
      B.Vy := B.Vy / L * Ball_Speed;
      --  never let the ball travel almost horizontally
      if abs B.Vy < Ball_Speed * 0.3 then
         B.Vy := (if B.Vy < 0.0 then -1.0 else 1.0) * Ball_Speed * 0.3;
         B.Vx := Sign (B.Vx) * Sqrt (Ball_Speed ** 2 - B.Vy ** 2);
      end if;
   end Normalize;

   procedure Drop (K : Pick_Kind; X, Y : Float) is
   begin
      for P of Picks loop
         if not P.Active then
            P := (True, K, X, Y, 0.0);
            return;
         end if;
      end loop;
   end Drop;

   procedure Hit_Brick (R, C : Positive) is
      Br : Brick renames Bricks (R, C);
      Cx : constant Float := BX (C) + BW / 2.0;
      Cy : constant Float := BY (R) + BH / 2.0;
   begin
      Br.Flash := 0.1;
      if Br.Kind = 'X' then
         Sound.Play (Sound.Bounce);
         return;
      end if;
      Br.HP := Br.HP - 1;
      Ball_Speed := Float'Min (Max_Speed, Ball_Speed + 3.0);
      if Br.HP > 0 then
         Effects.Burst (Cx, Cy, White, 6, 100.0);
         Add_Score (20);
         Sound.Play (Sound.Ice_Crack);
         return;
      end if;
      Br.Alive := False;
      Left_Count := Left_Count - 1;
      Add_Score ((if Br.Kind = 'H' then 150 else 80));
      Effects.Burst (Cx, Cy, Ice, 16, 180.0);
      Sound.Play (Sound.Brick);
      case Br.Kind is
         when 'g' => Drop (P_Gift, Cx, Cy);
         when 'b' => Drop (P_Bell, Cx, Cy);
         when 'w' => Drop (P_Wide, Cx, Cy);
         when 'm' => Drop (P_Multi, Cx, Cy);
         when 'l' => Drop (P_Life, Cx, Cy);
         when others => null;
      end case;
      if Left_Count = 0 then
         Stat := Cleared;
         Effects.Burst (400.0, 200.0, Gold, 80, 300.0);
      end if;
   end Hit_Brick;

   procedure Step_Ball (B : in out Ball; Dt : Float) is
      Cx, Cy, Dx, Dy, Ox, Oy, Rel, Ang : Float;
      Bx0, By0 : Float;
      Hit      : Boolean := False;
   begin
      B.X := B.X + B.Vx * Dt;
      B.Y := B.Y + B.Vy * Dt;
      --  walls
      if B.X < Ball_R then
         B.X := Ball_R;
         B.Vx := abs B.Vx;
      elsif B.X > 800.0 - Ball_R then
         B.X := 800.0 - Ball_R;
         B.Vx := -abs B.Vx;
      end if;
      if B.Y < 44.0 + Ball_R then
         B.Y := 44.0 + Ball_R;
         B.Vy := abs B.Vy;
      end if;
      --  paddle
      if B.Vy > 0.0 and then B.Y + Ball_R >= Paddle_Y
        and then B.Y + Ball_R <= Paddle_Y + 18.0
        and then abs (B.X - Paddle_X) <= Paddle_W / 2.0 + Ball_R
      then
         Rel := Clamp ((B.X - Paddle_X) / (Paddle_W / 2.0), -1.0, 1.0);
         Ang := Rel * 1.05;
         B.Vx := Ball_Speed * Sin (Ang);
         B.Vy := -Ball_Speed * Cos (Ang);
         B.Y := Paddle_Y - Ball_R;
         Effects.Burst (B.X, B.Y + Ball_R, Snow, 4, 70.0);
         Sound.Play (Sound.Bounce);
      end if;
      --  bricks (at most one per step)
      for R in 1 .. Rows loop
         for C in 1 .. Cols loop
            if Bricks (R, C).Alive then
               Bx0 := BX (C);
               By0 := BY (R);
               Cx := Clamp (B.X, Bx0, Bx0 + BW);
               Cy := Clamp (B.Y, By0, By0 + BH);
               Dx := B.X - Cx;
               Dy := B.Y - Cy;
               if Dx * Dx + Dy * Dy < Ball_R * Ball_R then
                  Ox := Float'Min (B.X + Ball_R - Bx0, Bx0 + BW - (B.X - Ball_R));
                  Oy := Float'Min (B.Y + Ball_R - By0, By0 + BH - (B.Y - Ball_R));
                  if Ox < Oy then
                     if B.X < Bx0 + BW / 2.0 then
                        B.X := Bx0 - Ball_R;
                        B.Vx := -abs B.Vx;
                     else
                        B.X := Bx0 + BW + Ball_R;
                        B.Vx := abs B.Vx;
                     end if;
                  else
                     if B.Y < By0 + BH / 2.0 then
                        B.Y := By0 - Ball_R;
                        B.Vy := -abs B.Vy;
                     else
                        B.Y := By0 + BH + Ball_R;
                        B.Vy := abs B.Vy;
                     end if;
                  end if;
                  Hit_Brick (R, C);
                  Normalize (B);
                  Hit := True;
               end if;
            end if;
            exit when Hit;
         end loop;
         exit when Hit;
      end loop;
   end Step_Ball;

   procedure Update (Dt : Float) is
      Move     : Float := 0.0;
      Any_Ball : Boolean := False;
      Steps    : constant := 4;
   begin
      T := T + Dt;
      for R in 1 .. Rows loop
         for C in 1 .. Cols loop
            if Bricks (R, C).Flash > 0.0 then
               Bricks (R, C).Flash := Bricks (R, C).Flash - Dt;
            end if;
         end loop;
      end loop;
      if Stat /= Running then
         return;
      end if;

      --  paddle
      if Wide_T > 0.0 then
         Wide_T := Wide_T - Dt;
      end if;
      Paddle_W := Paddle_W + ((if Wide_T > 0.0 then Base_W + 60.0 else Base_W) - Paddle_W)
        * Float'Min (1.0, Dt * 8.0);
      if Held (K_Left) then
         Move := Move - 1.0;
      end if;
      if Held (K_Right) then
         Move := Move + 1.0;
      end if;
      Paddle_X := Clamp (Paddle_X + Move * 560.0 * Dt, Paddle_W / 2.0,
                         800.0 - Paddle_W / 2.0);

      --  balls
      if Stuck then
         Balls (1).X := Paddle_X + 12.0;
         Balls (1).Y := Paddle_Y - Ball_R - 1.0;
         if Pressed (K_Action) or else Pressed (K_Up) then
            Stuck := False;
            Sound.Play (Sound.Launch);
            Balls (1).Vx := Ball_Speed * Sin (0.35);
            Balls (1).Vy := -Ball_Speed * Cos (0.35);
         end if;
      else
         for B of Balls loop
            if B.Active then
               for S in 1 .. Steps loop
                  Step_Ball (B, Dt / Float (Steps));
                  exit when Stat /= Running;
               end loop;
               if B.Y > 640.0 then
                  B.Active := False;
               end if;
            end if;
         end loop;
      end if;
      if Stat /= Running then
         return;
      end if;
      for B of Balls loop
         Any_Ball := Any_Ball or else B.Active;
      end loop;
      if not Any_Ball then
         Stat := Died;
         Effects.Burst (Paddle_X, Paddle_Y, Red, 25);
         return;
      end if;

      --  pickups
      for P of Picks loop
         if P.Active then
            P.T := P.T + Dt;
            P.Y := P.Y + 130.0 * Dt;
            if P.Y > 640.0 then
               P.Active := False;
            elsif P.Y + 12.0 >= Paddle_Y and then P.Y - 12.0 <= Paddle_Y + 16.0
              and then abs (P.X - Paddle_X) < Paddle_W / 2.0 + 12.0
            then
               P.Active := False;
               Effects.Burst (P.X, P.Y, Gold, 16);
               Sound.Play ((case P.Kind is
                               when P_Bell => Sound.Bell,
                               when P_Life => Sound.Extra_Life,
                               when P_Gift => Sound.Pickup,
                               when others => Sound.Power));
               case P.Kind is
                  when P_Gift =>
                     Add_Score (500);
                     Effects.Popup (P.X, P.Y - 20.0, "+500");
                  when P_Bell =>
                     Bells_Got := Bells_Got + 1;
                     Add_Score (1000);
                     Effects.Popup (P.X, P.Y - 20.0, "+1000");
                  when P_Wide =>
                     Wide_T := 15.0 * Time_Factor;
                     Effects.Popup (P.X, P.Y - 20.0, "BIG SLEIGH!", White);
                  when P_Multi =>
                     declare
                        Added : Natural := 0;
                        Src   : constant Ball := Balls (1);
                        Base  : Ball := Src;
                     begin
                        for B of Balls loop
                           if B.Active then
                              Base := B;
                              exit;
                           end if;
                        end loop;
                        for B of Balls loop
                           if not B.Active and then Added < 2 then
                              Added := Added + 1;
                              B := Base;
                              B.Active := True;
                              B.Vx := Base.Vx + (if Added = 1 then -150.0 else 150.0);
                              B.Vy := -abs Base.Vy;
                              Normalize (B);
                           end if;
                        end loop;
                        Effects.Popup (P.X, P.Y - 20.0, "MULTI SNOW!", White);
                     end;
                  when P_Life =>
                     Lives := Lives + 1;
                     Effects.Popup (P.X, P.Y - 20.0, "1 UP!", Green);
               end case;
            end if;
         end if;
      end loop;
   end Update;

   ---------------------------------------------------------------------

   procedure Draw (Cr : Ctx) is
      X, Y  : Float;
      Frozen : constant Float := Float (Left_Count) / Float (Natural'Max (1, Total));
   begin
      V_Gradient (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.03, 0.08, 0.2),
                  Rgb (0.05, 0.3, 0.4));
      --  icy cave walls
      for I in 0 .. 9 loop
         Triangle (Cr, Float (I) * 85.0, 40.0, Float (I) * 85.0 + 85.0, 40.0,
                   Float (I) * 85.0 + 42.0, 70.0 + Float ((I * 37) mod 30),
                   Rgb (0.7, 0.9, 1.0, 0.3));
      end loop;
      --  Comet the reindeer, trapped behind the ice
      Reindeer_Face (Cr, 400.0, 320.0, 1.5, Stat = Cleared);
      if Frozen > 0.0 then
         Round_Rect (Cr, 240.0, 96.0, 320.0, 340.0, 30.0,
                     Rgb (0.6, 0.85, 1.0, 0.55 * Frozen));
         Line (Cr, 270.0, 300.0, 330.0, 240.0, 6.0, Alpha (White, 0.5 * Frozen));
         Line (Cr, 285.0, 330.0, 360.0, 255.0, 3.0, Alpha (White, 0.4 * Frozen));
         Line (Cr, 470.0, 420.0, 530.0, 360.0, 5.0, Alpha (White, 0.4 * Frozen));
      end if;
      if Stat = Cleared then
         Text_Outlined (Cr, "Comet is free!", 400.0, 470.0, 30.0, Gold);
      end if;

      for R in 1 .. Rows loop
         for C in 1 .. Cols loop
            declare
               Br : Brick renames Bricks (R, C);
            begin
               if Br.Alive then
                  X := BX (C);
                  Y := BY (R);
                  if Br.Kind = 'X' then
                     Round_Rect (Cr, X, Y, BW, BH, 4.0, Rgb (0.45, 0.48, 0.55));
                     Round_Rect (Cr, X + 3.0, Y + 3.0, BW - 6.0, BH - 6.0, 3.0,
                                 (if Br.Flash > 0.0 then Rgb (0.9, 0.9, 1.0)
                                  else Rgb (0.6, 0.63, 0.7)));
                     for K in 0 .. 1 loop
                        Circle (Cr, X + 7.0 + Float (K) * (BW - 14.0), Y + BH / 2.0,
                                2.0, Rgb (0.3, 0.32, 0.38));
                     end loop;
                  elsif Br.Flash > 0.0 then
                     Round_Rect (Cr, X, Y, BW, BH, 5.0, White);
                  elsif Br.Kind = 'H' then
                     Round_Rect (Cr, X, Y, BW, BH, 5.0, Rgb (0.3, 0.55, 0.85, 0.95));
                     if Br.HP = 1 then
                        Line (Cr, X + 10.0, Y + 4.0, X + 25.0, Y + 14.0, 1.5, White);
                        Line (Cr, X + 25.0, Y + 14.0, X + 40.0, Y + 8.0, 1.5, White);
                     end if;
                  else
                     Round_Rect (Cr, X, Y, BW, BH, 5.0, Rgb (0.6, 0.85, 1.0, 0.9));
                  end if;
                  if Br.Kind /= 'X' then
                     Round_Rect (Cr, X + 4.0, Y + 3.0, BW - 8.0, 5.0, 2.5,
                                 Alpha (White, 0.5));
                  end if;
                  case Br.Kind is
                     when 'g' =>
                        Present (Cr, X + BW / 2.0, Y + BH / 2.0 + 2.0, 13.0, Red, Gold);
                     when 'b' =>
                        Bell (Cr, X + BW / 2.0, Y + BH / 2.0 + 1.0, 8.0, 0.0);
                     when 'w' =>
                        Text (Cr, "<->", X + BW / 2.0, Y + 17.0, 13.0, Dark_Red, Center);
                     when 'm' =>
                        Circle (Cr, X + BW / 2.0 - 9.0, Y + BH / 2.0, 4.0, White);
                        Circle (Cr, X + BW / 2.0, Y + BH / 2.0, 4.0, White);
                        Circle (Cr, X + BW / 2.0 + 9.0, Y + BH / 2.0, 4.0, White);
                     when 'l' =>
                        Text (Cr, "1UP", X + BW / 2.0, Y + 17.0, 13.0, Dark_Green, Center);
                     when others =>
                        null;
                  end case;
               end if;
            end;
         end loop;
      end loop;

      for P of Picks loop
         if P.Active then
            Glow (Cr, P.X, P.Y, 24.0, Rgb (1.0, 0.9, 0.5, 0.4));
            case P.Kind is
               when P_Gift  => Present (Cr, P.X, P.Y, 22.0, Red, Gold);
               when P_Bell  => Bell (Cr, P.X, P.Y, 12.0, Sin (P.T * 6.0) * 0.4);
               when P_Wide  =>
                  Round_Rect (Cr, P.X - 18.0, P.Y - 9.0, 36.0, 18.0, 9.0, Red);
                  Text (Cr, "<->", P.X, P.Y + 5.0, 12.0, White, Center);
               when P_Multi =>
                  Circle (Cr, P.X - 8.0, P.Y, 6.0, White);
                  Circle (Cr, P.X + 8.0, P.Y, 6.0, White);
                  Circle (Cr, P.X, P.Y - 8.0, 6.0, White);
               when P_Life  =>
                  Santa_Face (Cr, P.X, P.Y, 11.0, 0.0, 0.0, 0.3);
            end case;
         end if;
      end loop;

      --  paddle: a little sleigh
      if Stat /= Died then
         Round_Rect (Cr, Paddle_X - Paddle_W / 2.0, Paddle_Y, Paddle_W, 14.0, 7.0, Red);
         Line (Cr, Paddle_X - Paddle_W / 2.0 + 4.0, Paddle_Y + 5.0,
               Paddle_X + Paddle_W / 2.0 - 4.0, Paddle_Y + 5.0, 2.0, Gold);
         Line (Cr, Paddle_X - Paddle_W / 2.0, Paddle_Y + 19.0,
               Paddle_X + Paddle_W / 2.0 + 6.0, Paddle_Y + 19.0, 3.0, Gold);
         Line (Cr, Paddle_X + Paddle_W / 2.0 + 6.0, Paddle_Y + 19.0,
               Paddle_X + Paddle_W / 2.0 + 10.0, Paddle_Y + 12.0, 3.0, Gold);
      end if;

      for B of Balls loop
         if B.Active then
            Glow (Cr, B.X, B.Y, 16.0, Rgb (0.8, 0.95, 1.0, 0.4));
            Circle (Cr, B.X, B.Y, Ball_R, Snow);
            Circle (Cr, B.X + 2.0, B.Y + 2.0, Ball_R * 0.5, Rgb (0.8, 0.86, 0.96));
         end if;
      end loop;

      Effects.Draw (Cr);
      if Stuck and then Stat = Running then
         Text_Outlined (Cr, "Press SPACE to launch", 400.0, 520.0, 18.0, White);
      end if;
   end Draw;

end Stage_Ice;
