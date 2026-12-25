--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : tb_xadc_interface.vhd              Owner: Hatip Adar Temel
-- DUT     : xadc_drp_ctrl (XADC VAUX6 DRP reader & 100 Hz sampler)
-- Checks  :
--   * DRP address is permanently 0x16 (VAUX6)
--   * EOC pulse triggers a 1-clock DEN read strobe
--   * DRDY latches upper 12 bits DO(15 downto 4) and ignores lower 4 bits
--   * sample_tick forwards the latched 12-bit code with a 1-clock sample_valid
-- Expect  : "tb_xadc_interface: ALL TESTS PASSED"
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity tb_xadc_interface is
end entity tb_xadc_interface;

architecture sim of tb_xadc_interface is
    constant T_CLK : time := 10 ns;
    signal clk     : std_logic := '0';
    signal done    : boolean := false;
    signal rst     : std_logic := '1';

    signal sample_tick  : std_logic := '0';
    signal eoc          : std_logic := '0';
    signal drdy         : std_logic := '0';
    signal drp_do       : std_logic_vector(15 downto 0) := (others => '0');
    signal drp_addr     : std_logic_vector(6 downto 0);
    signal drp_den      : std_logic;
    signal sample_valid : std_logic;
    signal sample_data  : std_logic_vector(C_ADC_WIDTH-1 downto 0);
begin
    clk <= not clk after T_CLK / 2 when not done else '0';

    dut : entity work.xadc_drp_ctrl
        port map (
            clk          => clk,
            rst          => rst,
            sample_tick  => sample_tick,
            eoc          => eoc,
            drdy         => drdy,
            drp_do       => drp_do,
            drp_addr     => drp_addr,
            drp_den      => drp_den,
            sample_valid => sample_valid,
            sample_data  => sample_data
        );

    stim : process
        variable errors : natural := 0;

        procedure tick(n : natural) is
        begin
            for i in 1 to n loop
                wait until rising_edge(clk);
            end loop;
            wait for 1 ns;
        end procedure;

        procedure check(cond : boolean; msg : string) is
        begin
            if not cond then
                report "FAIL: " & msg severity error;
                errors := errors + 1;
            end if;
        end procedure;

        -- Simulate one XADC conversion + DRP response (12-bit adc_code in bits 15..4)
        procedure fake_xadc_conversion(adc_code : natural; noise_lsb4 : std_logic_vector(3 downto 0)) is
        begin
            eoc <= '1'; tick(1); eoc <= '0';
            check(drp_den = '1', "EOC must trigger a 1-clock DRP DEN pulse");
            tick(1);
            check(drp_den = '0', "DRP DEN must last only 1 clock");
            -- XADC returns DRDY after 2 clocks
            tick(1);
            drp_do <= std_logic_vector(to_unsigned(adc_code, 12)) & noise_lsb4;
            drdy   <= '1';
            tick(1);
            drdy   <= '0';
            tick(1);
        end procedure;

        procedure request_sample(expected : natural; tag : string) is
        begin
            sample_tick <= '1'; tick(1); sample_tick <= '0';
            check(sample_valid = '1', tag & ": sample_valid must pulse on sample_tick");
            check(to_integer(unsigned(sample_data)) = expected,
                  tag & ": expected " & integer'image(expected) &
                  " got " & integer'image(to_integer(unsigned(sample_data))));
            tick(1);
            check(sample_valid = '0', tag & ": sample_valid must be 1 clock wide");
        end procedure;
    begin
        tick(3);
        rst <= '0';
        tick(2);

        -- 1) VAUX6 address check
        check(drp_addr = "0010110", "DRP address must be 0x16 (VAUX6)");

        -- 2) Clean air reading D0 = 420 (with dummy lower 4 bits "1010" ignored)
        fake_xadc_conversion(420, "1010");
        request_sample(420, "Clean air D0=420");

        -- 3) DANGER threshold reading ~1252 (with lower 4 bits "1111" ignored)
        fake_xadc_conversion(1252, "1111");
        request_sample(1252, "DANGER A=1252");

        -- 4) Full-scale reading DFS = 2500
        fake_xadc_conversion(2500, "0101");
        request_sample(2500, "Full-scale DFS=2500");

        -- 5) Reset clears latched sample
        rst <= '1'; tick(1); rst <= '0'; tick(1);
        request_sample(0, "After reset");

        -- 6) A lost DRDY must not block the reader forever
        eoc <= '1'; tick(1); eoc <= '0';         -- read starts, no answer
        tick(10);
        eoc <= '1'; tick(1); eoc <= '0';
        check(drp_den = '0', "no second read while the first one is pending");
        tick(1100);                              -- longer than the timeout
        fake_xadc_conversion(777, "0000");
        request_sample(777, "Recovery after a lost DRDY");

        if errors = 0 then
            report "tb_xadc_interface: ALL TESTS PASSED" severity note;
        else
            report "tb_xadc_interface: " & integer'image(errors) & " ERROR(S)" severity error;
        end if;
        done <= true;
        wait;
    end process;
end architecture sim;
