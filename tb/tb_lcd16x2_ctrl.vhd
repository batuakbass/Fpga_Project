--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : tb_lcd16x2_ctrl.vhd                Owner: Muhammet Fatih Satik
-- DUT     : lcd16x2_ctrl + bin2bcd (HD44780 4-bit controller & MUX logic)
-- Checks  :
--   * 4-bit initialization sequence (0x3 x3, 0x2, 0x28, 0x0C, 0x06, 0x01)
--   * Reconstructs Line 1 & Line 2 ASCII strings via a virtual HD44780 model:
--       WARM-UP      -> "MQ-2 WARM-UP    " / "WAIT 25 s       "
--       SAFE         -> "GAS LEVEL:  0.5 " / "SAFE            "
--       WARNING      -> "GAS LEVEL:  2.3 " / "Gas Increasing  "
--       RAPID RISE   -> "RAPID RISE  3.8 " / "Gas Increasing  "
--       DANGER       -> "GAS LEVEL: 10.0 " / "DANGER          "
--       DANGER MUTED -> "GAS LEVEL:  6.4 " / "DANGER MUTED    "
-- Expect  : "tb_lcd16x2_ctrl: ALL TESTS PASSED"
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity tb_lcd16x2_ctrl is
end entity tb_lcd16x2_ctrl;

architecture sim of tb_lcd16x2_ctrl is
    constant T_CLK : time := 10 ns;
    signal clk     : std_logic := '0';
    signal done    : boolean := false;
    signal rst     : std_logic := '1';

    signal refresh    : std_logic := '0';
    signal state      : std_logic_vector(1 downto 0) := ST_WARMUP;
    signal muted      : std_logic := '0';
    signal rapid_rise : std_logic := '0';
    signal g10        : unsigned(C_G10_WIDTH-1 downto 0) := (others => '0');
    signal wait_sec   : unsigned(5 downto 0) := to_unsigned(25, 6);

    signal lcd_rs     : std_logic;
    signal lcd_e      : std_logic;
    signal lcd_d      : std_logic_vector(3 downto 0);

    -- Virtual HD44780 captured screen & init trace
    signal line1      : string(1 to 16) := (others => ' ');
    signal line2      : string(1 to 16) := (others => ' ');
    signal frame_cnt  : natural := 0;
    signal init_ok    : boolean := false;
