--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : seg7_driver.vhd                    Owner: Yusuf Asaf Yigit
-- Status  : WEEK 11 SKELETON - port list is frozen, architecture is a stub.
-- Purpose : Show the Extension 1 countdown digit (3/2/1) on the rightmost
--           Basys3 7-segment digit. Segments and anodes are ACTIVE-LOW.
--           seg(0)=CA ... seg(6)=CG ; an(0) = rightmost digit.
--
-- TODO (Week 11): BCD -> 7-segment decoder (truth table in report), blank
--                 when show = '0', TB that checks the codes for 0..9.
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

architecture stub of seg7_driver is
begin
    seg <= (others => '1');   -- all segments off
    dp  <= '1';
    an  <= "1111";            -- all digits off
end architecture stub;
