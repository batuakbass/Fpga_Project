--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : sync_2ff.vhd                       Owner: Yusuf Asaf Yigit
-- Purpose : Two-stage D flip-flop synchronizer for asynchronous inputs
--           (BTNU, BTNC, SW0). Reduces metastability before the signal is
--           used by the 100 MHz logic.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity sync_2ff is
    port (
        clk      : in  std_logic;
        async_in : in  std_logic;
        sync_out : out std_logic
    );
end entity sync_2ff;

architecture rtl of sync_2ff is
    signal ff1 : std_logic := '0';
    signal ff2 : std_logic := '0';
    attribute ASYNC_REG : string;
    attribute ASYNC_REG of ff1 : signal is "TRUE";
    attribute ASYNC_REG of ff2 : signal is "TRUE";
begin
    process (clk)
    begin
        if rising_edge(clk) then
            ff1 <= async_in;   -- first D-FF  (may go metastable)
            ff2 <= ff1;        -- second D-FF (settled value)
        end if;
    end process;

    sync_out <= ff2;
end architecture rtl;