begin
    clk <= not clk after T_CLK / 2 when not done else '0';

    dut : entity work.lcd16x2_ctrl
        generic map (SIM_FAST => true)
        port map (
            clk => clk, rst => rst, refresh => refresh,
            state => state, muted => muted, rapid_rise => rapid_rise,
            g10 => g10, wait_sec => wait_sec,
            lcd_rs => lcd_rs, lcd_e => lcd_e, lcd_d => lcd_d
        );

    -- Virtual HD44780 4-bit receiver: latches data on falling_edge(lcd_e)
    lcd_model : process (lcd_e)
        variable mode4     : boolean := false;
        variable init_step : natural := 0;
        variable hi_phase  : boolean := true;
        variable hi_nib    : std_logic_vector(3 downto 0) := (others => '0');
        variable byte_val  : std_logic_vector(7 downto 0);
        variable cur_line  : natural := 1;
        variable cur_col   : natural := 1;
        variable l1        : string(1 to 16) := (others => ' ');
        variable l2        : string(1 to 16) := (others => ' ');
        variable ok_init   : boolean := true;
    begin
        if falling_edge(lcd_e) then
            if not mode4 then
                -- Expect 0x3, 0x3, 0x3, 0x2 in 8-bit startup phase
                if lcd_rs /= '0' then
                    ok_init := false;
                end if;
                if init_step < 3 then
                    if lcd_d /= x"3" then ok_init := false; end if;
                    init_step := init_step + 1;
                else
                    if lcd_d /= x"2" then ok_init := false; end if;
                    mode4    := true;
                    hi_phase := true;
                    init_step := 4;
                end if;
            else
                if hi_phase then
                    hi_nib   := lcd_d;
                    hi_phase := false;
                else
                    byte_val := hi_nib & lcd_d;
                    hi_phase := true;
                    if lcd_rs = '0' then
                        if init_step = 4 then
                            if byte_val /= x"28" then ok_init := false; end if;
                            init_step := 5;
                        elsif init_step = 5 then
                            if byte_val /= x"0C" then ok_init := false; end if;
                            init_step := 6;
                        elsif init_step = 6 then
                            if byte_val /= x"06" then ok_init := false; end if;
                            init_step := 7;
                        elsif init_step = 7 then
                            if byte_val /= x"01" then ok_init := false; end if;
                            init_step := 8;
                            init_ok   <= ok_init;
                        elsif byte_val = x"80" then
                            cur_line := 1; cur_col := 1;
                        elsif byte_val = x"C0" then
                            cur_line := 2; cur_col := 1;
                        end if;
                    else
                        if cur_line = 1 and cur_col <= 16 then
                            l1(cur_col) := character'val(to_integer(unsigned(byte_val)));
                            cur_col := cur_col + 1;
                            line1 <= l1;
                        elsif cur_line = 2 and cur_col <= 16 then
                            l2(cur_col) := character'val(to_integer(unsigned(byte_val)));
                            if cur_col = 16 then
                                line2     <= l2;
                                frame_cnt <= frame_cnt + 1;
                            else
                                line2 <= l2;
                            end if;
                            cur_col := cur_col + 1;
                        end if;
                    end if;
                end if;
            end if;
        end if;
    end process;

    stim : process
        variable errors    : natural := 0;
        variable exp_frame : natural := 0;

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

        procedure wait_frame(e1 : string(1 to 16); e2 : string(1 to 16); tag : string) is
        begin
            exp_frame := exp_frame + 1;
            wait until frame_cnt = exp_frame for 100 us;
            tick(2);
            check(frame_cnt = exp_frame, tag & ": timeout waiting for LCD frame");
            check(line1 = e1, tag & " Line1 expected '" & e1 & "' got '" & line1 & "'");
            check(line2 = e2, tag & " Line2 expected '" & e2 & "' got '" & line2 & "'");
        end procedure;

        procedure trigger_refresh is
        begin
            tick(3);                      -- let bin2bcd register new inputs
            refresh <= '1'; tick(1); refresh <= '0';
        end procedure;
    begin
        -- 1) Reset -> init -> automatic first frame (WARM-UP, 25 s)
        tick(4);
        rst <= '0';
        wait_frame("MQ-2 WARM-UP    ", "WAIT 25 s       ", "WARM-UP");
        check(init_ok, "HD44780 4-bit initialization sequence failed");

        -- 2) SAFE, G = 0.5
        state <= ST_SAFE; muted <= '0'; rapid_rise <= '0'; g10 <= to_unsigned(5, 7);
        trigger_refresh;
        wait_frame("GAS LEVEL:  0.5 ", "SAFE            ", "SAFE");

        -- 3) WARNING, G = 2.3
        state <= ST_WARNING; g10 <= to_unsigned(23, 7);
        trigger_refresh;
        wait_frame("GAS LEVEL:  2.3 ", "Gas Increasing  ", "WARNING");

        -- 4) WARNING + RAPID RISE, G = 3.8
        rapid_rise <= '1'; g10 <= to_unsigned(38, 7);
        trigger_refresh;
        wait_frame("RAPID RISE  3.8 ", "Gas Increasing  ", "RAPID RISE");

        -- 5) DANGER, G = 10.0 (checks leading '1' digit)
        state <= ST_DANGER; rapid_rise <= '0'; g10 <= to_unsigned(100, 7);
        trigger_refresh;
        wait_frame("GAS LEVEL: 10.0 ", "DANGER          ", "DANGER 10.0");

        -- 6) DANGER MUTED, G = 6.4
        muted <= '1'; g10 <= to_unsigned(64, 7);
        trigger_refresh;
        wait_frame("GAS LEVEL:  6.4 ", "DANGER MUTED    ", "DANGER MUTED");

        if errors = 0 then
            report "tb_lcd16x2_ctrl: ALL TESTS PASSED" severity note;
        else
            report "tb_lcd16x2_ctrl: " & integer'image(errors) & " ERROR(S)" severity error;
        end if;
        done <= true;
        wait;
    end process;
end architecture sim;
