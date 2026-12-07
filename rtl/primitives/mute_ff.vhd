--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : mute_ff.vhd                        Owner: Yusuf Asaf Yigit
-- Purpose : Extension 2 - set/clear D flip-flop (1-bit mute FSM).
--           NOT MUTED (0) -> MUTED (1) : BTNC pulse while state = DANGER
--           MUTED (1) -> NOT MUTED (0) : state leaves DANGER, or reset
--           Clear has priority over set.
--
--   D = (Q or set) and not clr      (characteristic equation)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity mute_ff is
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;   -- synchronous, active-high (BTNU)
        in_danger : in  std_logic;   -- '1' when main FSM state = "11"
        mute_btn  : in  std_logic;   -- debounced BTNC rising-edge pulse
        muted     : out std_logic
    );
end entity mute_ff;

architecture rtl of mute_ff is
    signal q   : std_logic := '0';
    signal set : std_logic;
    signal clr : std_logic;
begin
    set <= mute_btn and in_danger;
    clr <= rst or not in_danger;

    process (clk)
    begin
        if rising_edge(clk) then
            q <= (q or set) and not clr;
        end if;
    end process;

    muted <= q;
end architecture rtl;
