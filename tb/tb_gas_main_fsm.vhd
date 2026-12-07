--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : tb_gas_main_fsm.vhd                Owner: Batuhan Akbas
-- DUT     : gas_main_fsm (4-state Moore FSM with hysteresis)
-- Checks  : every transition of the state table, both hysteresis bands
--           (8..9 and 35..39), direct SAFE<->DANGER jumps, BTNU reset,
--           state hold without update tick, Moore output decoding.
-- Expect  : "tb_gas_main_fsm: ALL TESTS PASSED"
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity tb_gas_main_fsm is
end entity tb_gas_main_fsm;

architecture sim of tb_gas_main_fsm is
    constant T_CLK : time := 10 ns;
    signal clk     : std_logic := '0';
    signal done    : boolean := false;

    signal rst, upd, wdone : std_logic := '0';
    signal g10             : unsigned(C_G10_WIDTH-1 downto 0) := (others => '0');
    signal state           : std_logic_vector(1 downto 0);
    signal green, yellow, red, buz_on, buz_hi : std_logic;
begin
    clk <= not clk after T_CLK / 2 when not done else '0';

    dut : entity work.gas_main_fsm
        port map (clk => clk, rst => rst, update_tick => upd, warmup_done => wdone,
                  g10 => g10, state => state, green_on => green, yellow_flash => yellow,
                  red_flash => red, buzzer_on => buz_on, buzzer_hi => buz_hi);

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

        function name(s : std_logic_vector(1 downto 0)) return string is
        begin
            case s is
                when "00"   => return "WARM-UP";
                when "01"   => return "SAFE";
                when "10"   => return "WARNING";
                when "11"   => return "DANGER";
                when others => return "INVALID";
            end case;
        end function;

        -- apply one new gas reading (one update tick) and check the state
        procedure apply(g : natural; expected : std_logic_vector(1 downto 0)) is
        begin
            g10 <= to_unsigned(g, C_G10_WIDTH);
            upd <= '1';
            tick(1);
            upd <= '0';
            tick(1);
            check(state = expected,
                  "G10=" & integer'image(g) & " expected " & name(expected) &
                  " got " & name(state));
        end procedure;
    begin
        rst <= '1'; tick(2); rst <= '0';
        check(state = ST_WARMUP, "reset state must be WARM-UP");

        ---------------------------------------------------- WARM-UP
        apply(50, ST_WARMUP);              -- gas ignored during warm-up
        check(green = '0' and yellow = '0' and red = '0' and buz_on = '0',
              "all outputs OFF in WARM-UP");
        wdone <= '1';
        apply(0, ST_SAFE);                 -- warm-up done -> SAFE
        check(green = '1' and yellow = '0' and red = '0' and buz_on = '0',
              "SAFE outputs: green only");

        ---------------------------------------------------- SAFE <-> WARNING (band 8..9)
        apply(9,  ST_SAFE);                -- 0.9 < 1.0  stay
        apply(10, ST_WARNING);             -- 1.0 enter WARNING
        check(green = '0' and yellow = '1' and red = '0' and buz_on = '1' and buz_hi = '0',
              "WARNING outputs: yellow flash + 1 kHz");
        apply(9,  ST_WARNING);             -- hysteresis band
        apply(8,  ST_WARNING);             -- 0.8 still WARNING
        apply(7,  ST_SAFE);                -- < 0.8 back to SAFE

        ---------------------------------------------------- WARNING <-> DANGER (band 35..39)
        apply(39, ST_WARNING);             -- from SAFE, 3.9 -> WARNING
        apply(40, ST_DANGER);              -- 4.0 -> DANGER
        check(green = '0' and yellow = '1' and red = '1' and buz_on = '1' and buz_hi = '1',
              "DANGER outputs: all flash + 2.5 kHz");
        apply(39, ST_DANGER);              -- hysteresis band
        apply(35, ST_DANGER);              -- 3.5 still DANGER
        apply(34, ST_WARNING);             -- < 3.5 -> WARNING
        apply(37, ST_WARNING);             -- 3.7 from WARNING: stay

        ---------------------------------------------------- direct jumps
        apply(100, ST_DANGER);
        apply(5,   ST_SAFE);               -- DANGER -> SAFE directly (< 0.8)
        apply(45,  ST_DANGER);             -- SAFE -> DANGER directly (>= 4.0)
        apply(8,   ST_WARNING);            -- DANGER, 0.8 -> WARNING

        ---------------------------------------------------- no update tick -> hold
        g10 <= to_unsigned(80, C_G10_WIDTH);
        tick(10);
        check(state = ST_WARNING, "state must only change on update_tick");

        ---------------------------------------------------- BTNU reset
        apply(80, ST_DANGER);
        rst <= '1'; tick(1); rst <= '0';
        check(state = ST_WARMUP, "BTNU must return the FSM to WARM-UP from any state");

        ---------------------------------------------------- summary
        tick(2);
        if errors = 0 then
            report "tb_gas_main_fsm: ALL TESTS PASSED" severity note;
        else
            report "tb_gas_main_fsm: " & integer'image(errors) & " ERROR(S)" severity error;
        end if;
        done <= true;
        wait;
    end process;
end architecture sim;
