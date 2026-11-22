with Gdk.Types.Keysyms; use Gdk.Types.Keysyms;

package body Input is
   use Gdk.Types;

   Down  : array (Key) of Boolean := (others => False);
   Latch : array (Key) of Boolean := (others => False);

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
      elsif V = GDK_space or else V = Ch ('z') or else V = Ch ('Z')
        or else V = Ch ('x') or else V = Ch ('X')
      then
         K := K_Action;
      elsif V = GDK_Return or else V = GDK_KP_Enter then
         K := K_Start;
      elsif V = Ch ('p') or else V = Ch ('P') then
         K := K_Pause;
      elsif V = Ch ('o') or else V = Ch ('O') then
         K := K_Options;
      elsif V = Ch ('m') or else V = Ch ('M') then
         K := K_Mute;
      elsif V = GDK_Escape then
         K := K_Escape;
      elsif V = Ch ('1') then
         K := K_1;
      elsif V = Ch ('2') then
         K := K_2;
      elsif V = Ch ('3') then
         K := K_3;
      elsif V = Ch ('4') then
         K := K_4;
      elsif V = Ch ('5') then
         K := K_5;
      else
         K := K_Left;
         Found := False;
      end if;
   end Map;

   procedure Press (Val : Gdk_Key_Type) is
      K : Key;
      F : Boolean;
   begin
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

   function Held (K : Key) return Boolean is (Down (K));
   function Pressed (K : Key) return Boolean is (Latch (K));

   procedure End_Frame is
   begin
      Latch := (others => False);
   end End_Frame;

   procedure Clear is
   begin
      Down := (others => False);
      Latch := (others => False);
   end Clear;
end Input;
