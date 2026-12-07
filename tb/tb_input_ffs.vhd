--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : tb_input_ffs.vhd                   Owner: Yusuf Asaf Yigit
-- DUTs    : sync_2ff, debouncer, toggle_ff, mute_ff   (Week 10 flip-flops)
-- Run     : Vivado -> Simulation Sources -> set as top -> Run Behavioral
--           Simulation -> "run all". Expect "tb_input_ffs: ALL TESTS PASSED".
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_input_ffs is
end entity tb_input_ffs;

architecture sim of tb_input_ffs is
    constant T_CLK : time := 10 ns;
    signal clk     : std_logic := '0';
    signal done    : boolean := false;

    -- sync + debouncer
    signal btn_raw, btn_sync, btn_clean, btn_rise : std_logic := '0';
    signal rise_count : natural := 0;
    -- toggle ff
    signal t_rst, t_in, t_q : std_logic := '0';
    -- mute ff
    signal m_rst, m_danger, m_btn, m_muted : std_logic := '0';

begin
    clk <= not clk after T_CLK / 2 when not done else '0';

    u_sync : entity work.sync_2ff
        port map (clk => clk, async_in => btn_raw, sync_out => btn_sync);

    u_deb : entity work.debouncer
        generic map (CNT_MAX => 9)                 -- 10 clocks instead of 20 ms
        port map (clk => clk, din => btn_sync, dout => btn_clean, rise => btn_rise);

    u_tff : entity work.toggle_ff
        port map (clk => clk, rst => t_rst, t => t_in, q => t_q);

    u_mute : entity work.mute_ff
        port map (clk => clk, rst => m_rst, in_danger => m_danger, mute_btn => m_btn, muted => m_muted);

    count_rise : process (clk)
    begin
        if rising_edge(clk) then
            if btn_rise = '1' then
                rise_count <= rise_count + 1;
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

        ---------------------------------------------------------- 1) sync_2ff
        btn_raw <= '1';
        tick(1);
        check(btn_sync = '0', "sync_2ff must not pass the input after 1 clock");
        tick(1);
        check(btn_sync = '1', "sync_2ff output must be 1 after 2 clocks");
        btn_raw <= '0';
        tick(15);

        ---------------------------------------------------------- 2) debouncer
        -- bouncy press: short glitches shorter than 10 clocks
        for i in 1 to 5 loop
            btn_raw <= '1'; tick(3);
            btn_raw <= '0'; tick(2);
        end loop;
        check(btn_clean = '0', "debouncer must ignore bounces");
        btn_raw <= '1';
        tick(20);
        check(btn_clean = '1', "debouncer must accept a stable press");
        check(rise_count = 1, "exactly one rise pulse expected for one press");
        -- bouncy release
        for i in 1 to 4 loop
            btn_raw <= '0'; tick(2);
            btn_raw <= '1'; tick(2);
        end loop;
        btn_raw <= '0';
        tick(20);
        check(btn_clean = '0', "debouncer must follow a stable release");
        check(rise_count = 1, "release must not create a rise pulse");

        ---------------------------------------------------------- 3) toggle_ff
        t_rst <= '1'; tick(1); t_rst <= '0';
        check(t_q = '0', "T-FF reset value must be 0");
        for i in 1 to 3 loop
            t_in <= '1'; tick(1);
            t_in <= '0'; tick(2);
        end loop;
        check(t_q = '1', "T-FF must be 1 after 3 toggles");
        t_in <= '1'; tick(1); t_in <= '0'; tick(1);
        check(t_q = '0', "T-FF must be 0 after 4 toggles");

        ---------------------------------------------------------- 4) mute_ff
        m_danger <= '0';
        m_btn <= '1'; tick(1); m_btn <= '0'; tick(1);
        check(m_muted = '0', "mute must NOT set outside DANGER");

        m_danger <= '1'; tick(2);
        m_btn <= '1'; tick(1); m_btn <= '0'; tick(1);
        check(m_muted = '1', "mute must set with BTNC in DANGER");
        tick(5);
        check(m_muted = '1', "mute must hold while in DANGER");

        m_danger <= '0'; tick(1);
        check(m_muted = '0', "leaving DANGER must clear mute");

        m_danger <= '1'; tick(1);
        m_btn <= '1'; tick(1); m_btn <= '0'; tick(1);
        m_rst <= '1'; tick(1); m_rst <= '0';
        check(m_muted = '0', "reset must clear mute");

        ---------------------------------------------------------- summary
        tick(2);
        if errors = 0 then
            report "tb_input_ffs: ALL TESTS PASSED" severity note;
        else
            report "tb_input_ffs: " & integer'image(errors) & " ERROR(S)" severity error;
        end if;
        done <= true;
        wait;
    end process;
end architecture sim;
