--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : tb_sensor_path.vhd                 Owner: Hatip Adar Temel
-- DUTs    : moving_avg8 -> gas_scaler -> g10_history_reg   (Week 10 registers)
-- Checks  : 8-sample average, G10 fixed-point scaling with D0=420, DFS=2500
--           (K = 3151), clamping, RAPID RISE flag.
-- Expect  : "tb_sensor_path: ALL TESTS PASSED"
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity tb_sensor_path is
end entity tb_sensor_path;

architecture sim of tb_sensor_path is
    constant T_CLK : time := 10 ns;
    signal clk     : std_logic := '0';
    signal done    : boolean := false;
    signal rst     : std_logic := '1';

    signal smp_valid : std_logic := '0';
    signal smp_data  : std_logic_vector(C_ADC_WIDTH-1 downto 0) := (others => '0');
    signal avg_valid : std_logic;
    signal avg_val   : unsigned(C_ADC_WIDTH-1 downto 0);
    signal g10_valid : std_logic;
    signal g10       : unsigned(C_G10_WIDTH-1 downto 0);
    signal tick_1s   : std_logic := '0';
    signal g_prev    : unsigned(C_G10_WIDTH-1 downto 0);
    signal rapid     : std_logic;

begin
    clk <= not clk after T_CLK / 2 when not done else '0';

    u_avg : entity work.moving_avg8
        port map (clk => clk, rst => rst, sample_valid => smp_valid, sample_in => smp_data,
                  avg_valid => avg_valid, avg_out => avg_val);

    u_scale : entity work.gas_scaler
        generic map (D0 => 420, DFS => 2500)
        port map (clk => clk, rst => rst, avg_valid => avg_valid, avg_in => avg_val,
                  g10_valid => g10_valid, g10 => g10);

    u_hist : entity work.g10_history_reg
        port map (clk => clk, rst => rst, tick_1s => tick_1s, g10 => g10,
                  g_prev => g_prev, rapid_rise => rapid);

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

        -- one XADC sample (1-clock strobe), like the 100 Hz sample tick
        procedure sample(v : natural) is
        begin
            smp_data  <= std_logic_vector(to_unsigned(v, C_ADC_WIDTH));
            smp_valid <= '1';
            tick(1);
            smp_valid <= '0';
            tick(3);
        end procedure;

        -- fill all 8 taps with the same value, then wait for the pipeline
        procedure fill(v : natural) is
        begin
            for i in 1 to 8 loop
                sample(v);
            end loop;
            tick(4);
        end procedure;

        procedure expect_g10(a : natural; g : natural) is
        begin
            fill(a);
            check(to_integer(avg_val) = a,
                  "average of 8 x " & integer'image(a) & " = " & integer'image(to_integer(avg_val)));
            check(to_integer(g10) = g,
                  "A=" & integer'image(a) & " expected G10=" & integer'image(g) &
                  " got " & integer'image(to_integer(g10)));
        end procedure;
    begin
        tick(3);
        rst <= '0';
        tick(2);

        report "K = " & integer'image(calc_scale_k(420, 2500)) severity note;
        check(calc_scale_k(420, 2500) = 3151, "K must be 3151 for D0=420, DFS=2500");

        ---------------------------------------------------------- 1) moving average
        for i in 1 to 4 loop
            sample(990);
            sample(1010);
        end loop;
        tick(4);
        check(to_integer(avg_val) = 1000, "noisy 990/1010 samples must average to 1000");

        ---------------------------------------------------------- 2) scaling + clamp
        expect_g10(100,  0);     -- below clean air  -> clamp 0
        expect_g10(420,  0);     -- clean air        -> G = 0.0
        expect_g10(628,  10);    -- G = 1.0  (WARNING threshold)
        expect_g10(1252, 40);    -- G = 4.0  (DANGER threshold)
        expect_g10(1460, 50);    -- G = 5.0
        expect_g10(2500, 100);   -- G = 10.0
        expect_g10(4000, 100);   -- above DFS        -> clamp 100

        ---------------------------------------------------------- 3) RAPID RISE
        expect_g10(628, 10);
        tick_1s <= '1'; tick(1); tick_1s <= '0'; tick(2);
        check(to_integer(g_prev) = 10, "history register must store G10 = 10");
        check(rapid = '0', "no rapid rise while G is constant");

        expect_g10(836, 20);     -- +1.0 within the same second
        check(rapid = '1', "G10 - G_prev = 10 must raise RAPID RISE");

        tick_1s <= '1'; tick(1); tick_1s <= '0'; tick(2);
        check(rapid = '0', "after the next 1 s tick the flag must clear");

        expect_g10(1024, 29);    -- +0.9 only (604*3151 >> 16 = 29)
        check(rapid = '0', "+0.9 must NOT raise RAPID RISE");

        ---------------------------------------------------------- summary
        tick(2);
        if errors = 0 then
            report "tb_sensor_path: ALL TESTS PASSED" severity note;
        else
            report "tb_sensor_path: " & integer'image(errors) & " ERROR(S)" severity error;
        end if;
        done <= true;
        wait;
    end process;
end architecture sim;
