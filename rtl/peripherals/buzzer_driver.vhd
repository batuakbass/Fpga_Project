--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : buzzer_driver.vhd                  Owner: Yusuf Asaf Yigit
-- Status  : WEEK 11 SKELETON - port list is frozen, architecture is a stub.
-- Purpose : WARNING -> steady 1 kHz tone, DANGER -> 2.5 kHz periodic beep
--           (gated by the 2 Hz flash signal), muted -> silent.
--             1 kHz  : tick_counter MAX = 49 999 -> toggle_ff
--             2.5kHz : tick_counter MAX = 19 999 -> toggle_ff
--             tone MUX selected by 'buzzer_hi'
--           If the training-board buzzer turns out to be ACTIVE (Week 12),
--           set ACTIVE_BUZZER = true and output plain ON/OFF gating instead.
--
-- TODO (Week 11): two tone counters + T-FFs, tone MUX, mute/beep gating, TB.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.gas_detector_pkg.all;

entity buzzer_driver is
    generic (
        TONE_1K_MAX   : natural := C_TONE_1K_MAX;
        TONE_2K5_MAX  : natural := C_TONE_2K5_MAX;
        ACTIVE_BUZZER : boolean := false
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        buzzer_on : in  std_logic;   -- from FSM: WARNING or DANGER
        buzzer_hi : in  std_logic;   -- from FSM: DANGER (2.5 kHz beep)
        flash     : in  std_logic;   -- 2 Hz square wave (beep gating)
        muted     : in  std_logic;   -- mute flip-flop
        buzzer    : out std_logic
    );
end entity buzzer_driver;

architecture stub of buzzer_driver is
begin
    buzzer <= '0';
end architecture stub;
