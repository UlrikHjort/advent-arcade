--  Keyboard state: GTK key events are fed in, stages query it per frame.
with Gdk.Types;

package Input is
   type Key is (K_Left, K_Right, K_Up, K_Down, K_Action, K_Start,
                K_Pause, K_Escape, K_Mute, K_Options, K_1, K_2, K_3, K_4, K_5);

   procedure Press (Val : Gdk.Types.Gdk_Key_Type);
   procedure Release (Val : Gdk.Types.Gdk_Key_Type);

   function Held (K : Key) return Boolean;     --  key is down
   function Pressed (K : Key) return Boolean;  --  went down since last frame

   procedure End_Frame;   --  call once after each logic update
   procedure Clear;       --  forget everything (e.g. on focus loss)
end Input;
