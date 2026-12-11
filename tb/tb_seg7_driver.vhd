--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : tb_seg7_driver.vhd                 Owner: Yusuf Asaf Yigit
-- DUT     : seg7_driver (active-low BCD -> 7-segment decoder)
-- Checks  : All digits 0..9, invalid BCD blanking, and show='0' blanking.
-- Expect  : "tb_seg7_driver: ALL TESTS PASSED"
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_seg7_driver is
end entity tb_seg7_driver;

architecture sim of tb_seg7_driver is
    signal digit : unsigned(3 downto 0) := (others => '0');
    signal show  : std_logic := '0';
    signal seg   : std_logic_vector(6 downto 0);
    signal dp    : std_logic;
    signal an    : std_logic_vector(3 downto 0);
begin
    dut : entity work.seg7_driver
        port map (digit => digit, show => show, seg => seg, dp => dp, an => an);

    stim : process
        type pat_array_t is array (0 to 9) of std_logic_vector(6 downto 0);
        constant EXPECTED : pat_array_t := (
            0 => "1000000", 1 => "1111001", 2 => "0100100", 3 => "0110000", 4 => "0011001",
            5 => "0010010", 6 => "0000010", 7 => "1111000", 8 => "0000000", 9 => "0010000"
        );
        variable errors : natural := 0;

        procedure check(cond : boolean; msg : string) is
        begin
            if not cond then
                report "FAIL: " & msg severity error;
                errors := errors + 1;
            end if;
        end procedure;
    begin
        -- 1) Blank when show = '0'
        show  <= '0';
        digit <= to_unsigned(3, 4);
        wait for 10 ns;
        check(an = "1111" and seg = "1111111" and dp = '1', "display must be blank when show=0");

        -- 2) Every digit 0..9 with rightmost anode active ("1110")
        show <= '1';
        for d in 0 to 9 loop
            digit <= to_unsigned(d, 4);
            wait for 10 ns;
            check(an = "1110", "rightmost anode must be active for digit " & integer'image(d));
            check(seg = EXPECTED(d), "wrong segment code for digit " & integer'image(d));
            check(dp = '1', "decimal point must stay off");
        end loop;

        -- 3) Extension 1 countdown sequence 3 -> 2 -> 1 -> blank
        digit <= to_unsigned(3, 4); wait for 10 ns; check(seg = "0110000", "Ext.1 digit 3");
        digit <= to_unsigned(2, 4); wait for 10 ns; check(seg = "0100100", "Ext.1 digit 2");
        digit <= to_unsigned(1, 4); wait for 10 ns; check(seg = "1111001", "Ext.1 digit 1");
        show  <= '0';               wait for 10 ns; check(an = "1111", "Ext.1 blank after 1");

        -- 4) Invalid BCD (15) -> segments off
        show  <= '1';
        digit <= to_unsigned(15, 4);
        wait for 10 ns;
        check(seg = "1111111", "invalid BCD must turn all segments off");

        if errors = 0 then
            report "tb_seg7_driver: ALL TESTS PASSED" severity note;
        else
            report "tb_seg7_driver: " & integer'image(errors) & " ERROR(S)" severity error;
        end if;
        wait;
    end process;
end architecture sim;
