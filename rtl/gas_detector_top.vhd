--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : gas_detector_top.vhd               Owner: whole team
-- Purpose : Top level for Basys3. Connects
--             inputs  : sync_2ff + debouncer (BTNU, BTNC), sync_2ff (SW0)
--             timing  : timebase_gen, warmup_counter
--             sensor  : xadc_interface -> moving_avg8 -> gas_scaler
--                       -> g10_slew -> g10_history_reg
--             control : gas_main_fsm, mute_ff, countdown_fsm, toggle_ff (2 Hz flash)
--             outputs : LEDs, buzzer_driver, pwm_fan, seg7_driver, lcd16x2_ctrl
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity gas_detector_top is
    generic (
        -- Simulation can shrink every timing constant with these generics.
        MAX_100HZ   : natural := C_TICK_100HZ_MAX;
        MAX_200MS   : natural := C_TICK_200MS_MAX;
        MAX_250MS   : natural := C_TICK_250MS_MAX;
        MAX_1S      : natural := C_TICK_1S_MAX;
        DEBOUNCE    : natural := C_DEBOUNCE_MAX;
        CAL_D0      : natural := C_CAL_D0;
        CAL_DFS     : natural := C_CAL_DFS;
        FAN_KICK    : natural := C_FAN_KICK_CLKS;
        LCD_FAST    : boolean := false        -- true only in tb_gas_detector_top
    );
    port (
        clk        : in  std_logic;
        btnu       : in  std_logic;
        btnc       : in  std_logic;
        sw0        : in  std_logic;
        vauxp6     : in  std_logic;
        vauxn6     : in  std_logic;
        led_green  : out std_logic;
        led_yellow : out std_logic;
        led_red    : out std_logic;
        led_board  : out std_logic_vector(2 downto 0);  -- LD2..LD0 = red, yellow, green
        buzzer     : out std_logic;
        motor_en   : out std_logic;
        motor_in1  : out std_logic;
        motor_in2  : out std_logic;
        lcd_rs     : out std_logic;
        lcd_e      : out std_logic;
        lcd_d      : out std_logic_vector(3 downto 0);
        seg        : out std_logic_vector(6 downto 0);
        dp         : out std_logic;
        an         : out std_logic_vector(3 downto 0)
    );
end entity gas_detector_top;

architecture structural of gas_detector_top is
    -- inputs
    signal btnu_s, btnc_s, sw0_s     : std_logic;
    signal rst, btnc_pulse           : std_logic;
    -- timing
    signal tick_100hz, tick_200ms    : std_logic;
    signal tick_250ms, tick_1s       : std_logic;
    signal flash                     : std_logic;
    signal warm_left                 : unsigned(5 downto 0);
    signal warm_done                 : std_logic;
    -- sensor path
    signal smp_valid, avg_valid      : std_logic;
    signal smp_data                  : std_logic_vector(C_ADC_WIDTH-1 downto 0);
    signal avg_val                   : unsigned(C_ADC_WIDTH-1 downto 0);
    signal raw_valid, g10_valid      : std_logic;
    signal g10_raw                   : unsigned(C_G10_WIDTH-1 downto 0);
    signal g10                       : unsigned(C_G10_WIDTH-1 downto 0);
    signal rapid_rise                : std_logic;
    -- control
    signal state                     : std_logic_vector(1 downto 0);
    signal in_danger, in_warning     : std_logic;
    signal green_on, yellow_fl       : std_logic;
    signal red_fl, buz_on, buz_hi    : std_logic;
    signal muted                     : std_logic;
    signal leds                      : std_logic_vector(2 downto 0);
    signal cd_digit                  : unsigned(1 downto 0);
    signal cd_show, fan_run          : std_logic;
    signal cd_digit4                 : unsigned(3 downto 0);
