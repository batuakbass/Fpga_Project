--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : xadc_interface.vhd                 Owner: Hatip Adar Temel
-- Status  : WEEK 11 SKELETON - port list is frozen, architecture is a stub.
-- Purpose : Read MQ-2 voltage on VAUX6 (JXADC1/J3 = P, JXADC7/K3 = N) with the
--           7-series XADC primitive (UNISIM.XADC, see UG480), single-channel
--           mode, extended settling time. Latch the 12-bit result (DO[15:4])
--           and output a 1-clock 'sample_valid' at every 'sample_tick'.
--
-- TODO (Week 11):
--   * Instantiate UNISIM XADC (library unisim; use unisim.vcomponents.all;)
--     INIT_40 : channel = VAUX6 (0x16), averaging off, ACQ=1 (extended)
--     INIT_41 : sequencer = single channel
--     INIT_42 : DCLK divider (e.g. 0x0400 -> ADCCLK = 100 MHz / 4)
--   * Read DRP register 0x16 after EOC, take DO(15 downto 4)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.gas_detector_pkg.all;

entity xadc_interface is
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;
        sample_tick  : in  std_logic;    -- 100 Hz
        vauxp6       : in  std_logic;
        vauxn6       : in  std_logic;
        sample_valid : out std_logic;
        sample_data  : out std_logic_vector(C_ADC_WIDTH-1 downto 0)
    );
end entity xadc_interface;

architecture stub of xadc_interface is
begin
    -- Placeholder so the top level elaborates: forwards the tick, data = 0.
    process (clk)
    begin
        if rising_edge(clk) then
            sample_valid <= sample_tick and not rst;
        end if;
    end process;
    sample_data <= (others => '0');
end architecture stub;
