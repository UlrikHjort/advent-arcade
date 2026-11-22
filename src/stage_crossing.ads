with Cairo;
with Session;

package Stage_Crossing is
   procedure Start (Level : Positive);   --  fresh start, Level 1 .. 4
   procedure Respawn;    --  continue after losing a life (keeps progress)
   procedure Update (Dt : Float);
   procedure Draw (Cr : Cairo.Cairo_Context);
   function Status return Session.Stage_Status;
   function Progress return String;    --  short HUD text
   function Goal_Text return String;   --  goal line for the intro card
   function Perfect return Boolean;    --  stage challenge met (third star)
   function Perfect_Text return String;
end Stage_Crossing;
