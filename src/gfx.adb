with Ada.Numerics;                      use Ada.Numerics;
with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;
with Glib;                              use Glib;
with Cairo;                             use Cairo;
with Cairo.Pattern;
with Gtkada.Types;

package body Gfx is

   function D (V : Float) return Gdouble is (Gdouble (V));
   function Cl (V : Float) return Color_Range is
     (Color_Range (Float'Max (0.0, Float'Min (1.0, V))));

   function Rgb (R, G, B : Float; A : Float := 1.0) return Color is
     ((R, G, B, A));

   function Alpha (C : Color; A : Float) return Color is
     ((C.R, C.G, C.B, C.A * A));

   function Mix (C1, C2 : Color; T : Float) return Color is
     ((C1.R + (C2.R - C1.R) * T, C1.G + (C2.G - C1.G) * T,
       C1.B + (C2.B - C1.B) * T, C1.A + (C2.A - C1.A) * T));

   ---------------------------------------------------------------------
   procedure Push (Cr : Ctx; Dx, Dy : Float; Rot : Float := 0.0;
                   Sx : Float := 1.0; Sy : Float := 1.0) is
   begin
      Save (Cr);
      Translate (Cr, D (Dx), D (Dy));
      if Rot /= 0.0 then
         Rotate (Cr, D (Rot));
      end if;
      if Sx /= 1.0 or else Sy /= 1.0 then
         Scale (Cr, D (Sx), D (Sy));
      end if;
   end Push;

   procedure Pop (Cr : Ctx) is
   begin
      Restore (Cr);
   end Pop;

   procedure Set (Cr : Ctx; C : Color) is
   begin
      Set_Source_Rgba (Cr, Cl (C.R), Cl (C.G), Cl (C.B), Cl (C.A));
   end Set;

   procedure Rect (Cr : Ctx; X, Y, W, H : Float; C : Color) is
   begin
      Set (Cr, C);
      Rectangle (Cr, D (X), D (Y), D (W), D (H));
      Fill (Cr);
   end Rect;

   procedure Round_Path (Cr : Ctx; X, Y, W, H, R : Float) is
      RR : constant Float := Float'Max (0.1, Float'Min (R, Float'Min (W, H) / 2.0));
   begin
      New_Path (Cr);
      Arc (Cr, D (X + W - RR), D (Y + RR), D (RR), D (-Pi / 2.0), 0.0);
      Arc (Cr, D (X + W - RR), D (Y + H - RR), D (RR), 0.0, D (Pi / 2.0));
      Arc (Cr, D (X + RR), D (Y + H - RR), D (RR), D (Pi / 2.0), D (Pi));
      Arc (Cr, D (X + RR), D (Y + RR), D (RR), D (Pi), D (1.5 * Pi));
      Close_Path (Cr);
   end Round_Path;

   procedure Round_Rect (Cr : Ctx; X, Y, W, H, R : Float; C : Color) is
   begin
      Set (Cr, C);
      Round_Path (Cr, X, Y, W, H, R);
      Fill (Cr);
   end Round_Rect;

   procedure Circle (Cr : Ctx; X, Y, R : Float; C : Color) is
   begin
      Set (Cr, C);
      New_Path (Cr);
      Arc (Cr, D (X), D (Y), D (Float'Max (0.1, R)), 0.0, D (2.0 * Pi));
      Fill (Cr);
   end Circle;

   procedure Ellipse (Cr : Ctx; X, Y, Rx, Ry : Float; C : Color) is
   begin
      Set (Cr, C);
      New_Path (Cr);
      Save (Cr);
      Translate (Cr, D (X), D (Y));
      Scale (Cr, D (Float'Max (0.05, Rx)), D (Float'Max (0.05, Ry)));
      Arc (Cr, 0.0, 0.0, 1.0, 0.0, D (2.0 * Pi));
      Restore (Cr);
      Fill (Cr);
   end Ellipse;

   procedure Ring (Cr : Ctx; X, Y, R, Width : Float; C : Color) is
   begin
      Set (Cr, C);
      Set_Line_Width (Cr, D (Width));
      New_Path (Cr);
      Arc (Cr, D (X), D (Y), D (R), 0.0, D (2.0 * Pi));
      Stroke (Cr);
   end Ring;

   procedure Line (Cr : Ctx; X1, Y1, X2, Y2, Width : Float; C : Color) is
   begin
      Set (Cr, C);
      Set_Line_Width (Cr, D (Width));
      Set_Line_Cap (Cr, Cairo_Line_Cap_Round);
      New_Path (Cr);
      Move_To (Cr, D (X1), D (Y1));
      Line_To (Cr, D (X2), D (Y2));
      Stroke (Cr);
   end Line;

   procedure Triangle (Cr : Ctx; X1, Y1, X2, Y2, X3, Y3 : Float; C : Color) is
   begin
      Set (Cr, C);
      New_Path (Cr);
      Move_To (Cr, D (X1), D (Y1));
      Line_To (Cr, D (X2), D (Y2));
      Line_To (Cr, D (X3), D (Y3));
      Close_Path (Cr);
      Fill (Cr);
   end Triangle;

   procedure Star (Cr : Ctx; X, Y, R_Out, R_In : Float; Points : Positive;
                   Rot : Float; C : Color) is
      Ang, R : Float;
   begin
      Set (Cr, C);
      New_Path (Cr);
      for I in 0 .. 2 * Points - 1 loop
         Ang := Rot + Float (I) * Pi / Float (Points) - Pi / 2.0;
         R := (if I mod 2 = 0 then R_Out else R_In);
         if I = 0 then
            Move_To (Cr, D (X + R * Cos (Ang)), D (Y + R * Sin (Ang)));
         else
            Line_To (Cr, D (X + R * Cos (Ang)), D (Y + R * Sin (Ang)));
         end if;
      end loop;
      Close_Path (Cr);
      Fill (Cr);
   end Star;

   procedure Glow (Cr : Ctx; X, Y, R : Float; C : Color) is
      P : constant Cairo_Pattern :=
        Cairo.Pattern.Create_Radial (D (X), D (Y), 0.0, D (X), D (Y), D (R));
   begin
      Cairo.Pattern.Add_Color_Stop_Rgba
        (P, 0.0, D (C.R), D (C.G), D (C.B), D (C.A));
      Cairo.Pattern.Add_Color_Stop_Rgba
        (P, 1.0, D (C.R), D (C.G), D (C.B), 0.0);
      Set_Source (Cr, P);
      New_Path (Cr);
      Arc (Cr, D (X), D (Y), D (R), 0.0, D (2.0 * Pi));
      Fill (Cr);
      Cairo.Pattern.Destroy (P);
   end Glow;

   procedure V_Gradient (Cr : Ctx; X, Y, W, H : Float; Top, Bottom : Color) is
      P : constant Cairo_Pattern :=
        Cairo.Pattern.Create_Linear (D (X), D (Y), D (X), D (Y + H));
   begin
      Cairo.Pattern.Add_Color_Stop_Rgba
        (P, 0.0, D (Top.R), D (Top.G), D (Top.B), D (Top.A));
      Cairo.Pattern.Add_Color_Stop_Rgba
        (P, 1.0, D (Bottom.R), D (Bottom.G), D (Bottom.B), D (Bottom.A));
      Set_Source (Cr, P);
      Rectangle (Cr, D (X), D (Y), D (W), D (H));
      Fill (Cr);
      Cairo.Pattern.Destroy (P);
   end V_Gradient;

   procedure Text (Cr : Ctx; S : String; X, Y, Size : Float; C : Color;
                   A : Align := Left) is
      Xs : Float := X;
      E  : aliased Cairo_Text_Extents;
      P  : Gtkada.Types.Chars_Ptr;
   begin
      Select_Font_Face (Cr, "Sans", Cairo_Font_Slant_Normal,
                        Cairo_Font_Weight_Bold);
      Set_Font_Size (Cr, D (Size));
      if A /= Left then
         P := Gtkada.Types.New_String (S);
         Text_Extents (Cr, P, E'Access);
         Gtkada.Types.Free (P);
         if A = Center then
            Xs := X - Float (E.X_Advance) / 2.0;
         else
            Xs := X - Float (E.X_Advance);
         end if;
      end if;
      Set (Cr, C);
      New_Path (Cr);
      Move_To (Cr, D (Xs), D (Y));
      Show_Text (Cr, S);
   end Text;

   procedure Text_Outlined (Cr : Ctx; S : String; X, Y, Size : Float;
                            C : Color; A : Align := Center;
                            Outline : Color := Black) is
      O : constant Float := Float'Max (1.0, Size / 14.0);
   begin
      for Dx in -1 .. 1 loop
         for Dy in -1 .. 1 loop
            if Dx /= 0 or else Dy /= 0 then
               Text (Cr, S, X + Float (Dx) * O, Y + Float (Dy) * O, Size,
                     Outline, A);
            end if;
         end loop;
      end loop;
      Text (Cr, S, X, Y, Size, C, A);
   end Text_Outlined;

   ---------------------------------------------------------------------
   --  Sprites
   ---------------------------------------------------------------------

   procedure Santa (Cr : Ctx; X, Y : Float; Facing : Integer;
                    Walk : Float; Air : Boolean) is
      F   : constant Float := Float (Facing);
      Leg : constant Float := (if Air then 3.0 else Sin (Walk) * 4.0);
      HX  : constant Float := X + 2.0 * F;
   begin
      --  legs and boots
      Rect (Cr, X - 7.0 - Leg, Y - 12.0, 6.0, 6.0, Dark_Red);
      Rect (Cr, X + 1.0 + Leg, Y - 12.0, 6.0, 6.0, Dark_Red);
      Round_Rect (Cr, X - 8.0 - Leg + F, Y - 7.0, 9.0, 7.0, 2.0, Black);
      Round_Rect (Cr, X + Leg + F, Y - 7.0, 9.0, 7.0, 2.0, Black);
      --  body
      Round_Rect (Cr, X - 11.0, Y - 31.0, 22.0, 21.0, 8.0, Red);
      Round_Rect (Cr, X - 12.0, Y - 14.0, 24.0, 5.0, 2.5, White);
      Rect (Cr, X - 11.0, Y - 22.0, 22.0, 4.0, Black);
      Rect (Cr, X - 3.0, Y - 23.0, 6.0, 6.0, Gold);
      Rect (Cr, X - 1.5, Y - 21.5, 3.0, 3.0, Black);
      --  arm
      Ellipse (Cr, X + 7.0 * F - (if Air then 0.0 else Leg * 0.5),
               Y - 23.0 - (if Air then 5.0 else 0.0), 4.0, 7.0, Red);
      Circle (Cr, X + 8.0 * F - (if Air then 0.0 else Leg * 0.5),
              Y - 16.0 - (if Air then 10.0 else 0.0), 3.0, Black);
      --  head
      Circle (Cr, HX, Y - 35.0, 7.0, Skin);
      Ellipse (Cr, HX + F, Y - 30.0, 8.0, 6.5, White);
      Ellipse (Cr, HX + 3.0 * F, Y - 33.5, 4.0, 1.8, White);
      Circle (Cr, HX + 4.0 * F, Y - 37.0, 1.3, Black);
      Circle (Cr, HX + 7.0 * F, Y - 34.5, 2.0, Rgb (1.0, 0.55, 0.55));
      --  hat
      Triangle (Cr, HX - 8.0, Y - 39.0, HX + 8.0, Y - 39.0,
                HX - 11.0 * F, Y - 50.0, Red);
      Round_Rect (Cr, HX - 9.0, Y - 43.0, 18.0, 5.0, 2.5, White);
      Circle (Cr, HX - 11.0 * F, Y - 50.0, 3.2, White);
   end Santa;

   procedure Santa_Face (Cr : Ctx; X, Y, R, Dir_X, Dir_Y, Mouth : Float) is
   begin
      Circle (Cr, X, Y + R * 0.1, R * 0.85, Skin);
      --  beard
      Ellipse (Cr, X, Y + R * 0.45, R * 0.95, R * 0.6, White);
      --  mouth (chomping)
      if Mouth > 0.05 then
         Ellipse (Cr, X + Dir_X * R * 0.3, Y + R * 0.45 + Dir_Y * R * 0.2,
                  R * 0.35, R * 0.4 * Mouth, Rgb (0.4, 0.05, 0.05));
      end if;
      --  eyes & nose
      Circle (Cr, X - R * 0.3 + Dir_X * R * 0.12, Y - R * 0.05 + Dir_Y * R * 0.1,
              R * 0.11, Black);
      Circle (Cr, X + R * 0.3 + Dir_X * R * 0.12, Y - R * 0.05 + Dir_Y * R * 0.1,
              R * 0.11, Black);
      Circle (Cr, X + Dir_X * R * 0.15, Y + R * 0.15, R * 0.15,
              Rgb (1.0, 0.55, 0.55));
      --  hat
      Triangle (Cr, X - R * 0.9, Y - R * 0.35, X + R * 0.9, Y - R * 0.35,
                X + R * 0.7, Y - R * 1.35, Red);
      Round_Rect (Cr, X - R, Y - R * 0.55, R * 2.0, R * 0.35, R * 0.17, White);
      Circle (Cr, X + R * 0.75, Y - R * 1.35, R * 0.25, White);
   end Santa_Face;

   procedure Present (Cr : Ctx; X, Y, S : Float; Box, Ribbon : Color) is
   begin
      Round_Rect (Cr, X - S / 2.0, Y - S * 0.3, S, S * 0.8, S * 0.08, Box);
      Rect (Cr, X - S * 0.56, Y - S * 0.45, S * 1.12, S * 0.22,
            Mix (Box, White, 0.2));
      Rect (Cr, X - S * 0.08, Y - S * 0.45, S * 0.16, S * 0.95, Ribbon);
      Ellipse (Cr, X - S * 0.2, Y - S * 0.52, S * 0.2, S * 0.1, Ribbon);
      Ellipse (Cr, X + S * 0.2, Y - S * 0.52, S * 0.2, S * 0.1, Ribbon);
      Circle (Cr, X, Y - S * 0.5, S * 0.08, Mix (Ribbon, Black, 0.2));
   end Present;

   procedure Snowman (Cr : Ctx; X, Y, S, Phase : Float) is
      Arm : constant Float := Sin (Phase) * 3.0 * S;
      Twig : constant Color := Rgb (0.35, 0.2, 0.08);
   begin
      Line (Cr, X - 7.0 * S, Y - 29.0 * S, X - 18.0 * S, Y - 36.0 * S + Arm,
            2.0 * S, Twig);
      Line (Cr, X + 7.0 * S, Y - 29.0 * S, X + 18.0 * S, Y - 36.0 * S - Arm,
            2.0 * S, Twig);
      Circle (Cr, X, Y - 11.0 * S, 12.0 * S, Snow);
      Circle (Cr, X, Y - 28.0 * S, 9.0 * S, Snow);
      Circle (Cr, X, Y - 41.0 * S, 7.0 * S, Snow);
      Ellipse (Cr, X + 3.0 * S, Y - 9.0 * S, 7.0 * S, 8.0 * S,
               Rgb (0.75, 0.82, 0.95, 0.5));
      Circle (Cr, X, Y - 26.0 * S, 1.5 * S, Black);
      Circle (Cr, X, Y - 31.0 * S, 1.5 * S, Black);
      Circle (Cr, X, Y - 15.0 * S, 1.5 * S, Black);
      --  angry face
      Circle (Cr, X - 2.5 * S, Y - 43.0 * S, 1.3 * S, Black);
      Circle (Cr, X + 2.5 * S, Y - 43.0 * S, 1.3 * S, Black);
      Line (Cr, X - 5.0 * S, Y - 47.0 * S, X - 1.0 * S, Y - 45.0 * S,
            1.3 * S, Black);
      Line (Cr, X + 5.0 * S, Y - 47.0 * S, X + 1.0 * S, Y - 45.0 * S,
            1.3 * S, Black);
      Triangle (Cr, X, Y - 41.5 * S, X, Y - 39.0 * S, X + 8.0 * S,
                Y - 40.0 * S, Orange);
      --  scarf and hat
      Rect (Cr, X - 8.0 * S, Y - 36.5 * S, 16.0 * S, 3.0 * S, Red);
      Rect (Cr, X + 3.0 * S, Y - 36.0 * S, 3.0 * S, 8.0 * S, Red);
      Rect (Cr, X - 8.0 * S, Y - 49.0 * S, 16.0 * S, 2.5 * S, Black);
      Rect (Cr, X - 5.0 * S, Y - 57.0 * S, 10.0 * S, 8.0 * S, Black);
      Rect (Cr, X - 5.0 * S, Y - 51.5 * S, 10.0 * S, 1.5 * S, Dark_Green);
   end Snowman;

   procedure Tree (Cr : Ctx; X, Y, H : Float; Lights : Boolean; T : Float) is
      Base, W, Top : Float;
      Colors : constant array (0 .. 3) of Color :=
        (Red, Gold, Rgb (0.3, 0.6, 1.0), Rgb (1.0, 0.4, 0.9));
   begin
      Rect (Cr, X - H * 0.06, Y - H * 0.13, H * 0.12, H * 0.13, Brown);
      for I in 0 .. 2 loop
         Base := Y - H * 0.1 - Float (I) * H * 0.25;
         W := H * 0.55 * (1.0 - Float (I) * 0.22);
         Top := Base - H * 0.42;
         Triangle (Cr, X - W / 2.0, Base, X + W / 2.0, Base, X, Top,
                   Dark_Green);
         Triangle (Cr, X, Base, X + W / 2.0, Base, X, Top,
                   Rgb (0.02, 0.25, 0.12));
         Ellipse (Cr, X, Base - H * 0.01, W * 0.45, H * 0.025,
                  Alpha (Snow, 0.9));
         if Lights then
            for K in 0 .. 3 loop
               declare
                  Lx : constant Float :=
                    X - W * 0.35 + Float (K) * W * 0.23;
                  Ly : constant Float := Base - H * 0.06 - Float (K mod 2) * H * 0.04;
                  Ci : constant Integer :=
                    (K + I + Integer (Float'Floor (T * 3.0))) mod 4;
               begin
                  Circle (Cr, Lx, Ly, Float'Max (1.5, H * 0.02), Colors (Ci));
               end;
            end loop;
         end if;
      end loop;
      if Lights then
         Glow (Cr, X, Y - H * 1.02, H * 0.15, Alpha (Gold, 0.6));
         Star (Cr, X, Y - H * 1.02, H * 0.07, H * 0.03, 5, 0.0, Gold);
      end if;
   end Tree;

   procedure Snowflake (Cr : Ctx; X, Y, R, Rot : Float; C : Color) is
      A, Cx, Cy : Float;
      W : constant Float := Float'Max (1.0, R * 0.15);
   begin
      for I in 0 .. 5 loop
         A := Rot + Float (I) * Pi / 3.0;
         Line (Cr, X, Y, X + R * Cos (A), Y + R * Sin (A), W, C);
         Cx := X + R * 0.55 * Cos (A);
         Cy := Y + R * 0.55 * Sin (A);
         Line (Cr, Cx, Cy, Cx + R * 0.3 * Cos (A + 0.8),
               Cy + R * 0.3 * Sin (A + 0.8), W, C);
         Line (Cr, Cx, Cy, Cx + R * 0.3 * Cos (A - 0.8),
               Cy + R * 0.3 * Sin (A - 0.8), W, C);
      end loop;
   end Snowflake;

   procedure Bell (Cr : Ctx; X, Y, R, Swing : Float) is
   begin
      Push (Cr, X, Y, Swing);
      Ring (Cr, 0.0, -R * 0.95, R * 0.2, R * 0.12, Rgb (0.8, 0.6, 0.1));
      Set (Cr, Gold);
      New_Path (Cr);
      Move_To (Cr, D (-R * 0.9), D (R * 0.6));
      Curve_To (Cr, D (-R * 0.8), D (-R * 0.2), D (-R * 0.55), D (-R * 0.9),
                0.0, D (-R * 0.9));
      Curve_To (Cr, D (R * 0.55), D (-R * 0.9), D (R * 0.8), D (-R * 0.2),
                D (R * 0.9), D (R * 0.6));
      Close_Path (Cr);
      Fill (Cr);
      Ellipse (Cr, 0.0, R * 0.6, R * 0.95, R * 0.2, Rgb (0.85, 0.62, 0.1));
      Circle (Cr, 0.0, R * 0.82, R * 0.2, Rgb (0.6, 0.4, 0.05));
      Ellipse (Cr, -R * 0.35, -R * 0.2, R * 0.13, R * 0.35,
               Alpha (White, 0.55));
      Pop (Cr);
   end Bell;

   procedure Candy_Cane (Cr : Ctx; X, Y, H, Rot : Float) is
      W : constant Float := H * 0.16;
      Yy : Float;
   begin
      Push (Cr, X, Y, Rot);
      Set (Cr, White);
      Set_Line_Width (Cr, D (W));
      Set_Line_Cap (Cr, Cairo_Line_Cap_Round);
      New_Path (Cr);
      Move_To (Cr, 0.0, D (H * 0.5));
      Line_To (Cr, 0.0, D (-H * 0.25));
      Arc (Cr, D (H * 0.17), D (-H * 0.25), D (H * 0.17), D (Pi), D (2.0 * Pi));
      Stroke (Cr);
      --  red stripes along the shaft
      Yy := H * 0.45;
      while Yy > -H * 0.25 loop
         Line (Cr, -W * 0.45, Yy, W * 0.45, Yy - W * 0.6, W * 0.35, Red);
         Yy := Yy - H * 0.15;
      end loop;
      for K in 1 .. 3 loop
         declare
            A : constant Float := Pi + Float (K) * Pi / 4.0;
         begin
            Circle (Cr, H * 0.17 + H * 0.17 * Cos (A),
                    -H * 0.25 + H * 0.17 * Sin (A), W * 0.3, Red);
         end;
      end loop;
      Pop (Cr);
   end Candy_Cane;

   procedure Cookie (Cr : Ctx; X, Y, R : Float) is
   begin
      Circle (Cr, X, Y, R, Rgb (0.85, 0.62, 0.33));
      Circle (Cr, X - R * 0.35, Y - R * 0.2, R * 0.2, Rgb (0.3, 0.15, 0.05));
      Circle (Cr, X + R * 0.3, Y + R * 0.3, R * 0.2, Rgb (0.3, 0.15, 0.05));
   end Cookie;

   procedure Sleigh_Top (Cr : Ctx; X, Y, T : Float) is
      Rx, Ry : Float;
   begin
      --  two reindeer ahead of the sleigh
      for Side in 0 .. 1 loop
         Rx := X + (if Side = 0 then -9.0 else 9.0);
         Ry := Y - 36.0 + Sin (T * 14.0 + Float (Side) * 2.0) * 1.5;
         Line (Cr, Rx, Ry + 8.0, X + (if Side = 0 then -7.0 else 7.0),
               Y - 14.0, 1.2, Gold);
         Ellipse (Cr, Rx, Ry, 5.5, 11.0, Brown);
         Circle (Cr, Rx, Ry - 12.0, 4.5, Rgb (0.55, 0.35, 0.18));
         Line (Cr, Rx - 2.0, Ry - 15.0, Rx - 7.0, Ry - 21.0, 1.5,
               Rgb (0.75, 0.6, 0.4));
         Line (Cr, Rx + 2.0, Ry - 15.0, Rx + 7.0, Ry - 21.0, 1.5,
               Rgb (0.75, 0.6, 0.4));
         Circle (Cr, Rx, Ry - 16.0, 1.7, Black);
      end loop;
      --  runners
      Line (Cr, X - 15.0, Y - 15.0, X - 15.0, Y + 19.0, 3.0, Gold);
      Line (Cr, X + 15.0, Y - 15.0, X + 15.0, Y + 19.0, 3.0, Gold);
      --  body
      Round_Rect (Cr, X - 13.0, Y - 14.0, 26.0, 33.0, 8.0, Red);
      Round_Rect (Cr, X - 9.0, Y - 9.0, 18.0, 23.0, 5.0, Dark_Red);
      Circle (Cr, X, Y + 11.0, 6.5, Brown);
      Circle (Cr, X - 2.0, Y + 9.0, 2.0, Red);
      Circle (Cr, X + 2.5, Y + 12.0, 2.0, Green);
      --  Santa seen from above
      Circle (Cr, X, Y - 1.0, 7.5, Red);
      Ring (Cr, X, Y - 1.0, 6.5, 2.0, White);
      Circle (Cr, X, Y - 2.0, 3.5, Red);
      Circle (Cr, X + 2.5, Y - 5.5, 2.2, White);
   end Sleigh_Top;

   procedure Sleigh_Side (Cr : Ctx; X, Y, S, T : Float) is
      Rx, Ry, G : Float;
      Antler : constant Color := Rgb (0.8, 0.65, 0.45);
   begin
      Push (Cr, X, Y, 0.0, S, S);
      --  reindeer team
      for I in reverse 1 .. 4 loop
         Rx := 30.0 + Float (I) * 40.0;
         Ry := -6.0 + Sin (T * 6.0 + Float (I)) * 3.0;
         G := Sin (T * 12.0 + Float (I));
         Line (Cr, 26.0, -14.0, Rx - 6.0, Ry - 2.0, 1.0, Gold);
         Line (Cr, Rx - 9.0, Ry + 4.0, Rx - 14.0 - G * 5.0, Ry + 15.0, 2.5, Brown);
         Line (Cr, Rx + 9.0, Ry + 4.0, Rx + 13.0 + G * 5.0, Ry + 14.0, 2.5, Brown);
         Ellipse (Cr, Rx, Ry, 14.0, 7.0, Brown);
         Ellipse (Cr, Rx + 14.0, Ry - 8.0, 6.0, 4.0, Rgb (0.55, 0.35, 0.18));
         Line (Cr, Rx + 10.0, Ry - 3.0, Rx + 13.0, Ry - 8.0, 4.0, Brown);
         Line (Cr, Rx + 12.0, Ry - 11.0, Rx + 8.0, Ry - 20.0, 1.5, Antler);
         Line (Cr, Rx + 9.0, Ry - 16.0, Rx + 4.0, Ry - 18.0, 1.5, Antler);
         Line (Cr, Rx + 15.0, Ry - 11.0, Rx + 15.0, Ry - 20.0, 1.5, Antler);
         Circle (Cr, Rx + 20.0, Ry - 8.5, 1.8, Black);
         Ellipse (Cr, Rx - 13.0, Ry - 3.0, 3.0, 2.0, White);
      end loop;
      --  sleigh
      Set (Cr, Gold);
      Set_Line_Width (Cr, 3.0);
      New_Path (Cr);
      Move_To (Cr, -44.0, 20.0);
      Line_To (Cr, 28.0, 20.0);
      Curve_To (Cr, 40.0, 20.0, 42.0, 10.0, 34.0, 7.0);
      Stroke (Cr);
      Line (Cr, -28.0, 12.0, -28.0, 20.0, 2.5, Gold);
      Line (Cr, 14.0, 12.0, 14.0, 20.0, 2.5, Gold);
      Circle (Cr, -30.0, -22.0, 13.0, Brown);
      Circle (Cr, -34.0, -33.0, 4.0, Red);
      Star (Cr, -24.0, -32.0, 5.0, 2.0, 5, 0.3, Gold);
      --  Santa
      Ellipse (Cr, -6.0, -20.0, 11.0, 12.0, Red);
      Circle (Cr, -2.0, -36.0, 7.0, Skin);
      Ellipse (Cr, 0.0, -31.0, 7.0, 6.0, White);
      Circle (Cr, 2.0, -38.0, 1.2, Black);
      Triangle (Cr, -9.0, -40.0, 5.0, -40.0, -13.0, -51.0, Red);
      Round_Rect (Cr, -10.0, -43.0, 16.0, 4.0, 2.0, White);
      Circle (Cr, -13.0, -51.0, 3.0, White);
      --  sleigh body in front of Santa
      Round_Rect (Cr, -42.0, -14.0, 70.0, 27.0, 9.0, Red);
      Round_Rect (Cr, -46.0, -28.0, 14.0, 41.0, 6.0, Red);
      Line (Cr, -38.0, -6.0, 22.0, -6.0, 2.0, Gold);
      Circle (Cr, -8.0, 2.0, 3.0, Gold);
      Pop (Cr);
   end Sleigh_Side;

   procedure Frost_Sprite (Cr : Ctx; X, Y, R : Float; Tint : Color;
                           Look_X, Look_Y, T : Float;
                           Scared : Boolean := False;
                           Eyes_Only : Boolean := False) is
      Wob : constant Float := Sin (T * 10.0) * R * 0.08;
      Bx  : Float;
   begin
      if not Eyes_Only then
         --  ice crown
         for I in -1 .. 1 loop
            Triangle (Cr, X + Float (I) * R * 0.45 - R * 0.2, Y - R * 0.75,
                      X + Float (I) * R * 0.45 + R * 0.2, Y - R * 0.75,
                      X + Float (I) * R * 0.45,
                      Y - R * (1.35 - abs (Float (I)) * 0.2),
                      Mix (Tint, White, 0.5));
         end loop;
         Set (Cr, Tint);
         New_Path (Cr);
         Arc (Cr, D (X), D (Y), D (R), D (Pi), D (2.0 * Pi));
         Line_To (Cr, D (X + R), D (Y + R));
         for K in 0 .. 5 loop
            Bx := X + R - Float (K + 1) * (2.0 * R / 6.0);
            Line_To (Cr, D (Bx + R / 6.0), D (Y + R * 0.65 + Wob));
            Line_To (Cr, D (Bx), D (Y + R));
         end loop;
         Close_Path (Cr);
         Fill (Cr);
         Ellipse (Cr, X - R * 0.45, Y - R * 0.4, R * 0.15, R * 0.28,
                  Alpha (White, 0.5));
      end if;
      if Scared and then not Eyes_Only then
         Circle (Cr, X - R * 0.32, Y - R * 0.15, R * 0.12, White);
         Circle (Cr, X + R * 0.32, Y - R * 0.15, R * 0.12, White);
         for K in 0 .. 3 loop
            Line (Cr, X - R * 0.5 + Float (K) * R * 0.25,
                  Y + R * 0.3 + (if K mod 2 = 0 then 0.0 else R * 0.12),
                  X - R * 0.25 + Float (K) * R * 0.25,
                  Y + R * 0.3 + (if K mod 2 = 0 then R * 0.12 else 0.0),
                  R * 0.08, White);
         end loop;
      else
         Ellipse (Cr, X - R * 0.35, Y - R * 0.15, R * 0.25, R * 0.32, White);
         Ellipse (Cr, X + R * 0.35, Y - R * 0.15, R * 0.25, R * 0.32, White);
         Circle (Cr, X - R * 0.35 + Look_X * R * 0.12,
                 Y - R * 0.15 + Look_Y * R * 0.14, R * 0.13,
                 Rgb (0.05, 0.1, 0.4));
         Circle (Cr, X + R * 0.35 + Look_X * R * 0.12,
                 Y - R * 0.15 + Look_Y * R * 0.14, R * 0.13,
                 Rgb (0.05, 0.1, 0.4));
      end if;
   end Frost_Sprite;

   procedure Goblin_Drone (Cr : Ctx; X, Y, R, T : Float; Hurt : Boolean) is
      Flap : constant Float := abs (Sin (T * 25.0));
      Face : constant Color :=
        (if Hurt then White else Rgb (0.35, 0.75, 0.3));
   begin
      Ellipse (Cr, X - R * 1.2, Y - R * 0.2, R * 0.7, R * 0.25 * Flap + 1.0,
               Alpha (White, 0.6));
      Ellipse (Cr, X + R * 1.2, Y - R * 0.2, R * 0.7, R * 0.25 * Flap + 1.0,
               Alpha (White, 0.6));
      Triangle (Cr, X - R * 0.5, Y - R * 0.3, X - R * 1.1, Y - R * 0.9,
                X - R * 0.3, Y - R * 0.6, Face);
      Triangle (Cr, X + R * 0.5, Y - R * 0.3, X + R * 1.1, Y - R * 0.9,
                X + R * 0.3, Y - R * 0.6, Face);
      Circle (Cr, X, Y, R, Alpha (Ice, 0.45));
      Circle (Cr, X, Y, R * 0.65, Face);
      Circle (Cr, X - R * 0.25, Y - R * 0.1, R * 0.14, Rgb (1.0, 0.2, 0.1));
      Circle (Cr, X + R * 0.25, Y - R * 0.1, R * 0.14, Rgb (1.0, 0.2, 0.1));
      Line (Cr, X - R * 0.25, Y + R * 0.3, X + R * 0.25, Y + R * 0.3,
            R * 0.1, Rgb (0.1, 0.25, 0.05));
      Ring (Cr, X, Y, R, R * 0.12, Alpha (White, 0.7));
   end Goblin_Drone;

   procedure Ice_Mine (Cr : Ctx; X, Y, R, T : Float; Hurt : Boolean) is
   begin
      Star (Cr, X, Y, R * 1.25, R * 0.6, 8, T * 1.5,
            (if Hurt then White else Ice));
      Circle (Cr, X, Y, R * 0.55, Rgb (0.1, 0.2, 0.5));
      Circle (Cr, X, Y, R * 0.25,
              (if Sin (T * 8.0) > 0.0 then Rgb (1.0, 0.2, 0.2)
               else Rgb (0.4, 0.05, 0.05)));
   end Ice_Mine;

   procedure Frostbite (Cr : Ctx; X, Y, S, T : Float; Hurt : Boolean) is
      Tint : constant Color :=
        (if Hurt then White else Rgb (0.55, 0.8, 1.0));
      Dark : constant Color := Rgb (0.1, 0.12, 0.35);
      Bob  : constant Float := Sin (T * 2.0) * 3.0 * S;
      Yy   : constant Float := Y + Bob;
      Ix   : Float;
   begin
      --  icicle crown
      for I in -3 .. 3 loop
         Ix := X + Float (I) * 15.0 * S;
         Triangle (Cr, Ix - 8.0 * S, Yy - 38.0 * S, Ix + 8.0 * S, Yy - 38.0 * S,
                   Ix, Yy - (78.0 - abs (Float (I)) * 8.0) * S,
                   Rgb (0.8, 0.93, 1.0));
      end loop;
      --  pointy ears
      Triangle (Cr, X - 52.0 * S, Yy - 10.0 * S, X - 90.0 * S, Yy - 30.0 * S,
                X - 50.0 * S, Yy + 10.0 * S, Tint);
      Triangle (Cr, X + 52.0 * S, Yy - 10.0 * S, X + 90.0 * S, Yy - 30.0 * S,
                X + 50.0 * S, Yy + 10.0 * S, Tint);
      --  icicle beard
      for I in -3 .. 3 loop
         Ix := X + Float (I) * 12.0 * S;
         Triangle (Cr, Ix - 7.0 * S, Yy + 35.0 * S, Ix + 7.0 * S, Yy + 35.0 * S,
                   Ix, Yy + (62.0 - abs (Float (I)) * 5.0) * S,
                   Rgb (0.75, 0.9, 1.0));
      end loop;
      Ellipse (Cr, X, Yy, 60.0 * S, 48.0 * S, Tint);
      Ellipse (Cr, X, Yy + 22.0 * S, 48.0 * S, 20.0 * S,
               Rgb (0.3, 0.5, 0.8, 0.3));
      --  eyes
      Ellipse (Cr, X - 21.0 * S, Yy - 8.0 * S, 12.0 * S, 9.0 * S, White);
      Ellipse (Cr, X + 21.0 * S, Yy - 8.0 * S, 12.0 * S, 9.0 * S, White);
      Circle (Cr, X - 19.0 * S, Yy - 6.0 * S, 4.5 * S, Rgb (0.9, 0.1, 0.1));
      Circle (Cr, X + 19.0 * S, Yy - 6.0 * S, 4.5 * S, Rgb (0.9, 0.1, 0.1));
      Line (Cr, X - 36.0 * S, Yy - 26.0 * S, X - 8.0 * S, Yy - 15.0 * S,
            6.0 * S, Dark);
      Line (Cr, X + 36.0 * S, Yy - 26.0 * S, X + 8.0 * S, Yy - 15.0 * S,
            6.0 * S, Dark);
      --  grin with teeth
      Ellipse (Cr, X, Yy + 20.0 * S, 26.0 * S, 10.0 * S, Dark);
      for I in -2 .. 2 loop
         Ix := X + Float (I) * 9.0 * S;
         Triangle (Cr, Ix - 4.0 * S, Yy + 12.0 * S, Ix + 4.0 * S, Yy + 12.0 * S,
                   Ix, Yy + 20.0 * S, White);
      end loop;
      Ellipse (Cr, X - 30.0 * S, Yy - 28.0 * S, 8.0 * S, 5.0 * S,
               Alpha (White, 0.5));
   end Frostbite;

   procedure Reindeer_Face (Cr : Ctx; X, Y, S : Float; Happy : Boolean) is
      Antler : constant Color := Rgb (0.8, 0.65, 0.45);
   begin
      --  antlers
      for Side in 0 .. 1 loop
         declare
            F : constant Float := (if Side = 0 then -1.0 else 1.0);
         begin
            Line (Cr, X + F * 20.0 * S, Y - 40.0 * S, X + F * 50.0 * S,
                  Y - 95.0 * S, 7.0 * S, Antler);
            Line (Cr, X + F * 35.0 * S, Y - 68.0 * S, X + F * 70.0 * S,
                  Y - 75.0 * S, 6.0 * S, Antler);
            Line (Cr, X + F * 45.0 * S, Y - 86.0 * S, X + F * 25.0 * S,
                  Y - 110.0 * S, 5.0 * S, Antler);
            Ellipse (Cr, X + F * 52.0 * S, Y - 30.0 * S, 18.0 * S, 9.0 * S,
                     Rgb (0.55, 0.33, 0.15));
         end;
      end loop;
      Ellipse (Cr, X, Y, 45.0 * S, 55.0 * S, Rgb (0.6, 0.38, 0.18));
      Ellipse (Cr, X, Y + 30.0 * S, 30.0 * S, 25.0 * S, Rgb (0.85, 0.7, 0.5));
      if Happy then
         Circle (Cr, X - 18.0 * S, Y - 12.0 * S, 7.0 * S, Black);
         Circle (Cr, X + 18.0 * S, Y - 12.0 * S, 7.0 * S, Black);
         Circle (Cr, X - 16.0 * S, Y - 14.0 * S, 2.5 * S, White);
         Circle (Cr, X + 20.0 * S, Y - 14.0 * S, 2.5 * S, White);
         Set (Cr, Black);
         Set_Line_Width (Cr, D (3.0 * S));
         New_Path (Cr);
         Arc (Cr, D (X), D (Y + 35.0 * S), D (12.0 * S), D (0.2), D (Pi - 0.2));
         Stroke (Cr);
      else
         Line (Cr, X - 25.0 * S, Y - 12.0 * S, X - 11.0 * S, Y - 12.0 * S,
               3.0 * S, Black);
         Line (Cr, X + 25.0 * S, Y - 12.0 * S, X + 11.0 * S, Y - 12.0 * S,
               3.0 * S, Black);
      end if;
      Circle (Cr, X, Y + 22.0 * S, 10.0 * S, Rgb (0.2, 0.1, 0.05));
   end Reindeer_Face;

   --  A little elf, optionally carrying a present over its head.
   procedure Elf (Cr : Ctx; X, Y, S : Float; Facing : Integer; Hop : Float;
                  Carrying : Boolean) is
      F    : constant Float := Float (Facing);
      Lift : constant Float := Sin (Hop * 3.14159) * 8.0 * S;
      Yy   : constant Float := Y - Lift;
      Tunic : constant Color := Rgb (0.1, 0.55, 0.2);
   begin
      Ellipse (Cr, X, Y, 8.0 * S, 2.5 * S, Rgb (0.0, 0.0, 0.0, 0.25));
      --  curly shoes and legs
      Rect (Cr, X - 5.0 * S, Yy - 9.0 * S, 3.5 * S, 7.0 * S, Red);
      Rect (Cr, X + 1.5 * S, Yy - 9.0 * S, 3.5 * S, 7.0 * S, White);
      Ellipse (Cr, X - 4.0 * S + F * 2.0 * S, Yy - 1.5 * S, 4.5 * S, 2.0 * S, Brown);
      Ellipse (Cr, X + 3.0 * S + F * 2.0 * S, Yy - 1.5 * S, 4.5 * S, 2.0 * S, Brown);
      --  tunic with a belt
      Triangle (Cr, X - 9.0 * S, Yy - 8.0 * S, X + 9.0 * S, Yy - 8.0 * S, X, Yy - 22.0 * S, Tunic);
      Rect (Cr, X - 6.0 * S, Yy - 22.0 * S, 12.0 * S, 10.0 * S, Tunic);
      Rect (Cr, X - 7.0 * S, Yy - 13.0 * S, 14.0 * S, 2.5 * S, Black);
      Rect (Cr, X - 1.5 * S, Yy - 13.5 * S, 3.0 * S, 3.5 * S, Gold);
      --  arms (up when carrying)
      if Carrying then
         Line (Cr, X - 6.0 * S, Yy - 20.0 * S, X - 7.0 * S, Yy - 33.0 * S, 2.5 * S, Tunic);
         Line (Cr, X + 6.0 * S, Yy - 20.0 * S, X + 7.0 * S, Yy - 33.0 * S, 2.5 * S, Tunic);
      else
         Line (Cr, X - 6.0 * S, Yy - 20.0 * S, X - 9.0 * S, Yy - 12.0 * S, 2.5 * S, Tunic);
         Line (Cr, X + 6.0 * S, Yy - 20.0 * S, X + 9.0 * S, Yy - 12.0 * S, 2.5 * S, Tunic);
      end if;
      --  head with pointy ears
      Triangle (Cr, X - 6.0 * S, Yy - 27.0 * S, X - 11.0 * S, Yy - 30.0 * S,
                X - 5.0 * S, Yy - 24.0 * S, Skin);
      Triangle (Cr, X + 6.0 * S, Yy - 27.0 * S, X + 11.0 * S, Yy - 30.0 * S,
                X + 5.0 * S, Yy - 24.0 * S, Skin);
      Circle (Cr, X, Yy - 26.0 * S, 6.0 * S, Skin);
      Circle (Cr, X - 2.0 * S + F, Yy - 27.0 * S, 1.0 * S, Black);
      Circle (Cr, X + 2.0 * S + F, Yy - 27.0 * S, 1.0 * S, Black);
      Circle (Cr, X - 3.5 * S, Yy - 24.5 * S, 1.3 * S, Rgb (1.0, 0.6, 0.6, 0.7));
      Circle (Cr, X + 3.5 * S, Yy - 24.5 * S, 1.3 * S, Rgb (1.0, 0.6, 0.6, 0.7));
      --  floppy hat with a bell
      Triangle (Cr, X - 7.0 * S, Yy - 30.0 * S, X + 7.0 * S, Yy - 30.0 * S,
                X - F * 9.0 * S, Yy - 42.0 * S, Red);
      Rect (Cr, X - 7.5 * S, Yy - 32.0 * S, 15.0 * S, 3.0 * S, Green);
      Circle (Cr, X - F * 9.0 * S, Yy - 42.0 * S, 2.2 * S, Gold);
      if Carrying then
         Present (Cr, X, Yy - 46.0 * S, 14.0 * S, Red, Gold);
      end if;
   end Elf;

   --  Grumble, a grumpy holly troll: round, leafy and green.
   procedure Grumble (Cr : Ctx; X, Y, S, T : Float; Throwing : Boolean) is
      Stomp : constant Float := (if Throwing then abs (Sin (T * 30.0)) * 3.0 * S else 0.0);
      Leaf  : constant Color := Rgb (0.1, 0.45, 0.15);
      Skin_G  : constant Color := Rgb (0.3, 0.68, 0.25);
      A     : Float;
   begin
      --  feet
      Ellipse (Cr, X - 10.0 * S, Y - 3.0 * S - Stomp, 9.0 * S, 4.5 * S, Rgb (0.15, 0.35, 0.1));
      Ellipse (Cr, X + 10.0 * S, Y - 3.0 * S, 9.0 * S, 4.5 * S, Rgb (0.15, 0.35, 0.1));
      --  holly-leaf hair (spiky leaves around the top of the head)
      for K in 0 .. 6 loop
         A := 3.4 + Float (K) * 0.45;
         Triangle (Cr, X + Cos (A) * 18.0 * S, Y - 32.0 * S + Sin (A) * 18.0 * S,
                   X + Cos (A + 0.25) * 34.0 * S, Y - 32.0 * S + Sin (A + 0.25) * 34.0 * S,
                   X + Cos (A + 0.4) * 18.0 * S, Y - 32.0 * S + Sin (A + 0.4) * 18.0 * S,
                   Leaf);
      end loop;
      Circle (Cr, X - 8.0 * S, Y - 60.0 * S, 3.5 * S, Red);
      Circle (Cr, X - 2.0 * S, Y - 62.0 * S, 3.5 * S, Red);
      Circle (Cr, X - 5.0 * S, Y - 57.0 * S, 3.5 * S, Red);
      --  round body
      Circle (Cr, X, Y - 28.0 * S, 24.0 * S, Skin_G);
      Ellipse (Cr, X, Y - 18.0 * S, 20.0 * S, 12.0 * S, Rgb (0.22, 0.55, 0.18, 0.7));
      Ellipse (Cr, X - 9.0 * S, Y - 40.0 * S, 5.0 * S, 7.0 * S, Rgb (1.0, 1.0, 1.0, 0.25));
      --  arms; one raised with a snowball when throwing
      Line (Cr, X - 20.0 * S, Y - 26.0 * S, X - 30.0 * S, Y - 16.0 * S, 5.0 * S, Skin_G);
      if Throwing then
         Line (Cr, X + 20.0 * S, Y - 30.0 * S, X + 30.0 * S, Y - 48.0 * S, 5.0 * S, Skin_G);
         Circle (Cr, X + 31.0 * S, Y - 53.0 * S, 6.0 * S, Snow);
      else
         Line (Cr, X + 20.0 * S, Y - 26.0 * S, X + 30.0 * S, Y - 16.0 * S, 5.0 * S, Skin_G);
      end if;
      --  grumpy face: bushy brows, red berry nose, frown
      Ellipse (Cr, X - 8.0 * S, Y - 34.0 * S, 5.0 * S, 5.5 * S, White);
      Ellipse (Cr, X + 8.0 * S, Y - 34.0 * S, 5.0 * S, 5.5 * S, White);
      Circle (Cr, X - 7.0 * S, Y - 33.0 * S, 2.2 * S, Black);
      Circle (Cr, X + 7.0 * S, Y - 33.0 * S, 2.2 * S, Black);
      Line (Cr, X - 15.0 * S, Y - 44.0 * S, X - 3.0 * S, Y - 39.0 * S, 3.5 * S,
            Rgb (0.1, 0.25, 0.05));
      Line (Cr, X + 15.0 * S, Y - 44.0 * S, X + 3.0 * S, Y - 39.0 * S, 3.5 * S,
            Rgb (0.1, 0.25, 0.05));
      Circle (Cr, X, Y - 26.0 * S, 6.0 * S, Rgb (0.85, 0.1, 0.12));
      Circle (Cr, X - 2.0 * S, Y - 28.0 * S, 1.8 * S, Rgb (1.0, 0.6, 0.6));
      Line (Cr, X - 8.0 * S, Y - 14.0 * S, X, Y - 17.0 * S, 2.0 * S, Rgb (0.1, 0.25, 0.05));
      Line (Cr, X, Y - 17.0 * S, X + 8.0 * S, Y - 14.0 * S, 2.0 * S, Rgb (0.1, 0.25, 0.05));
   end Grumble;

   --  Krampus from Alpine folklore, drawn cartoon style: shaggy, horned,
   --  with a long tongue and a rattling chain.
   procedure Krampus (Cr : Ctx; X, Y, S, T : Float; Throwing : Boolean) is
      Fur   : constant Color := Rgb (0.35, 0.2, 0.1);
      Light : constant Color := Rgb (0.55, 0.35, 0.2);
      Horn  : constant Color := Rgb (0.9, 0.85, 0.7);
      Shake : constant Float := (if Throwing then Sin (T * 40.0) * 2.0 * S else 0.0);
   begin
      --  hooves and shaggy legs
      Rect (Cr, X - 12.0 * S, Y - 14.0 * S, 8.0 * S, 12.0 * S, Fur);
      Rect (Cr, X + 4.0 * S, Y - 14.0 * S, 8.0 * S, 12.0 * S, Fur);
      Ellipse (Cr, X - 8.0 * S, Y - 2.0 * S, 6.0 * S, 3.0 * S, Black);
      Ellipse (Cr, X + 8.0 * S, Y - 2.0 * S, 6.0 * S, 3.0 * S, Black);
      --  shaggy body with fur tufts
      Ellipse (Cr, X, Y - 28.0 * S, 19.0 * S, 18.0 * S, Fur);
      for K in 0 .. 5 loop
         declare
            Tx : constant Float := X - 17.0 * S + Float (K) * 6.8 * S;
         begin
            Triangle (Cr, Tx - 4.0 * S, Y - 14.0 * S, Tx + 4.0 * S, Y - 14.0 * S,
                      Tx, Y - 8.0 * S, Fur);
         end;
      end loop;
      --  chain across the chest
      for K in 0 .. 4 loop
         Ring (Cr, X - 14.0 * S + Float (K) * 7.0 * S + Shake,
               Y - 34.0 * S + Float (K) * 3.5 * S, 3.0 * S, 1.5 * S, Grey);
      end loop;
      --  arms
      Line (Cr, X - 17.0 * S, Y - 32.0 * S, X - 27.0 * S, Y - 20.0 * S, 6.0 * S, Fur);
      if Throwing then
         Line (Cr, X + 17.0 * S, Y - 34.0 * S, X + 27.0 * S, Y - 52.0 * S, 6.0 * S, Fur);
         Circle (Cr, X + 28.0 * S, Y - 58.0 * S, 7.0 * S, Snow);
      else
         Line (Cr, X + 17.0 * S, Y - 32.0 * S, X + 27.0 * S, Y - 20.0 * S, 6.0 * S, Fur);
      end if;
      --  horns curling outwards
      Triangle (Cr, X - 9.0 * S, Y - 58.0 * S, X - 3.0 * S, Y - 60.0 * S,
                X - 20.0 * S, Y - 78.0 * S, Horn);
      Triangle (Cr, X - 20.0 * S, Y - 78.0 * S, X - 16.0 * S, Y - 74.0 * S,
                X - 26.0 * S, Y - 72.0 * S, Horn);
      Triangle (Cr, X + 9.0 * S, Y - 58.0 * S, X + 3.0 * S, Y - 60.0 * S,
                X + 20.0 * S, Y - 78.0 * S, Horn);
      Triangle (Cr, X + 20.0 * S, Y - 78.0 * S, X + 16.0 * S, Y - 74.0 * S,
                X + 26.0 * S, Y - 72.0 * S, Horn);
      --  head with pointed ears
      Triangle (Cr, X - 12.0 * S, Y - 54.0 * S, X - 24.0 * S, Y - 58.0 * S,
                X - 12.0 * S, Y - 47.0 * S, Light);
      Triangle (Cr, X + 12.0 * S, Y - 54.0 * S, X + 24.0 * S, Y - 58.0 * S,
                X + 12.0 * S, Y - 47.0 * S, Light);
      Circle (Cr, X, Y - 50.0 * S, 13.0 * S, Light);
      --  big cartoon eyes, a cheeky grin and a long tongue
      Circle (Cr, X - 5.0 * S, Y - 53.0 * S, 4.5 * S, Rgb (1.0, 0.85, 0.2));
      Circle (Cr, X + 5.0 * S, Y - 53.0 * S, 4.5 * S, Rgb (1.0, 0.85, 0.2));
      Circle (Cr, X - 4.5 * S, Y - 53.0 * S, 2.0 * S, Black);
      Circle (Cr, X + 5.5 * S, Y - 53.0 * S, 2.0 * S, Black);
      Ellipse (Cr, X, Y - 43.0 * S, 7.0 * S, 3.0 * S, Rgb (0.25, 0.05, 0.05));
      Triangle (Cr, X - 5.0 * S, Y - 45.0 * S, X - 3.0 * S, Y - 45.0 * S,
                X - 4.0 * S, Y - 42.0 * S, White);
      Triangle (Cr, X + 3.0 * S, Y - 45.0 * S, X + 5.0 * S, Y - 45.0 * S,
                X + 4.0 * S, Y - 42.0 * S, White);
      Ellipse (Cr, X + 2.0 * S, Y - 37.0 * S + Abs (Sin (T * 4.0)) * 2.0 * S,
               3.0 * S, 6.0 * S, Rgb (0.9, 0.25, 0.35));
   end Krampus;

   procedure Moon (Cr : Ctx; X, Y, R : Float) is
   begin
      Glow (Cr, X, Y, R * 2.2, Rgb (1.0, 1.0, 0.8, 0.25));
      Circle (Cr, X, Y, R, Rgb (1.0, 0.97, 0.82));
      Circle (Cr, X - R * 0.3, Y - R * 0.2, R * 0.18, Rgb (0.9, 0.86, 0.7));
      Circle (Cr, X + R * 0.35, Y + R * 0.25, R * 0.12, Rgb (0.9, 0.86, 0.7));
      Circle (Cr, X + R * 0.1, Y - R * 0.45, R * 0.09, Rgb (0.9, 0.86, 0.7));
   end Moon;

   procedure Item_Icon (Cr : Ctx; Index : Positive; X, Y, S : Float;
                        Owned : Boolean := True) is
   begin
      if not Owned then
         Ring (Cr, X, Y, S * 0.42, Float'Max (1.0, S * 0.06),
               Alpha (White, 0.35));
         Text (Cr, "?", X, Y + S * 0.18, S * 0.5, Alpha (White, 0.35), Center);
         return;
      end if;
      Glow (Cr, X, Y, S * 0.7, Alpha (Gold, 0.35));
      case Index is
         when 1 =>   --  toy sack
            Ellipse (Cr, X, Y + S * 0.12, S * 0.36, S * 0.32, Brown);
            Triangle (Cr, X - S * 0.15, Y - S * 0.15, X + S * 0.15,
                      Y - S * 0.15, X, Y - S * 0.32, Brown);
            Circle (Cr, X - S * 0.12, Y - S * 0.36, S * 0.1, Red);
            Circle (Cr, X + S * 0.1, Y - S * 0.38, S * 0.09, Green);
            Rect (Cr, X - S * 0.16, Y - S * 0.2, S * 0.32, S * 0.06, Gold);
         when 2 =>   --  sleigh bells
            Bell (Cr, X - S * 0.17, Y + S * 0.05, S * 0.26, -0.3);
            Bell (Cr, X + S * 0.17, Y + S * 0.05, S * 0.26, 0.3);
            Ellipse (Cr, X - S * 0.1, Y - S * 0.3, S * 0.1, S * 0.06, Red);
            Ellipse (Cr, X + S * 0.1, Y - S * 0.3, S * 0.1, S * 0.06, Red);
         when 3 =>   --  north star
            Star (Cr, X, Y, S * 0.46, S * 0.2, 5, 0.0, Gold);
            Star (Cr, X, Y, S * 0.2, S * 0.09, 5, 0.0, White);
         when 4 =>   --  nice list
            Rect (Cr, X - S * 0.28, Y - S * 0.38, S * 0.56, S * 0.76,
                  Rgb (1.0, 0.96, 0.82));
            Round_Rect (Cr, X - S * 0.34, Y - S * 0.44, S * 0.68, S * 0.1,
                        S * 0.05, Rgb (0.6, 0.35, 0.15));
            Round_Rect (Cr, X - S * 0.34, Y + S * 0.34, S * 0.68, S * 0.1,
                        S * 0.05, Rgb (0.6, 0.35, 0.15));
            for I in 0 .. 3 loop
               Line (Cr, X - S * 0.05, Y - S * 0.22 + Float (I) * S * 0.15,
                     X + S * 0.2, Y - S * 0.22 + Float (I) * S * 0.15,
                     Float'Max (1.0, S * 0.04), Grey);
               Line (Cr, X - S * 0.2, Y - S * 0.22 + Float (I) * S * 0.15,
                     X - S * 0.14, Y - S * 0.17 + Float (I) * S * 0.15,
                     Float'Max (1.0, S * 0.04), Green);
               Line (Cr, X - S * 0.14, Y - S * 0.17 + Float (I) * S * 0.15,
                     X - S * 0.08, Y - S * 0.27 + Float (I) * S * 0.15,
                     Float'Max (1.0, S * 0.04), Green);
            end loop;
         when others =>   --  magic snow globe
            Round_Rect (Cr, X - S * 0.32, Y + S * 0.2, S * 0.64, S * 0.2,
                        S * 0.05, Dark_Red);
            Circle (Cr, X, Y - S * 0.06, S * 0.34, Rgb (0.7, 0.9, 1.0, 0.75));
            Tree (Cr, X, Y + S * 0.18, S * 0.36, False, 0.0);
            Circle (Cr, X - S * 0.15, Y - S * 0.2, S * 0.03, White);
            Circle (Cr, X + S * 0.12, Y - S * 0.25, S * 0.03, White);
            Circle (Cr, X + S * 0.2, Y - S * 0.02, S * 0.03, White);
            Ellipse (Cr, X - S * 0.16, Y - S * 0.2, S * 0.05, S * 0.1,
                     Alpha (White, 0.6));
      end case;
   end Item_Icon;

   procedure Night_Sky (Cr : Ctx; T : Float) is
      Sx, Sy, Tw : Float;
   begin
      V_Gradient (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.01, 0.02, 0.09),
                  Rgb (0.16, 0.1, 0.3));
      for I in 1 .. 90 loop
         Sx := Float ((I * 137) mod 800);
         Sy := Float ((I * 71) mod 380) + 5.0;
         Tw := 0.5 + 0.5 * Sin (T * 2.0 + Float (I));
         Circle (Cr, Sx, Sy, 0.8 + Float (I mod 3) * 0.4,
                 Alpha (White, 0.3 + 0.6 * Tw));
      end loop;
   end Night_Sky;

   procedure App_Icon (Cr : Ctx; S : Float) is
      K : constant Float := S / 256.0;
   begin
      Push (Cr, 0.0, 0.0, 0.0, K, K);
      Round_Rect (Cr, 8.0, 8.0, 240.0, 240.0, 48.0, Rgb (0.05, 0.08, 0.25));
      Glow (Cr, 128.0, 140.0, 120.0, Rgb (1.0, 0.85, 0.4, 0.35));
      for I in 1 .. 12 loop
         Circle (Cr, Float ((I * 97) mod 190) + 30.0, Float ((I * 53) mod 50) + 24.0,
                 1.5 + Float (I mod 3) * 0.7, Alpha (White, 0.8));
      end loop;
      Present (Cr, 128.0, 162.0, 130.0, Red, Gold);
      --  a Santa hat sitting on the present
      Triangle (Cr, 78.0, 92.0, 178.0, 92.0, 196.0, 30.0, Red);
      Round_Rect (Cr, 70.0, 84.0, 116.0, 22.0, 11.0, White);
      Circle (Cr, 196.0, 30.0, 14.0, White);
      Round_Rect (Cr, 8.0, 8.0, 240.0, 240.0, 48.0, Rgb (1.0, 1.0, 1.0, 0.0));
      Pop (Cr);
   end App_Icon;

   procedure Theme_Sky (Cr : Ctx; Theme : Positive; T : Float) is
      Y : Float;
   begin
      case Theme is
         when 2 =>
            V_Gradient (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.18, 0.08, 0.3),
                        Rgb (0.95, 0.5, 0.35));
            for I in 1 .. 30 loop
               Circle (Cr, Float ((I * 137) mod 800), Float ((I * 71) mod 200) + 5.0,
                       0.9, Alpha (White, 0.25 + 0.25 * Sin (T * 2.0 + Float (I))));
            end loop;
         when 3 =>
            V_Gradient (Cr, 0.0, 0.0, 800.0, 600.0, Rgb (0.3, 0.33, 0.42),
                        Rgb (0.6, 0.65, 0.75));
         when 4 =>
            Night_Sky (Cr, T);
            for Band in 0 .. 2 loop
               for K in 0 .. 40 loop
                  Y := 90.0 + Float (Band) * 45.0
                    + 35.0 * Sin (Float (K) * 0.25 + T * 0.4 + Float (Band));
                  Glow (Cr, Float (K) * 20.0, Y, 50.0,
                        (if Band = 1 then Rgb (0.6, 0.4, 1.0, 0.1)
                         else Rgb (0.3, 1.0, 0.6, 0.12)));
               end loop;
            end loop;
         when others =>
            Night_Sky (Cr, T);
      end case;
   end Theme_Sky;

end Gfx;
