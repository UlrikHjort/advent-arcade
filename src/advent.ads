--  The advent calendar: which stage belongs to which day, which doors are
--  open (from the real date, or --day N / --all on the command line) and
--  the saved progress for each day.
package Advent is

   subtype Day_Num is Integer range 1 .. 24;
   subtype Level_Num is Integer range 1 .. 4;

   type Genre is (Rooftop, Sleigh, Drop, Maze, Breaker, Sky);

   function Genre_Of (D : Day_Num) return Genre;
   function Level_Of (D : Day_Num) return Level_Num;
   function Name_Of (D : Day_Num) return String;

   procedure Init;    --  read the date / command line and load progress

   function Open_Count return Natural;         --  doors open so far (0 .. 24)
   function Is_Open (D : Day_Num) return Boolean;
   function Days_To_Go return Natural;          --  days until December 1st
   function Simulated return Boolean;           --  --day / --all used

   function Done (D : Day_Num) return Boolean;
   function Best (D : Day_Num) return Natural;
   function Done_Count return Natural;
   function Total_Best return Natural;
   procedure Record_Clear (D : Day_Num; Score : Natural);

end Advent;
