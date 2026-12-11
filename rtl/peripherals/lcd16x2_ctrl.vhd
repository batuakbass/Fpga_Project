--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : lcd16x2_ctrl.vhd                   Owner: Muhammet Fatih Satik
-- Purpose : HD44780 16x2 LCD controller, 4-bit write-only mode (R/W = GND).
--             * Power-on init : >15 ms wait, 0x3 x3, 0x2 (4-bit), 0x28, 0x0C,
--                               0x06, 0x01 (clear)
--             * Line 1 3-to-1 MUX:
--                 WARM-UP     -> "MQ-2 WARM-UP    "
--                 RAPID RISE  -> "RAPID RISE xx.x "
--                 Normal      -> "GAS LEVEL: xx.x "
--             * Line 2 8-to-1 MUX (select = state & muted, 5 active entries):
--                 WARM-UP     -> "WAIT xx s       "
--                 SAFE        -> "SAFE            "
--                 WARNING     -> "Gas Increasing  "
--                 DANGER      -> "DANGER          "
--                 DANGER+MUTE -> "DANGER MUTED    "
--             * Refreshes both lines on every 'refresh' (200 ms) tick.
--           Set SIM_FAST = true in testbenches to shrink HD44780 millisecond
--           waits to a few clock cycles.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity lcd16x2_ctrl is
    generic (
        SIM_FAST : boolean := false
    );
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

