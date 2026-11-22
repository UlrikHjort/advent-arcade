with Ada.Calendar;
with Ada.Command_Line;
with Ada.Environment_Variables;
with Ada.Text_IO;

package body Advent is

   use type Session.Difficulty_T;

   type Day_Info is record
      G : Genre;
      L : Level_Num;
   end record;

   --  Nine games over 24 days. Six of them are played three times and
   --  Sleigh Dash, Chimney Drop and Ice Breaker twice, always getting
   --  harder (Tree Climb uses levels 1-3 for its three villains).
   --  Frostbite flees on days 8 and 14 and is beaten on Christmas Eve.
   Schedule : constant array (Day_Num) of Day_Info :=
     ((Rooftop, 1),  (Sleigh, 1),   (Drop, 1),     (Climb, 1),
      (Crossing, 1), (Maze, 1),     (Rescue, 1),   (Sky, 1),
      (Breaker, 1),  (Crossing, 3), (Climb, 2),    (Rescue, 3),
      (Rooftop, 3),  (Sky, 3),      (Maze, 3),     (Sleigh, 4),
      (Rooftop, 4),  (Climb, 3),    (Breaker, 4),  (Crossing, 4),
      (Drop, 4),     (Rescue, 4),   (Maze, 4),     (Sky, 4));

   function Genre_Of (D : Day_Num) return Genre is (Schedule (D).G);
   function Level_Of (D : Day_Num) return Level_Num is (Schedule (D).L);

   type Str is access constant String;
   Names : constant array (Genre, Level_Num) of Str :=
     (Rooftop => (new String'("Rooftop Run"), new String'("Twilight Rooftops"),
                  new String'("Blizzard Roofs"), new String'("Northern Lights")),
      Sleigh  => (new String'("Sleigh Dash"), new String'("Sunset Sleigh Ride"),
                  new String'("Midnight Run"), new String'("Whiteout Dash")),
      Drop    => (new String'("Chimney Drop"), new String'("Windy Chimneys"),
                  new String'("Gusty Village"), new String'("Starlight Delivery")),
      Climb   => (new String'("Tree Climb"), new String'("Tinsel Tower"),
                  new String'("Icicle Heights"), new String'("Star on Top")),
      Crossing => (new String'("Elf Crossing"), new String'("Slippery Street"),
                   new String'("Midnight Crossing"), new String'("Blizzard Crossing")),
      Maze    => (new String'("Cookie Maze"), new String'("Candy Cane Maze"),
                  new String'("Gingerbread Labyrinth"), new String'("Frost Palace")),
      Breaker => (new String'("Ice Breaker"), new String'("Frozen Lake"),
                  new String'("Glacier Wall"), new String'("Frostbite's Fortress")),
      Rescue  => (new String'("Toy Rescue"), new String'("Teddy Squadron"),
                  new String'("Tin Soldier Storm"), new String'("Workshop Siege")),
      Sky     => (new String'("Sky Patrol"), new String'("Storm Patrol"),
                  new String'("Aurora Assault"), new String'("Christmas Eve Showdown")));

   function Name_Of (D : Day_Num) return String is
     (Names (Schedule (D).G, Schedule (D).L).all);

   function Genre_Name (G : Genre) return String is
     (case G is
         when Rooftop => "Rooftop Run", when Sleigh => "Sleigh Dash",
         when Drop => "Chimney Drop", when Climb => "Tree Climb",
         when Crossing => "Elf Crossing", when Rescue => "Toy Rescue",
         when Maze => "Cookie Maze", when Breaker => "Ice Breaker",
         when Sky => "Sky Patrol");

   ---------------------------------------------------------------------

   type Progress_Array is array (Day_Num) of Natural;

   type Profile is record
      Name      : String (1 .. 4 * Max_Name) := (others => ' ');
      Len       : Natural := 0;
      Diff      : Session.Difficulty_T := Session.Normal;
      Completed : Progress_Array := (others => 0);   --  0 / 1
      Scores    : Progress_Array := (others => 0);
      Got_Stars : Progress_Array := (others => 0);
   end record;

   Profiles : array (1 .. Max_Profiles) of Profile;
   N_Prof   : Natural := 0;
   Cur      : Natural := 0;

   Open  : Natural := 0;
   To_Go : Natural := 0;
   Sim   : Boolean := False;
   Debug : Boolean := False;

   function File_Name return String is
   begin
      if Ada.Environment_Variables.Exists ("HOME") then
         return Ada.Environment_Variables.Value ("HOME")
           & "/.xmas_arcade_calendar";
      end if;
      return ".xmas_arcade_calendar";
   end File_Name;

   function Trim (S : String) return String is
      F : Natural := S'First;
      L : Natural := S'Last;
   begin
      while F <= L and then S (F) = ' ' loop
         F := F + 1;
      end loop;
      while L >= F and then S (L) = ' ' loop
         L := L - 1;
      end loop;
      return S (F .. L);
   end Trim;

   function New_Profile (Name : String) return Natural is
      N : constant String := Trim (Name);
   begin
      if N_Prof >= Max_Profiles or else N'Length = 0 then
         return 0;
      end if;
      N_Prof := N_Prof + 1;
      Profiles (N_Prof) := (others => <>);
      Profiles (N_Prof).Len := Natural'Min (N'Length, Profiles (N_Prof).Name'Length);
      Profiles (N_Prof).Name (1 .. Profiles (N_Prof).Len) :=
        N (N'First .. N'First + Profiles (N_Prof).Len - 1);
      return N_Prof;
   end New_Profile;

   procedure Save is
      F : Ada.Text_IO.File_Type;
      function I (N : Integer) return String is (Trim (Integer'Image (N)));
   begin
      Ada.Text_IO.Create (F, Ada.Text_IO.Out_File, File_Name);
      Ada.Text_IO.Put_Line (F, "version 2");
      Ada.Text_IO.Put_Line (F, "current " & I (Cur));
      for P in 1 .. N_Prof loop
         declare
            Pr : Profile renames Profiles (P);
         begin
            Ada.Text_IO.Put_Line (F, "profile " & Pr.Name (1 .. Pr.Len));
            Ada.Text_IO.Put_Line
              (F, "difficulty " & Session.Difficulty_T'Image (Pr.Diff));
            for D in Day_Num loop
               if Pr.Completed (D) > 0 or else Pr.Scores (D) > 0 then
                  Ada.Text_IO.Put_Line
                    (F, I (D) & " " & I (Pr.Completed (D)) & " " & I (Pr.Scores (D))
                     & " " & I (Pr.Got_Stars (D)));
               end if;
            end loop;
         end;
      end loop;
      Ada.Text_IO.Close (F);
   exception
      when others =>
         null;
   end Save;

   procedure Load is
      F : Ada.Text_IO.File_Type;
      Wanted_Cur : Natural := 1;
   begin
      Ada.Text_IO.Open (F, Ada.Text_IO.In_File, File_Name);
      while not Ada.Text_IO.End_Of_File (F) loop
         declare
            Line : constant String := Ada.Text_IO.Get_Line (F);
            Sp   : Natural := 0;
         begin
            for I in Line'Range loop
               if Line (I) = ' ' then
                  Sp := I;
                  exit;
               end if;
            end loop;
            if Sp > 0 then
               declare
                  Key  : constant String := Line (Line'First .. Sp - 1);
                  Rest : constant String := Line (Sp + 1 .. Line'Last);
               begin
                  if Key = "profile" then
                     if New_Profile (Rest) = 0 then
                        null;
                     end if;
                  elsif Key = "current" then
                     Wanted_Cur := Natural'Value (Rest);
                  elsif Key = "difficulty" then
                     if N_Prof > 0 then
                        Profiles (N_Prof).Diff := Session.Difficulty_T'Value (Rest);
                     end if;
                  elsif Key (Key'First) in '0' .. '9' then
                     --  a day line: "day done best [stars]" (the old format
                     --  had no profiles and no stars)
                     if N_Prof = 0 and then New_Profile ("Player 1") = 0 then
                        null;
                     end if;
                     declare
                        D     : constant Integer := Integer'Value (Key);
                        Parts : array (1 .. 3) of Natural := (0, 0, 0);
                        N     : Natural := 0;
                        Start : Positive := Rest'First;
                     begin
                        for I in Rest'First .. Rest'Last + 1 loop
                           if I > Rest'Last or else Rest (I) = ' ' then
                              if I > Start and then N < 3 then
                                 N := N + 1;
                                 Parts (N) := Natural'Value (Rest (Start .. I - 1));
                              end if;
                              Start := I + 1;
                           end if;
                        end loop;
                        if D in Day_Num then
                           Profiles (N_Prof).Completed (D) := (if Parts (1) > 0 then 1 else 0);
                           Profiles (N_Prof).Scores (D) := Parts (2);
                           Profiles (N_Prof).Got_Stars (D) :=
                             (if N >= 3 then Natural'Min (3, Parts (3))
                              elsif Parts (1) > 0 then 1 else 0);
                        end if;
                     end;
                  end if;
               end;
            end if;
         exception
            when others =>
               null;   --  ignore a damaged line
         end;
      end loop;
      Ada.Text_IO.Close (F);
      if Wanted_Cur in 1 .. N_Prof then
         Cur := Wanted_Cur;
      elsif N_Prof > 0 then
         Cur := 1;
      end if;
   exception
      when others =>
         if Ada.Text_IO.Is_Open (F) then
            Ada.Text_IO.Close (F);
         end if;
   end Load;

   procedure Init is
      use Ada.Calendar;
      Now : constant Time := Clock;
      M   : constant Month_Number := Month (Now);
      Dd  : constant Day_Number := Day (Now);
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

      --  Command line options, handy for testing:
      --    --day N   pretend it is December N
      --    --all     open all 24 doors
      --    --debug   open all doors and enable the debug keys (F3)
      for I in 1 .. Ada.Command_Line.Argument_Count loop
         declare
            A : constant String := Ada.Command_Line.Argument (I);
         begin
            if A = "--all" then
               Open := 24;
               Sim := True;
            elsif A = "--debug" then
               Open := 24;
               Sim := True;
               Debug := True;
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
      if Cur > 0 then
         Session.Difficulty := Profiles (Cur).Diff;
      end if;
   end Init;

   function Open_Count return Natural is (Open);
   function Is_Open (D : Day_Num) return Boolean is (D <= Open);
   function Days_To_Go return Natural is (To_Go);
   function Simulated return Boolean is (Sim);
   function Debug_Mode return Boolean is (Debug);

   ---------------------------------------------------------------------

   function Sum (A : Progress_Array) return Natural is
      N : Natural := 0;
   begin
      for V of A loop
         N := N + V;
      end loop;
      return N;
   end Sum;

   function Profile_Count return Natural is (N_Prof);
   function Profile_Name (P : Positive) return String is
     (Profiles (P).Name (1 .. Profiles (P).Len));
   function Profile_Stars (P : Positive) return Natural is (Sum (Profiles (P).Got_Stars));
   function Profile_Done (P : Positive) return Natural is (Sum (Profiles (P).Completed));
   function Profile_Score (P : Positive) return Natural is (Sum (Profiles (P).Scores));
   function Current return Natural is (Cur);

   procedure Select_Profile (P : Positive) is
   begin
      if P <= N_Prof then
         Cur := P;
         Session.Difficulty := Profiles (P).Diff;
         Save;
      end if;
   end Select_Profile;

   function Add_Profile (Name : String) return Natural is
      P : constant Natural := New_Profile (Name);
   begin
      if P > 0 then
         Save;
      end if;
      return P;
   end Add_Profile;

   procedure Delete_Profile (P : Positive) is
   begin
      if P > N_Prof then
         return;
      end if;
      for I in P .. N_Prof - 1 loop
         Profiles (I) := Profiles (I + 1);
      end loop;
      N_Prof := N_Prof - 1;
      if Cur = P then
         Cur := (if N_Prof > 0 then 1 else 0);
      elsif Cur > P then
         Cur := Cur - 1;
      end if;
      Save;
   end Delete_Profile;

   procedure Set_Difficulty (D : Session.Difficulty_T) is
   begin
      Session.Difficulty := D;
      if Cur > 0 then
         Profiles (Cur).Diff := D;
         Save;
      end if;
   end Set_Difficulty;

   function Done (D : Day_Num) return Boolean is
     (Cur > 0 and then Profiles (Cur).Completed (D) > 0);
   function Best (D : Day_Num) return Natural is
     (if Cur > 0 then Profiles (Cur).Scores (D) else 0);
   function Stars (D : Day_Num) return Star_Count is
     (if Cur > 0 then Profiles (Cur).Got_Stars (D) else 0);
   function Done_Count return Natural is
     (if Cur > 0 then Sum (Profiles (Cur).Completed) else 0);
   function Star_Total return Natural is
     (if Cur > 0 then Sum (Profiles (Cur).Got_Stars) else 0);
   function Total_Best return Natural is
     (if Cur > 0 then Sum (Profiles (Cur).Scores) else 0);

   procedure Record_Clear (D : Day_Num; Score : Natural; S : Star_Count) is
   begin
      if Cur = 0 then
         return;
      end if;
      Profiles (Cur).Completed (D) := 1;
      Profiles (Cur).Scores (D) := Natural'Max (Profiles (Cur).Scores (D), Score);
      Profiles (Cur).Got_Stars (D) := Natural'Max (Profiles (Cur).Got_Stars (D), S);
      Save;
   end Record_Clear;

end Advent;
