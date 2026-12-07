--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : basys3_board_demo.vhd
-- Purpose : Week 10 live hardware test on the Basys3 board ALONE (no MQ-2
--           sensor or training board required). Uses the real Week 10 modules
--           (sync_2ff, debouncer, timebase_gen, toggle_ff, warmup_counter,
--           g10_history_reg, gas_main_fsm, mute_ff, countdown_fsm) and maps
--           them to Basys3 on-board switches, buttons, LEDs and 7-segment.
--
-- Controls (Basys3 on-board):
--   BTNU         : Reset -> WARM-UP (5 seconds in this demo for fast testing)
--   BTNC         : Mute buzzer while in DANGER (Extension 2)
--   SW0          : Enable 3-2-1 countdown in WARNING (Extension 1)
--   SW7..SW1     : Manual 7-bit gas level G10 (0..100, clamped at 100)
--                    0  (all OFF)         -> G = 0.0  (SAFE)
--                    8  (SW4)             -> G = 0.8  (SAFE/WARN hysteresis)
--                    10 (SW4+SW2)         -> G = 1.0  (enter WARNING)
--                    34 (SW6+SW2)         -> G = 3.4  (leave DANGER -> WARN)
--                    36 (SW6+SW3)         -> G = 3.6  (WARN/DANGER hysteresis)
--                    40 (SW6+SW4)         -> G = 4.0  (enter DANGER)
--                    64 (SW7)             -> G = 6.4  (DANGER)
--
-- Indicators (Basys3 on-board):
--   LD0          : Green LED  (ON in SAFE)
--   LD1          : Yellow LED (2 Hz flash in WARNING & DANGER)
--   LD2          : Red LED    (2 Hz flash in DANGER)
--   LD3          : Buzzer active (steady in WARNING, 2 Hz beep in DANGER,
--                  OFF when muted)
--   LD4          : Muted flag (Extension 2 mute_ff)
--   LD5          : Fan active (ON in DANGER or after Ext.1 3-2-1 countdown)
--   LD6          : RAPID RISE flag (jumped >= +10 within 1 second)
--   LD7          : Warm-up active (ON during 5 s warm-up)
--   LD15..LD14   : 2-bit FSM state code (00=WARM-UP, 01=SAFE, 10=WARN, 11=DANGER)
--   7-seg right  : Countdown 3-2-1 (Ext.1) or warm-up seconds 5..1
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity basys3_board_demo is
    generic (
        DEMO_WARMUP_SEC : natural := 5   -- 5 s instead of 30 s for quick board test
    );
    port (
        clk  : in  std_logic;
        btnu : in  std_logic;
        btnc : in  std_logic;
        sw   : in  std_logic_vector(7 downto 0);
        led  : out std_logic_vector(15 downto 0);
        seg  : out std_logic_vector(6 downto 0);
        dp   : out std_logic;
        an   : out std_logic_vector(3 downto 0)
    );
end entity basys3_board_demo;

architecture rtl of basys3_board_demo is
    signal btnu_s, btnc_s, sw0_s : std_logic;
    signal rst, btnc_pulse       : std_logic;

    signal tick_100hz, tick_250ms, tick_1s : std_logic;
    signal flash                 : std_logic;
    signal warm_left             : unsigned(5 downto 0);
    signal warm_done             : std_logic;

    signal g10_raw               : unsigned(6 downto 0);
    signal g10                   : unsigned(C_G10_WIDTH-1 downto 0);
    signal rapid_rise            : std_logic;

    signal state                 : std_logic_vector(1 downto 0);
    signal in_danger, in_warning : std_logic;
    signal green_on, yellow_fl   : std_logic;
    signal red_fl, buz_on, buz_hi: std_logic;
    signal muted                 : std_logic;
    signal cd_digit              : unsigned(1 downto 0);
    signal cd_show, fan_run      : std_logic;

    signal disp_val              : unsigned(3 downto 0);
    signal disp_on               : std_logic;