begin
    ---------------------------------------------------------------- inputs
    u_sync_u : entity work.sync_2ff port map (clk => clk, async_in => btnu, sync_out => btnu_s);
    u_sync_c : entity work.sync_2ff port map (clk => clk, async_in => btnc, sync_out => btnc_s);
    u_sync_s : entity work.sync_2ff port map (clk => clk, async_in => sw0,  sync_out => sw0_s);

    u_deb_u : entity work.debouncer generic map (CNT_MAX => DEBOUNCE)
        port map (clk => clk, din => btnu_s, dout => rst, rise => open);
    u_deb_c : entity work.debouncer generic map (CNT_MAX => DEBOUNCE)
        port map (clk => clk, din => btnc_s, dout => open, rise => btnc_pulse);

    ---------------------------------------------------------------- timing
    u_tb : entity work.timebase_gen
        generic map (MAX_100HZ => MAX_100HZ, MAX_200MS => MAX_200MS,
                     MAX_250MS => MAX_250MS, MAX_1S    => MAX_1S)
        port map (clk => clk, rst => rst, tick_100hz => tick_100hz,
                  tick_200ms => tick_200ms, tick_250ms => tick_250ms, tick_1s => tick_1s);

    u_flash : entity work.toggle_ff
        port map (clk => clk, rst => rst, t => tick_250ms, q => flash);

    u_warm : entity work.warmup_counter
        port map (clk => clk, rst => rst, tick => tick_1s, remaining => warm_left, done => warm_done);

    ---------------------------------------------------------------- sensor path
    u_xadc : entity work.xadc_interface
        port map (clk => clk, rst => rst, sample_tick => tick_100hz,
                  vauxp6 => vauxp6, vauxn6 => vauxn6,
                  sample_valid => smp_valid, sample_data => smp_data);

    u_avg : entity work.moving_avg8
        port map (clk => clk, rst => rst, sample_valid => smp_valid, sample_in => smp_data,
                  avg_valid => avg_valid, avg_out => avg_val);

    u_scale : entity work.gas_scaler
        generic map (D0 => CAL_D0, DFS => CAL_DFS)
        port map (clk => clk, rst => rst, avg_valid => avg_valid, avg_in => avg_val,
                  g10_valid => raw_valid, g10 => g10_raw);

    u_slew : entity work.g10_slew
        port map (clk => clk, rst => rst, in_valid => raw_valid, g10_in => g10_raw,
                  out_valid => g10_valid, g10_out => g10);

    u_hist : entity work.g10_history_reg
        port map (clk => clk, rst => rst, tick_1s => tick_1s, g10 => g10,
                  g_prev => open, rapid_rise => rapid_rise);

    ---------------------------------------------------------------- control
    -- FSM is updated with g10_valid (100 Hz, after the averaging pipeline)
    u_fsm : entity work.gas_main_fsm
        port map (clk => clk, rst => rst, update_tick => g10_valid, warmup_done => warm_done,
                  g10 => g10, state => state, green_on => green_on, yellow_flash => yellow_fl,
                  red_flash => red_fl, buzzer_on => buz_on, buzzer_hi => buz_hi);

    in_danger  <= '1' when state = ST_DANGER  else '0';
    in_warning <= '1' when state = ST_WARNING else '0';

    u_mute : entity work.mute_ff
        port map (clk => clk, rst => rst, in_danger => in_danger, mute_btn => btnc_pulse, muted => muted);

    u_cd : entity work.countdown_fsm
        generic map (SEC_MAX => MAX_1S)
        port map (clk => clk, rst => rst, sw0 => sw0_s, in_warning => in_warning,
                  digit => cd_digit, show_digit => cd_show, fan_run => fan_run);

    ---------------------------------------------------------------- outputs
    -- DANGER: all three LEDs flash (project manual, behaviour table)
    leds(0) <= green_on or (red_fl and flash);
    leds(1) <= yellow_fl and flash;
    leds(2) <= red_fl and flash;

    led_green  <= leds(0);
    led_yellow <= leds(1);
    led_red    <= leds(2);
    led_board  <= leds;                          -- same signals on the Basys3 LEDs

    u_buz : entity work.buzzer_driver
        port map (clk => clk, rst => rst, buzzer_on => buz_on, buzzer_hi => buz_hi,
                  flash => flash, muted => muted, buzzer => buzzer);

    u_pwm : entity work.pwm_fan
        generic map (KICK_CLKS => FAN_KICK)
        port map (clk => clk, rst => rst, in_danger => in_danger, fan_run => fan_run, g10 => g10,
                  motor_en => motor_en, motor_in1 => motor_in1, motor_in2 => motor_in2);

    cd_digit4 <= resize(cd_digit, 4);

    u_seg : entity work.seg7_driver
        port map (digit => cd_digit4, show => cd_show, seg => seg, dp => dp, an => an);

    u_lcd : entity work.lcd16x2_ctrl
        generic map (SIM_FAST => LCD_FAST)
        port map (clk => clk, rst => rst, refresh => tick_200ms, state => state, muted => muted,
                  rapid_rise => rapid_rise, g10 => g10, wait_sec => warm_left,
                  lcd_rs => lcd_rs, lcd_e => lcd_e, lcd_d => lcd_d);
end architecture structural;
