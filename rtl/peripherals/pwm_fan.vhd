--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : pwm_fan.vhd                        Owner: Furkan San
-- Purpose : 5 kHz fan PWM driver for the training-board DC motor driver IC.
--             * PWM counter : 0 .. PWM_MAX (default 19 999 -> 5 kHz at 100 MHz)
--             * Fan duty MUX:
--                 in_danger = '1' -> compare = 200 * G10  (duty = 10*G %, 40..100%)
--                 fan_run   = '1' -> compare = EXT1_DUTY  (default 6000 = 30 %)
--                 otherwise       -> compare = 0          (fan OFF)
--             * Comparator  : motor_en = '1' while pwm_cnt < compare
--             * Direction   : fixed forward (IN1 = '1', IN2 = '0')
--           Generics PWM_MAX, DUTY_PER_G10, EXT1_DUTY can be shrunk in
--           simulation so multiple full PWM periods finish in microseconds.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity pwm_fan is
    generic (
        PWM_MAX      : natural := C_PWM_MAX;         -- 19 999 -> 20 000 ticks (5 kHz)
        DUTY_PER_G10 : natural := C_PWM_PER_G10;     -- 200 ticks per G10 unit (1 %)
        EXT1_DUTY    : natural := C_PWM_EXT1_FIXED   -- 6 000 ticks (30 %)
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        in_danger : in  std_logic;
        fan_run   : in  std_logic;                   -- Extension 1 countdown finished
        g10       : in  unsigned(C_G10_WIDTH-1 downto 0);
        motor_en  : out std_logic;
        motor_in1 : out std_logic;
        motor_in2 : out std_logic
    );
end entity pwm_fan;

architecture rtl of pwm_fan is
    signal pwm_cnt    : natural range 0 to PWM_MAX := 0;
    signal duty_cmp   : natural range 0 to PWM_MAX + 1 := 0;
    signal en_reg     : std_logic := '0';
begin
    -- Reuse the baseline modulo counter for the 5 kHz PWM period
    u_pwm_cnt : entity work.tick_counter
        generic map (MAX => PWM_MAX)
        port map (
            clk   => clk,
            rst   => rst,
            en    => '1',
            count => pwm_cnt,
            tick  => open
        );

    -- Fan duty MUX (3-to-1: DANGER proportional / Ext.1 fixed / OFF)
    process (in_danger, fan_run, g10)
        variable danger_cmp : natural;
    begin
        danger_cmp := to_integer(g10) * DUTY_PER_G10;
        if danger_cmp > PWM_MAX + 1 then
            danger_cmp := PWM_MAX + 1;               -- clamp to 100 %
        end if;

        if in_danger = '1' then
            duty_cmp <= danger_cmp;
        elsif fan_run = '1' then
            if EXT1_DUTY > PWM_MAX + 1 then
                duty_cmp <= PWM_MAX + 1;
            else
                duty_cmp <= EXT1_DUTY;
            end if;
        else
            duty_cmp <= 0;
        end if;
    end process;

    -- Registered PWM comparator output (glitch-free on the motor driver EN pin)
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                en_reg <= '0';
            elsif pwm_cnt < duty_cmp then
                en_reg <= '1';
            else
                en_reg <= '0';
            end if;
        end if;
    end process;

    motor_en  <= en_reg;
    motor_in1 <= '1';
    motor_in2 <= '0';
end architecture rtl;
