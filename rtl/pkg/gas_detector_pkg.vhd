--------------------------------------------------------------------------------
-- EE2003 Digital Design Lab - Group S2.G12
-- Project : FPGA-Based Gas Leak Detector with Fan Control (MQ-2 on Basys3)
-- File    : gas_detector_pkg.vhd
-- Purpose : Shared constants, state codes, thresholds and calibration values.
--           Every module includes this package so that a value is changed in
--           exactly one place.
-- Tool    : Vivado 2015.3+ (VHDL-93 compatible, IEEE.NUMERIC_STD only)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package gas_detector_pkg is

    ---------------------------------------------------------------------------
    -- Counter terminal values for the single 100 MHz clock (10 ns)
    -- A counter counts 0 .. MAX and emits a one-clock tick when it wraps.
    ---------------------------------------------------------------------------
    constant C_TICK_100HZ_MAX  : natural := 999_999;      -- 10 ms  sample tick
    constant C_TICK_200MS_MAX  : natural := 19_999_999;   -- 200 ms LCD refresh
    constant C_TICK_250MS_MAX  : natural := 24_999_999;   -- 250 ms flash toggle (2 Hz)
    constant C_TICK_1S_MAX     : natural := 99_999_999;   -- 1 s tick
    constant C_DEBOUNCE_MAX    : natural := 1_999_999;    -- 20 ms debouncer
    constant C_TONE_1K_MAX     : natural := 49_999;       -- 1 kHz   (toggle every 0.5 ms)
    constant C_TONE_2K5_MAX    : natural := 19_999;       -- 2.5 kHz (toggle every 0.2 ms)
    constant C_PWM_MAX         : natural := 19_999;       -- 5 kHz PWM period

    constant C_WARMUP_SECONDS  : natural := 30;           -- MQ-2 heater warm-up

    ---------------------------------------------------------------------------
    -- Main FSM state codes (2-bit state register, Proposal Section 6)
    ---------------------------------------------------------------------------
    constant ST_WARMUP  : std_logic_vector(1 downto 0) := "00";
    constant ST_SAFE    : std_logic_vector(1 downto 0) := "01";
    constant ST_WARNING : std_logic_vector(1 downto 0) := "10";
    constant ST_DANGER  : std_logic_vector(1 downto 0) := "11";

    ---------------------------------------------------------------------------
    -- Gas level G10 = 10 * G  (0..100, 7-bit)  and hysteresis thresholds
    ---------------------------------------------------------------------------
    constant C_G10_WIDTH       : natural := 7;
    constant C_G10_MAX         : natural := 100;
    constant C_TH_WARN_ENTER   : natural := 10;  -- G >= 1.0 -> WARNING
    constant C_TH_SAFE_RETURN  : natural := 8;   -- G <  0.8 -> SAFE
    constant C_TH_DANGER_ENTER : natural := 40;  -- G >= 4.0 -> DANGER
    constant C_TH_DANGER_LEAVE : natural := 35;  -- G <  3.5 -> leave DANGER
    constant C_RAPID_RISE_DIFF : natural := 10;  -- +1.0 within 1 s -> RAPID RISE

    -- Rate limits of the gas level, in 100 Hz samples per 0.1 step (g10_slew)
    constant C_RISE_SAMPLES    : natural := 4;   -- rises  by at most 2.5  per second
    constant C_FALL_SAMPLES    : natural := 40;  -- falls  by at most 0.25 per second

    ---------------------------------------------------------------------------
    -- XADC / calibration (Proposal Section 8).
    -- D0 / DFS are the proposal values; clean air reads 0.0 on the board.
    ---------------------------------------------------------------------------
    constant C_ADC_WIDTH       : natural := 12;  -- 0..4095 for 0..1 V
    constant C_AVG_DEPTH_LOG2  : natural := 3;   -- 8-sample moving average
    constant C_ACC_WIDTH       : natural := C_ADC_WIDTH + C_AVG_DEPTH_LOG2; -- 15
    constant C_CAL_D0          : natural := 420;   -- clean air level
    constant C_CAL_DFS         : natural := 2500;  -- reading defined as G = 10.0
    constant C_SCALE_SHIFT     : natural := 16;

    -- K = round(100 * 2^16 / (DFS - D0)) ; D0=420, DFS=2500 -> K = 3151
    function calc_scale_k(d0 : natural; dfs : natural) return natural;

    ---------------------------------------------------------------------------
    -- Fan PWM compare values (Proposal Section 8)
    ---------------------------------------------------------------------------
    -- Measured on the training board: the motor stops at about 70 % duty, so
    -- the usable range starts above that value.
    constant C_PWM_BASE        : natural := 14_000; -- 70 %
    constant C_PWM_PER_G10     : natural := 60;     -- + 3 % per 1.0 -> 82 .. 100 %
    constant C_PWM_EXT1_FIXED  : natural := 16_000; -- 80 % (Extension 1)
    constant C_FAN_KICK_CLKS   : natural := 50_000_000; -- 0.5 s full power at start

end package gas_detector_pkg;

package body gas_detector_pkg is

    function calc_scale_k(d0 : natural; dfs : natural) return natural is
        variable span : natural;
    begin
        span := dfs - d0;
        return (100 * (2 ** C_SCALE_SHIFT) + span / 2) / span;  -- rounded
    end function;

end package body gas_detector_pkg;
