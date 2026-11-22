--  Rooftop Run - a side scrolling platformer over snowy roofs.
--  Each level is generated from a fixed seed, so a given day always has
--  the same layout. Gaps and heights are kept within jumping range.
with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;
with Gfx;     use Gfx;
with Input;   use Input;
with Effects;
with Session; use Session;
with Util;    use Util;
with Sound;

package body Stage_Rooftop is

   Gravity   : constant Float := 1700.0;
   Jump_V    : constant Float := -690.0;
   Run_Speed : constant Float := 250.0;
   PW        : constant Float := 22.0;
   PH        : constant Float := 42.0;

   type Plat_Kind is (Roof, Ledge, Chimney);
   type Plat is record
      X, Y, W, H : Float := 0.0;
      Kind       : Plat_Kind := Roof;
   end record;

   type Pt is record
      X, Y : Float := 0.0;
   end record;

   type Snowman_Def is record
      Min_X, Max_X, Ground : Float := 0.0;
      Thrower              : Boolean := False;
   end record;

   type Snowman_State is record
      X, Dir, Throw_T : Float := 0.0;
      Alive           : Boolean := True;
   end record;

   type Ball is record
      Active       : Boolean := False;
      X, Y, Vx, Vy : Float := 0.0;
   end record;

   Plats      : array (1 .. 90) of Plat;
   N_Plats    : Natural := 0;
   Gift_Pos   : array (1 .. 60) of Pt;
   Gift_Taken : array (1 .. 60) of Boolean := (others => False);
   N_Gifts    : Natural := 0;
   Defs       : array (1 .. 30) of Snowman_Def;
   Men        : array (1 .. 30) of Snowman_State;
   N_Men      : Natural := 0;
   Balls      : array (1 .. 10) of Ball;

   Level_W  : Float := 3400.0;
   Goal_X   : Float := 0.0;
   Goal_Y   : Float := 0.0;
   Goal_W   : constant Float := 52.0;
   Goal_H   : constant Float := 68.0;
   Need     : Natural := 12;
   Theme    : Positive := 1;

   Box_Colors : constant array (0 .. 3) of Color :=
     (Red, Green, Rgb (0.2, 0.4, 0.9), Rgb (0.7, 0.2, 0.8));

   PX, PY, Vx, Vy   : Float := 0.0;
   On_Ground        : Boolean := False;
   Facing           : Integer := 1;
   Walk             : Float := 0.0;
   Coyote, Jump_Buf : Float := 0.0;
   Invuln           : Float := 0.0;
   Check_X, Check_Y : Float := 0.0;
   Cam              : Float := 0.0;
   Hint_T           : Float := 0.0;
   T                : Float := 0.0;
   Collected        : Natural := 0;
   Stat             : Stage_Status := Running;

   ---------------------------------------------------------------------
   --  Level generator
   ---------------------------------------------------------------------

   procedure Add_Plat (X, Y, W, H : Float; K : Plat_Kind) is
   begin
      if N_Plats < Plats'Last then
         N_Plats := N_Plats + 1;
         Plats (N_Plats) := (X, Y, W, H, K);
      end if;
   end Add_Plat;

   procedure Add_Gift (X, Y : Float) is
   begin
      if N_Gifts < Gift_Pos'Last then
         N_Gifts := N_Gifts + 1;
         Gift_Pos (N_Gifts) := (X, Y);
      end if;
   end Add_Gift;

   procedure Add_Man (Min_X, Max_X, Ground : Float; Thrower : Boolean) is
   begin
      if N_Men < Defs'Last and then Max_X > Min_X + 20.0 then
         N_Men := N_Men + 1;
         Defs (N_Men) := (Min_X, Max_X, Ground, Thrower);
      end if;
   end Add_Man;

   procedure Generate (Level : Positive) is
      G          : Seeded;
      D          : constant Float := Float (Level);
      Target_W   : constant Float := 3000.0 + 500.0 * D;
      X, Y, W    : Float;
      Prev_End, Prev_Y, Gap : Float;
      L1x, L1y, L1w, L2x, L2y, L2w : Float;
      Cx         : Float;
      Has_Chim   : Boolean;
   begin
      Seed (G, Level * 7919 + 17);
      N_Plats := 0;
      N_Gifts := 0;
      N_Men := 0;

      X := 0.0;
      Y := 470.0;
      W := 520.0;
      Add_Plat (X, Y, W, 660.0 - Y, Roof);
      Add_Gift (300.0, Y - 30.0);
      Add_Gift (460.0, Y - 95.0);

      while X + W < Target_W loop
         Prev_End := X + W;
         Prev_Y := Y;
         if Next (G) < 0.22 + 0.08 * D then
            --  a wide gap bridged by two floating ledges
            L1x := Prev_End + Next (G, 70.0, 100.0);
            L1y := Clamp (Prev_Y - Next (G, 40.0, 90.0), 240.0, 460.0);
            L1w := Next (G, 90.0, 120.0);
            Add_Plat (L1x, L1y, L1w, 16.0, Ledge);
            Add_Gift (L1x + L1w / 2.0, L1y - 30.0);
            L2x := L1x + L1w + Next (G, 70.0, 100.0);
            L2y := Clamp (L1y + Next (G, -70.0, 50.0), 230.0, 460.0);
            L2w := Next (G, 90.0, 120.0);
            Add_Plat (L2x, L2y, L2w, 16.0, Ledge);
            if Next (G) < 0.5 then
               Add_Gift (L2x + L2w / 2.0, L2y - 30.0);
            end if;
            X := L2x + L2w + Next (G, 60.0, 100.0);
            Y := Clamp (L2y + Next (G, 20.0, 140.0), 380.0, 500.0);
         else
            Y := Clamp (Prev_Y + Next (G, -70.0, 60.0), 370.0, 500.0);
            Gap := Next (G, 70.0, 95.0 + 12.0 * D);
            if Y < Prev_Y - 40.0 then
               Gap := Float'Min (Gap, 110.0);   --  going up: keep it short
            end if;
            X := Prev_End + Gap;
         end if;

         W := Next (G, 240.0, 440.0);
         Add_Plat (X, Y, W, 660.0 - Y, Roof);
         Add_Gift (X + W * 0.3, Y - 30.0);

         Has_Chim := W >= 300.0 and then Next (G) < 0.5;
         Cx := X + W * 0.5 - 22.0;
         if Has_Chim then
            Add_Plat (Cx, Y - 60.0, 44.0, 60.0, Chimney);
            Add_Gift (Cx + 22.0, Y - 90.0);
         end if;
         if Next (G) < 0.4 then
            Add_Gift (X + W * 0.75, Y - 105.0);
         end if;
         if W >= 260.0 and then Next (G) < 0.35 + 0.13 * D then
            if Has_Chim then
               Add_Man (Cx + 44.0 + 25.0, X + W - 25.0, Y, Next (G) < 0.15 * D);
            else
               Add_Man (X + 60.0, X + W - 30.0, Y, Next (G) < 0.15 * D);
            end if;
         end if;
      end loop;

      --  the final roof with the golden chimney
      X := X + W + Next (G, 70.0, 90.0);
      Y := Clamp (Y + Next (G, -40.0, 40.0), 400.0, 480.0);
      W := 330.0;
      Add_Plat (X, Y, W, 660.0 - Y, Roof);
      Goal_X := X + 220.0;
      Goal_Y := Y - Goal_H;
      Level_W := X + W;
      Need := Natural'Min (N_Gifts, Quota (Natural'Max (8, (N_Gifts * (60 + 5 * Level)) / 100)));
   end Generate;

   ---------------------------------------------------------------------

   procedure Reset_Player is
   begin
      PX := Check_X;
      PY := Check_Y;
      Vx := 0.0;
      Vy := 0.0;
      On_Ground := False;
      Invuln := 2.0;
      for B of Balls loop
         B.Active := False;
      end loop;
   end Reset_Player;

   procedure Start (Level : Positive) is
   begin
      Theme := Level;
      Generate (Level);
      for I in 1 .. N_Men loop
         Men (I) := (X => (Defs (I).Min_X + Defs (I).Max_X) / 2.0,
                     Dir => 1.0, Throw_T => 1.0 + Float (I) * 0.3,
                     Alive => True);
      end loop;
      Gift_Taken := (others => False);
      Collected := 0;
      Check_X := 40.0;
      Check_Y := 470.0 - PH;
      Reset_Player;
      Invuln := 0.0;
      Facing := 1;
      Cam := 0.0;
      T := 0.0;
      Hint_T := 0.0;
      Stat := Running;
   end Start;

   procedure Respawn is
   begin
      Reset_Player;
      Stat := Running;
   end Respawn;

   function Status return Stage_Status is (Stat);

   function Progress return String is
     ("Presents " & Img (Collected) & "/" & Img (Need));

   function Goal_Text return String is
     ("Collect " & Img (Need) & " presents, then reach the golden chimney!");

   function Perfect return Boolean is (Collected = N_Gifts);
   function Perfect_Text return String is
     ("Collect all " & Img (N_Gifts) & " presents");

   procedure Die is
   begin
      if Stat = Running then
         Stat := Died;
         Effects.Burst (PX + PW / 2.0, PY + PH / 2.0, Red, 30);
         Effects.Burst (PX + PW / 2.0, PY + PH / 2.0, White, 20);
      end if;
   end Die;

   function Solid_Hit (X, Y, W, H : Float; Idx : out Natural) return Boolean is
   begin
      for I in 1 .. N_Plats loop
         if Overlap (X, Y, W, H, Plats (I).X, Plats (I).Y, Plats (I).W,
                     Plats (I).H)
         then
            Idx := I;
            return True;
         end if;
      end loop;
      Idx := 0;
      return False;
   end Solid_Hit;

   procedure Throw (I : Positive) is
      Sx : constant Float := Men (I).X;
      Sy : constant Float := Defs (I).Ground - 40.0;
      Tf : constant Float := 0.9;
      Dx : constant Float := (PX + PW / 2.0) - Sx;
      Dy : constant Float := (PY + PH / 2.0) - Sy;
   begin
      for B of Balls loop
         if not B.Active then
            B := (Active => True, X => Sx, Y => Sy,
                  Vx => Clamp (Dx / Tf, -320.0, 320.0),
                  Vy => (Dy - 0.5 * 600.0 * Tf * Tf) / Tf);
            Sound.Play (Sound.Throw);
            return;
         end if;
      end loop;
   end Throw;

   procedure Update (Dt : Float) is
      Target, G : Float;
      Idx       : Natural;
      Jump_Held : constant Boolean := Held (K_Action) or else Held (K_Up);
   begin
      T := T + Dt;
      if Hint_T > 0.0 then
         Hint_T := Hint_T - Dt;
      end if;
      if Stat /= Running then
         return;
      end if;
      if Invuln > 0.0 then
         Invuln := Invuln - Dt;
      end if;

      --  horizontal control
      Target := 0.0;
      if Held (K_Left) then
         Target := Target - Run_Speed;
      end if;
      if Held (K_Right) then
         Target := Target + Run_Speed;
      end if;
      if Target < 0.0 then
         Facing := -1;
      elsif Target > 0.0 then
         Facing := 1;
      end if;
      Vx := Vx + (Target - Vx) * Float'Min (1.0, Dt * (if On_Ground then 14.0 else 7.0));
      if On_Ground and then abs Vx > 20.0 then
         Walk := Walk + Dt * abs Vx * 0.06;
      end if;

      --  jumping with coyote time and input buffering
      if Pressed (K_Action) or else Pressed (K_Up) then
         Jump_Buf := 0.13;
      end if;
      Jump_Buf := Jump_Buf - Dt;
      Coyote := Coyote - Dt;
      if On_Ground then
         Coyote := 0.09;
      end if;
      if Jump_Buf > 0.0 and then Coyote > 0.0 then
         Vy := Jump_V;
         Jump_Buf := 0.0;
         Coyote := 0.0;
         On_Ground := False;
         Effects.Burst (PX + PW / 2.0, PY + PH, Snow, 6, 80.0, 100.0);
         Sound.Play (Sound.Jump);
      end if;
      G := Gravity;
      if Vy < 0.0 and then not Jump_Held then
         G := Gravity * 2.3;
      end if;
      Vy := Float'Min (Vy + G * Dt, 950.0);

      --  move X then resolve
      PX := PX + Vx * Dt;
      if Solid_Hit (PX, PY, PW, PH, Idx) then
         if Vx > 0.0 then
            PX := Plats (Idx).X - PW;
         else
            PX := Plats (Idx).X + Plats (Idx).W;
         end if;
         Vx := 0.0;
      end if;
      PX := Clamp (PX, 0.0, Level_W - PW);

      --  move Y then resolve
      PY := PY + Vy * Dt;
      On_Ground := False;
      if Solid_Hit (PX, PY, PW, PH, Idx) then
         if Vy > 0.0 then
            PY := Plats (Idx).Y - PH;
            On_Ground := True;
            if Plats (Idx).Kind = Roof then
               Check_X := Plats (Idx).X + 20.0;
               Check_Y := Plats (Idx).Y - PH;
            end if;
         else
            PY := Plats (Idx).Y + Plats (Idx).H;
         end if;
         Vy := 0.0;
      end if;

      if PY > 640.0 then
         Die;
         return;
      end if;

      --  presents
      for I in 1 .. N_Gifts loop
         if not Gift_Taken (I)
           and then Overlap (PX, PY, PW, PH, Gift_Pos (I).X - 13.0,
                             Gift_Pos (I).Y - 15.0, 26.0, 28.0)
         then
            Gift_Taken (I) := True;
            Collected := Collected + 1;
            Add_Score (250);
            Sound.Play (Sound.Pickup);
            Effects.Burst (Gift_Pos (I).X, Gift_Pos (I).Y,
                           Box_Colors (I mod 4), 18);
            Effects.Popup (Gift_Pos (I).X, Gift_Pos (I).Y - 20.0, "+250");
            if Collected = Need then
               Effects.Popup (PX, PY - 40.0, "TO THE CHIMNEY!", White);
            end if;
         end if;
      end loop;

      --  snowmen
      for I in 1 .. N_Men loop
         declare
            M : Snowman_State renames Men (I);
            D : Snowman_Def renames Defs (I);
         begin
            if M.Alive then
               M.X := M.X + M.Dir * (50.0 + 5.0 * Float (Theme)) * Speed_Factor * Dt;
               if M.X > D.Max_X then
                  M.Dir := -1.0;
               elsif M.X < D.Min_X then
                  M.Dir := 1.0;
               end if;
               if D.Thrower then
                  M.Throw_T := M.Throw_T - Dt;
                  if M.Throw_T <= 0.0 then
                     M.Throw_T := (2.0 + Rnd) / Speed_Factor;
                     if abs (PX - M.X) < 480.0 and then abs (PX - M.X) > 50.0 then
                        Throw (I);
                     end if;
                  end if;
               end if;
               if Overlap (PX, PY, PW, PH, M.X - 14.0, D.Ground - 52.0,
                           28.0, 52.0)
               then
                  if Vy > 0.0 and then PY + PH - Vy * Dt <= D.Ground - 40.0 then
                     M.Alive := False;
                     Vy := -450.0;
                     Add_Score (200);
                     Sound.Play (Sound.Stomp);
                     Effects.Burst (M.X, D.Ground - 25.0, Snow, 30);
                     Effects.Popup (M.X, D.Ground - 60.0, "+200");
                  elsif Invuln <= 0.0 then
                     Die;
                     return;
                  end if;
               end if;
            end if;
         end;
      end loop;

      --  snowballs
      for B of Balls loop
         if B.Active then
            B.Vy := B.Vy + 600.0 * Dt;
            B.X := B.X + B.Vx * Dt;
            B.Y := B.Y + B.Vy * Dt;
            if B.Y > 650.0 then
               B.Active := False;
            elsif Solid_Hit (B.X - 5.0, B.Y - 5.0, 10.0, 10.0, Idx) then
               B.Active := False;
               Effects.Burst (B.X, B.Y, Snow, 8, 80.0);
            elsif Overlap (PX, PY, PW, PH, B.X - 5.0, B.Y - 5.0, 10.0, 10.0) then
               B.Active := False;
               if Invuln <= 0.0 then
                  Die;
                  return;
               end if;
            end if;
         end if;
      end loop;

      --  golden chimney goal
      if Overlap (PX, PY, PW, PH, Goal_X, Goal_Y, Goal_W, Goal_H) then
         if Collected >= Need then
            Stat := Cleared;
            Effects.Burst (Goal_X + Goal_W / 2.0, Goal_Y, Gold, 60, 260.0);
         elsif Hint_T <= 0.0 then
            Hint_T := 2.0;
         end if;
      end if;

      Cam := Clamp (PX - 320.0, 0.0, Level_W - 800.0);
   end Update;

   ---------------------------------------------------------------------
   --  Drawing
   ---------------------------------------------------------------------

   procedure Draw_Backdrop (Cr : Ctx) is
      X, H  : Float;
      House : constant Color :=
        (case Theme is
            when 2 => Rgb (0.3, 0.12, 0.3),
            when 3 => Rgb (0.35, 0.38, 0.48),
            when others => Rgb (0.12, 0.1, 0.25));
   begin
      Theme_Sky (Cr, Theme, T);
      if Theme /= 3 then
         Moon (Cr, 640.0 - Cam * 0.03, 110.0, 42.0);
      end if;
      --  far houses
      for I in 0 .. 44 loop
         X := Float (I) * 130.0 - Cam * 0.25;
         if X > -140.0 and then X < 820.0 then
            H := Float ((I * 53) mod 110) + 110.0;
            Rect (Cr, X, 600.0 - H, 110.0, H, House);
            Triangle (Cr, X - 8.0, 600.0 - H, X + 118.0, 600.0 - H,
                      X + 55.0, 560.0 - H, House);
            Triangle (Cr, X - 4.0, 600.0 - H, X + 114.0, 600.0 - H,
                      X + 55.0, 566.0 - H, Rgb (0.7, 0.75, 0.9, 0.5));
            for W in 0 .. 2 loop
               if (I + W) mod 3 /= 0 then
                  Rect (Cr, X + 15.0 + Float (W) * 32.0, 620.0 - H, 14.0, 16.0,
                        Rgb (1.0, 0.85, 0.4, 0.55));
               end if;
            end loop;
         end if;
      end loop;
      --  mid layer pines
      for I in 0 .. 80 loop
         X := Float (I) * 90.0 - Cam * 0.5;
         if X > -60.0 and then X < 860.0 then
            Tree (Cr, X, 610.0, 90.0 + Float ((I * 37) mod 60), False, 0.0);
         end if;
      end loop;
      Rect (Cr, 0.0, 0.0, 800.0, 600.0,
            (if Theme = 3 then Rgb (0.8, 0.85, 0.95, 0.25)
             else Rgb (0.05, 0.05, 0.2, 0.35)));
   end Draw_Backdrop;

   procedure Draw_Plat (Cr : Ctx; I : Positive) is
      P     : Plat renames Plats (I);
      Brick : constant Color :=
        Mix (Rgb (0.5, 0.16, 0.12), Rgb (0.35, 0.22, 0.3), Float (I mod 3) * 0.4);
      Yy    : Float;
      Wx    : Float;
   begin
      case P.Kind is
         when Roof =>
            Rect (Cr, P.X, P.Y, P.W, P.H, Brick);
            Yy := P.Y + 16.0;
            while Yy < 600.0 loop
               Line (Cr, P.X, Yy, P.X + P.W, Yy, 1.0, Mix (Brick, Black, 0.35));
               Yy := Yy + 16.0;
            end loop;
            Wx := P.X + 40.0;
            while Wx < P.X + P.W - 50.0 loop
               Glow (Cr, Wx + 15.0, P.Y + 70.0, 40.0, Rgb (1.0, 0.8, 0.3, 0.25));
               Rect (Cr, Wx, P.Y + 50.0, 30.0, 38.0, Rgb (1.0, 0.85, 0.45));
               Rect (Cr, Wx + 13.5, P.Y + 50.0, 3.0, 38.0, Rgb (0.3, 0.15, 0.1));
               Rect (Cr, Wx, P.Y + 67.0, 30.0, 3.0, Rgb (0.3, 0.15, 0.1));
               Rect (Cr, Wx - 3.0, P.Y + 86.0, 36.0, 5.0, Snow);
               Wx := Wx + 120.0;
            end loop;
            Round_Rect (Cr, P.X - 5.0, P.Y - 9.0, P.W + 10.0, 16.0, 7.0, Snow);
            for K in 0 .. Integer (P.W / 30.0) loop
               Circle (Cr, P.X + Float (K) * 30.0 + 8.0, P.Y + 6.0,
                       4.0 + Float ((K * 7) mod 3), Snow);
            end loop;
         when Ledge =>
            Round_Rect (Cr, P.X, P.Y, P.W, P.H, 4.0, Rgb (0.5, 0.32, 0.15));
            Line (Cr, P.X + 4.0, P.Y + 9.0, P.X + P.W - 4.0, P.Y + 9.0, 1.0,
                  Rgb (0.35, 0.2, 0.1));
            Round_Rect (Cr, P.X - 3.0, P.Y - 6.0, P.W + 6.0, 10.0, 5.0, Snow);
         when Chimney =>
            Rect (Cr, P.X, P.Y, P.W, P.H, Rgb (0.55, 0.2, 0.15));
            Rect (Cr, P.X - 4.0, P.Y, P.W + 8.0, 10.0, Rgb (0.4, 0.14, 0.1));
            Round_Rect (Cr, P.X - 6.0, P.Y - 7.0, P.W + 12.0, 11.0, 5.0, Snow);
      end case;
   end Draw_Plat;

   procedure Draw_Goal (Cr : Ctx) is
      Ready : constant Boolean := Collected >= Need;
      Bob   : constant Float := Sin (T * 3.0) * 5.0;
   begin
      if Ready then
         Glow (Cr, Goal_X + Goal_W / 2.0, Goal_Y + 20.0, 90.0,
               Rgb (1.0, 0.85, 0.3, 0.5));
      end if;
      Rect (Cr, Goal_X, Goal_Y, Goal_W, Goal_H, Rgb (0.85, 0.65, 0.15));
      Rect (Cr, Goal_X - 5.0, Goal_Y, Goal_W + 10.0, 12.0, Rgb (1.0, 0.8, 0.25));
      for K in 0 .. 3 loop
         Line (Cr, Goal_X, Goal_Y + 22.0 + Float (K) * 12.0, Goal_X + Goal_W,
               Goal_Y + 22.0 + Float (K) * 12.0, 1.0, Rgb (0.6, 0.45, 0.1));
      end loop;
      Round_Rect (Cr, Goal_X - 7.0, Goal_Y - 7.0, Goal_W + 14.0, 10.0, 5.0, Snow);
      Star (Cr, Goal_X + Goal_W / 2.0, Goal_Y - 40.0 + Bob, 16.0, 7.0, 5,
            T, (if Ready then Gold else Alpha (Gold, 0.4)));
      if Ready then
         Text_Outlined (Cr, "GOAL", Goal_X + Goal_W / 2.0, Goal_Y - 66.0 + Bob,
                        16.0, Gold);
      end if;
   end Draw_Goal;

   procedure Draw (Cr : Ctx) is
      Bob : Float;
   begin
      Draw_Backdrop (Cr);
      Push (Cr, -Cam, 0.0);
      for I in 1 .. N_Plats loop
         if Plats (I).X + Plats (I).W > Cam - 20.0
           and then Plats (I).X < Cam + 820.0
         then
            Draw_Plat (Cr, I);
         end if;
      end loop;
      Draw_Goal (Cr);
      for I in 1 .. N_Gifts loop
         if not Gift_Taken (I) then
            Bob := Sin (T * 3.0 + Float (I)) * 3.0;
            Glow (Cr, Gift_Pos (I).X, Gift_Pos (I).Y + Bob, 26.0,
                  Rgb (1.0, 0.9, 0.5, 0.3));
            Present (Cr, Gift_Pos (I).X, Gift_Pos (I).Y + Bob, 24.0,
                     Box_Colors (I mod 4), Gold);
         end if;
      end loop;
      for I in 1 .. N_Men loop
         if Men (I).Alive then
            Snowman (Cr, Men (I).X, Defs (I).Ground, 0.95, T * 4.0 + Float (I));
         end if;
      end loop;
      for B of Balls loop
         if B.Active then
            Circle (Cr, B.X, B.Y, 6.0, Snow);
            Circle (Cr, B.X + 1.5, B.Y + 1.5, 3.0, Rgb (0.8, 0.85, 0.95));
         end if;
      end loop;
      if Stat /= Died
        and then (Invuln <= 0.0 or else Sin (T * 30.0) > 0.0)
      then
         Santa (Cr, PX + PW / 2.0, PY + PH, Facing, Walk, not On_Ground);
      end if;
      Effects.Draw (Cr);
      Pop (Cr);
      Effects.Snow_Draw (Cr, 0.8);
      if Theme = 3 then
         --  blizzard: a second, faster snow layer
         Push (Cr, Wrap (T * 160.0, 800.0) - 800.0, 0.0);
         Effects.Snow_Draw (Cr, 0.7);
         Pop (Cr);
         Push (Cr, Wrap (T * 160.0, 800.0), 0.0);
         Effects.Snow_Draw (Cr, 0.7);
         Pop (Cr);
      end if;
      if Hint_T > 0.0 then
         Text_Outlined (Cr, "Collect " & Img (Need - Collected)
                        & " more presents first!", 400.0, 120.0, 22.0, White);
      end if;
   end Draw;

end Stage_Rooftop;
