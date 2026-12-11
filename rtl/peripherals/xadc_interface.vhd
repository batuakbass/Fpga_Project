--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : xadc_interface.vhd                 Owner: Hatip Adar Temel
-- Purpose : Artix-7 XADC wrapper reading MQ-2 on VAUX6 (JXADC1/J3 = P,
--           JXADC7/K3 = N) in unipolar 0..1 V single-channel mode with
--           extended acquisition settling time (ACQ = 1, UG480).
--           Uses UNISIM.XADC + xadc_drp_ctrl.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
library unisim;
use unisim.vcomponents.all;
use work.gas_detector_pkg.all;

entity xadc_interface is
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;
        sample_tick  : in  std_logic;                              -- 100 Hz
        vauxp6       : in  std_logic;
        vauxn6       : in  std_logic;
        sample_valid : out std_logic;
        sample_data  : out std_logic_vector(C_ADC_WIDTH-1 downto 0)
    );
end entity xadc_interface;

architecture rtl of xadc_interface is
    signal drp_addr : std_logic_vector(6 downto 0);
    signal drp_den  : std_logic;
    signal drp_drdy : std_logic;
    signal drp_do   : std_logic_vector(15 downto 0);
    signal xadc_eoc : std_logic;
    signal vauxp    : std_logic_vector(15 downto 0);
    signal vauxn    : std_logic_vector(15 downto 0);
begin
    vauxp <= (6 => vauxp6, others => '0');
    vauxn <= (6 => vauxn6, others => '0');

    -- Artix-7 built-in XADC primitive (UG480)
    --   INIT_40 = 0x0116 : Channel VAUX6 (0x16), unipolar, ACQ=1 (extended settling)
    --   INIT_41 = 0x30F0 : Single-channel continuous mode, alarms disabled
    --   INIT_42 = 0x0400 : DCLK divider = 4 (100 MHz / 4 = 25 MHz ADCCLK)
    u_xadc : XADC
        generic map (
            INIT_40 => x"0116",
            INIT_41 => x"30F0",
            INIT_42 => x"0400"
        )
        port map (
            DCLK         => clk,
            RESET        => rst,
            DADDR        => drp_addr,
            DEN          => drp_den,
            DWE          => '0',
            DI           => x"0000",
            DO           => drp_do,
            DRDY         => drp_drdy,
            EOC          => xadc_eoc,
            VP           => '0',
            VN           => '0',
            VAUXP        => vauxp,
            VAUXN        => vauxn,
            CONVST       => '0',
            CONVSTCLK    => '0',
            ALM          => open,
            BUSY         => open,
            CHANNEL      => open,
            EOS          => open,
            JTAGBUSY     => open,
            JTAGLOCKED   => open,
            JTAGMODIFIED => open,
            MUXADDR      => open,
            OT           => open
        );

    -- DRP reader + 100 Hz sample synchronizer
    u_drp : entity work.xadc_drp_ctrl
        port map (
            clk          => clk,
            rst          => rst,
            sample_tick  => sample_tick,
            eoc          => xadc_eoc,
            drdy         => drp_drdy,
            drp_do       => drp_do,
            drp_addr     => drp_addr,
            drp_den      => drp_den,
            sample_valid => sample_valid,
            sample_data  => sample_data
        );
end architecture rtl;
