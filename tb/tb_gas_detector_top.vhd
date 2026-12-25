--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : tb_gas_detector_top.vhd            Owner: whole team
-- DUT     : gas_detector_top (full system, including the UNISIM XADC model)
-- Method  : An analog gas voltage is written to "design.txt", which the XADC
--           model reads as the VAUX6 input. Only the board-level outputs are
--           checked: LEDs, buzzer, fan PWM, 7-segment and the text on a
--           virtual HD44780 LCD.
-- Time    : 1 "second" is shortened to 200 us, so the 30 s warm-up takes 6 ms.
--           PWM (5 kHz) and buzzer tones run at their real frequencies.
-- Expect  : "tb_gas_detector_top: ALL TESTS PASSED" after about 30 ms (run all)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_gas_detector_top is
end entity tb_gas_detector_top;

architecture sim of tb_gas_detector_top is
    constant T_CLK : time := 10 ns;

    -- Gas profile: from time T (us) the sensor gives G10 (0..100, 115 = overload)
    type gas_step_t is record
        t_us : natural;
        g10  : natural;
    end record;
    type gas_profile_t is array (natural range <>) of gas_step_t;
    constant PROFILE : gas_profile_t := (
        (0, 3),      (2000, 30),  (3500, 3),   (7000, 9),   (8000, 25),
        (9600, 9),   (11100, 7),  (11900, 25), (13400, 50), (15100, 80),
        (15800, 37), (19600, 33), (20300, 115), (21500, 3));

    -- Writes the XADC analog file. xsim evaluates this constant during
    -- elaboration, so re-elaborate if design.txt is ever deleted.
    impure function write_profile return boolean is
        file f     : text;
        variable l : line;
        variable v : real;
    begin
        file_open(f, "design.txt", write_mode);
        write(l, string'("TIME VAUXP[6] VAUXN[6]"));
        writeline(f, l);
        for i in PROFILE'range loop
            -- inverse of gas_scaler: code = D0 + G10 * (DFS - D0) / 100
            v := (420.0 + (real(PROFILE(i).g10) + 0.5) * 20.8) / 4096.0;
            write(l, PROFILE(i).t_us * 1000);
            write(l, string'(" "));
            write(l, v, right, 0, 5);
            write(l, string'(" 0.0"));
            writeline(f, l);
        end loop;
        file_close(f);                           -- flush to disk
        return true;
    end function;
    constant PROFILE_READY : boolean := write_profile;

    signal clk              : std_logic := '0';
    signal done             : boolean := false;
    signal btnu, btnc, sw0  : std_logic := '0';
    signal led_g, led_y     : std_logic;
    signal led_r, buzzer    : std_logic;
    signal fan, in1, in2    : std_logic;
    signal lcd_rs, lcd_e    : std_logic;
    signal lcd_d, an        : std_logic_vector(3 downto 0);
    signal seg              : std_logic_vector(6 downto 0);
    signal dp               : std_logic;
    signal led_board        : std_logic_vector(2 downto 0);
    signal mirror_ok        : boolean := true;

    signal line1, line2     : string(1 to 16) := (others => ' ');
    signal rapid_seen       : boolean := false;
    signal rs_setup_ok      : boolean := true;
begin
    clk <= not clk after T_CLK / 2 when not done else '0';

    dut : entity work.gas_detector_top
        generic map (MAX_100HZ => 199, MAX_200MS => 3_999, MAX_250MS => 4_999,
                     MAX_1S => 19_999, DEBOUNCE => 99, FAN_KICK => 10_000,
                     CAL_D0 => 420, CAL_DFS => 2500, LCD_FAST => true)
        port map (clk => clk, btnu => btnu, btnc => btnc, sw0 => sw0,
                  vauxp6 => '0', vauxn6 => '0',
                  led_green => led_g, led_yellow => led_y, led_red => led_r,
                  led_board => led_board,
                  buzzer => buzzer, motor_en => fan, motor_in1 => in1, motor_in2 => in2,
                  lcd_rs => lcd_rs, lcd_e => lcd_e, lcd_d => lcd_d,
                  seg => seg, dp => dp, an => an);

    -- The Basys3 LEDs must always show the same signals as the training board
    mirror : process (clk)
    begin
        if falling_edge(clk) and led_board /= led_r & led_y & led_g then
            mirror_ok <= false;
        end if;
    end process;

    -- Virtual HD44780 (4-bit mode): latches a nibble on every falling edge of E
    lcd_model : process (lcd_e)
        variable init_cnt : natural := 0;
        variable high     : boolean := true;
        variable byte_v   : std_logic_vector(7 downto 0) := (others => '0');
        variable row, col : natural := 1;
        variable buf      : string(1 to 16) := (others => ' ');
    begin
        if rising_edge(lcd_e) and lcd_rs'last_event < 2 * T_CLK then
            rs_setup_ok <= false;                -- RS changed together with E
        end if;
        if falling_edge(lcd_e) then
            if init_cnt < 4 then                 -- 0x3, 0x3, 0x3, 0x2
                init_cnt := init_cnt + 1;
            elsif high then
                byte_v(7 downto 4) := lcd_d;
                high := false;
            else
                byte_v(3 downto 0) := lcd_d;
                high := true;
                if lcd_rs = '0' then
                    if byte_v = x"80" then
                        row := 1; col := 1;
                    elsif byte_v = x"C0" then
                        row := 2; col := 1;
                    end if;
                elsif col <= 16 then
                    buf(col) := character'val(to_integer(unsigned(byte_v)));
                    if col = 16 and row = 1 then
                        line1 <= buf;
                        if buf(1 to 10) = "RAPID RISE" then
                            rapid_seen <= true;
                        end if;
                    elsif col = 16 then
                        line2 <= buf;
                    end if;
                    col := col + 1;
                end if;
            end if;
        end if;
    end process;

    stim : process
        variable errors          : natural := 0;
        variable g, y, r, b, m   : natural;      -- percent of time '1'
        variable edges           : natural;      -- buzzer edges
        file     stim_file       : text;
        variable status          : file_open_status;

        procedure check(cond : boolean; msg : string) is
        begin
            if not cond then
                report "FAIL: " & msg severity error;
                errors := errors + 1;
            end if;
        end procedure;

        procedure go_to(t_us : natural) is       -- wait until absolute time
        begin
            wait for t_us * 1 us - now;
        end procedure;

        procedure check_lcd(l1, l2 : string; msg : string) is
        begin
            check(line1 = l1 and line2 = l2, msg & " LCD: [" & line1 & "] [" & line2 & "]");
        end procedure;

        procedure measure(n_clks : natural) is
            variable prev : std_logic;
        begin
            g := 0; y := 0; r := 0; b := 0; m := 0; edges := 0;
            prev := buzzer;
            for i in 1 to n_clks loop
                wait until falling_edge(clk);
                if led_g = '1' then g := g + 1; end if;
                if led_y = '1' then y := y + 1; end if;
                if led_r = '1' then r := r + 1; end if;
                if buzzer = '1' then b := b + 1; end if;
                if fan = '1' then m := m + 1; end if;
                if buzzer /= prev then edges := edges + 1; end if;
                prev := buzzer;
            end loop;
            g := g * 100 / n_clks; y := y * 100 / n_clks; r := r * 100 / n_clks;
            b := b * 100 / n_clks; m := m * 100 / n_clks;
        end procedure;

        function half(p : natural) return boolean is   -- flashing: about 50 %
        begin
            return p >= 48 and p <= 52;
        end function;
    begin
        file_open(status, stim_file, "design.txt", read_mode);
        check(PROFILE_READY and status = open_ok,
              "design.txt not found, so the XADC reads 0 V: re-elaborate the testbench");
        if status = open_ok then
            file_close(stim_file);
        end if;

        ------------------------------------------------ WARM-UP (gas is ignored)
        go_to(3000);
        check(line1 = "MQ-2 WARM-UP    " and line2(1 to 5) = "WAIT ", "WARM-UP LCD text");
        measure(40_000);
        check(g = 0 and y = 0 and r = 0 and b = 0 and m = 0, "WARM-UP: all outputs OFF");
        go_to(5850);
        check(line2(1 to 5) = "WAIT ", "warm-up must last 30 s");

        ------------------------------------------------ SAFE
        go_to(6300);
        check_lcd("GAS LEVEL:  0.3 ", "SAFE            ", "SAFE");
        measure(40_000);
        check(g = 100 and y = 0 and r = 0 and b = 0 and m = 0, "SAFE: only green LED ON");
        go_to(7400);
        check_lcd("GAS LEVEL:  0.9 ", "SAFE            ", "0.9 from below stays SAFE");

        ------------------------------------------------ WARNING, SW0 = 0
        go_to(8500);
        check_lcd("GAS LEVEL:  2.5 ", "Gas Increasing  ", "WARNING");
        measure(100_000);
        check(g = 0 and half(y) and r = 0, "WARNING: only yellow flashes");
        check(half(b) and edges = 2, "WARNING: steady 1 kHz tone");
        check(m = 0, "WARNING: fan OFF while SW0 = 0");
        go_to(11000);
        check_lcd("GAS LEVEL:  0.9 ", "Gas Increasing  ", "0.9 from above stays WARNING");
        go_to(11400);
        check_lcd("GAS LEVEL:  0.7 ", "SAFE            ", "0.7 returns to SAFE");

        ------------------------------------------------ Extension 1: 3-2-1 countdown
        go_to(11500);
        sw0 <= '1';
        go_to(12030);
        check(seg = "0110000" and an = "1110" and fan = '0', "countdown shows 3, fan OFF");
        go_to(12230);
        check(seg = "0100100" and an = "1110" and fan = '0', "countdown shows 2, fan OFF");
        go_to(12430);
        check(seg = "1111001" and an = "1110" and fan = '0', "countdown shows 1, fan OFF");
        go_to(12700);
        check(an = "1111", "display is blank after the countdown");
        measure(20_000);
        check(m = 80, "fan runs at 80 % after the countdown");
        go_to(12950);
        sw0 <= '0';
        go_to(13000);
        measure(20_000);
        check(m = 0, "SW0 = 0 stops the fan");

        ------------------------------------------------ DANGER
        go_to(13900);
        check(rapid_seen, "RAPID RISE message after a sudden increase");
        check_lcd("GAS LEVEL:  5.0 ", "DANGER          ", "DANGER");
        measure(40_000);
        check(half(g) and half(y) and half(r), "DANGER: all three LEDs flash");
        check(b >= 20 and b <= 30, "DANGER: periodic beep");
        check(m = 85 and in1 = '1' and in2 = '0', "G = 5.0 -> fan 85 % forward");

        ------------------------------------------------ Extension 2: mute
        go_to(14500);
        btnc <= '1', '0' after 5 us;
        go_to(14600);
        measure(40_000);
        check(b = 0 and m = 85, "mute silences the buzzer, fan keeps running");
        check_lcd("GAS LEVEL:  5.0 ", "DANGER MUTED    ", "MUTED");
        go_to(15500);
        measure(20_000);
        check(m = 94, "G = 8.0 -> fan 94 %");

        ------------------------------------------------ DANGER hysteresis / overload
        go_to(16000);                            -- input is 3.7, output falls slowly
        measure(20_000);
        check(m >= 91 and m <= 93, "slow fall: fan slows down gradually");
        go_to(19400);
        check_lcd("GAS LEVEL:  3.7 ", "DANGER MUTED    ", "3.7 from above stays DANGER");
        go_to(20000);
        check_lcd("GAS LEVEL:  3.3 ", "Gas Increasing  ", "3.3 returns to WARNING");
        go_to(20500);                            -- input is 10.0 since 20300
        measure(20_000);
        check(m >= 85 and m <= 94, "slow rise: fan speeds up gradually");
        go_to(21000);
        check_lcd("GAS LEVEL: 10.0 ", "DANGER          ", "overload is clamped at 10.0");
        measure(40_000);
        check(m = 100, "G = 10.0 -> fan 100 %");
        check(b >= 20 and b <= 30, "buzzer sounds again on a new alarm");

        ------------------------------------------------ Slow fall after a gas puff
        go_to(24000);                            -- gas is gone since 21500
        check(line2 = "DANGER          ", "alarm is held after the gas puff");
        go_to(28000);
        check(line2 = "Gas Increasing  ", "level passes through WARNING while falling");
        go_to(29500);
        check_lcd("GAS LEVEL:  0.3 ", "SAFE            ", "level ends in SAFE");

        ------------------------------------------------ BTNU reset
        go_to(29700);
        btnu <= '1', '0' after 5 us;
        go_to(29800);
        measure(20_000);
        check(g = 0 and y = 0 and r = 0 and b = 0 and m = 0, "BTNU -> WARM-UP, outputs OFF");
        check(mirror_ok, "LD2..LD0 must mirror the training board LEDs");
        check(rs_setup_ok, "LCD RS must be stable before E rises");

        if errors = 0 then
            report "tb_gas_detector_top: ALL TESTS PASSED" severity note;
        else
            report "tb_gas_detector_top: " & integer'image(errors) & " ERROR(S)" severity error;
        end if;
        done <= true;
        wait;
    end process;
end architecture sim;
