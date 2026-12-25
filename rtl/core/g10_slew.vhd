--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : g10_slew.vhd                       Owner: whole team
-- Purpose : Rate limiter for the gas level (up/down counter that follows the
--           scaled sensor value). 'in_valid' comes 100 times per second.
--             * rising : +1 (G = 0.1) every RISE_SAMPLES samples
--             * falling: -1 (G = 0.1) every FALL_SAMPLES samples
--           Defaults: 4 -> +2.5 per second, 40 -> -0.25 per second. The level
--           does not jump on a short gas puff, and the alarm and the fan stay
--           on for a while after the gas is gone.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity g10_slew is
    generic (
        RISE_SAMPLES : positive := C_RISE_SAMPLES;
        FALL_SAMPLES : positive := C_FALL_SAMPLES
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        in_valid  : in  std_logic;                          -- 100 Hz
        g10_in    : in  unsigned(C_G10_WIDTH-1 downto 0);
        out_valid : out std_logic;
        g10_out   : out unsigned(C_G10_WIDTH-1 downto 0)
    );
end entity g10_slew;

architecture rtl of g10_slew is
    signal level    : unsigned(C_G10_WIDTH-1 downto 0) := (others => '0');
    signal rise_cnt : natural range 0 to RISE_SAMPLES-1 := 0;
    signal fall_cnt : natural range 0 to FALL_SAMPLES-1 := 0;
    signal valid_d  : std_logic := '0';
begin
    process (clk)
    begin
        if rising_edge(clk) then
            valid_d <= '0';
            if rst = '1' then
                level    <= (others => '0');
                rise_cnt <= 0;
                fall_cnt <= 0;
            elsif in_valid = '1' then
                valid_d  <= '1';
                rise_cnt <= 0;                              -- cleared unless still moving
                fall_cnt <= 0;
                if g10_in > level then
                    if rise_cnt = RISE_SAMPLES-1 then
                        level <= level + 1;
                    else
                        rise_cnt <= rise_cnt + 1;
                    end if;
                elsif g10_in < level then
                    if fall_cnt = FALL_SAMPLES-1 then
                        level <= level - 1;
                    else
                        fall_cnt <= fall_cnt + 1;
                    end if;
                end if;
            end if;
        end if;
    end process;

    g10_out   <= level;
    out_valid <= valid_d;
end architecture rtl;
