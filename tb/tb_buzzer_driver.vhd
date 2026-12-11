--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : tb_buzzer_driver.vhd               Owner: Yusuf Asaf Yigit
-- DUT     : buzzer_driver (passive tone MUX + active buzzer fallback)
-- Checks  : Silent in SAFE, steady 1 kHz in WARNING, 2.5 kHz gated by flash
--           in DANGER, muted silences DANGER, active buzzer ON/OFF mode.
-- Expect  : "tb_buzzer_driver: ALL TESTS PASSED"
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_buzzer_driver is
end entity tb_buzzer_driver;

architecture sim of tb_buzzer_driver is
    constant T_CLK : time := 10 ns;
    signal clk     : std_logic := '0';
    signal done    : boolean := false;
    signal rst     : std_logic := '1';

    signal buz_on, buz_hi, flash, muted : std_logic := '0';
    signal buz_passive : std_logic;
    signal buz_active  : std_logic;
begin
    clk <= not clk after T_CLK / 2 when not done else '0';

    -- Passive buzzer: 1 kHz -> toggle every 10 clk (period 20), 2.5 kHz -> toggle every 4 clk (period 8)
    u_passive : entity work.buzzer_driver
        generic map (TONE_1K_MAX => 9, TONE_2K5_MAX => 3, ACTIVE_BUZZER => false)
        port map (clk => clk, rst => rst, buzzer_on => buz_on, buzzer_hi => buz_hi,
                  flash => flash, muted => muted, buzzer => buz_passive);

    -- Active buzzer fallback (Week 12 backup plan)
    u_active : entity work.buzzer_driver
        generic map (TONE_1K_MAX => 9, TONE_2K5_MAX => 3, ACTIVE_BUZZER => true)
        port map (clk => clk, rst => rst, buzzer_on => buz_on, buzzer_hi => buz_hi,
                  flash => flash, muted => muted, buzzer => buz_active);

    stim : process
        variable errors  : natural := 0;
        variable toggles : natural;
        variable prev    : std_logic;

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

        procedure count_toggles(n_clks : natural; variable cnt : out natural) is
            variable c : natural := 0;
        begin
            prev := buz_passive;
            for i in 1 to n_clks loop
                wait until rising_edge(clk);
                wait for 1 ns;
                if buz_passive /= prev then
                    c    := c + 1;
                    prev := buz_passive;
                end if;
            end loop;
            cnt := c;
        end procedure;
    begin
        tick(3);
        rst <= '0';
        tick(2);

        -- 1) SAFE: silent
        buz_on <= '0'; buz_hi <= '0'; flash <= '1'; muted <= '0';
        count_toggles(40, toggles);
        check(toggles = 0 and buz_passive = '0' and buz_active = '0', "SAFE must be silent");

        -- 2) WARNING: steady 1 kHz (ignores flash = '0')
        buz_on <= '1'; buz_hi <= '0'; flash <= '0'; muted <= '0';
        tick(2);
        check(buz_active = '1', "active buzzer must be steady ON in WARNING");
        count_toggles(100, toggles);             -- toggle every 10 clk -> ~10 toggles
        check(toggles >= 9 and toggles <= 11,
              "WARNING 1 kHz expected ~10 toggles in 100 clks, got " & integer'image(toggles));

        -- 3) DANGER with flash = '1': 2.5 kHz tone (2.5x faster)
        buz_on <= '1'; buz_hi <= '1'; flash <= '1'; muted <= '0';
        tick(2);
        check(buz_active = '1', "active buzzer must be ON during DANGER flash=1");
        count_toggles(100, toggles);             -- toggle every 4 clk -> ~25 toggles
        check(toggles >= 24 and toggles <= 26,
              "DANGER 2.5 kHz expected ~25 toggles in 100 clks, got " & integer'image(toggles));

        -- 4) DANGER with flash = '0': silent gap of periodic beep
        flash <= '0';
        tick(2);
        count_toggles(40, toggles);
        check(toggles = 0 and buz_passive = '0' and buz_active = '0',
              "DANGER must be silent when flash=0");

        -- 5) DANGER with flash = '1' and muted = '1': Extension 2 silence
        flash <= '1'; muted <= '1';
        tick(2);
        count_toggles(40, toggles);
        check(toggles = 0 and buz_passive = '0' and buz_active = '0',
              "muted=1 must silence both passive and active buzzers");

        if errors = 0 then
            report "tb_buzzer_driver: ALL TESTS PASSED" severity note;
        else
            report "tb_buzzer_driver: " & integer'image(errors) & " ERROR(S)" severity error;
        end if;
        done <= true;
        wait;
    end process;
end architecture sim;
