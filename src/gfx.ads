--  Drawing helpers on top of Cairo, plus all the hand drawn game sprites.
--  All coordinates are in the logical 800 x 600 game space.
with Cairo;

package Gfx is

   subtype Ctx is Cairo.Cairo_Context;

   type Color is record
      R, G, B : Float := 1.0;
      A       : Float := 1.0;
   end record;

   function Rgb (R, G, B : Float; A : Float := 1.0) return Color;
   function Alpha (C : Color; A : Float) return Color;
   function Mix (C1, C2 : Color; T : Float) return Color;

   White      : constant Color := (1.0, 1.0, 1.0, 1.0);
   Black      : constant Color := (0.0, 0.0, 0.0, 1.0);
   Red        : constant Color := (0.86, 0.10, 0.12, 1.0);
   Dark_Red   : constant Color := (0.50, 0.04, 0.08, 1.0);
   Green      : constant Color := (0.12, 0.62, 0.22, 1.0);
   Dark_Green : constant Color := (0.04, 0.34, 0.16, 1.0);
   Gold       : constant Color := (1.00, 0.80, 0.20, 1.0);
   Snow       : constant Color := (0.95, 0.97, 1.00, 1.0);
   Ice        : constant Color := (0.60, 0.85, 1.00, 1.0);
   Brown      : constant Color := (0.45, 0.27, 0.12, 1.0);
   Skin       : constant Color := (1.00, 0.82, 0.70, 1.0);
   Orange     : constant Color := (1.00, 0.50, 0.10, 1.0);
   Night      : constant Color := (0.03, 0.05, 0.15, 1.0);
   Grey       : constant Color := (0.50, 0.50, 0.55, 1.0);

   type Align is (Left, Center, Right);

   --  Transform stack helpers
   procedure Push (Cr : Ctx; Dx, Dy : Float; Rot : Float := 0.0;
                   Sx : Float := 1.0; Sy : Float := 1.0);
   procedure Pop (Cr : Ctx);

   --  Primitives
   procedure Set (Cr : Ctx; C : Color);
   procedure Rect (Cr : Ctx; X, Y, W, H : Float; C : Color);
   procedure Round_Rect (Cr : Ctx; X, Y, W, H, R : Float; C : Color);
   procedure Circle (Cr : Ctx; X, Y, R : Float; C : Color);
   procedure Ellipse (Cr : Ctx; X, Y, Rx, Ry : Float; C : Color);
   procedure Ring (Cr : Ctx; X, Y, R, Width : Float; C : Color);
   procedure Line (Cr : Ctx; X1, Y1, X2, Y2, Width : Float; C : Color);
   procedure Triangle (Cr : Ctx; X1, Y1, X2, Y2, X3, Y3 : Float; C : Color);
   procedure Star (Cr : Ctx; X, Y, R_Out, R_In : Float; Points : Positive;
                   Rot : Float; C : Color);
   procedure Glow (Cr : Ctx; X, Y, R : Float; C : Color);
   procedure V_Gradient (Cr : Ctx; X, Y, W, H : Float; Top, Bottom : Color);
   procedure Text (Cr : Ctx; S : String; X, Y, Size : Float; C : Color;
                   A : Align := Left);
   procedure Text_Outlined (Cr : Ctx; S : String; X, Y, Size : Float;
                            C : Color; A : Align := Center;
                            Outline : Color := Black);

   --  Sprites
   procedure Santa (Cr : Ctx; X, Y : Float; Facing : Integer;
                    Walk : Float; Air : Boolean);
   --  X, Y = point between the feet
   procedure Santa_Face (Cr : Ctx; X, Y, R, Dir_X, Dir_Y, Mouth : Float);
   procedure Present (Cr : Ctx; X, Y, S : Float; Box, Ribbon : Color);
   procedure Snowman (Cr : Ctx; X, Y, S, Phase : Float);
   --  X, Y = bottom center, about 58 * S tall
   procedure Tree (Cr : Ctx; X, Y, H : Float; Lights : Boolean; T : Float);
   procedure Snowflake (Cr : Ctx; X, Y, R, Rot : Float; C : Color);
   procedure Bell (Cr : Ctx; X, Y, R, Swing : Float);
   procedure Candy_Cane (Cr : Ctx; X, Y, H, Rot : Float);
   procedure Cookie (Cr : Ctx; X, Y, R : Float);
   procedure Sleigh_Top (Cr : Ctx; X, Y, T : Float);
   procedure Sleigh_Side (Cr : Ctx; X, Y, S, T : Float);
   procedure Frost_Sprite (Cr : Ctx; X, Y, R : Float; Tint : Color;
                           Look_X, Look_Y, T : Float;
                           Scared : Boolean := False;
                           Eyes_Only : Boolean := False);
   procedure Goblin_Drone (Cr : Ctx; X, Y, R, T : Float; Hurt : Boolean);
   procedure Ice_Mine (Cr : Ctx; X, Y, R, T : Float; Hurt : Boolean);
   procedure Frostbite (Cr : Ctx; X, Y, S, T : Float; Hurt : Boolean);
   procedure Reindeer_Face (Cr : Ctx; X, Y, S : Float; Happy : Boolean);
   procedure Grumble (Cr : Ctx; X, Y, S, T : Float; Throwing : Boolean);
   procedure Elf (Cr : Ctx; X, Y, S : Float; Facing : Integer; Hop : Float;
                  Carrying : Boolean);
   --  X, Y = between the feet, about 36 * S tall; Hop 0 .. 1 lifts the elf
   procedure Krampus (Cr : Ctx; X, Y, S, T : Float; Throwing : Boolean);
   --  X, Y = between the feet; about 62 * S pixels tall
   procedure Moon (Cr : Ctx; X, Y, R : Float);
   procedure Item_Icon (Cr : Ctx; Index : Positive; X, Y, S : Float;
                        Owned : Boolean := True);
   procedure Night_Sky (Cr : Ctx; T : Float);   --  gradient + stars
   procedure App_Icon (Cr : Ctx; S : Float);   --  the game icon, S x S pixels
   procedure Theme_Sky (Cr : Ctx; Theme : Positive; T : Float);
   --  1 night, 2 dusk, 3 blizzard, 4 northern lights

end Gfx;
