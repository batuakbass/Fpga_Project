--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : lcd16x2_ctrl.vhd                   Owner: Muhammet Fatih Satik
-- Status  : WEEK 11 SKELETON - port list is frozen, architecture is a stub.
-- Purpose : HD44780 16x2 LCD controller, 4-bit mode, write-only (R/W = GND).
--           Line 1 MUX (3-to-1): "GAS LEVEL: xx.x" / "MQ-2 WARM-UP" /
--                                "RAPID RISE xx.x"
--           Line 2 MUX (8-to-1, select = state & muted):
--                                "SAFE" / "Gas Increasing" / "DANGER" /
--                                "DANGER MUTED" / "WAIT xx s"
--           Content is re-written every 200 ms (tick_200ms).
--
-- TODO (Week 11): power-on init sequence (>15 ms, 0x3 x3, 0x2, 0x28, 0x0C,
--                 0x06, 0x01), LCD delay counter, nibble write FSM,
--                 binary-to-BCD (bin2bcd) for xx.x and xx, message ROM/MUX.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity lcd16x2_ctrl is
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        refresh    : in  std_logic;                          -- 200 ms tick
        state      : in  std_logic_vector(1 downto 0);
        muted      : in  std_logic;
        rapid_rise : in  std_logic;
        g10        : in  unsigned(C_G10_WIDTH-1 downto 0);
        wait_sec   : in  unsigned(5 downto 0);               -- warm-up seconds left
        lcd_rs     : out std_logic;
        lcd_e      : out std_logic;
        lcd_d      : out std_logic_vector(3 downto 0)        -- D4..D7
    );
end entity lcd16x2_ctrl;

architecture stub of lcd16x2_ctrl is
begin
    lcd_rs <= '0';
    lcd_e  <= '0';
    lcd_d  <= (others => '0');
end architecture stub;
