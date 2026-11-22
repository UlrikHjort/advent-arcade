with Ada.Numerics.Float_Random;
with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;

package body Util is

   Gen : Ada.Numerics.Float_Random.Generator;

   function Rnd return Float is
      V : constant Float := Ada.Numerics.Float_Random.Random (Gen);
   begin
      if V >= 1.0 then
         return 0.999_999;
      end if;
      return V;
   end Rnd;

   function Rnd (A, B : Float) return Float is (A + (B - A) * Rnd);

   function Rnd_Int (A, B : Integer) return Integer is
     (A + Integer (Float'Floor (Rnd * Float (B - A + 1))));

   function Clamp (V, Lo, Hi : Float) return Float is
     (Float'Max (Lo, Float'Min (Hi, V)));

   function Sign (V : Float) return Float is
     (if V < 0.0 then -1.0 elsif V > 0.0 then 1.0 else 0.0);

   function Wrap (V, M : Float) return Float is
     (V - M * Float'Floor (V / M));

   function Overlap (X1, Y1, W1, H1, X2, Y2, W2, H2 : Float) return Boolean is
     (X1 < X2 + W2 and then X2 < X1 + W1
      and then Y1 < Y2 + H2 and then Y2 < Y1 + H1);

   function Dist (X1, Y1, X2, Y2 : Float) return Float is
     (Sqrt ((X2 - X1) ** 2 + (Y2 - Y1) ** 2));

   function Img (N : Integer) return String is
      S : constant String := Integer'Image (N);
   begin
      if S (S'First) = ' ' then
         return S (S'First + 1 .. S'Last);
      end if;
      return S;
   end Img;

   function Pad (N : Natural; Width : Positive) return String is
      S : constant String := Img (N);
   begin
      if S'Length >= Width then
         return S;
      end if;
      return (1 .. Width - S'Length => '0') & S;
   end Pad;

   use type Interfaces.Unsigned_32;

   procedure Seed (G : in out Seeded; V : Natural) is
   begin
      G.S := Interfaces.Unsigned_32 (V) * 2654435761 + 12345;
      if G.S = 0 then
         G.S := 1;
      end if;
      for I in 1 .. 8 loop
         G.S := G.S xor Interfaces.Shift_Left (G.S, 13);
         G.S := G.S xor Interfaces.Shift_Right (G.S, 17);
         G.S := G.S xor Interfaces.Shift_Left (G.S, 5);
      end loop;
   end Seed;

   function Next (G : in out Seeded) return Float is
   begin
      G.S := G.S xor Interfaces.Shift_Left (G.S, 13);
      G.S := G.S xor Interfaces.Shift_Right (G.S, 17);
      G.S := G.S xor Interfaces.Shift_Left (G.S, 5);
      return Float (G.S mod 1_000_000) / 1_000_000.0;
   end Next;

   function Next (G : in out Seeded; A, B : Float) return Float is
   begin
      return A + (B - A) * Next (G);
   end Next;

begin
   Ada.Numerics.Float_Random.Reset (Gen);
end Util;
