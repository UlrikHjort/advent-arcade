--  Cookie Maze - a maze chase in Santa's gingerbread workshop.
with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;
with Gfx;     use Gfx;
with Input;   use Input;
with Effects;
with Session; use Session;
with Util;    use Util;
with Sound;

package body Stage_Maze is

   Cols  : constant := 25;
   Rows  : constant := 17;
   Tile  : constant Float := 30.0;
   Off_X : constant Float := 25.0;
   Off_Y : constant Float := 52.0;

   --  Left half (13 columns incl. the centre); the right half is mirrored.
   --  # wall  . cookie  o candy cane  G frost sprite house  - house gate
   Layouts : constant array (1 .. 4, 0 .. Rows - 1) of String (1 .. 13) :=
     (1 => ("#############",
       "#o...........",
       "#.###.#.###.#",
       "#...........#",
       "#.###.#.#####",
       "#.....#...#..",
       "#####.###.#.#",
       "#####.#.....-",
       "......#.#GGGG",
       "#####.#.#####",
       "#####.#......",
       "#.......###.#",
       "#.###.#.....#",
       "#o..#.#.#.###",
       "#...#...#....",
       "#.....#####..",
       "#############"),
      2 => ("#############",
       "#o....#......",
       "#.###.#.##.##",
       "#...........#",
       "#.#.###.###.#",
       "#.....#.....#",
       "#####.###.#.#",
       "#####.#.....-",
       "......#.#GGGG",
       "#####.#.#####",
       "#####.#......",
       "#...#...#...#",
       "#.#.#.#.#.###",
       "#o#...#.....#",
       "#.###.#####.#",
       "#............",
       "#############"),
      3 => ("#############",
       "#o.......#...",
       "#.#.####.#.##",
       "#.#..........",
       "#.#.#.###.###",
       "#...#........",
       "#####.###.#.#",
       "#####.#.....-",
       "......#.#GGGG",
       "#####.#.#####",
       "#####.#......",
       "#.....#.###.#",
       "#.###.#.....#",
       "#o..#...###..",
       "#.....#...#.#",
       "#....###.....",
       "#############"),
      4 => ("#############",
       "#o...........",
       "#.##.###.###.",
       "#.........#..",
       "#.##.##.#.#.#",
       "#.......#....",
       "#####.###.#.#",
       "#####.#.....-",
       "......#.#GGGG",
       "#####.#.#####",
       "#####.#......",
       "#.........#.#",
       "#.#.###.#.#.#",
       "#o..#...#....",
       "#..##.###.###",
       "#............",
       "#############"));

   Map : array (0 .. Rows - 1, 0 .. Cols - 1) of Character;

   type Dir_T is (None, Up, Down, Left, Right);
   DX  : constant array (Dir_T) of Integer := (0, 0, 0, -1, 1);
   DY  : constant array (Dir_T) of Integer := (0, -1, 1, 0, 0);
   Opp : constant array (Dir_T) of Dir_T := (None, Down, Up, Right, Left);

   type Mover is record
      Col, Row : Integer := 0;
      Dir      : Dir_T := None;
      Off      : Float := 0.0;
   end record;

   type Ghost_Mode is (In_House, Leaving, Chase, Scared, Eaten);
   type Ghost is record
      M        : Mover;
      Mode     : Ghost_Mode := In_House;
      Wait     : Float := 0.0;
      Home_Col : Integer := 12;
      Tint     : Color;
   end record;

   Ghost_Colors : constant array (1 .. 4) of Color :=
     (Rgb (0.4, 0.9, 1.0), Rgb (0.78, 0.58, 1.0), Rgb (0.5, 1.0, 0.75),
      Rgb (0.9, 0.95, 1.0));
   Home_Cols : constant array (1 .. 4) of Integer := (10, 11, 13, 14);
   Waits     : constant array (1 .. 4) of Float := (0.3, 2.5, 5.0, 7.5);

   Player       : Mover;
   Want, Facing : Dir_T := None;
   Ghosts       : array (1 .. 4) of Ghost;
   Fright_T     : Float := 0.0;
   Chain        : Natural := 0;
   Sprites_Eaten : Natural := 0;
   Left_Count   : Natural := 0;
   Ready_T      : Float := 0.0;
   Cycle_T      : Float := 0.0;
   Mouth_T, T   : Float := 0.0;
   Stat         : Stage_Status := Running;
   Lvl          : Positive := 1;
   Fright_Time  : constant array (1 .. 4) of Float := (7.0, 6.0, 5.0, 4.0);
   Chase_Speed  : constant array (1 .. 4) of Float := (5.0, 5.3, 5.6, 5.9);

   function Wrap_Col (C : Integer) return Integer is (C mod Cols);

   function At_Tile (C, R : Integer) return Character is
     (if R < 0 or else R >= Rows then '#' else Map (R, Wrap_Col (C)));

   function Player_Ok (C, R : Integer) return Boolean is
     (At_Tile (C, R) /= '#' and then At_Tile (C, R) /= 'G');

   function Ghost_Ok (G : Ghost; C, R : Integer) return Boolean is
     (At_Tile (C, R) /= '#'
      and then (At_Tile (C, R) /= 'G' or else G.Mode in Leaving | Eaten));

   function Pix_X (M : Mover) return Float is
     (Off_X + (Float (M.Col) + 0.5 + Float (DX (M.Dir)) * M.Off) * Tile);
   function Pix_Y (M : Mover) return Float is
     (Off_Y + (Float (M.Row) + 0.5 + Float (DY (M.Dir)) * M.Off) * Tile);

   procedure Reverse_Dir (M : in out Mover) is
   begin
      if M.Dir /= None then
         M.Col := Wrap_Col (M.Col + DX (M.Dir));
         M.Row := M.Row + DY (M.Dir);
         M.Off := 1.0 - M.Off;
         M.Dir := Opp (M.Dir);
      end if;
   end Reverse_Dir;

   procedure Reset_Actors is
   begin
      Player := (Col => 12, Row => 10, Dir => None, Off => 0.0);
      Want := None;
      Facing := Left;
      for I in Ghosts'Range loop
         Ghosts (I) := (M => (Col => Home_Cols (I), Row => 8, Dir => None, Off => 0.0),
                        Mode => In_House, Wait => Waits (I),
                        Home_Col => Home_Cols (I), Tint => Ghost_Colors (I));
      end loop;
      Fright_T := 0.0;
      Ready_T := 1.6;
      Cycle_T := 0.0;
   end Reset_Actors;

   procedure Start (Level : Positive) is
   begin
      Lvl := Positive'Min (Level, 4);
      Left_Count := 0;
      for R in 0 .. Rows - 1 loop
         for C in 0 .. Cols - 1 loop
            if C <= 12 then
               Map (R, C) := Layouts (Lvl, R) (C + 1);
            else
               Map (R, C) := Layouts (Lvl, R) (24 - C + 1);
            end if;
            if Map (R, C) = '.' or else Map (R, C) = 'o' then
               Left_Count := Left_Count + 1;
            end if;
         end loop;
      end loop;
      --  no cookie under the player's start
      Map (10, 12) := ' ';
      Left_Count := Left_Count - 1;
      Reset_Actors;
      Sprites_Eaten := 0;
      T := 0.0;
      Stat := Running;
   end Start;

   procedure Respawn is
   begin
      Reset_Actors;
      Stat := Running;
   end Respawn;

   function Status return Stage_Status is (Stat);

   function Progress return String is ("Cookies left " & Img (Left_Count));

   function Perfect return Boolean is (Sprites_Eaten >= 4);
   function Perfect_Text return String is ("Catch 4 frost sprites");

   function Goal_Text return String is
     ("Eat all " & Img (Left_Count) & " cookies! Candy canes let you chase the frost sprites.");

   procedure Eat (C, R : Integer) is
      Ch : constant Character := At_Tile (C, R);
   begin
      if Ch = '.' then
         Map (R, Wrap_Col (C)) := ' ';
         Left_Count := Left_Count - 1;
         Add_Score (10);
         Sound.Play (Sound.Chomp);
      elsif Ch = 'o' then
         Map (R, Wrap_Col (C)) := ' ';
         Left_Count := Left_Count - 1;
         Add_Score (50);
         Sound.Play (Sound.Power);
         Fright_T := Fright_Time (Lvl) * Time_Factor;
         Chain := 0;
         Effects.Burst (Pix_X (Player), Pix_Y (Player), Red, 20);
         for G of Ghosts loop
            if G.Mode = Chase then
               G.Mode := Scared;
               Reverse_Dir (G.M);
            end if;
         end loop;
      end if;
      if Left_Count = 0 then
         Stat := Cleared;
         Effects.Burst (Pix_X (Player), Pix_Y (Player), Gold, 60, 260.0);
      end if;
   end Eat;

   procedure Update_Player (Dt : Float) is
      P : Mover renames Player;
   begin
      if Held (K_Left) then
         Want := Left;
      elsif Held (K_Right) then
         Want := Right;
      elsif Held (K_Up) then
         Want := Up;
      elsif Held (K_Down) then
         Want := Down;
      end if;

      if P.Dir /= None and then Want = Opp (P.Dir) then
         Reverse_Dir (P);
      end if;
      if P.Dir = None and then Want /= None
        and then Player_Ok (P.Col + DX (Want), P.Row + DY (Want))
      then
         P.Dir := Want;
         P.Off := 0.0;
      end if;
      if P.Dir /= None then
         Facing := P.Dir;
         Mouth_T := Mouth_T + Dt;
         P.Off := P.Off + 6.5 * Dt;
         while P.Off >= 1.0 loop
            P.Off := P.Off - 1.0;
            P.Col := Wrap_Col (P.Col + DX (P.Dir));
            P.Row := P.Row + DY (P.Dir);
            Eat (P.Col, P.Row);
            if Want /= None and then Want /= P.Dir
              and then Player_Ok (P.Col + DX (Want), P.Row + DY (Want))
            then
               P.Dir := Want;
            elsif not Player_Ok (P.Col + DX (P.Dir), P.Row + DY (P.Dir)) then
               P.Dir := None;
               P.Off := 0.0;
               exit;
            end if;
         end loop;
      end if;
   end Update_Player;

   procedure Choose (G : in out Ghost; Idx : Positive) is
      Tc, Tr     : Integer;
      Best       : Dir_T := None;
      Best_D     : Integer := Integer'Last;
      Nc, Nr, Dd : Integer;
      Options    : array (1 .. 4) of Dir_T;
      N          : Natural := 0;
      Scatter    : constant Boolean := Wrap (Cycle_T, 26.0) < 6.0;
   begin
      --  pick a target tile
      case G.Mode is
         when Leaving =>
            Tc := 12;
            Tr := 7;
         when Eaten =>
            Tc := 12;
            Tr := 8;
         when others =>
            if Scatter then
               Tc := (if Idx mod 2 = 1 then 24 else 0);
               Tr := (if Idx <= 2 then 0 else 16);
            else
               case Idx is
                  when 1 =>
                     Tc := Player.Col;
                     Tr := Player.Row;
                  when 2 =>
                     Tc := Player.Col + 4 * DX (Facing);
                     Tr := Player.Row + 4 * DY (Facing);
                  when 3 =>
                     if abs (G.M.Col - Player.Col) + abs (G.M.Row - Player.Row) > 7 then
                        Tc := Player.Col;
                        Tr := Player.Row;
                     else
                        Tc := 1;
                        Tr := 15;
                     end if;
                  when others =>
                     Tc := 2 * (Player.Col + 2 * DX (Facing)) - Ghosts (1).M.Col;
                     Tr := 2 * (Player.Row + 2 * DY (Facing)) - Ghosts (1).M.Row;
               end case;
            end if;
      end case;

      for D in Up .. Right loop
         if (D /= Opp (G.M.Dir) or else G.M.Dir = None)
           and then Ghost_Ok (G, G.M.Col + DX (D), G.M.Row + DY (D))
         then
            N := N + 1;
            Options (N) := D;
         end if;
      end loop;
      if N = 0 then
         --  dead end: turn around
         if G.M.Dir /= None
           and then Ghost_Ok (G, G.M.Col + DX (Opp (G.M.Dir)), G.M.Row + DY (Opp (G.M.Dir)))
         then
            G.M.Dir := Opp (G.M.Dir);
         else
            G.M.Dir := None;
         end if;
         return;
      end if;
      if G.Mode = Scared then
         G.M.Dir := Options (Rnd_Int (1, N));
         return;
      end if;
      for I in 1 .. N loop
         Nc := G.M.Col + DX (Options (I));
         Nr := G.M.Row + DY (Options (I));
         Dd := (Nc - Tc) ** 2 + (Nr - Tr) ** 2;
         if Dd < Best_D then
            Best_D := Dd;
            Best := Options (I);
         end if;
      end loop;
      G.M.Dir := Best;
   end Choose;

   procedure Update_Ghost (G : in out Ghost; Idx : Positive; Dt : Float) is
      Speed : Float;
   begin
      case G.Mode is
         when In_House =>
            G.Wait := G.Wait - Dt;
            if G.Wait <= 0.0 then
               G.Mode := Leaving;
               G.M.Dir := None;
               G.M.Off := 0.0;
            end if;
            return;
         when Leaving => Speed := 4.0;
         when Chase   => Speed := Chase_Speed (Lvl) * Speed_Factor;
         when Scared  => Speed := 3.3;
         when Eaten   => Speed := 11.0;
      end case;
      if At_Tile (G.M.Col, G.M.Row) = '.' or else At_Tile (G.M.Col, G.M.Row) = ' ' then
         if G.M.Row = 8 and then (G.M.Col < 6 or else G.M.Col > 18) then
            Speed := Speed * 0.6;   --  slow in the tunnel
         end if;
      end if;
      if G.M.Dir = None then
         Choose (G, Idx);
         if G.M.Dir = None then
            return;
         end if;
      end if;
      G.M.Off := G.M.Off + Speed * Dt;
      while G.M.Off >= 1.0 loop
         G.M.Off := G.M.Off - 1.0;
         G.M.Col := Wrap_Col (G.M.Col + DX (G.M.Dir));
         G.M.Row := G.M.Row + DY (G.M.Dir);
         if G.Mode = Leaving and then At_Tile (G.M.Col, G.M.Row) /= 'G' then
            G.Mode := Chase;
         elsif G.Mode = Eaten and then At_Tile (G.M.Col, G.M.Row) = 'G' then
            G.Mode := In_House;
            G.Wait := 1.5;
            G.M.Dir := None;
            G.M.Off := 0.0;
            exit;
         end if;
         Choose (G, Idx);
         if G.M.Dir = None then
            G.M.Off := 0.0;
            exit;
         end if;
      end loop;
   end Update_Ghost;

   procedure Update (Dt : Float) is
      Px, Py : Float;
   begin
      T := T + Dt;
      if Stat /= Running then
         return;
      end if;
      if Ready_T > 0.0 then
         Ready_T := Ready_T - Dt;
         return;
      end if;
      Cycle_T := Cycle_T + Dt;
      if Fright_T > 0.0 then
         Fright_T := Fright_T - Dt;
         if Fright_T <= 0.0 then
            for G of Ghosts loop
               if G.Mode = Scared then
                  G.Mode := Chase;
               end if;
            end loop;
         end if;
      end if;

      Update_Player (Dt);
      if Stat /= Running then
         return;
      end if;
      for I in Ghosts'Range loop
         Update_Ghost (Ghosts (I), I, Dt);
      end loop;

      Px := Pix_X (Player);
      Py := Pix_Y (Player);
      for G of Ghosts loop
         if G.Mode /= In_House and then G.Mode /= Eaten
           and then Dist (Px, Py, Pix_X (G.M), Pix_Y (G.M)) < Tile * 0.65
         then
            if G.Mode = Scared then
               G.Mode := Eaten;
               Sprites_Eaten := Sprites_Eaten + 1;
               Sound.Play (Sound.Eat_Sprite);
               Chain := Chain + 1;
               Add_Score (100 * 2 ** Natural'Min (Chain, 4));
               Effects.Popup (Px, Py - 20.0,
                              "+" & Img (100 * 2 ** Natural'Min (Chain, 4)));
               Effects.Burst (Pix_X (G.M), Pix_Y (G.M), Ice, 20);
            else
               Stat := Died;
               Effects.Burst (Px, Py, Red, 30);
               Effects.Burst (Px, Py, White, 20);
               return;
            end if;
         end if;
      end loop;
   end Update;

   ---------------------------------------------------------------------

   function Is_Wall (C, R : Integer) return Boolean is
     (R >= 0 and then R < Rows and then C >= 0 and then C < Cols
      and then Map (R, C) = '#');

   procedure Draw (Cr : Ctx) is
      X, Y  : Float;
      Ginger : constant Color :=
        (case Lvl is
            when 2 => Rgb (0.75, 0.2, 0.3),     --  candy
            when 3 => Rgb (0.5, 0.3, 0.14),     --  dark gingerbread
            when 4 => Rgb (0.35, 0.6, 0.85),    --  ice palace
            when others => Rgb (0.62, 0.37, 0.18));
      Icing  : constant Color := Rgb (1.0, 0.97, 0.94);
      Sprinkles : constant array (0 .. 3) of Color :=
        (Red, Green, Gold, Rgb (0.4, 0.6, 1.0));
   begin
      V_Gradient (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.08, 0.05, 0.14),
                  Rgb (0.14, 0.06, 0.12));
      for R in 0 .. Rows - 1 loop
         for C in 0 .. Cols - 1 loop
            X := Off_X + Float (C) * Tile;
            Y := Off_Y + Float (R) * Tile;
            case Map (R, C) is
               when '#' =>
                  Rect (Cr, X, Y, Tile, Tile, Ginger);
                  if not Is_Wall (C, R - 1) and then R > 0 then
                     Line (Cr, X + 1.0, Y + 3.0, X + Tile - 1.0, Y + 3.0, 3.0, Icing);
                  end if;
                  if not Is_Wall (C, R + 1) and then R < Rows - 1 then
                     Line (Cr, X + 1.0, Y + Tile - 3.0, X + Tile - 1.0,
                           Y + Tile - 3.0, 3.0, Icing);
                  end if;
                  if not Is_Wall (C - 1, R) and then C > 0 then
                     Line (Cr, X + 3.0, Y + 1.0, X + 3.0, Y + Tile - 1.0, 3.0, Icing);
                  end if;
                  if not Is_Wall (C + 1, R) and then C < Cols - 1 then
                     Line (Cr, X + Tile - 3.0, Y + 1.0, X + Tile - 3.0,
                           Y + Tile - 1.0, 3.0, Icing);
                  end if;
                  if (R * 7 + C * 3) mod 5 = 0 then
                     Circle (Cr, X + Tile / 2.0, Y + Tile / 2.0, 2.5,
                             Sprinkles ((R + C) mod 4));
                  end if;
               when '.' =>
                  Cookie (Cr, X + Tile / 2.0, Y + Tile / 2.0, 4.5);
               when 'o' =>
                  Glow (Cr, X + Tile / 2.0, Y + Tile / 2.0, 18.0,
                        Rgb (1.0, 0.4, 0.4, 0.4 + 0.3 * Sin (T * 6.0)));
                  Candy_Cane (Cr, X + Tile / 2.0, Y + Tile / 2.0, 22.0,
                              Sin (T * 3.0) * 0.3);
               when 'G' =>
                  Rect (Cr, X, Y, Tile, Tile, Rgb (0.5, 0.8, 1.0, 0.12));
                  for K in 0 .. 2 loop
                     Rect (Cr, X + Float (K) * 10.0, Y - 2.0, 5.0, 4.0, Red);
                     Rect (Cr, X + Float (K) * 10.0 + 5.0, Y - 2.0, 5.0, 4.0, White);
                  end loop;
               when others =>
                  null;
            end case;
         end loop;
      end loop;

      --  frost sprites
      for G of Ghosts loop
         declare
            Gx : constant Float := Pix_X (G.M);
            Gy : constant Float := Pix_Y (G.M)
              + (if G.Mode = In_House then Sin (T * 5.0 + Float (G.Home_Col)) * 3.0
                 else 0.0);
            Tint : Color := G.Tint;
         begin
            if G.Mode = Scared then
               Tint := (if Fright_T < 2.0 and then Sin (T * 20.0) > 0.0
                        then White else Rgb (0.2, 0.3, 0.9));
            end if;
            Frost_Sprite (Cr, Gx, Gy, 12.0, Tint,
                          Float (DX (G.M.Dir)), Float (DY (G.M.Dir)), T,
                          Scared => G.Mode = Scared,
                          Eyes_Only => G.Mode = Eaten);
         end;
      end loop;

      if Stat /= Died then
         Santa_Face (Cr, Pix_X (Player), Pix_Y (Player), 12.0,
                     Float (DX (Facing)), Float (DY (Facing)),
                     (if Player.Dir = None then 0.3 else abs (Sin (Mouth_T * 14.0))));
      end if;

      Effects.Draw (Cr);
      if Ready_T > 0.0 and then Stat = Running then
         Text_Outlined (Cr, "READY!", 400.0, Off_Y + 11.6 * Tile, 26.0, Gold);
      end if;
   end Draw;

end Stage_Maze;
