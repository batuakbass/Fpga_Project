--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : timebase_gen.vhd                   Owner: Muhammet Fatih Satik
-- Purpose : Shared timebase. Four free-running tick counters that produce
--           one-clock enable pulses for the whole design:
--             tick_100hz : XADC sample / FSM update      (0 .. 999 999)
--             tick_200ms : LCD refresh                   (0 .. 19 999 999)
--             tick_250ms : LED flash toggle -> 2 Hz      (0 .. 24 999 999)
--             tick_1s    : warm-up, RAPID RISE history   (0 .. 99 999 999)
--           The MAX values are generics so that testbenches can run with
--           small numbers (e.g. 9, 19, 24, 99) instead of millions of clocks.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.gas_detector_pkg.all;

entity timebase_gen is
    generic (
        MAX_100HZ : natural := C_TICK_100HZ_MAX;
        MAX_200MS : natural := C_TICK_200MS_MAX;
        MAX_250MS : natural := C_TICK_250MS_MAX;
        MAX_1S    : natural := C_TICK_1S_MAX
    );
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        tick_100hz : out std_logic;
        tick_200ms : out std_logic;
        tick_250ms : out std_logic;
        tick_1s    : out std_logic
    );
end entity timebase_gen;

architecture structural of timebase_gen is
begin
    u_100hz : entity work.tick_counter
        generic map (MAX => MAX_100HZ)
        port map (clk => clk, rst => rst, en => '1', count => open, tick => tick_100hz);

    u_200ms : entity work.tick_counter
        generic map (MAX => MAX_200MS)
        port map (clk => clk, rst => rst, en => '1', count => open, tick => tick_200ms);

    u_250ms : entity work.tick_counter
        generic map (MAX => MAX_250MS)
        port map (clk => clk, rst => rst, en => '1', count => open, tick => tick_250ms);

    u_1s : entity work.tick_counter
        generic map (MAX => MAX_1S)
        port map (clk => clk, rst => rst, en => '1', count => open, tick => tick_1s);
end architecture structural;
