with Gdk.Types.Keysyms; use Gdk.Types.Keysyms;
with Interfaces;        use Interfaces;
with Interfaces.C;
with Interfaces.C.Strings;
with System;
with GNAT.OS_Lib;

package body Input is
   use Gdk.Types;

   type Key_Bool is array (Key) of Boolean;

   Down     : Key_Bool := (others => False);
   Latch    : Key_Bool := (others => False);
   Pad_Down : Key_Bool := (others => False);

   Text_Buf : String (1 .. 64);
   Text_Len : Natural := 0;

   function Ch (C : Character) return Gdk_Key_Type is
     (Gdk_Key_Type (Character'Pos (C)));

   procedure Map (V : Gdk_Key_Type; K : out Key; Found : out Boolean) is
   begin
      Found := True;
      if V = GDK_Left or else V = Ch ('a') or else V = Ch ('A') then
         K := K_Left;
      elsif V = GDK_Right or else V = Ch ('d') or else V = Ch ('D') then
         K := K_Right;
      elsif V = GDK_Up or else V = Ch ('w') or else V = Ch ('W') then
         K := K_Up;
      elsif V = GDK_Down or else V = Ch ('s') or else V = Ch ('S') then
         K := K_Down;
      elsif V = GDK_space or else V = Ch ('z') or else V = Ch ('Z') then
         K := K_Action;
      elsif V = Ch ('x') or else V = Ch ('X') or else V = Ch ('c') or else V = Ch ('C')
        or else V = GDK_Control_L or else V = GDK_Control_R
      then
         K := K_Fire;
      elsif V = GDK_Return or else V = GDK_KP_Enter then
         K := K_Start;
      elsif V = Ch ('p') or else V = Ch ('P') then
         K := K_Pause;
      elsif V = Ch ('o') or else V = Ch ('O') then
         K := K_Options;
      elsif V = Ch ('t') or else V = Ch ('T') then
         K := K_Trophies;
      elsif V = Ch ('m') or else V = Ch ('M') then
         K := K_Mute;
      elsif V = Ch ('n') or else V = Ch ('N') then
         K := K_Dbg_Clear;
      elsif V = Ch ('k') or else V = Ch ('K') then
         K := K_Dbg_Kill;
      elsif V = GDK_Escape then
         K := K_Escape;
      elsif V = GDK_Delete then
         K := K_Delete;
      elsif V = GDK_BackSpace then
         K := K_Backspace;
      elsif V = GDK_F3 then
         K := K_Debug;
      else
         K := K_Left;
         Found := False;
      end if;
   end Map;

   --  Latin-1 key values (which include æ, ø, å) are encoded as UTF-8.
   procedure Add_Text (V : Gdk_Key_Type) is
      C : constant Natural := Natural (V);
   begin
      if C in 32 .. 126 and then Text_Len < Text_Buf'Last then
         Text_Len := Text_Len + 1;
         Text_Buf (Text_Len) := Character'Val (C);
      elsif C in 160 .. 255 and then Text_Len < Text_Buf'Last - 1 then
         Text_Buf (Text_Len + 1) := Character'Val (16#C0# + C / 64);
         Text_Buf (Text_Len + 2) := Character'Val (16#80# + C mod 64);
         Text_Len := Text_Len + 2;
      end if;
   end Add_Text;

   procedure Press (Val : Gdk_Key_Type) is
      K : Key;
      F : Boolean;
   begin
      Add_Text (Val);
      Map (Val, K, F);
      if F then
         if not Down (K) then
            Latch (K) := True;   --  ignore auto-repeat
         end if;
         Down (K) := True;
      end if;
   end Press;

   procedure Release (Val : Gdk_Key_Type) is
      K : Key;
      F : Boolean;
   begin
      Map (Val, K, F);
      if F then
         Down (K) := False;
      end if;
   end Release;

   function Held_Exact (K : Key) return Boolean is (Down (K) or else Pad_Down (K));
   function Pressed_Exact (K : Key) return Boolean is (Latch (K));

   function Held (K : Key) return Boolean is
     (Held_Exact (K) or else (K = K_Action and then Held_Exact (K_Fire)));
   function Pressed (K : Key) return Boolean is
     (Latch (K) or else (K = K_Action and then Latch (K_Fire)));
   function Typed return String is (Text_Buf (1 .. Text_Len));

   ---------------------------------------------------------------------
   --  Gamepad (Linux joystick API)
   ---------------------------------------------------------------------

   --  Each connected controller has three sources (stick, d-pad, buttons);
   --  a key is held if any source on any controller holds it.
   Max_Pads : constant := 4;
   subtype Source is Natural range 0 .. 3 * Max_Pads - 1;
   Stick   : constant := 0;
   Hat     : constant := 1;
   Buttons : constant := 2;
   type Source_State is array (Key, Source) of Boolean;

   protected Pad is
      procedure Set (K : Key; S : Source; Value : Boolean);
      procedure Release_Source (Dev : Natural);
      procedure Take (D : out Key_Bool; L : out Key_Bool);
      procedure Set_Count (N : Natural);
      function Count return Natural;
      procedure Stop;
      function Stopping return Boolean;
   private
      State   : Source_State := (others => (others => False));
      Latched : Key_Bool := (others => False);
      Conn    : Natural := 0;
      Halt    : Boolean := False;
   end Pad;

   protected body Pad is
      function Any (K : Key) return Boolean is
        (for some S in Source => State (K, S));

      procedure Set (K : Key; S : Source; Value : Boolean) is
         Was : constant Boolean := Any (K);
      begin
         State (K, S) := Value;
         if Value and then not Was then
            Latched (K) := True;
         end if;
      end Set;

      procedure Release_Source (Dev : Natural) is
      begin
         for K in Key loop
            for S in Dev * 3 .. Dev * 3 + 2 loop
               State (K, S) := False;
            end loop;
         end loop;
      end Release_Source;

      procedure Take (D : out Key_Bool; L : out Key_Bool) is
      begin
         for K in Key loop
            D (K) := Any (K);
         end loop;
         L := Latched;
         Latched := (others => False);
      end Take;

      procedure Set_Count (N : Natural) is
      begin
         Conn := N;
      end Set_Count;

      function Count return Natural is (Conn);

      procedure Stop is
      begin
         Halt := True;
      end Stop;

      function Stopping return Boolean is (Halt);
   end Pad;

   package C renames Interfaces.C;
   use type C.int, C.long, C.size_t;

   O_NONBLOCK : constant C.int := 8#4000#;
   EAGAIN     : constant := 11;

   function C_Open (Path : C.Strings.chars_ptr; Flags : C.int) return C.int
     with Import, Convention => C, External_Name => "open";
   function C_Read (Fd : C.int; Buf : System.Address; N : C.size_t) return C.long
     with Import, Convention => C, External_Name => "read";
   function C_Close (Fd : C.int) return C.int
     with Import, Convention => C, External_Name => "close";

   type Js_Event is record
      Time   : Unsigned_32;
      Value  : Integer_16;
      Kind   : Unsigned_8;
      Number : Unsigned_8;
   end record with Convention => C;

   task type Pad_Reader;
   type Pad_Reader_Access is access Pad_Reader;
   Reader : Pad_Reader_Access;

   task body Pad_Reader is
      Dead : constant Integer_16 := 12_000;

      --  Axes that rest at an extreme (pedals, analog triggers) are ignored,
      --  so an untouched pedal never looks like a held direction.
      type Axis_Flags is array (Unsigned_8) of Boolean;
      type Device is record
         Fd       : C.int := -1;
         Centered : Axis_Flags := (others => True);
      end record;
      Devs  : array (0 .. Max_Pads - 1) of Device;
      Ev    : aliased Js_Event;
      N     : C.long;
      Retry : Duration := 0.0;
      Busy  : Boolean;
      Ignore : C.int;
      pragma Unreferenced (Ignore);

      procedure Recount is
         Cnt : Natural := 0;
      begin
         for D of Devs loop
            if D.Fd >= 0 then
               Cnt := Cnt + 1;
            end if;
         end loop;
         Pad.Set_Count (Cnt);
      end Recount;

      procedure Try_Open is
         Path : C.Strings.chars_ptr;
      begin
         for I in Devs'Range loop
            if Devs (I).Fd < 0 then
               Path := C.Strings.New_String ("/dev/input/js" & Character'Val (48 + I));
               Devs (I) := (Fd => C_Open (Path, O_NONBLOCK), Centered => (others => True));
               C.Strings.Free (Path);
            end if;
         end loop;
         Recount;
      end Try_Open;

      procedure Handle (Dev : Natural) is
         Init : constant Boolean := (Ev.Kind and 16#80#) /= 0;
         Kind : constant Unsigned_8 := Ev.Kind and 16#7F#;
         V    : constant Integer_16 := Ev.Value;
         Base : constant Natural := Dev * 3;
      begin
         if Kind = 1 then          --  button
            case Ev.Number is
               when 0 | 3  => Pad.Set (K_Action, Base + Buttons, V /= 0);
               when 1 | 2  => Pad.Set (K_Fire, Base + Buttons, V /= 0);
               when 6      => Pad.Set (K_Escape, Base + Buttons, V /= 0);
               when 7      =>
                  Pad.Set (K_Start, Base + Buttons, V /= 0);
                  Pad.Set (K_Pause, Base + Buttons, V /= 0);
               when others => null;
            end case;
         elsif Kind = 2 then       --  axis
            if Init then
               Devs (Dev).Centered (Ev.Number) := abs Integer (V) < 8_000;
            end if;
            if not Devs (Dev).Centered (Ev.Number) then
               return;
            end if;
            case Ev.Number is
               when 0 =>
                  Pad.Set (K_Left, Base + Stick, V < -Dead);
                  Pad.Set (K_Right, Base + Stick, V > Dead);
               when 1 =>
                  Pad.Set (K_Up, Base + Stick, V < -Dead);
                  Pad.Set (K_Down, Base + Stick, V > Dead);
               when 6 =>
                  Pad.Set (K_Left, Base + Hat, V < -Dead);
                  Pad.Set (K_Right, Base + Hat, V > Dead);
               when 7 =>
                  Pad.Set (K_Up, Base + Hat, V < -Dead);
                  Pad.Set (K_Down, Base + Hat, V > Dead);
               when others => null;
            end case;
         end if;
      end Handle;

   begin
      while not Pad.Stopping loop
         if Retry <= 0.0 then
            Try_Open;   --  pick up newly plugged controllers every 2 s
            Retry := 2.0;
         end if;
         Busy := False;
         for I in Devs'Range loop
            if Devs (I).Fd >= 0 then
               N := C_Read (Devs (I).Fd, Ev'Address, Js_Event'Size / 8);
               if N = C.long (Js_Event'Size / 8) then
                  Handle (I);
                  Busy := True;
               elsif N = 0 or else (N < 0 and then GNAT.OS_Lib.Errno /= EAGAIN) then
                  Ignore := C_Close (Devs (I).Fd);   --  unplugged
                  Devs (I).Fd := -1;
                  Pad.Release_Source (I);
                  Recount;
               end if;
            end if;
         end loop;
         if not Busy then
            delay 0.005;
            Retry := Retry - 0.005;
         end if;
      end loop;
      for D of Devs loop
         if D.Fd >= 0 then
            Ignore := C_Close (D.Fd);
         end if;
      end loop;
   exception
      when others =>
         Pad.Set_Count (0);   --  never take the game down
   end Pad_Reader;

   procedure Start_Gamepad is
   begin
      if Reader = null then
         Reader := new Pad_Reader;
      end if;
   end Start_Gamepad;

   procedure Stop_Gamepad is
   begin
      Pad.Stop;
   end Stop_Gamepad;

   function Gamepad_Connected return Boolean is (Pad.Count > 0);
   function Gamepad_Count return Natural is (Pad.Count);

   procedure Poll is
      L : Key_Bool;
   begin
      Pad.Take (Pad_Down, L);
      for K in Key loop
         Latch (K) := Latch (K) or else L (K);
      end loop;
   end Poll;

   procedure End_Frame is
   begin
      Latch := (others => False);
      Text_Len := 0;
   end End_Frame;

   procedure Clear is
   begin
      Down := (others => False);
      Latch := (others => False);
      Text_Len := 0;
   end Clear;
end Input;
