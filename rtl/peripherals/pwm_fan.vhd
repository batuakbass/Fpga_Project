--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : pwm_fan.vhd                        Owner: Furkan San
-- Status  : WEEK 11 SKELETON - port list is frozen, architecture is a stub.
-- Purpose : 5 kHz fan PWM for the training-board motor driver.
--             PWM counter 0 .. 19 999 (C_PWM_MAX)
--             fan duty MUX: DANGER          -> compare = 200 * G10  (10*G %)
--                           Ext.1 fan_run   -> compare = C_PWM_EXT1_FIXED (30 %)
--                           otherwise       -> compare = 0          (off)
--             motor_en = '1' while counter < compare ; IN1 = '1', IN2 = '0'
--
-- TODO (Week 11): counter (reuse tick_counter), duty MUX, duty comparator,
--                 testbench checking duty at G = 4.0, 7.0, 10.0.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity pwm_fan is
    generic (
        PWM_MAX     : natural := C_PWM_MAX;
        EXT1_DUTY   : natural := C_PWM_EXT1_FIXED
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        in_danger : in  std_logic;
        fan_run   : in  std_logic;   -- Extension 1 countdown finished
        g10       : in  unsigned(C_G10_WIDTH-1 downto 0);
        motor_en  : out std_logic;
        motor_in1 : out std_logic;
        motor_in2 : out std_logic
    );
end entity pwm_fan;

architecture stub of pwm_fan is
begin
    motor_en  <= '0';
    motor_in1 <= '1';
    motor_in2 <= '0';
end architecture stub;
