--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : g10_history_reg.vhd                Owner: Hatip Adar Temel
-- Purpose : 7-bit "one-second-old" G10 register + RAPID RISE comparator.
--           On every 1 s tick the current G10 is stored in g_prev.
--           rapid_rise = '1' when G10 - g_prev >= 10 (i.e. +1.0 within 1 s).
--           It is only a message flag for the LCD; it does not change state.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity g10_history_reg is
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        tick_1s    : in  std_logic;
        g10        : in  unsigned(C_G10_WIDTH-1 downto 0);
        g_prev     : out unsigned(C_G10_WIDTH-1 downto 0);
        rapid_rise : out std_logic
    );
end entity g10_history_reg;

architecture rtl of g10_history_reg is
    signal prev_reg : unsigned(C_G10_WIDTH-1 downto 0) := (others => '0');
    signal rr       : std_logic := '0';
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                prev_reg <= g10;       -- avoid a false flag right after reset
                rr       <= '0';
            else
                if tick_1s = '1' then
                    prev_reg <= g10;
                end if;
                -- subtractor/comparator (one extra bit avoids underflow)
                if resize(g10, C_G10_WIDTH+1) >=
                   resize(prev_reg, C_G10_WIDTH+1) + C_RAPID_RISE_DIFF then
                    rr <= '1';
                else
                    rr <= '0';
                end if;
            end if;
        end if;
    end process;

    g_prev     <= prev_reg;
    rapid_rise <= rr;
end architecture rtl;
