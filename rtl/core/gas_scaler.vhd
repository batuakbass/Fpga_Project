--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : gas_scaler.vhd                     Owner: Hatip Adar Temel
-- Purpose : Fixed-point 0..10 scaling without a divider.
--             G10 = clamp( ((A - D0) * K) >> 16 , 0 , 100 )
--             K   = round(100 * 2^16 / (DFS - D0))   (D0=420, DFS=2500 -> 3151)
--           Two pipeline stages (subtract/clamp, then multiply/shift/clamp),
--           output valid two clocks after 'avg_valid'.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity gas_scaler is
    generic (
        D0  : natural := C_CAL_D0;
        DFS : natural := C_CAL_DFS
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        avg_valid : in  std_logic;
        avg_in    : in  unsigned(C_ADC_WIDTH-1 downto 0);
        g10_valid : out std_logic;
        g10       : out unsigned(C_G10_WIDTH-1 downto 0)   -- 0..100 (tenths)
    );
end entity gas_scaler;

architecture rtl of gas_scaler is
    constant K       : natural := calc_scale_k(D0, DFS);
    constant K_WIDTH : natural := 16;                    -- K < 65536 for DFS-D0 > 100
    constant P_WIDTH : natural := C_ADC_WIDTH + K_WIDTH; -- 28-bit product

    signal diff_reg  : unsigned(C_ADC_WIDTH-1 downto 0) := (others => '0');
    signal v1, v2    : std_logic := '0';
    signal g10_reg   : unsigned(C_G10_WIDTH-1 downto 0) := (others => '0');
begin
    process (clk)
        variable prod    : unsigned(P_WIDTH-1 downto 0);
        variable shifted : unsigned(P_WIDTH-C_SCALE_SHIFT-1 downto 0);
    begin
        if rising_edge(clk) then
            v1 <= '0';
            v2 <= '0';
            if rst = '1' then
                diff_reg <= (others => '0');
                g10_reg  <= (others => '0');
            else
                -- Stage 1: A - D0, clamped at 0
                if avg_valid = '1' then
                    if avg_in > to_unsigned(D0, C_ADC_WIDTH) then
                        diff_reg <= avg_in - to_unsigned(D0, C_ADC_WIDTH);
                    else
                        diff_reg <= (others => '0');
                    end if;
                    v1 <= '1';
                end if;

                -- Stage 2: multiply by K, shift right 16, clamp at 100
                if v1 = '1' then
                    prod    := diff_reg * to_unsigned(K, K_WIDTH);
                    shifted := prod(P_WIDTH-1 downto C_SCALE_SHIFT);
                    if shifted > to_unsigned(C_G10_MAX, shifted'length) then
                        g10_reg <= to_unsigned(C_G10_MAX, C_G10_WIDTH);
                    else
                        g10_reg <= shifted(C_G10_WIDTH-1 downto 0);
                    end if;
                    v2 <= '1';
                end if;
            end if;
        end if;
    end process;

    g10       <= g10_reg;
    g10_valid <= v2;
end architecture rtl;
