--  Top level game flow: title, story, stage intros, HUD, victory.
with Gfx;

package Game is
   procedure Init;
   procedure Shutdown;
   procedure Update (Dt : Float);
   procedure Draw (Cr : Gfx.Ctx);
   function Quit_Requested return Boolean;
end Game;
