--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : xadc_drp_ctrl.vhd                  Owner: Hatip Adar Temel
-- Purpose : Pure-RTL DRP reader for the Artix-7 XADC VAUX6 register (0x16).
--           * When XADC asserts 'eoc' (end of conversion), issues a 1-clock
--             DRP read strobe ('den') at address 0x16.
--           * When XADC responds with 'drdy', latches the 12 MSBs
--             drp_do(15 downto 4) into the latest-reading register.
--           * If 'drdy' never comes (e.g. Vivado Hardware Manager is using the
--             XADC over JTAG), the read is given up after ~10 us and retried.
--           * On every 'sample_tick' (100 Hz), outputs that latest 12-bit
--             reading with a 1-clock 'sample_valid' strobe to moving_avg8.
--           Separated from the UNISIM XADC primitive so the DRP logic can be
--           verified cleanly in any VHDL-93 simulator.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use work.gas_detector_pkg.all;

entity xadc_drp_ctrl is
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;
        sample_tick  : in  std_logic;                              -- 100 Hz
        -- DRP interface to XADC primitive
        eoc          : in  std_logic;
        drdy         : in  std_logic;
        drp_do       : in  std_logic_vector(15 downto 0);
        drp_addr     : out std_logic_vector(6 downto 0);
        drp_den      : out std_logic;
        -- Output to moving_avg8
        sample_valid : out std_logic;
        sample_data  : out std_logic_vector(C_ADC_WIDTH-1 downto 0)
    );
end entity xadc_drp_ctrl;

architecture rtl of xadc_drp_ctrl is
    constant C_VAUX6_ADDR : std_logic_vector(6 downto 0) := "0010110"; -- 0x16

    constant C_DRDY_TIMEOUT : natural := 1023;                        -- clocks
    signal wait_cnt    : natural range 0 to C_DRDY_TIMEOUT := 0;

    signal den_reg     : std_logic := '0';
    signal wait_drdy   : std_logic := '0';
    signal latest_adc  : std_logic_vector(C_ADC_WIDTH-1 downto 0) := (others => '0');
    signal out_data    : std_logic_vector(C_ADC_WIDTH-1 downto 0) := (others => '0');
    signal out_valid   : std_logic := '0';
begin
    drp_addr <= C_VAUX6_ADDR;

    process (clk)
    begin
        if rising_edge(clk) then
            den_reg   <= '0';
            out_valid <= '0';

            if rst = '1' then
                wait_drdy  <= '0';
                latest_adc <= (others => '0');
                out_data   <= (others => '0');
            else
                -- Trigger a DRP read on each XADC End-Of-Conversion
                if eoc = '1' and wait_drdy = '0' then
                    den_reg   <= '1';
                    wait_drdy <= '1';
                    wait_cnt  <= 0;
                elsif wait_drdy = '1' then
                    if wait_cnt = C_DRDY_TIMEOUT then
                        wait_drdy <= '0';        -- answer lost: allow a new read
                    else
                        wait_cnt <= wait_cnt + 1;
                    end if;
                end if;

                -- Capture 12-bit ADC code (MSBs 15..4) when DRP data is ready
                if drdy = '1' then
                    latest_adc <= drp_do(15 downto 4);
                    wait_drdy  <= '0';
                end if;

                -- Forward latest reading to the 100 Hz averaging pipeline
                if sample_tick = '1' then
                    out_data  <= latest_adc;
                    out_valid <= '1';
                end if;
            end if;
        end if;
    end process;

    drp_den      <= den_reg;
    sample_valid <= out_valid;
    sample_data  <= out_data;
end architecture rtl;
