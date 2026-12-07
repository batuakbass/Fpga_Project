--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : moving_avg8.vhd                    Owner: Hatip Adar Temel
-- Purpose : Registers of the sensor path:
--             * 12-bit XADC sample register
--             * 8 x 12-bit shift register (latest 8 samples)
--             * 15-bit accumulator: sum <= sum + new - oldest
--             * average = sum >> 3  (12-bit)
--           A new average is valid one clock after 'sample_valid'.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity moving_avg8 is
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;
        sample_valid : in  std_logic;                                 -- 1-clock strobe
        sample_in    : in  std_logic_vector(C_ADC_WIDTH-1 downto 0);   -- raw XADC code
        avg_valid    : out std_logic;
        avg_out      : out unsigned(C_ADC_WIDTH-1 downto 0)
    );
end entity moving_avg8;

architecture rtl of moving_avg8 is
    type shreg_t is array (0 to 7) of unsigned(C_ADC_WIDTH-1 downto 0);
    signal shreg      : shreg_t := (others => (others => '0'));
    signal sample_reg : unsigned(C_ADC_WIDTH-1 downto 0) := (others => '0');
    signal acc        : unsigned(C_ACC_WIDTH-1 downto 0) := (others => '0');
    signal valid_d    : std_logic := '0';
begin
    process (clk)
    begin
        if rising_edge(clk) then
            valid_d <= '0';
            if rst = '1' then
                shreg      <= (others => (others => '0'));
                sample_reg <= (others => '0');
                acc        <= (others => '0');
            elsif sample_valid = '1' then
                sample_reg <= unsigned(sample_in);
                -- shift register: element 0 = newest, element 7 = oldest
                shreg(0) <= unsigned(sample_in);
                for i in 1 to 7 loop
                    shreg(i) <= shreg(i-1);
                end loop;
                -- running sum (never overflows: 8 * 4095 = 32760 < 2^15)
                acc <= acc + resize(unsigned(sample_in), C_ACC_WIDTH)
                           - resize(shreg(7), C_ACC_WIDTH);
                valid_d <= '1';
            end if;
        end if;
    end process;

    avg_out   <= acc(C_ACC_WIDTH-1 downto C_AVG_DEPTH_LOG2);
    avg_valid <= valid_d;
end architecture rtl;
