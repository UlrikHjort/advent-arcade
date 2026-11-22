--  Chimney Drop - fly the sleigh over the village and drop presents down
--  the chimneys. Presents keep the sleigh's forward speed, so you have to
--  lead your drops. Smoking chimneys burn presents; balloons and frost
--  bats must be avoided. Later days add wind.
with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;
with Gfx;     use Gfx;
with Input;   use Input;
with Effects;
with Session; use Session;
with Util;    use Util;
with Sound;

package body Stage_Drop is

   Ground_Y : constant Float := 560.0;
   Gravity  : constant Float := 520.0;
   Scale    : constant Float := 0.55;

   Goals    : constant array (1 .. 4) of Natural := (8, 10, 13, 16);
   Times    : constant array (1 .. 4) of Float := (80.0, 85.0, 90.0, 95.0);

   type House is record
      Active      : Boolean := False;
      X, W, Top   : Float := 0.0;   --  world x, width, wall top
      Cx          : Float := 0.0;   --  chimney left edge (world)
      Smoking     : Boolean := False;
      Delivered   : Boolean := False;
      Tint        : Natural := 0;
   end record;
   Houses : array (1 .. 24) of House;

   type Gift is record
      Active       : Boolean := False;
      X, Y, Vx, Vy : Float := 0.0;   --  world coordinates
      Col          : Natural := 0;
   end record;
   Gifts : array (1 .. 8) of Gift;

   type Hazard_Kind is (Balloon, Bat);
   type Hazard is record
      Active    : Boolean := False;
      Kind      : Hazard_Kind := Balloon;
      X, Y, Vx  : Float := 0.0;   --  world x
      Base_Y, T : Float := 0.0;
   end record;
   Hazards : array (1 .. 16) of Hazard;

   type Shot is record
      Active : Boolean := False;
      X, Y   : Float := 0.0;   --  world coordinates
      Life   : Float := 0.0;
   end record;
   Shots : array (1 .. 12) of Shot;
   Shot_Speed : constant Float := 560.0;   --  relative to the sleigh

   Box_Colors : constant array (0 .. 3) of Color :=
     (Red, Green, Rgb (0.2, 0.4, 0.9), Rgb (0.7, 0.2, 0.8));

   Lvl        : Positive := 1;
   Goal       : Natural := 10;
   Got        : Natural := 0;
   Misses     : Natural := 0;
   Cam        : Float := 0.0;   --  world x of the screen's left edge
   SX         : constant Float := 170.0;   --  sleigh screen x
   SY         : Float := 150.0;
   Speed      : Float := 200.0;
   Wind       : Float := 0.0;
   Next_House : Float := 0.0;
   Next_Haz   : Float := 0.0;
   Drop_T     : Float := 0.0;
   Fire_T     : Float := 0.0;
   Invuln     : Float := 0.0;
   Timer      : Float := 0.0;
   T          : Float := 0.0;
   Col_Next   : Natural := 0;
   Stat       : Stage_Status := Running;

   function Roof_Y (H : House; X : Float) return Float is
      --  y of the roof surface at world x (pointed roof), or Ground_Y
      Mid  : constant Float := H.X + H.W / 2.0;
      Half : constant Float := H.W / 2.0 + 12.0;
   begin
      if abs (X - Mid) > Half then
         return Ground_Y;
      end if;
      return H.Top - 55.0 * (1.0 - abs (X - Mid) / Half);
   end Roof_Y;

   procedure Spawn_Houses is
      W, Top : Float;
   begin
      while Next_House < Cam + 1100.0 loop
         W := Rnd (130.0, 210.0);
         Top := Rnd (340.0, 450.0);
         for H of Houses loop
            if not H.Active then
               H := (Active => True, X => Next_House, W => W, Top => Top,
                     Cx => Next_House + W * 0.62,
                     Smoking => Rnd < 0.1 + 0.05 * Float (Lvl),
                     Delivered => False, Tint => Rnd_Int (0, 3));
               exit;
            end if;
         end loop;
         Next_House := Next_House + W + Rnd (50.0, 140.0);
      end loop;
   end Spawn_Houses;

   procedure Spawn_Hazards is
   begin
      while Next_Haz < Cam + 1000.0 loop
         for Hz of Hazards loop
            if not Hz.Active then
               if Rnd < 0.55 then
                  Hz := (True, Balloon, Next_Haz, 0.0, -20.0,
                         Rnd (90.0, 290.0), Rnd * 6.0);
               else
                  Hz := (True, Bat, Next_Haz, 0.0, -90.0 - 20.0 * Float (Lvl),
                         Rnd (80.0, 300.0), Rnd * 6.0);
               end if;
               Hz.Y := Hz.Base_Y;
               exit;
            end if;
         end loop;
         Next_Haz := Next_Haz + (Rnd (420.0, 700.0) - 60.0 * Float (Lvl)) / Speed_Factor;
      end loop;
   end Spawn_Hazards;

   procedure Start (Level : Positive) is
   begin
      Lvl := Positive'Min (Level, 4);
      Goal := Quota (Goals (Lvl));
      Timer := Times (Lvl) * Time_Factor;
      Misses := 0;
      for H of Houses loop
         H.Active := False;
      end loop;
      for G of Gifts loop
         G.Active := False;
      end loop;
      for Hz of Hazards loop
         Hz.Active := False;
      end loop;
      for S of Shots loop
         S.Active := False;
      end loop;
      Got := 0;
      Cam := 0.0;
      SY := 150.0;
      Speed := 200.0;
      Next_House := 350.0;
      Next_Haz := 1300.0;
      Invuln := 0.0;
      T := 0.0;
      Stat := Running;
      Spawn_Houses;
   end Start;

   procedure Respawn is
   begin
      for Hz of Hazards loop
         if Hz.Active and then Hz.X - Cam < 700.0 then
            Hz.Active := False;
         end if;
      end loop;
      for G of Gifts loop
         G.Active := False;
      end loop;
      SY := 150.0;
      Invuln := 2.5;
      Timer := Float'Max (Timer, 40.0);
      Stat := Running;
   end Respawn;

   function Status return Stage_Status is (Stat);

   function Progress return String is
     ("Delivered " & Img (Got) & "/" & Img (Goal) & "   Time "
      & Img (Integer (Float'Ceiling (Float'Max (0.0, Timer)))));

   function Goal_Text return String is
     ("Drop " & Img (Goal) & " presents down the chimneys - not the smoking ones!");

   function Perfect return Boolean is (Misses <= 2);
   function Perfect_Text return String is ("Miss no more than 2 presents");

   procedure Crash is
   begin
      if Stat = Running then
         Stat := Died;
         Effects.Burst (SX + Cam, SY, Red, 30);
         Effects.Burst (SX + Cam, SY, Gold, 20);
      end if;
   end Crash;

   procedure Update (Dt : Float) is
      Old_Y : Float;
      Hit   : Boolean;
   begin
      T := T + Dt;
      if Stat /= Running then
         return;
      end if;
      if Invuln > 0.0 then
         Invuln := Invuln - Dt;
      end if;
      Timer := Timer - Dt;
      if Timer <= 0.0 then
         Effects.Popup (Cam + 400.0, 300.0, "OUT OF TIME!", White);
         Crash;
         return;
      end if;

      --  wind picks up on later days
      Wind := (if Lvl >= 2 then Float (Lvl - 1) * 45.0 * Sin (T * 0.35) else 0.0);

      --  controls: up/down altitude, left/right speed
      if Held (K_Up) then
         SY := SY - 170.0 * Dt;
      end if;
      if Held (K_Down) then
         SY := SY + 170.0 * Dt;
      end if;
      SY := Clamp (SY, 70.0, 300.0);
      if Held (K_Right) then
         Speed := Float'Min (330.0, Speed + 200.0 * Dt);
      elsif Held (K_Left) then
         Speed := Float'Max (110.0, Speed - 200.0 * Dt);
      end if;
      Cam := Cam + Speed * Dt;

      --  drop a present from the sack
      --  fire candy canes forward (hold for auto-fire)
      Fire_T := Fire_T - Dt;
      if Held_Exact (K_Fire) and then Fire_T <= 0.0 then
         for S of Shots loop
            if not S.Active then
               S := (True, Cam + SX + 118.0, SY - 6.0, 0.0);
               Fire_T := 0.22;
               Sound.Play (Sound.Shoot);
               exit;
            end if;
         end loop;
      end if;
      for S of Shots loop
         if S.Active then
            S.X := S.X + (Speed + Shot_Speed) * Dt;
            S.Life := S.Life + Dt;
            if S.X > Cam + 840.0 or else S.Life > 1.5 then
               S.Active := False;
            else
               for Hz of Hazards loop
                  if Hz.Active
                    and then abs (Hz.X - S.X) < (if Hz.Kind = Balloon then 22.0 else 18.0)
                    and then abs (Hz.Y - S.Y) < (if Hz.Kind = Balloon then 24.0 else 16.0)
                  then
                     Hz.Active := False;
                     S.Active := False;
                     Add_Score ((if Hz.Kind = Balloon then 100 else 150));
                     Effects.Popup (Hz.X, Hz.Y - 20.0,
                                    (if Hz.Kind = Balloon then "+100" else "+150"));
                     Effects.Burst (Hz.X, Hz.Y,
                                    (if Hz.Kind = Balloon then Rgb (0.3, 0.7, 0.3) else Ice),
                                    22, 200.0, 150.0);
                     Sound.Play (Sound.Explode);
                     exit;
                  end if;
               end loop;
            end if;
         end if;
      end loop;

      Drop_T := Drop_T - Dt;
      if Pressed_Exact (K_Action) and then Drop_T <= 0.0 then
         for G of Gifts loop
            if not G.Active then
               G := (True, Cam + SX - 8.0, SY + 6.0, Speed, 0.0, Col_Next mod 4);
               Col_Next := Col_Next + 1;
               Drop_T := 0.3;
               Sound.Play (Sound.Throw);
               exit;
            end if;
         end loop;
      end if;

      Spawn_Houses;
      Spawn_Hazards;
      for H of Houses loop
         if H.Active and then H.X + H.W < Cam - 100.0 then
            H.Active := False;
         end if;
      end loop;

      --  falling presents
      for G of Gifts loop
         if G.Active then
            Old_Y := G.Y;
            G.Vx := G.Vx + Wind * Dt;
            G.Vy := G.Vy + Gravity * Dt;
            G.X := G.X + G.Vx * Dt;
            G.Y := G.Y + G.Vy * Dt;
            Hit := False;
            for H of Houses loop
               exit when Hit;
               if H.Active then
                  --  through the chimney opening?
                  if Old_Y < H.Top - 62.0 and then G.Y >= H.Top - 62.0
                    and then G.X > H.Cx + 3.0 and then G.X < H.Cx + 31.0
                  then
                     Hit := True;
                     if H.Smoking then
                        Misses := Misses + 1;
                        Effects.Burst (G.X, G.Y, Orange, 20);
                        Effects.Popup (G.X, G.Y - 20.0, "TOO HOT!", Orange);
                        Sound.Play (Sound.Splat);
                     elsif H.Delivered then
                        Misses := Misses + 1;
                        Effects.Popup (G.X, G.Y - 20.0, "ALREADY GOT ONE", White);
                        Sound.Play (Sound.Splat);
                     else
                        H.Delivered := True;
                        Got := Got + 1;
                        Add_Score (500);
                        Sound.Play (Sound.Deliver);
                        Effects.Burst (G.X, G.Y, Gold, 25);
                        Effects.Popup (G.X, G.Y - 25.0, "+500");
                        if Got >= Goal then
                           Stat := Cleared;
                           return;
                        end if;
                     end if;
                  elsif (G.X >= H.Cx and then G.X <= H.Cx + 34.0
                         and then G.Y >= H.Top - 62.0 and then G.Y < H.Top)
                    or else (G.Y >= Roof_Y (H, G.X) and then G.Y < Ground_Y)
                  then
                     --  hit the chimney side or the roof: a missed delivery
                     Hit := True;
                     Misses := Misses + 1;
                     Effects.Burst (G.X, G.Y, Box_Colors (G.Col), 10, 100.0);
                     Sound.Play (Sound.Splat);
                  end if;
               end if;
            end loop;
            if not Hit and then G.Y >= Ground_Y then
               Hit := True;
               Misses := Misses + 1;
               Effects.Burst (G.X, Ground_Y, Snow, 12, 100.0);
               Sound.Play (Sound.Splat);
            end if;
            if Hit then
               G.Active := False;
            end if;
         end if;
      end loop;

      --  hazards
      for Hz of Hazards loop
         if Hz.Active then
            Hz.T := Hz.T + Dt;
            Hz.X := Hz.X + Hz.Vx * Dt;
            Hz.Y := Hz.Base_Y + (if Hz.Kind = Balloon then 25.0 * Sin (Hz.T * 1.2)
                                 else 45.0 * Sin (Hz.T * 3.0));
            if Hz.X < Cam - 100.0 then
               Hz.Active := False;
            elsif Invuln <= 0.0 then
               declare
                  Sx_W : constant Float := Cam + SX;
                  R    : constant Float := (if Hz.Kind = Balloon then 20.0 else 14.0);
               begin
                  --  sleigh body box and reindeer box
                  if Overlap (Hz.X - R, Hz.Y - R, 2.0 * R, 2.0 * R,
                              Sx_W - 25.0, SY - 28.0, 41.0, 39.0)
                    or else Overlap (Hz.X - R, Hz.Y - R, 2.0 * R, 2.0 * R,
                                     Sx_W + 31.0, SY - 15.0, 84.0, 22.0)
                  then
                     Hz.Active := False;
                     Sound.Play (Sound.Crash);
                     Crash;
                     return;
                  end if;
               end;
            end if;
         end if;
      end loop;
   end Update;

   ---------------------------------------------------------------------

   procedure Draw_House (Cr : Ctx; H : House) is
      X    : constant Float := H.X - Cam;
      Wall : constant Color :=
        (case H.Tint is
            when 0 => Rgb (0.55, 0.25, 0.2), when 1 => Rgb (0.3, 0.35, 0.5),
            when 2 => Rgb (0.5, 0.4, 0.25), when others => Rgb (0.35, 0.45, 0.35));
      Lit  : constant Color :=
        (if H.Delivered then Rgb (1.0, 0.85, 0.4) else Rgb (0.25, 0.22, 0.3));
      Cx   : constant Float := H.Cx - Cam;
   begin
      Rect (Cr, X, H.Top, H.W, Ground_Y - H.Top + 2.0, Wall);
      --  windows (light up when a present is delivered)
      for K in 0 .. Integer (H.W / 55.0) - 1 loop
         if H.Delivered then
            Glow (Cr, X + 30.0 + Float (K) * 55.0, H.Top + 45.0, 35.0,
                  Rgb (1.0, 0.8, 0.3, 0.4));
         end if;
         Rect (Cr, X + 18.0 + Float (K) * 55.0, H.Top + 28.0, 24.0, 30.0, Lit);
         Rect (Cr, X + 29.0 + Float (K) * 55.0, H.Top + 28.0, 2.0, 30.0, Wall);
      end loop;
      Rect (Cr, X + H.W / 2.0 - 14.0, Ground_Y - 44.0, 28.0, 44.0,
            Rgb (0.3, 0.15, 0.08));
      if H.Delivered then
         Circle (Cr, X + H.W / 2.0, Ground_Y - 34.0, 7.0, Dark_Green);
         Circle (Cr, X + H.W / 2.0, Ground_Y - 34.0, 3.0, Red);
      end if;
      --  chimney (drawn before the roof so the roof covers its base)
      Rect (Cr, Cx, H.Top - 62.0, 34.0, 62.0, Rgb (0.55, 0.2, 0.15));
      Rect (Cr, Cx - 3.0, H.Top - 62.0, 40.0, 8.0, Rgb (0.4, 0.14, 0.1));
      Round_Rect (Cr, Cx - 4.0, H.Top - 67.0, 42.0, 7.0, 3.0, Snow);
      if H.Smoking then
         for K in 0 .. 3 loop
            declare
               Ph : constant Float := Wrap (T * 0.8 + Float (K) * 0.25, 1.0);
            begin
               Circle (Cr, Cx + 17.0 + Sin (Ph * 6.0 + Float (K)) * 6.0,
                       H.Top - 70.0 - Ph * 70.0, 6.0 + Ph * 10.0,
                       Rgb (0.5, 0.5, 0.55, 0.6 * (1.0 - Ph)));
            end;
         end loop;
         Glow (Cr, Cx + 17.0, H.Top - 64.0, 16.0, Rgb (1.0, 0.5, 0.1, 0.6));
      elsif not H.Delivered then
         --  a gentle marker for open chimneys
         Triangle (Cr, Cx + 9.0, H.Top - 92.0 + Sin (T * 5.0) * 3.0,
                   Cx + 25.0, H.Top - 92.0 + Sin (T * 5.0) * 3.0,
                   Cx + 17.0, H.Top - 80.0 + Sin (T * 5.0) * 3.0,
                   Alpha (Gold, 0.8));
      end if;
      --  pointed snowy roof
      Triangle (Cr, X - 12.0, H.Top + 2.0, X + H.W + 12.0, H.Top + 2.0,
                X + H.W / 2.0, H.Top - 55.0, Rgb (0.35, 0.12, 0.1));
      Triangle (Cr, X - 8.0, H.Top - 2.0, X + H.W + 8.0, H.Top - 2.0,
                X + H.W / 2.0, H.Top - 55.0, Snow);
   end Draw_House;

   procedure Draw (Cr : Ctx) is
      X : Float;
   begin
      Theme_Sky (Cr, (case Lvl is when 1 => 1, when 2 => 2, when 3 => 3,
                                  when others => 4), T);
      if Lvl /= 3 then
         Moon (Cr, 620.0, 90.0, 38.0);
      end if;
      --  distant hills and trees
      for I in 0 .. 12 loop
         X := Wrap (Float (I) * 160.0 - Cam * 0.2, 1120.0) - 160.0;
         Ellipse (Cr, X, 560.0, 140.0, 90.0, Rgb (0.7, 0.75, 0.88));
      end loop;
      for I in 0 .. 20 loop
         X := Wrap (Float (I) * 70.0 - Cam * 0.4, 1400.0) - 100.0;
         Tree (Cr, X, 565.0, 60.0 + Float ((I * 37) mod 40), False, 0.0);
      end loop;
      Rect (Cr, 0.0, Ground_Y, 800.0, 40.0, Snow);

      for H of Houses loop
         if H.Active and then H.X - Cam < 820.0 and then H.X + H.W - Cam > -40.0 then
            Draw_House (Cr, H);
         end if;
      end loop;

      for Hz of Hazards loop
         if Hz.Active then
            X := Hz.X - Cam;
            case Hz.Kind is
               when Balloon =>
                  Line (Cr, X, Hz.Y + 20.0, X, Hz.Y + 40.0, 1.0, Grey);
                  Rect (Cr, X - 7.0, Hz.Y + 38.0, 14.0, 10.0, Brown);
                  Circle (Cr, X, Hz.Y, 20.0, Rgb (0.3, 0.7, 0.3));
                  Circle (Cr, X - 6.0, Hz.Y - 3.0, 3.0, Rgb (1.0, 0.2, 0.1));
                  Circle (Cr, X + 6.0, Hz.Y - 3.0, 3.0, Rgb (1.0, 0.2, 0.1));
                  Line (Cr, X - 6.0, Hz.Y + 8.0, X + 6.0, Hz.Y + 8.0, 2.0,
                        Rgb (0.1, 0.25, 0.05));
                  Ellipse (Cr, X - 8.0, Hz.Y - 10.0, 4.0, 6.0, Alpha (White, 0.4));
               when Bat =>
                  declare
                     F : constant Float := Sin (Hz.T * 18.0) * 8.0;
                  begin
                     Triangle (Cr, X, Hz.Y, X - 22.0, Hz.Y - F, X - 10.0, Hz.Y + 6.0, Ice);
                     Triangle (Cr, X, Hz.Y, X + 22.0, Hz.Y - F, X + 10.0, Hz.Y + 6.0, Ice);
                     Circle (Cr, X, Hz.Y, 8.0, Rgb (0.4, 0.6, 0.9));
                     Circle (Cr, X - 3.0, Hz.Y - 2.0, 1.8, Rgb (1.0, 0.2, 0.2));
                     Circle (Cr, X + 3.0, Hz.Y - 2.0, 1.8, Rgb (1.0, 0.2, 0.2));
                  end;
            end case;
         end if;
      end loop;

      for G of Gifts loop
         if G.Active then
            Present (Cr, G.X - Cam, G.Y, 16.0, Box_Colors (G.Col), Gold);
         end if;
      end loop;

      for S of Shots loop
         if S.Active then
            X := S.X - Cam;
            Glow (Cr, X, S.Y, 10.0, Rgb (1.0, 0.6, 0.6, 0.5));
            Line (Cr, X - 9.0, S.Y, X + 9.0, S.Y, 5.0, White);
            Line (Cr, X - 5.0, S.Y - 2.0, X - 2.0, S.Y + 2.0, 2.0, Red);
            Line (Cr, X + 1.0, S.Y - 2.0, X + 4.0, S.Y + 2.0, 2.0, Red);
         end if;
      end loop;

      --  aiming guide on the early days: where a present would land
      if (Lvl <= 2 or else Difficulty = Easy) and then Stat = Running then
         declare
            Gx : Float := Cam + SX - 8.0;
            Gy : Float := SY + 6.0;
            Vx : Float := Speed;
            Vy : Float := 0.0;
         begin
            for K in 1 .. 40 loop
               Vx := Vx + Wind * 0.05;
               Vy := Vy + Gravity * 0.05;
               Gx := Gx + Vx * 0.05;
               Gy := Gy + Vy * 0.05;
               exit when Gy > Ground_Y;
               if K mod 2 = 0 then
                  Circle (Cr, Gx - Cam, Gy, 2.4, Alpha (Gold, 0.6));
               end if;
            end loop;
         end;
      end if;

      if Stat /= Died and then (Invuln <= 0.0 or else Sin (T * 30.0) > 0.0) then
         Sleigh_Side (Cr, SX, SY, Scale, T);
      end if;
      Push (Cr, -Cam, 0.0);
      Effects.Draw (Cr);
      Pop (Cr);
      Effects.Snow_Draw (Cr, (if Lvl = 3 then 1.0 else 0.5));

      if abs Wind > 8.0 then
         Text_Outlined (Cr, (if Wind > 0.0 then "WIND >>" else "<< WIND"),
                        400.0, 70.0, 16.0, Ice);
      end if;
      if Timer < 10.0 and then Stat = Running and then Sin (T * 10.0) > 0.0 then
         Text_Outlined (Cr, "HURRY!", 400.0, 120.0, 30.0, Red, Center, White);
      end if;
   end Draw;

end Stage_Drop;
