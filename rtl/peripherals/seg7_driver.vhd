--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : seg7_driver.vhd                    Owner: Yusuf Asaf Yigit
-- Purpose : Active-low BCD (0..9) -> 7-segment decoder for the Basys3
--           rightmost digit (an(0)). Used by Extension 1 to display the
--           3-2-1 countdown before the fan starts in WARNING state.
--
--   Basys3 segment mapping (active-low: '0' = ON, '1' = OFF):
--     seg(0)=CA (top), seg(1)=CB (top-right), seg(2)=CC (bottom-right),
--     seg(3)=CD (bottom), seg(4)=CE (bottom-left), seg(5)=CF (top-left),
--     seg(6)=CG (middle).  dp = '1' (off).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity seg7_driver is
    port (
        digit : in  unsigned(3 downto 0);
        show  : in  std_logic;
        seg   : out std_logic_vector(6 downto 0);
        dp    : out std_logic;
        an    : out std_logic_vector(3 downto 0)
    );
end entity seg7_driver;

architecture rtl of seg7_driver is
    signal seg_dec : std_logic_vector(6 downto 0);
begin
    -- Combinational BCD to 7-segment decoder (CG..CA, active-low)
    with digit select seg_dec <=
        "1000000" when "0000",   -- 0 : A B C D E F
        "1111001" when "0001",   -- 1 : B C
        "0100100" when "0010",   -- 2 : A B D E G
        "0110000" when "0011",   -- 3 : A B C D G
        "0011001" when "0100",   -- 4 : B C F G
        "0010010" when "0101",   -- 5 : A C D F G
        "0000010" when "0110",   -- 6 : A C D E F G
        "1111000" when "0111",   -- 7 : A B C
        "0000000" when "1000",   -- 8 : A B C D E F G
        "0010000" when "1001",   -- 9 : A B C D F G
        "1111111" when others;   -- blank for invalid BCD

    seg <= seg_dec when show = '1' else "1111111";
    dp  <= '1';
    an  <= "1110"  when show = '1' else "1111";   -- rightmost digit only
end architecture rtl;
