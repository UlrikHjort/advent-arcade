with Ada.Calendar;
with Ada.Command_Line;
with Ada.Environment_Variables;
with Ada.Text_IO;

package body Advent is

   type Day_Info is record
      G : Genre;
      L : Level_Num;
   end record;

   --  Genres rotate so every day is different; day 24 is the final battle.
   Order : constant array (0 .. 5) of Genre :=
     (Rooftop, Sleigh, Drop, Maze, Breaker, Sky);

   function Info (D : Day_Num) return Day_Info is
     ((Order ((D - 1) mod 6), (D - 1) / 6 + 1));

   function Genre_Of (D : Day_Num) return Genre is (Info (D).G);
   function Level_Of (D : Day_Num) return Level_Num is (Info (D).L);

   type Str is access constant String;
   Names : constant array (Day_Num) of Str :=
     (new String'("Rooftop Run"),          new String'("Sleigh Dash"),
      new String'("Chimney Drop"),         new String'("Cookie Maze"),
      new String'("Ice Breaker"),          new String'("Sky Patrol"),
      new String'("Twilight Rooftops"),    new String'("Sunset Sleigh Ride"),
      new String'("Windy Chimneys"),       new String'("Candy Cane Maze"),
      new String'("Frozen Lake"),          new String'("Storm Patrol"),
      new String'("Blizzard Roofs"),       new String'("Midnight Run"),
      new String'("Gusty Village"),        new String'("Gingerbread Labyrinth"),
      new String'("Glacier Wall"),         new String'("Aurora Assault"),
      new String'("Northern Lights"),      new String'("Whiteout Dash"),
      new String'("Starlight Delivery"),   new String'("Frost Palace"),
      new String'("Frostbite's Fortress"), new String'("Christmas Eve Showdown"));

   function Name_Of (D : Day_Num) return String is (Names (D).all);

   Open      : Natural := 0;
   To_Go     : Natural := 0;
   Sim       : Boolean := False;
   Completed : array (Day_Num) of Boolean := (others => False);
   Scores    : array (Day_Num) of Natural := (others => 0);

   function File_Name return String is
   begin
      if Ada.Environment_Variables.Exists ("HOME") then
         return Ada.Environment_Variables.Value ("HOME")
           & "/.xmas_arcade_calendar";
      end if;
      return ".xmas_arcade_calendar";
   end File_Name;

   procedure Load is
      F : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Open (F, Ada.Text_IO.In_File, File_Name);
      while not Ada.Text_IO.End_Of_File (F) loop
         declare
            Line : constant String := Ada.Text_IO.Get_Line (F);
            Sp1  : Natural := 0;
            Sp2  : Natural := 0;
         begin
            for I in Line'Range loop
               if Line (I) = ' ' then
                  if Sp1 = 0 then
                     Sp1 := I;
                  elsif Sp2 = 0 then
                     Sp2 := I;
                  end if;
               end if;
            end loop;
            if Sp1 > 0 and then Sp2 > 0 then
               declare
                  D : constant Integer := Integer'Value (Line (Line'First .. Sp1 - 1));
               begin
                  if D in Day_Num then
                     Completed (D) := Line (Sp1 + 1 .. Sp2 - 1) = "1";
                     Scores (D) := Natural'Value (Line (Sp2 + 1 .. Line'Last));
                  end if;
               end;
            end if;
         exception
            when others =>
               null;   --  ignore a damaged line
         end;
      end loop;
      Ada.Text_IO.Close (F);
   exception
      when others =>
         if Ada.Text_IO.Is_Open (F) then
            Ada.Text_IO.Close (F);
         end if;
   end Load;

   procedure Save is
      F : Ada.Text_IO.File_Type;
   begin
      Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, File_Name);
      for D in Day_Num loop
         Ada.Text_IO.Put_Line
           (F, Integer'Image (D) (2 .. Integer'Image (D)'Last) & " "
            & (if Completed (D) then "1" else "0") & Natural'Image (Scores (D)));
      end loop;
      Ada.Text_IO.Close (F);
   exception
      when others =>
         null;
   end Save;

   procedure Init is
      use Ada.Calendar;
      Now   : constant Time := Clock;
      M     : constant Month_Number := Month (Now);
      Dd    : constant Day_Number := Day (Now);
   begin
      --  Doors open from December 1st and stay open through January.
      if M = 12 then
         Open := Natural'Min (Dd, 24);
      elsif M = 1 then
         Open := 24;
      else
         Open := 0;
         declare
            Dec_1 : constant Time := Time_Of (Year (Now), 12, 1);   --  local midnight
         begin
            To_Go := Natural (Float'Ceiling (Float (Dec_1 - Now) / 86_400.0));
         end;
      end if;

      --  Command line overrides, handy for testing:
      --    --day N   pretend it is December N
      --    --all     open all 24 doors
      for I in 1 .. Ada.Command_Line.Argument_Count loop
         declare
            A : constant String := Ada.Command_Line.Argument (I);
         begin
            if A = "--all" then
               Open := 24;
               Sim := True;
            elsif A = "--day" and then I < Ada.Command_Line.Argument_Count then
               Open := Natural'Max (0, Natural'Min
                 (24, Integer'Value (Ada.Command_Line.Argument (I + 1))));
               Sim := True;
            end if;
         exception
            when others =>
               null;
         end;
      end loop;
      Load;
   end Init;

   function Open_Count return Natural is (Open);
   function Is_Open (D : Day_Num) return Boolean is (D <= Open);
   function Days_To_Go return Natural is (To_Go);
   function Simulated return Boolean is (Sim);

   function Done (D : Day_Num) return Boolean is (Completed (D));
   function Best (D : Day_Num) return Natural is (Scores (D));

   function Done_Count return Natural is
      N : Natural := 0;
   begin
      for D in Day_Num loop
         if Completed (D) then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Done_Count;

   function Total_Best return Natural is
      N : Natural := 0;
   begin
      for D in Day_Num loop
         N := N + Scores (D);
      end loop;
      return N;
   end Total_Best;

   procedure Record_Clear (D : Day_Num; Score : Natural) is
   begin
      Completed (D) := True;
      Scores (D) := Natural'Max (Scores (D), Score);
      Save;
   end Record_Clear;

end Advent;
