--  Top level game flow: title, story, stage intros, HUD, victory.
with Gfx;

package Game is
   procedure Init;
   procedure Shutdown;
   procedure Update (Dt : Float);
   procedure Draw (Cr : Gfx.Ctx);
   function Quit_Requested return Boolean;
   procedure Focus_Lost;   --  the window lost focus: pause a running game

   --  The 1280 x 640 GitHub social preview image (xmas_arcade --write-preview)
   procedure Draw_Preview (Cr : Gfx.Ctx);
end Game;
