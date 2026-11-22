--  Save Christmas! - an arcade advent calendar.
--    xmas_arcade [--day N | --all | --debug]
--    xmas_arcade --write-icon FILE.png        256 x 256 application icon
--    xmas_arcade --write-preview FILE.png     1280 x 640 GitHub social preview
with Ada.Command_Line;
with App;

procedure Xmas_Arcade is
   use Ada.Command_Line;
begin
   if Argument_Count = 2 and then Argument (1) = "--write-icon" then
      App.Write_Icon (Argument (2));
   elsif Argument_Count = 2 and then Argument (1) = "--write-preview" then
      App.Write_Preview (Argument (2));
   else
      App.Run;
   end if;
end Xmas_Arcade;
