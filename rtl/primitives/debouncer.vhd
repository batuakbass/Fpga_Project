--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : debouncer.vhd                      Owner: Yusuf Asaf Yigit
-- Purpose : 20 ms counter-based debouncer + rising-edge detector.
--           The input must stay at a new level for CNT_MAX+1 clocks before the
--           stable output follows it. 'rise' is a single-clock pulse.
-- Input must already be synchronized (use sync_2ff in front).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity debouncer is
    generic (
        CNT_MAX : natural := 1_999_999   -- 20 ms at 100 MHz
    );
    port (
        clk    : in  std_logic;
        din    : in  std_logic;   -- synchronized, bouncy
        dout   : out std_logic;   -- clean level
        rise   : out std_logic    -- 1-clock pulse on clean 0->1 edge
    );
end entity debouncer;

architecture rtl of debouncer is
    signal cnt     : natural range 0 to CNT_MAX := 0;
    signal stable  : std_logic := '0';
    signal stable_d: std_logic := '0';
begin
    process (clk)
    begin
        if rising_edge(clk) then
            stable_d <= stable;
            if din = stable then
                cnt <= 0;                      -- no change requested
            elsif cnt = CNT_MAX then
                stable <= din;                 -- held long enough: accept
                cnt    <= 0;
            else
                cnt <= cnt + 1;
            end if;
        end if;
    end process;

    dout <= stable;
    rise <= stable and not stable_d;
end architecture rtl;
