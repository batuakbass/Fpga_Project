--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : buzzer_driver.vhd                  Owner: Yusuf Asaf Yigit
-- Purpose : Buzzer tone generator and alarm gating.
--             * WARM-UP / SAFE : buzzer_on = '0' -> silent
--             * WARNING        : buzzer_on = '1', buzzer_hi = '0' -> steady 1 kHz
--             * DANGER         : buzzer_on = '1', buzzer_hi = '1' -> 2.5 kHz
--                                periodic beep gated by the 2 Hz 'flash' wave
--             * MUTED (Ext. 2) : muted = '1' -> silent
--           Uses two tick_counter + toggle_ff pairs (50 % duty square waves)
--           and a 2-to-1 tone MUX selected by 'buzzer_hi'.
--           Set ACTIVE_BUZZER = true in Week 12 if the training-board buzzer
--           is an active (self-oscillating) DC buzzer.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.gas_detector_pkg.all;

entity buzzer_driver is
    generic (
        TONE_1K_MAX   : natural := C_TONE_1K_MAX;    -- 49 999 -> toggle every 0.5 ms (1 kHz)
        TONE_2K5_MAX  : natural := C_TONE_2K5_MAX;   -- 19 999 -> toggle every 0.2 ms (2.5 kHz)
        ACTIVE_BUZZER : boolean := false             -- true -> plain ON/OFF gating
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        buzzer_on : in  std_logic;                   -- from FSM: WARNING or DANGER
        buzzer_hi : in  std_logic;                   -- from FSM: DANGER (2.5 kHz beep)
        flash     : in  std_logic;                   -- 2 Hz square wave (beep envelope)
        muted     : in  std_logic;                   -- from mute_ff (Extension 2)
        buzzer    : out std_logic
    );
end entity buzzer_driver;

architecture rtl of buzzer_driver is
    signal tick_1k   : std_logic;
    signal tick_2k5  : std_logic;
    signal wave_1k   : std_logic;
    signal wave_2k5  : std_logic;
    signal tone_sel  : std_logic;
    signal alarm_en  : std_logic;
    signal buz_reg   : std_logic := '0';
begin
    -- 1 kHz tone generator (counter + T flip-flop)
    u_cnt_1k : entity work.tick_counter
        generic map (MAX => TONE_1K_MAX)
        port map (clk => clk, rst => rst, en => '1', count => open, tick => tick_1k);

    u_tff_1k : entity work.toggle_ff
        port map (clk => clk, rst => rst, t => tick_1k, q => wave_1k);

    -- 2.5 kHz tone generator (counter + T flip-flop)
    u_cnt_2k5 : entity work.tick_counter
        generic map (MAX => TONE_2K5_MAX)
        port map (clk => clk, rst => rst, en => '1', count => open, tick => tick_2k5);

    u_tff_2k5 : entity work.toggle_ff
        port map (clk => clk, rst => rst, t => tick_2k5, q => wave_2k5);

    -- 2-to-1 Tone MUX (passive buzzer) or plain ON/OFF (active buzzer)
    tone_sel <= wave_2k5 when buzzer_hi = '1' else wave_1k;

    -- Alarm envelope: steady in WARNING, gated by 2 Hz 'flash' in DANGER, cut by mute
    alarm_en <= buzzer_on and (not muted) and ((not buzzer_hi) or flash);

    -- Registered output (glitch-free)
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                buz_reg <= '0';
            elsif ACTIVE_BUZZER then
                buz_reg <= alarm_en;
            else
                buz_reg <= alarm_en and tone_sel;
            end if;
        end if;
    end process;

    buzzer <= buz_reg;
end architecture rtl;
