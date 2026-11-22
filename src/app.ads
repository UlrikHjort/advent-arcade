--  GTK window, drawing area, keyboard hookup and the frame timer.
package App is
   procedure Run;
   procedure Write_Icon (Path : String);   --  PNG for the desktop launcher
   procedure Write_Preview (Path : String); --  1280 x 640 GitHub social preview
end App;
