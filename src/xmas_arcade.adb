--  Save Christmas! - an arcade advent calendar.
--    xmas_arcade [--day N | --all | --debug]
--    xmas_arcade --write-icon FILE.png
with Ada.Command_Line;
with App;

procedure Xmas_Arcade is
begin
   if Ada.Command_Line.Argument_Count = 2
     and then Ada.Command_Line.Argument (1) = "--write-icon"
   then
      App.Write_Icon (Ada.Command_Line.Argument (2));
   else
      App.Run;
   end if;
end Xmas_Arcade;
