with Ada.Calendar;     use Ada.Calendar;
with Glib;             use Glib;
with Glib.Main;        use Glib.Main;
with Gdk.Event;        use Gdk.Event;
with Gtk.Main;
with Gtk.Widget;       use Gtk.Widget;
with Gtk.Window;       use Gtk.Window;
with Gtk.Drawing_Area; use Gtk.Drawing_Area;
with Gdk.Pixbuf;       use Gdk.Pixbuf;
with Gdk.Types.Keysyms;
with Cairo;            use Cairo;
with Cairo.Image_Surface;
with Cairo.Png;
with Gfx;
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
   Is_Full : Boolean := False;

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
      use type Gdk.Types.Gdk_Key_Type;
   begin
      if Event.Keyval = Gdk.Types.Keysyms.GDK_F11 then
         if Is_Full then
            Win.Unfullscreen;
         else
            Win.Fullscreen;
         end if;
         Is_Full := not Is_Full;
         return True;
      end if;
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
      Game.Focus_Lost;   --  e.g. Alt+Tab mid-game: pause instead of losing a life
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
         Input.Poll;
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

   function Icon_Surface (Size : Integer) return Cairo_Surface is
      Surf : constant Cairo_Surface :=
        Cairo.Image_Surface.Create (Cairo.Image_Surface.Cairo_Format_ARGB32,
                                    Gint (Size), Gint (Size));
      Cr   : constant Cairo_Context := Create (Surf);
   begin
      Gfx.App_Icon (Cr, Float (Size));
      Destroy (Cr);
      return Surf;
   end Icon_Surface;

   procedure Write_Icon (Path : String) is
      Surf : constant Cairo_Surface := Icon_Surface (256);
      St   : constant Cairo_Status := Cairo.Png.Write_To_Png (Surf, Path);
      pragma Unreferenced (St);
   begin
      Surface_Destroy (Surf);
   end Write_Icon;

   procedure Write_Preview (Path : String) is
      Surf : constant Cairo_Surface :=
        Cairo.Image_Surface.Create (Cairo.Image_Surface.Cairo_Format_ARGB32, 1280, 640);
      Cr   : constant Cairo_Context := Create (Surf);
      St   : Cairo_Status;
      pragma Unreferenced (St);
   begin
      Game.Draw_Preview (Cr);
      Destroy (Cr);
      St := Cairo.Png.Write_To_Png (Surf, Path);
      Surface_Destroy (Surf);
   end Write_Preview;

   procedure Run is
      Id   : G_Source_Id;
      pragma Unreferenced (Id);
      Surf : Cairo_Surface;
      Icon : Gdk_Pixbuf;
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
      Surf := Icon_Surface (128);
      Icon := Get_From_Surface (Surf, 0, 0, 128, 128);
      Win.Set_Icon (Icon);
      Surface_Destroy (Surf);
      Win.Show_All;
      Input.Start_Gamepad;

      Sound.Init;
      Game.Init;
      Last := Clock;
      Id := Timeout_Add (8, Tick'Access);
      Gtk.Main.Main;
      Game.Shutdown;
      Sound.Shutdown;
      Input.Stop_Gamepad;
   end Run;

end App;
