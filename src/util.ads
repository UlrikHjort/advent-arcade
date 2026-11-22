--  Small helpers shared by all stages.
with Interfaces;

package Util is
   function Rnd return Float;                          --  [0, 1)
   function Rnd (A, B : Float) return Float;           --  [A, B)
   function Rnd_Int (A, B : Integer) return Integer;   --  [A, B]
   function Clamp (V, Lo, Hi : Float) return Float;
   function Sign (V : Float) return Float;
   function Wrap (V, M : Float) return Float;          --  V mod M, in [0, M)
   function Overlap (X1, Y1, W1, H1, X2, Y2, W2, H2 : Float) return Boolean;
   function Dist (X1, Y1, X2, Y2 : Float) return Float;
   function Img (N : Integer) return String;           --  no leading blank
   function Pad (N : Natural; Width : Positive) return String;

   --  Deterministic generator, used so generated levels are the same
   --  every time a given day is played.
   type Seeded is record
      S : Interfaces.Unsigned_32 := 2463534242;
   end record;
   procedure Seed (G : in out Seeded; V : Natural);
   function Next (G : in out Seeded) return Float;              --  [0, 1)
   function Next (G : in out Seeded; A, B : Float) return Float;  --  [A, B)
end Util;
