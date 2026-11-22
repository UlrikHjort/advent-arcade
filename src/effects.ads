--  Particles, floating score texts and the falling snow overlay.
with Gfx; use Gfx;

package Effects is
   procedure Clear;
   procedure Burst (X, Y : Float; C : Color; N : Positive;
                    Speed : Float := 160.0; Gravity : Float := 250.0);
   procedure Popup (X, Y : Float; S : String; C : Color := Gold);
   procedure Update (Dt : Float);
   procedure Draw (Cr : Ctx);   --  in the caller's current coordinate frame

   procedure Snow_Update (Dt : Float);
   procedure Snow_Draw (Cr : Ctx; Strength : Float := 1.0);
end Effects;
