with Ada.Numerics;                      use Ada.Numerics;
with Ada.Numerics.Elementary_Functions; use Ada.Numerics.Elementary_Functions;
with Util;                              use Util;

package body Effects is

   type Particle is record
      Active          : Boolean := False;
      X, Y, Vx, Vy    : Float := 0.0;
      Life, Max_Life  : Float := 1.0;
      Size, Grav      : Float := 2.0;
      C               : Color;
   end record;
   Parts : array (1 .. 700) of Particle;
   Next  : Positive := 1;

   Max_Text : constant := 28;
   type Pop is record
      Active : Boolean := False;
      X, Y, T : Float := 0.0;
      S      : String (1 .. Max_Text);
      Len    : Natural := 0;
      C      : Color;
   end record;
   Pops     : array (1 .. 24) of Pop;
   Next_Pop : Positive := 1;

   type Flake is record
      X, Y, R, Speed, Phase : Float := 0.0;
   end record;
   Flakes : array (1 .. 150) of Flake;
   Clock  : Float := 0.0;

   procedure Clear is
   begin
      for P of Parts loop
         P.Active := False;
      end loop;
      for P of Pops loop
         P.Active := False;
      end loop;
   end Clear;

   procedure Burst (X, Y : Float; C : Color; N : Positive;
                    Speed : Float := 160.0; Gravity : Float := 250.0) is
      A, S : Float;
   begin
      for I in 1 .. N loop
         A := Rnd * 2.0 * Pi;
         S := Speed * (0.25 + Rnd * 0.75);
         Parts (Next) :=
           (Active => True, X => X, Y => Y,
            Vx => S * Cos (A), Vy => S * Sin (A) - Speed * 0.2,
            Life => 0.0, Max_Life => 0.4 + Rnd * 0.6,
            Size => 1.5 + Rnd * 2.5, Grav => Gravity,
            C => Mix (C, White, Rnd * 0.4));
         Next := (if Next = Parts'Last then 1 else Next + 1);
      end loop;
   end Burst;

   procedure Popup (X, Y : Float; S : String; C : Color := Gold) is
      L : constant Natural := Natural'Min (S'Length, Max_Text);
      P : Pop renames Pops (Next_Pop);
   begin
      P.Active := True;
      P.X := X;
      P.Y := Y;
      P.T := 0.0;
      P.Len := L;
      P.S (1 .. L) := S (S'First .. S'First + L - 1);
      P.C := C;
      Next_Pop := (if Next_Pop = Pops'Last then 1 else Next_Pop + 1);
   end Popup;

   procedure Update (Dt : Float) is
   begin
      for P of Parts loop
         if P.Active then
            P.Life := P.Life + Dt;
            if P.Life >= P.Max_Life then
               P.Active := False;
            else
               P.Vy := P.Vy + P.Grav * Dt;
               P.X := P.X + P.Vx * Dt;
               P.Y := P.Y + P.Vy * Dt;
            end if;
         end if;
      end loop;
      for P of Pops loop
         if P.Active then
            P.T := P.T + Dt;
            P.Y := P.Y - 40.0 * Dt;
            if P.T > 1.2 then
               P.Active := False;
            end if;
         end if;
      end loop;
   end Update;

   procedure Draw (Cr : Ctx) is
      F : Float;
   begin
      for P of Parts loop
         if P.Active then
            F := 1.0 - P.Life / P.Max_Life;
            Circle (Cr, P.X, P.Y, P.Size * (0.4 + 0.6 * F), Alpha (P.C, F));
         end if;
      end loop;
      for P of Pops loop
         if P.Active then
            F := Float'Min (1.0, (1.2 - P.T) * 2.0);
            Text_Outlined (Cr, P.S (1 .. P.Len), P.X, P.Y, 16.0,
                           Alpha (P.C, F), Center, Alpha (Black, F));
         end if;
      end loop;
   end Draw;

   Snow_Ready : Boolean := False;

   procedure Snow_Init is
   begin
      for F of Flakes loop
         F := (X => Rnd * 800.0, Y => Rnd * 600.0, R => 1.0 + Rnd * 2.5,
               Speed => 30.0 + Rnd * 60.0, Phase => Rnd * 6.0);
      end loop;
      Snow_Ready := True;
   end Snow_Init;

   procedure Snow_Update (Dt : Float) is
   begin
      if not Snow_Ready then
         Snow_Init;
      end if;
      Clock := Clock + Dt;
      for F of Flakes loop
         F.Y := F.Y + F.Speed * Dt;
         F.X := F.X + Sin (Clock * 1.3 + F.Phase) * 25.0 * Dt;
         if F.Y > 605.0 then
            F.Y := -5.0;
            F.X := Rnd * 800.0;
         end if;
         F.X := Wrap (F.X, 800.0);
      end loop;
   end Snow_Update;

   procedure Snow_Draw (Cr : Ctx; Strength : Float := 1.0) is
   begin
      if not Snow_Ready then
         Snow_Init;
      end if;
      for F of Flakes loop
         Circle (Cr, F.X, F.Y, F.R, Alpha (White, 0.75 * Strength));
      end loop;
   end Snow_Draw;

end Effects;