architecture rtl of lcd16x2_ctrl is
    -- Delay constants (100 MHz clock = 10 ns; shrunk when SIM_FAST = true)
    function sel_delay(real_val : natural; sim_val : natural) return natural is
    begin
        if SIM_FAST then
            return sim_val;
        else
            return real_val;
        end if;
    end function;

    constant D_PWR_ON : natural := sel_delay(2_000_000, 10);  -- 20 ms (>15 ms)
    constant D_INIT1  : natural := sel_delay(500_000,   6);   -- 5 ms  (>4.1 ms)
    constant D_INIT2  : natural := sel_delay(20_000,    4);   -- 200 us (>100 us)
    constant D_CLEAR  : natural := sel_delay(200_000,   6);   -- 2 ms  (>1.52 ms)
    constant D_CMD    : natural := sel_delay(6_000,     3);   -- 60 us (>37 us)
    constant D_EPULSE : natural := sel_delay(100,       2);   -- 1 us  (>450 ns)
    constant D_NIBGAP : natural := sel_delay(100,       2);   -- 1 us between hi/lo nibbles

    -- Helper: convert ASCII character or BCD digit to 8-bit std_logic_vector
    function ch(c : character) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(character'pos(c), 8));
    end function;

    function bcd_ascii(d : unsigned(3 downto 0)) return std_logic_vector is
    begin
        return std_logic_vector(to_unsigned(48, 8) + resize(d, 8)); -- '0' + d
    end function;

    -- BCD registers from bin2bcd
    signal g_tens, g_ones, g_tenths : unsigned(3 downto 0);
    signal w_bin7                   : unsigned(6 downto 0);
    signal w_tens, w_ones           : unsigned(3 downto 0);

    -- Controller FSM
    type fsm_t is (
        S_PWR_WAIT,
        S_INIT_STEP,
        S_IDLE,
        S_LINE1_CMD,
        S_LINE1_DATA,
        S_LINE2_CMD,
        S_LINE2_DATA,
        S_SEND_HI_SETUP,
        S_SEND_HI_E,
        S_SEND_GAP,
        S_SEND_LO_SETUP,
        S_SEND_LO_E,
        S_POST_WAIT
    );
    signal st         : fsm_t := S_PWR_WAIT;
    signal ret_st     : fsm_t := S_INIT_STEP;

    signal delay_cnt  : natural range 0 to 2_000_000 := D_PWR_ON;
    signal post_delay : natural range 0 to 2_000_000 := D_CMD;
    signal init_idx   : natural range 0 to 7 := 0;
    signal char_idx   : natural range 0 to 15 := 0;

    signal tx_rs      : std_logic := '0';
    signal tx_byte    : std_logic_vector(7 downto 0) := (others => '0');
    signal tx_nibble  : std_logic := '0';  -- '1' = send high nibble only (init 0x3/0x2)

    signal rs_reg     : std_logic := '0';
    signal e_reg      : std_logic := '0';
    signal d_reg      : std_logic_vector(3 downto 0) := (others => '0');

    -- Latched snapshot of display inputs taken at start of each refresh
    signal snap_state  : std_logic_vector(1 downto 0) := ST_WARMUP;
    signal snap_muted  : std_logic := '0';
    signal snap_rapid  : std_logic := '0';
    signal snap_gtens  : unsigned(3 downto 0) := (others => '0');
    signal snap_gones  : unsigned(3 downto 0) := (others => '0');
    signal snap_gtenths: unsigned(3 downto 0) := (others => '0');
    signal snap_wtens  : unsigned(3 downto 0) := (others => '0');
    signal snap_wones  : unsigned(3 downto 0) := (others => '0');

    -- Combinational character MUX outputs
    signal line1_char  : std_logic_vector(7 downto 0);
    signal line2_char  : std_logic_vector(7 downto 0);
    signal line2_sel   : std_logic_vector(2 downto 0);
begin
    ---------------------------------------------------------------- BCD converters
    u_bcd_g10 : entity work.bin2bcd
        port map (
            clk => clk, rst => rst, bin_in => g10,
            hundreds => g_tens, tens => g_ones, ones => g_tenths
        );

    w_bin7 <= '0' & wait_sec;
    u_bcd_wait : entity work.bin2bcd
        port map (
            clk => clk, rst => rst, bin_in => w_bin7,
            hundreds => open, tens => w_tens, ones => w_ones
        );

    ---------------------------------------------------------------- Line 1 3-to-1 MUX
    -- 0: "MQ-2 WARM-UP    "
    -- 1: "RAPID RISE xx.x "
    -- 2: "GAS LEVEL: xx.x "
    process (snap_state, snap_rapid, snap_gtens, snap_gones, snap_gtenths, char_idx)
        variable c_tens : std_logic_vector(7 downto 0);
    begin
        if snap_gtens = 0 then
            c_tens := ch(' ');               -- leading blank for 0.0..9.9
        else
            c_tens := bcd_ascii(snap_gtens); -- '1' for 10.0
        end if;

        if snap_state = ST_WARMUP then
            case char_idx is
                when 0  => line1_char <= ch('M');
                when 1  => line1_char <= ch('Q');
                when 2  => line1_char <= ch('-');
                when 3  => line1_char <= ch('2');
                when 4  => line1_char <= ch(' ');
                when 5  => line1_char <= ch('W');
                when 6  => line1_char <= ch('A');
                when 7  => line1_char <= ch('R');
                when 8  => line1_char <= ch('M');
                when 9  => line1_char <= ch('-');
                when 10 => line1_char <= ch('U');
                when 11 => line1_char <= ch('P');
                when others => line1_char <= ch(' ');
            end case;
        elsif snap_rapid = '1' then
            case char_idx is
                when 0  => line1_char <= ch('R');
                when 1  => line1_char <= ch('A');
                when 2  => line1_char <= ch('P');
                when 3  => line1_char <= ch('I');
                when 4  => line1_char <= ch('D');
                when 5  => line1_char <= ch(' ');
                when 6  => line1_char <= ch('R');
                when 7  => line1_char <= ch('I');
                when 8  => line1_char <= ch('S');
                when 9  => line1_char <= ch('E');
                when 10 => line1_char <= ch(' ');
                when 11 => line1_char <= c_tens;
                when 12 => line1_char <= bcd_ascii(snap_gones);
                when 13 => line1_char <= ch('.');
                when 14 => line1_char <= bcd_ascii(snap_gtenths);
                when others => line1_char <= ch(' ');
            end case;
        else
            case char_idx is
                when 0  => line1_char <= ch('G');
                when 1  => line1_char <= ch('A');
                when 2  => line1_char <= ch('S');
                when 3  => line1_char <= ch(' ');
                when 4  => line1_char <= ch('L');
                when 5  => line1_char <= ch('E');
                when 6  => line1_char <= ch('V');
                when 7  => line1_char <= ch('E');
                when 8  => line1_char <= ch('L');
                when 9  => line1_char <= ch(':');
                when 10 => line1_char <= ch(' ');
                when 11 => line1_char <= c_tens;
                when 12 => line1_char <= bcd_ascii(snap_gones);
                when 13 => line1_char <= ch('.');
                when 14 => line1_char <= bcd_ascii(snap_gtenths);
                when others => line1_char <= ch(' ');
            end case;
        end if;
    end process;

    ---------------------------------------------------------------- Line 2 8-to-1 MUX
    -- Select = state & muted (5 distinct messages used)
    line2_sel <= snap_state & snap_muted;
    process (line2_sel, snap_wtens, snap_wones, char_idx)
    begin
        line2_char <= ch(' ');
        case line2_sel is
            when "000" | "001" =>            -- WARM-UP: "WAIT xx s       "
                case char_idx is
                    when 0 => line2_char <= ch('W');
                    when 1 => line2_char <= ch('A');
                    when 2 => line2_char <= ch('I');
                    when 3 => line2_char <= ch('T');
                    when 4 => line2_char <= ch(' ');
                    when 5 => line2_char <= bcd_ascii(snap_wtens);
                    when 6 => line2_char <= bcd_ascii(snap_wones);
                    when 7 => line2_char <= ch(' ');
                    when 8 => line2_char <= ch('s');
                    when others => line2_char <= ch(' ');
                end case;

            when "010" | "011" =>            -- SAFE: "SAFE            "
                case char_idx is
                    when 0 => line2_char <= ch('S');
                    when 1 => line2_char <= ch('A');
                    when 2 => line2_char <= ch('F');
                    when 3 => line2_char <= ch('E');
                    when others => line2_char <= ch(' ');
                end case;

            when "100" | "101" =>            -- WARNING: "Gas Increasing  "
                case char_idx is
                    when 0  => line2_char <= ch('G');
                    when 1  => line2_char <= ch('a');
                    when 2  => line2_char <= ch('s');
                    when 3  => line2_char <= ch(' ');
                    when 4  => line2_char <= ch('I');
                    when 5  => line2_char <= ch('n');
                    when 6  => line2_char <= ch('c');
                    when 7  => line2_char <= ch('r');
                    when 8  => line2_char <= ch('e');
                    when 9  => line2_char <= ch('a');
                    when 10 => line2_char <= ch('s');
                    when 11 => line2_char <= ch('i');
                    when 12 => line2_char <= ch('n');
                    when 13 => line2_char <= ch('g');
                    when others => line2_char <= ch(' ');
                end case;

            when "110" =>                    -- DANGER: "DANGER          "
                case char_idx is
                    when 0 => line2_char <= ch('D');
                    when 1 => line2_char <= ch('A');
                    when 2 => line2_char <= ch('N');
                    when 3 => line2_char <= ch('G');
                    when 4 => line2_char <= ch('E');
                    when 5 => line2_char <= ch('R');
                    when others => line2_char <= ch(' ');
                end case;

            when others =>                   -- "111" DANGER MUTED
                case char_idx is
                    when 0  => line2_char <= ch('D');
                    when 1  => line2_char <= ch('A');
                    when 2  => line2_char <= ch('N');
                    when 3  => line2_char <= ch('G');
                    when 4  => line2_char <= ch('E');
                    when 5  => line2_char <= ch('R');
                    when 6  => line2_char <= ch(' ');
                    when 7  => line2_char <= ch('M');
                    when 8  => line2_char <= ch('U');
                    when 9  => line2_char <= ch('T');
                    when 10 => line2_char <= ch('E');
                    when 11 => line2_char <= ch('D');
                    when others => line2_char <= ch(' ');
                end case;
        end case;
    end process;

    ---------------------------------------------------------------- Main LCD FSM
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                st        <= S_PWR_WAIT;
                delay_cnt <= D_PWR_ON;
                init_idx  <= 0;
                char_idx  <= 0;
                rs_reg    <= '0';
                e_reg     <= '0';
                d_reg     <= (others => '0');
            else
                case st is
                    when S_PWR_WAIT =>
                        if delay_cnt = 0 then
                            init_idx <= 0;
                            st       <= S_INIT_STEP;
                        else
                            delay_cnt <= delay_cnt - 1;
                        end if;

                    when S_INIT_STEP =>
                        tx_rs <= '0';
                        case init_idx is
                            when 0 => tx_byte <= x"30"; tx_nibble <= '1'; post_delay <= D_INIT1;
                            when 1 => tx_byte <= x"30"; tx_nibble <= '1'; post_delay <= D_INIT2;
                            when 2 => tx_byte <= x"30"; tx_nibble <= '1'; post_delay <= D_CMD;
                            when 3 => tx_byte <= x"20"; tx_nibble <= '1'; post_delay <= D_CMD;
                            when 4 => tx_byte <= x"28"; tx_nibble <= '0'; post_delay <= D_CMD;
                            when 5 => tx_byte <= x"0C"; tx_nibble <= '0'; post_delay <= D_CMD;
                            when 6 => tx_byte <= x"06"; tx_nibble <= '0'; post_delay <= D_CMD;
                            when others =>
                                tx_byte <= x"01"; tx_nibble <= '0'; post_delay <= D_CLEAR;
                        end case;
                        if init_idx = 7 then
                            ret_st <= S_LINE1_CMD;   -- draw first frame right after init
                            -- snapshot current inputs for the initial frame
                            snap_state   <= state;
                            snap_muted   <= muted;
                            snap_rapid   <= rapid_rise;
                            snap_gtens   <= g_tens;
                            snap_gones   <= g_ones;
                            snap_gtenths <= g_tenths;
                            snap_wtens   <= w_tens;
                            snap_wones   <= w_ones;
                        else
                            init_idx <= init_idx + 1;
                            ret_st   <= S_INIT_STEP;
                        end if;
                        st <= S_SEND_HI_SETUP;

                    when S_IDLE =>
                        if refresh = '1' then
                            snap_state   <= state;
                            snap_muted   <= muted;
                            snap_rapid   <= rapid_rise;
                            snap_gtens   <= g_tens;
                            snap_gones   <= g_ones;
                            snap_gtenths <= g_tenths;
                            snap_wtens   <= w_tens;
                            snap_wones   <= w_ones;
                            st           <= S_LINE1_CMD;
                        end if;

                    when S_LINE1_CMD =>
                        tx_rs      <= '0';
                        tx_byte    <= x"80";         -- DDRAM addr 0x00 (Line 1)
                        tx_nibble  <= '0';
                        post_delay <= D_CMD;
                        char_idx   <= 0;
                        ret_st     <= S_LINE1_DATA;
                        st         <= S_SEND_HI_SETUP;

                    when S_LINE1_DATA =>
                        tx_rs      <= '1';
                        tx_byte    <= line1_char;
                        tx_nibble  <= '0';
                        post_delay <= D_CMD;
                        if char_idx = 15 then
                            ret_st <= S_LINE2_CMD;
                        else
                            char_idx <= char_idx + 1;
                            ret_st   <= S_LINE1_DATA;
                        end if;
                        st <= S_SEND_HI_SETUP;

                    when S_LINE2_CMD =>
                        tx_rs      <= '0';
                        tx_byte    <= x"C0";         -- DDRAM addr 0x40 (Line 2)
                        tx_nibble  <= '0';
                        post_delay <= D_CMD;
                        char_idx   <= 0;
                        ret_st     <= S_LINE2_DATA;
                        st         <= S_SEND_HI_SETUP;

                    when S_LINE2_DATA =>
                        tx_rs      <= '1';
                        tx_byte    <= line2_char;
                        tx_nibble  <= '0';
                        post_delay <= D_CMD;
                        if char_idx = 15 then
                            ret_st <= S_IDLE;
                        else
                            char_idx <= char_idx + 1;
                            ret_st   <= S_LINE2_DATA;
                        end if;
                        st <= S_SEND_HI_SETUP;

                    ------------------------------------------------ 4-bit bus driver
                    when S_SEND_HI_SETUP =>
                        rs_reg    <= tx_rs;
                        d_reg     <= tx_byte(7 downto 4);
                        e_reg     <= '1';
                        delay_cnt <= D_EPULSE;
                        st        <= S_SEND_HI_E;

                    when S_SEND_HI_E =>
                        if delay_cnt = 0 then
                            e_reg <= '0';
                            if tx_nibble = '1' then
                                delay_cnt <= post_delay;
                                st        <= S_POST_WAIT;
                            else
                                delay_cnt <= D_NIBGAP;
                                st        <= S_SEND_GAP;
                            end if;
                        else
                            delay_cnt <= delay_cnt - 1;
                        end if;

                    when S_SEND_GAP =>
                        if delay_cnt = 0 then
                            st <= S_SEND_LO_SETUP;
                        else
                            delay_cnt <= delay_cnt - 1;
                        end if;

                    when S_SEND_LO_SETUP =>
                        d_reg     <= tx_byte(3 downto 0);
                        e_reg     <= '1';
                        delay_cnt <= D_EPULSE;
                        st        <= S_SEND_LO_E;

                    when S_SEND_LO_E =>
                        if delay_cnt = 0 then
                            e_reg     <= '0';
                            delay_cnt <= post_delay;
                            st        <= S_POST_WAIT;
                        else
                            delay_cnt <= delay_cnt - 1;
                        end if;

                    when S_POST_WAIT =>
                        if delay_cnt = 0 then
                            st <= ret_st;
                        else
                            delay_cnt <= delay_cnt - 1;
                        end if;
                end case;
            end if;
        end if;
    end process;

    lcd_rs <= rs_reg;
    lcd_e  <= e_reg;
    lcd_d  <= d_reg;
end architecture rtl;