begin
    ---------------------------------------------------------------- inputs
    u_sync_u : entity work.sync_2ff port map (clk => clk, async_in => btnu,  sync_out => btnu_s);
    u_sync_c : entity work.sync_2ff port map (clk => clk, async_in => btnc,  sync_out => btnc_s);
    u_sync_s : entity work.sync_2ff port map (clk => clk, async_in => sw(0), sync_out => sw0_s);

    u_deb_u : entity work.debouncer
        generic map (CNT_MAX => C_DEBOUNCE_MAX)
        port map (clk => clk, din => btnu_s, dout => rst, rise => open);
    u_deb_c : entity work.debouncer
        generic map (CNT_MAX => C_DEBOUNCE_MAX)
        port map (clk => clk, din => btnc_s, dout => open, rise => btnc_pulse);

    -- Clamp manual 7-bit switch value to 0..100
    g10_raw <= unsigned(sw(7 downto 1));
    g10     <= to_unsigned(C_G10_MAX, C_G10_WIDTH) when g10_raw > C_G10_MAX else g10_raw;

    ---------------------------------------------------------------- timing
    u_tb : entity work.timebase_gen
        port map (clk => clk, rst => rst, tick_100hz => tick_100hz,
                  tick_200ms => open, tick_250ms => tick_250ms, tick_1s => tick_1s);

    u_flash : entity work.toggle_ff
        port map (clk => clk, rst => rst, t => tick_250ms, q => flash);

    u_warm : entity work.warmup_counter
        generic map (START_VALUE => DEMO_WARMUP_SEC)
        port map (clk => clk, rst => rst, tick => tick_1s, remaining => warm_left, done => warm_done);

    u_hist : entity work.g10_history_reg
        port map (clk => clk, rst => rst, tick_1s => tick_1s, g10 => g10,
                  g_prev => open, rapid_rise => rapid_rise);

    ---------------------------------------------------------------- control
    u_fsm : entity work.gas_main_fsm
        port map (clk => clk, rst => rst, update_tick => tick_100hz, warmup_done => warm_done,
                  g10 => g10, state => state, green_on => green_on, yellow_flash => yellow_fl,
                  red_flash => red_fl, buzzer_on => buz_on, buzzer_hi => buz_hi);

    in_danger  <= '1' when state = ST_DANGER  else '0';
    in_warning <= '1' when state = ST_WARNING else '0';

    u_mute : entity work.mute_ff
        port map (clk => clk, rst => rst, in_danger => in_danger, mute_btn => btnc_pulse, muted => muted);

    u_cd : entity work.countdown_fsm
        port map (clk => clk, rst => rst, sw0 => sw0_s, in_warning => in_warning,
                  digit => cd_digit, show_digit => cd_show, fan_run => fan_run);

    ---------------------------------------------------------------- on-board LEDs
    led(0) <= green_on;
    led(1) <= yellow_fl and flash;
    led(2) <= red_fl and flash;
    led(3) <= '0' when (buz_on = '0' or muted = '1') else
              flash when buz_hi = '1' else '1';
    led(4) <= muted;
    led(5) <= in_danger or fan_run;
    led(6) <= rapid_rise;
    led(7) <= not warm_done;
    led(13 downto 8) <= (others => '0');
    led(15 downto 14) <= state;

    ---------------------------------------------------------------- rightmost 7-seg
    disp_on  <= '1' when (cd_show = '1' or state = ST_WARMUP) else '0';
    disp_val <= ("00" & cd_digit) when cd_show = '1' else warm_left(3 downto 0);

    -- Active-low 7-segment decoder: seg(6 downto 0) = CG..CA
    with disp_val select seg <=
        "1000000" when "0000",   -- 0
        "1111001" when "0001",   -- 1
        "0100100" when "0010",   -- 2
        "0110000" when "0011",   -- 3
        "0011001" when "0100",   -- 4
        "0010010" when "0101",   -- 5
        "0000010" when "0110",   -- 6
        "1111000" when "0111",   -- 7
        "0000000" when "1000",   -- 8
        "0010000" when "1001",   -- 9
        "1111111" when others;

    dp <= '1';
    an <= "1110" when disp_on = '1' else "1111";
end architecture rtl;
