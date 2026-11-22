--  The advent calendar: which stage belongs to which day, which doors are
--  open (from the real date, or --day N / --all on the command line) and
--  the saved progress of each player profile.
with Session;

package Advent is

   subtype Day_Num is Integer range 1 .. 24;
   subtype Level_Num is Integer range 1 .. 4;
   subtype Star_Count is Natural range 0 .. 3;

   type Genre is (Rooftop, Sleigh, Drop, Climb, Crossing, Maze, Breaker,
                  Rescue, Sky);

   function Genre_Of (D : Day_Num) return Genre;
   function Level_Of (D : Day_Num) return Level_Num;
   function Name_Of (D : Day_Num) return String;
   function Genre_Name (G : Genre) return String;

   procedure Init;    --  read the date / command line and load all profiles

   function Open_Count return Natural;         --  doors open so far (0 .. 24)
   function Is_Open (D : Day_Num) return Boolean;
   function Days_To_Go return Natural;          --  days until December 1st
   function Simulated return Boolean;           --  --day / --all used
   function Debug_Mode return Boolean;          --  --debug used

   --  Player profiles
   Max_Profiles : constant := 6;
   Max_Name     : constant := 16;   --  characters (UTF-8 may use more bytes)

   function Profile_Count return Natural;
   function Profile_Name (P : Positive) return String;
   function Profile_Stars (P : Positive) return Natural;
   function Profile_Done (P : Positive) return Natural;
   function Profile_Score (P : Positive) return Natural;
   function Current return Natural;             --  0 = none selected yet
   procedure Select_Profile (P : Positive);     --  also sets the difficulty
   function Add_Profile (Name : String) return Natural;   --  0 if full
   procedure Delete_Profile (P : Positive);
   procedure Set_Difficulty (D : Session.Difficulty_T);

   --  Progress of the current profile
   function Done (D : Day_Num) return Boolean;
   function Best (D : Day_Num) return Natural;
   function Stars (D : Day_Num) return Star_Count;
   function Done_Count return Natural;
   function Star_Total return Natural;
   function Total_Best return Natural;
   procedure Record_Clear (D : Day_Num; Score : Natural; S : Star_Count);

end Advent;
