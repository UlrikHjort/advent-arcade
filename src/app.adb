with Ada.Calendar;     use Ada.Calendar;
with Glib;             use Glib;
with Glib.Main;        use Glib.Main;
with Gdk.Event;        use Gdk.Event;
with Gtk.Main;
with Gtk.Widget;       use Gtk.Widget;
with Gtk.Window;       use Gtk.Window;
with Gtk.Drawing_Area; use Gtk.Drawing_Area;
with Cairo;            use Cairo;
with Game;
with Input;
with Sound;

package body App is

   Logical_W : constant Float := 800.0;
   Logical_H : constant Float := 600.0;
   Step      : constant Float := 1.0 / 60.0;

   Win     : Gtk_Window;
   Area    : Gtk_Drawing_Area;
   Last    : Time;
   Acc     : Float := 0.0;
   Closing : Boolean := False;

   function On_Draw
     (Self : access Gtk_Widget_Record'Class; Cr : Cairo_Context) return Boolean
   is
      W : constant Float := Float (Self.Get_Allocated_Width);
      H : constant Float := Float (Self.Get_Allocated_Height);
      S : constant Float := Float'Min (W / Logical_W, H / Logical_H);
   begin
      Set_Source_Rgb (Cr, 0.0, 0.0, 0.0);
      Paint (Cr);
      Translate (Cr, Gdouble ((W - Logical_W * S) / 2.0),
                 Gdouble ((H - Logical_H * S) / 2.0));
      Scale (Cr, Gdouble (S), Gdouble (S));
      Rectangle (Cr, 0.0, 0.0, Gdouble (Logical_W), Gdouble (Logical_H));
      Clip (Cr);
      Game.Draw (Cr);
      return True;
   end On_Draw;

   function On_Key_Press
     (Self : access Gtk_Widget_Record'Class; Event : Gdk_Event_Key) return Boolean
   is
      pragma Unreferenced (Self);
   begin
      Input.Press (Event.Keyval);
      return True;
   end On_Key_Press;

   function On_Key_Release
     (Self : access Gtk_Widget_Record'Class; Event : Gdk_Event_Key) return Boolean
   is
      pragma Unreferenced (Self);
   begin
      Input.Release (Event.Keyval);
      return True;
   end On_Key_Release;

   function On_Focus_Out
     (Self : access Gtk_Widget_Record'Class; Event : Gdk_Event_Focus) return Boolean
   is
      pragma Unreferenced (Self, Event);
   begin
      Input.Clear;
      return False;
   end On_Focus_Out;

   procedure On_Destroy (Self : access Gtk_Widget_Record'Class) is
      pragma Unreferenced (Self);
   begin
      Closing := True;
      Gtk.Main.Main_Quit;
   end On_Destroy;

   function Tick return Boolean is
      Now : constant Time := Clock;
   begin
      if Closing then
         return False;
      end if;
      Acc := Acc + Float (Now - Last);
      Last := Now;
      if Acc > 0.1 then
         Acc := 0.1;
      end if;
      while Acc >= Step loop
         Game.Update (Step);
         Input.End_Frame;
         Acc := Acc - Step;
      end loop;
      if Game.Quit_Requested then
         Win.Destroy;
         return False;
      end if;
      Area.Queue_Draw;
      return True;
   end Tick;

   procedure Run is
      Id : G_Source_Id;
      pragma Unreferenced (Id);
   begin
      Gtk.Main.Init;
      Gtk_New (Win);
      Win.Set_Title ("Save Christmas! - Xmas Arcade");
      Win.Set_Default_Size (1024, 768);
      Gtk_New (Area);
      Win.Add (Area);
      Area.On_Draw (On_Draw'Access);
      Win.On_Key_Press_Event (On_Key_Press'Access);
      Win.On_Key_Release_Event (On_Key_Release'Access);
      Win.On_Focus_Out_Event (On_Focus_Out'Access);
      Win.On_Destroy (On_Destroy'Access);
      Win.Show_All;

      Sound.Init;
      Game.Init;
      Last := Clock;
      Id := Timeout_Add (8, Tick'Access);
      Gtk.Main.Main;
      Game.Shutdown;
      Sound.Shutdown;
   end Run;

end App;
