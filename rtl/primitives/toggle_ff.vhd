--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : toggle_ff.vhd                      Owner: Yusuf Asaf Yigit
-- Purpose : T flip-flop with synchronous reset.
--           Q(next) = Q xor T.  Driven by the 250 ms tick it makes the 2 Hz
--           LED flasher; driven by the tone counters it makes the 1 kHz and
--           2.5 kHz 50 % duty buzzer square waves.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity toggle_ff is
    port (
        clk : in  std_logic;
        rst : in  std_logic;   -- synchronous, active-high
        t   : in  std_logic;   -- toggle enable (one-clock tick)
        q   : out std_logic
    );
end entity toggle_ff;

architecture rtl of toggle_ff is
    signal q_i : std_logic := '0';
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                q_i <= '0';
            elsif t = '1' then
                q_i <= not q_i;
            end if;
        end if;
    end process;

    q <= q_i;
end architecture rtl;
