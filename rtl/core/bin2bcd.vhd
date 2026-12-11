--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : bin2bcd.vhd                        Owner: Muhammet Fatih Satik
-- Purpose : 7-bit binary (0..127) to 3 x 4-bit BCD converter using the
--           double-dabble (shift-and-add-3) algorithm, with registered BCD
--           digit outputs (Proposal Section 7: "3 x 4-bit BCD digit registers"
--           and "binary-to-BCD decoder").
--           Examples:
--             G10 = 100 -> d2=1, d1=0, d0=0  ("10.0")
--             G10 =  42 -> d2=0, d1=4, d0=2  (" 4.2")
--             wait = 30 -> d2=0, d1=3, d0=0  ("30")
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity bin2bcd is
    port (
        clk      : in  std_logic;
        rst      : in  std_logic;
        bin_in   : in  unsigned(6 downto 0);
        hundreds : out unsigned(3 downto 0);
        tens     : out unsigned(3 downto 0);
        ones     : out unsigned(3 downto 0)
    );
end entity bin2bcd;

architecture rtl of bin2bcd is
    signal r_hund : unsigned(3 downto 0) := (others => '0');
    signal r_tens : unsigned(3 downto 0) := (others => '0');
    signal r_ones : unsigned(3 downto 0) := (others => '0');
begin
    process (clk)
        -- shift register: [18:15]=hundreds, [14:11]=tens, [10:7]=ones, [6:0]=binary
        variable sr : unsigned(18 downto 0);
    begin
        if rising_edge(clk) then
            if rst = '1' then
                r_hund <= (others => '0');
                r_tens <= (others => '0');
                r_ones <= (others => '0');
            else
                sr := (others => '0');
                sr(6 downto 0) := bin_in;
                for i in 0 to 6 loop
                    if sr(10 downto 7) >= 5 then
                        sr(10 downto 7) := sr(10 downto 7) + 3;
                    end if;
                    if sr(14 downto 11) >= 5 then
                        sr(14 downto 11) := sr(14 downto 11) + 3;
                    end if;
                    if sr(18 downto 15) >= 5 then
                        sr(18 downto 15) := sr(18 downto 15) + 3;
                    end if;
                    sr := sr(17 downto 0) & '0';
                end loop;
                r_hund <= sr(18 downto 15);
                r_tens <= sr(14 downto 11);
                r_ones <= sr(10 downto 7);
            end if;
        end if;
    end process;

    hundreds <= r_hund;
    tens     <= r_tens;
    ones     <= r_ones;
end architecture rtl;
