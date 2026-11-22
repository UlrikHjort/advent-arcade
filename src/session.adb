with Ada.Text_IO;
with Ada.Environment_Variables;

package body Session is

   Extra_Every : constant := 30_000;
   Next_Extra  : Natural := Extra_Every;

   procedure Reset is
   begin
      Score := 0;
      Lives := Start_Lives;
      Lives_Lost := 0;
      Next_Extra := Extra_Every;
   end Reset;

   procedure Add_Score (N : Natural) is
   begin
      Score := Score + N;
      if Score > Hi_Score then
         Hi_Score := Score;
      end if;
      while Score >= Next_Extra loop
         Lives := Lives + 1;
         Got_Extra := True;
         Next_Extra := Next_Extra + Extra_Every;
      end loop;
   end Add_Score;

   function File_Name return String is
   begin
      if Ada.Environment_Variables.Exists ("HOME") then
         return Ada.Environment_Variables.Value ("HOME")
           & "/.xmas_arcade_hiscore";
      end if;
      return ".xmas_arcade_hiscore";
   end File_Name;

   procedure Load_Hi is
      F : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Open (F, Ada.Text_IO.In_File, File_Name);
      Hi_Score := Natural'Value (Ada.Text_IO.Get_Line (F));
      Ada.Text_IO.Close (F);
   exception
      when others =>
         if Ada.Text_IO.Is_Open (F) then
            Ada.Text_IO.Close (F);
         end if;
   end Load_Hi;

   procedure Save_Hi is
      F : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, File_Name);
      Ada.Text_IO.Put_Line (F, Natural'Image (Hi_Score));
      Ada.Text_IO.Close (F);
   exception
      when others =>
         null;
   end Save_Hi;

end Session;
