--  Keyboard and gamepad state. GTK key events are fed in by the app, a
--  gamepad on /dev/input/js0 is read by a background task, and the game
--  queries the combined state once per frame.
with Gdk.Types;

package Input is
   type Key is (K_Left, K_Right, K_Up, K_Down, K_Action, K_Fire, K_Start,
                K_Pause, K_Escape, K_Mute, K_Options, K_Trophies,
                K_Delete, K_Backspace, K_Debug, K_Dbg_Clear, K_Dbg_Kill);

   procedure Press (Val : Gdk.Types.Gdk_Key_Type);
   procedure Release (Val : Gdk.Types.Gdk_Key_Type);

   function Held (K : Key) return Boolean;     --  key is down
   function Pressed (K : Key) return Boolean;  --  went down since last frame
   --  K_Fire (X, C, gamepad B/X) also counts as K_Action in Held/Pressed, so
   --  every stage can use it to jump or fire. Stages that need the two
   --  apart (Chimney Drop: drop vs. shoot) use the exact versions:
   function Held_Exact (K : Key) return Boolean;
   function Pressed_Exact (K : Key) return Boolean;

   function Typed return String;   --  UTF-8 text typed since last frame

   procedure Poll;        --  call once before each logic update (gamepad)
   procedure End_Frame;   --  call once after each logic update
   procedure Clear;       --  forget everything (e.g. on focus loss)

   procedure Start_Gamepad;
   procedure Stop_Gamepad;
   function Gamepad_Connected return Boolean;
   function Gamepad_Count return Natural;
end Input;
