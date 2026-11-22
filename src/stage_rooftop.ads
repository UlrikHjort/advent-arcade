with Cairo;
with Session;

package Stage_Rooftop is
   procedure Start (Level : Positive);   --  fresh start, Level 1 .. 4
   procedure Respawn;    --  continue after losing a life (keeps progress)
   procedure Update (Dt : Float);
   procedure Draw (Cr : Cairo.Cairo_Context);
   function Status return Session.Stage_Status;
   function Progress return String;    --  short HUD text
   function Goal_Text return String;   --  goal line for the intro card
end Stage_Rooftop;
