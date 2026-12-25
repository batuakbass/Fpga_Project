--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : tb_pwm_fan.vhd                     Owner: Furkan San
-- DUT     : pwm_fan (5 kHz PWM counter, duty MUX, comparator)
-- Checks  : Proposal Section 9 simulation plan:
--             * OFF (0 %), Ext.1 fan_run (fixed duty),
--             * DANGER duty = base + slope * G10, clamped at 100 %,
--             * Full-power start kick (second DUT, KICK_CLKS = 300),
--             * Fixed forward direction pins IN1 = '1', IN2 = '0'.
--           Scaled PWM period = 100 clocks (PWM_MAX=99, BASE_DUTY=20,
--           DUTY_PER_G10=1, EXT1_DUTY=30) so each 1 % duty = exactly 1 clock cycle.
-- Expect  : "tb_pwm_fan: ALL TESTS PASSED"
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity tb_pwm_fan is
end entity tb_pwm_fan;

architecture sim of tb_pwm_fan is
    constant T_CLK    : time := 10 ns;
    constant PERIOD   : natural := 100;   -- PWM_MAX + 1 = 100 clocks -> direct %

    signal clk        : std_logic := '0';
    signal done       : boolean := false;
    signal rst        : std_logic := '1';
    signal in_danger  : std_logic := '0';
    signal fan_run    : std_logic := '0';
    signal g10        : unsigned(C_G10_WIDTH-1 downto 0) := (others => '0');
    signal motor_en   : std_logic;
    signal motor_in1  : std_logic;
    signal motor_in2  : std_logic;
    signal kick_en    : std_logic;
begin
    clk <= not clk after T_CLK / 2 when not done else '0';

    dut : entity work.pwm_fan
        generic map (
            PWM_MAX      => PERIOD - 1,   -- 99
            BASE_DUTY    => 20,           -- 20 clocks (20 %)
            DUTY_PER_G10 => 1,            -- 1 clock per G10 unit (1 %)
            EXT1_DUTY    => 30,           -- 30 clocks (30 %)
            KICK_CLKS    => 0             -- steady duty only
        )
        port map (
            clk       => clk,
            rst       => rst,
            in_danger => in_danger,
            fan_run   => fan_run,
            g10       => g10,
            motor_en  => motor_en,
            motor_in1 => motor_in1,
            motor_in2 => motor_in2
        );

    dut_kick : entity work.pwm_fan
        generic map (PWM_MAX => PERIOD - 1, BASE_DUTY => 20, DUTY_PER_G10 => 1,
                     EXT1_DUTY => 30, KICK_CLKS => 300)
        port map (clk => clk, rst => rst, in_danger => in_danger, fan_run => fan_run,
                  g10 => g10, motor_en => kick_en, motor_in1 => open, motor_in2 => open);

    stim : process
        variable errors    : natural := 0;
        variable high_cnt  : natural;

        procedure check(cond : boolean; msg : string) is
        begin
            if not cond then
                report "FAIL: " & msg severity error;
                errors := errors + 1;
            end if;
        end procedure;

        -- Reset the PWM counter so measurement aligns cleanly with 1 full period
        procedure measure_duty(expected_pct : natural; label_str : string) is
        begin
            rst <= '1';
            wait until rising_edge(clk);
            wait for 1 ns;
            rst <= '0';
            -- 1 clock pipeline delay for registered comparator output
            wait until rising_edge(clk);
            wait for 1 ns;

            high_cnt := 0;
            for i in 1 to PERIOD loop
                if motor_en = '1' then
                    high_cnt := high_cnt + 1;
                end if;
                wait until rising_edge(clk);
                wait for 1 ns;
            end loop;

            check(high_cnt = expected_pct,
                  label_str & ": expected " & integer'image(expected_pct) &
                  "% got " & integer'image(high_cnt) & "%");
        end procedure;
    begin
        -- Direction pins must always be IN1=1, IN2=0
        wait until rising_edge(clk);
        wait for 1 ns;
        check(motor_in1 = '1' and motor_in2 = '0', "direction pins must be IN1=1, IN2=0");

        -- 1) OFF (SAFE / WARNING without Ext.1)
        in_danger <= '0'; fan_run <= '0'; g10 <= to_unsigned(25, C_G10_WIDTH);
        measure_duty(0, "OFF");

        -- 2) Extension 1: fixed 30 % after WARNING countdown
        in_danger <= '0'; fan_run <= '1'; g10 <= to_unsigned(25, C_G10_WIDTH);
        measure_duty(30, "Ext.1 WARNING 30%");

        -- 3) DANGER at G = 4.0 -> 20 + 40 %
        in_danger <= '1'; fan_run <= '0'; g10 <= to_unsigned(40, C_G10_WIDTH);
        measure_duty(60, "DANGER G=4.0");

        -- 4) DANGER at G = 7.0 -> 20 + 70 %
        in_danger <= '1'; fan_run <= '0'; g10 <= to_unsigned(70, C_G10_WIDTH);
        measure_duty(90, "DANGER G=7.0");

        -- 5) DANGER at G = 10.0 -> clamped at 100 %
        in_danger <= '1'; fan_run <= '0'; g10 <= to_unsigned(100, C_G10_WIDTH);
        measure_duty(100, "DANGER G=10.0");

        -- 6) DANGER has priority over Ext.1 fan_run
        in_danger <= '1'; fan_run <= '1'; g10 <= to_unsigned(65, C_G10_WIDTH);
        measure_duty(85, "DANGER priority over Ext.1");

        -- 7) Start kick: OFF -> Ext.1 gives 300 clocks at 100 %, then 30 %
        in_danger <= '0'; fan_run <= '0';
        for i in 1 to 5 loop wait until rising_edge(clk); end loop;
        wait for 1 ns;
        check(kick_en = '0', "fan must be OFF before the kick");
        fan_run <= '1';
        for i in 1 to 2 loop wait until rising_edge(clk); end loop;
        wait for 1 ns;
        high_cnt := 0;
        for i in 1 to 290 loop
            if kick_en = '1' then high_cnt := high_cnt + 1; end if;
            wait until rising_edge(clk);
            wait for 1 ns;
        end loop;
        check(high_cnt = 290, "start kick must be 100 %");
        for i in 1 to 20 loop wait until rising_edge(clk); end loop;
        wait for 1 ns;
        high_cnt := 0;
        for i in 1 to PERIOD loop
            if kick_en = '1' then high_cnt := high_cnt + 1; end if;
            wait until rising_edge(clk);
            wait for 1 ns;
        end loop;
        check(high_cnt = 30, "duty must return to 30 % after the kick");

        if errors = 0 then
            report "tb_pwm_fan: ALL TESTS PASSED" severity note;
        else
            report "tb_pwm_fan: " & integer'image(errors) & " ERROR(S)" severity error;
        end if;
        done <= true;
        wait;
    end process;
end architecture sim;
