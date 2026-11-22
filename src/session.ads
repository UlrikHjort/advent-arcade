--  Score, lives and other state that lives across stages.
package Session is
   type Stage_Status is (Running, Cleared, Died);

   Score     : Natural := 0;
   Hi_Score  : Natural := 0;
   Lives     : Natural := 3;
   Clock     : Float := 0.0;     --  global animation time
   Got_Extra : Boolean := False; --  set when an extra life was awarded
   Lives_Lost : Natural := 0;    --  in the current attempt

   type Difficulty_T is (Easy, Normal, Hard);
   Difficulty : Difficulty_T := Normal;

   --  Tuning helpers used by the stages
   function Speed_Factor return Float is      --  enemies, hazards, fire rate
     (case Difficulty is when Easy => 0.8, when Normal => 1.0, when Hard => 1.15);
   function Time_Factor return Float is       --  time limits, power-ups
     (case Difficulty is when Easy => 1.3, when Normal => 1.0, when Hard => 0.9);
   function Quota (N : Natural) return Natural is   --  things to collect
     (case Difficulty is
         when Easy   => Natural'Max (1, (N * 3) / 4),
         when Normal => N,
         when Hard   => N + N / 8);
   function Start_Lives return Natural is
     (case Difficulty is when Easy => 5, when Normal => 3, when Hard => 2);

   procedure Reset;
   procedure Add_Score (N : Natural);
   procedure Load_Hi;
   procedure Save_Hi;
end Session;
