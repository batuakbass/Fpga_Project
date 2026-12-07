--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : warmup_counter.vhd                 Owner: Batuhan Akbas
-- Purpose : MQ-2 heater warm-up down counter, 30 -> 0 at 1 Hz.
--           Loads START_VALUE on power-up (init value) and on reset (BTNU),
--           counts down on every 'tick', stops at 0 and raises 'done'.
--           'remaining' is shown on the LCD as "WAIT xx s".
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity warmup_counter is
    generic (
        START_VALUE : natural := C_WARMUP_SECONDS
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;   -- reload START_VALUE
        tick      : in  std_logic;   -- 1 s enable
        remaining : out unsigned(5 downto 0);
        done      : out std_logic
    );
end entity warmup_counter;

architecture rtl of warmup_counter is
    signal cnt : unsigned(5 downto 0) := to_unsigned(START_VALUE, 6);
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                cnt <= to_unsigned(START_VALUE, 6);
            elsif tick = '1' and cnt /= 0 then
                cnt <= cnt - 1;
            end if;
        end if;
    end process;

    remaining <= cnt;
    done      <= '1' when cnt = 0 else '0';
end architecture rtl;
