--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : tick_counter.vhd                   Owner: Muhammet Fatih Satik
-- Purpose : Generic modulo-(MAX+1) up counter. Emits a one-clock 'tick' when
--           it wraps from MAX to 0. Used as clock-enable generator so the
--           design stays in a single 100 MHz clock domain (no derived clocks).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tick_counter is
    generic (
        MAX : natural := 999_999
    );
    port (
        clk   : in  std_logic;
        rst   : in  std_logic;   -- synchronous, active-high
        en    : in  std_logic;   -- count enable
        count : out natural range 0 to MAX;
        tick  : out std_logic    -- '1' for one clock when count = MAX and en = '1'
    );
end entity tick_counter;

architecture rtl of tick_counter is
    signal cnt  : natural range 0 to MAX := 0;
    signal tk   : std_logic := '0';
begin
    process (clk)
    begin
        if rising_edge(clk) then
            tk <= '0';
            if rst = '1' then
                cnt <= 0;
            elsif en = '1' then
                if cnt = MAX then
                    cnt <= 0;
                    tk  <= '1';
                else
                    cnt <= cnt + 1;
                end if;
            end if;
        end if;
    end process;

    count <= cnt;
    tick  <= tk;
end architecture rtl;
