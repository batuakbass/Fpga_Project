--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : tb_counters.vhd                    Owner: Muhammet Fatih Satik
-- DUTs    : tick_counter / timebase_gen, warmup_counter, countdown_fsm
--           (Week 10 counters). Timing generics are shrunk:
--             100 Hz -> every 10 clk, 200 ms -> 20, 250 ms -> 25, 1 s -> 100
-- Expect  : "tb_counters: ALL TESTS PASSED"
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_counters is
end entity tb_counters;

architecture sim of tb_counters is
    constant T_CLK : time := 10 ns;
    signal clk     : std_logic := '0';
    signal done    : boolean := false;
    signal rst     : std_logic := '1';

    signal t100, t200, t250, t1s : std_logic;

    -- warm-up counter driven by a fast "second" (10 clocks)
    signal sec_tick  : std_logic;
    signal w_rst     : std_logic := '1';
    signal w_left    : unsigned(5 downto 0);
    signal w_done    : std_logic;

    -- countdown
    signal cd_sw0, cd_warn : std_logic := '0';
    signal cd_digit        : unsigned(1 downto 0);
    signal cd_show, cd_run : std_logic;

    -- tick period measurement
    signal last100, period100 : time := 0 ns;
    signal last1s,  period1s  : time := 0 ns;

begin
    clk <= not clk after T_CLK / 2 when not done else '0';

    u_tb : entity work.timebase_gen
        generic map (MAX_100HZ => 9, MAX_200MS => 19, MAX_250MS => 24, MAX_1S => 99)
        port map (clk => clk, rst => rst, tick_100hz => t100, tick_200ms => t200,
                  tick_250ms => t250, tick_1s => t1s);

    u_sec : entity work.tick_counter
        generic map (MAX => 9)
        port map (clk => clk, rst => w_rst, en => '1', count => open, tick => sec_tick);

    u_warm : entity work.warmup_counter
        generic map (START_VALUE => 5)
        port map (clk => clk, rst => w_rst, tick => sec_tick, remaining => w_left, done => w_done);

    u_cd : entity work.countdown_fsm
        generic map (SEC_MAX => 9)
        port map (clk => clk, rst => rst, sw0 => cd_sw0, in_warning => cd_warn,
                  digit => cd_digit, show_digit => cd_show, fan_run => cd_run);

    measure : process (clk)
    begin
        if rising_edge(clk) then
            if t100 = '1' then
                period100 <= now - last100;
                last100   <= now;
            end if;
            if t1s = '1' then
                period1s <= now - last1s;
                last1s   <= now;
            end if;
        end if;
    end process;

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
    begin
        tick(3);
        rst <= '0';

        ---------------------------------------------------------- 1) timebase
        tick(350);
        check(period100 = 10 * T_CLK, "100 Hz tick period must be MAX+1 = 10 clocks");
        check(period1s  = 100 * T_CLK, "1 s tick period must be MAX+1 = 100 clocks");

        ---------------------------------------------------------- 2) warm-up 5 -> 0
        check(w_left = 5 and w_done = '0', "warm-up must hold START_VALUE during reset");
        w_rst <= '0';
        tick(25);                                   -- 2 seconds elapsed
        check(w_left = 3, "warm-up must be 3 after 2 ticks");
        tick(40);                                   -- total 6.5 seconds
        check(w_left = 0 and w_done = '1', "warm-up must reach 0 and assert done");
        tick(30);
        check(w_left = 0, "warm-up must stop at 0 (no wrap-around)");
        w_rst <= '1'; tick(1); w_rst <= '0';
        check(w_left = 5 and w_done = '0', "BTNU must reload the warm-up counter");

        ---------------------------------------------------------- 3) countdown (Ext. 1)
        cd_warn <= '1';                             -- WARNING but SW0 = 0
        tick(15);
        check(cd_show = '0' and cd_run = '0', "countdown must stay IDLE when SW0 = 0");

        cd_sw0 <= '1';                              -- start: IDLE -> 3 -> 2 -> 1 -> RUN
        tick(5);
        check(cd_show = '1' and cd_digit = 3, "countdown must show 3");
        tick(10);
        check(cd_digit = 2, "countdown must show 2 after 1 s");
        tick(10);
        check(cd_digit = 1, "countdown must show 1 after 2 s");
        tick(10);
        check(cd_run = '1' and cd_show = '0', "fan must start (RUN) after 3 s");
        tick(30);
        check(cd_run = '1', "RUN must hold while still in WARNING");

        cd_warn <= '0'; tick(1);
        check(cd_run = '0' and cd_show = '0', "leaving WARNING must return to IDLE");

        cd_warn <= '1'; tick(15);
        check(cd_digit = 2, "re-entering WARNING must restart from 3 (now at 2)");
        cd_sw0 <= '0'; tick(1);
        check(cd_show = '0' and cd_run = '0', "SW0 = 0 must abort the countdown");

        ---------------------------------------------------------- summary
        tick(2);
        if errors = 0 then
            report "tb_counters: ALL TESTS PASSED" severity note;
        else
            report "tb_counters: " & integer'image(errors) & " ERROR(S)" severity error;
        end if;
        done <= true;
        wait;
    end process;
end architecture sim;
