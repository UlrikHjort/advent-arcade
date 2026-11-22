--  Score, lives and other state that lives across stages.
package Session is
   type Stage_Status is (Running, Cleared, Died);

   Score     : Natural := 0;
   Hi_Score  : Natural := 0;
   Lives     : Natural := 3;
   Clock     : Float := 0.0;     --  global animation time
   Got_Extra : Boolean := False; --  set when an extra life was awarded

   procedure Reset;
   procedure Add_Score (N : Natural);
   procedure Load_Hi;
   procedure Save_Hi;
end Session;
