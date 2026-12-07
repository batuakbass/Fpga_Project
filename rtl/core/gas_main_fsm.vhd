--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : gas_main_fsm.vhd                   Owner: Batuhan Akbas
-- Purpose : 4-state Moore FSM with hysteresis, 2-bit state register.
--
--   Code  State     Entered when
--   00    WARM-UP   power-on or BTNU
--   01    SAFE      warm-up done, or G10 < 8
--   10    WARNING   10 <= G10 < 40 (from SAFE) / 8 <= G10 < 35 (from DANGER)
--   11    DANGER    G10 >= 40
--
--   Inside a hysteresis band no condition holds -> state is kept.
--   State is updated only on 'update_tick' (100 Hz sample tick).
--
--   Moore outputs (decoded from the state code s1 s0, see K-maps in docs):
--     green_on     = not s1 and s0
--     yellow_flash = s1
--     red_flash    = s1 and s0
--     buzzer_on    = s1
--     buzzer_hi    = s1 and s0      ('1' = 2.5 kHz beep, '0' = 1 kHz steady)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity gas_main_fsm is
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;   -- BTNU (synchronous) -> WARM-UP
        update_tick  : in  std_logic;
        warmup_done  : in  std_logic;
        g10          : in  unsigned(C_G10_WIDTH-1 downto 0);
        state        : out std_logic_vector(1 downto 0);
        green_on     : out std_logic;
        yellow_flash : out std_logic;
        red_flash    : out std_logic;
        buzzer_on    : out std_logic;
        buzzer_hi    : out std_logic
    );
end entity gas_main_fsm;

architecture rtl of gas_main_fsm is
    signal state_reg  : std_logic_vector(1 downto 0) := ST_WARMUP;
    signal state_next : std_logic_vector(1 downto 0);

    -- threshold comparators (Proposal: 8, 10, 35, 40)
    signal ge8, ge10, ge35, ge40 : std_logic;
begin
    ge8  <= '1' when g10 >= C_TH_SAFE_RETURN  else '0';
    ge10 <= '1' when g10 >= C_TH_WARN_ENTER   else '0';
    ge35 <= '1' when g10 >= C_TH_DANGER_LEAVE else '0';
    ge40 <= '1' when g10 >= C_TH_DANGER_ENTER else '0';

    -- State register
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state_reg <= ST_WARMUP;
            elsif update_tick = '1' then
                state_reg <= state_next;
            end if;
        end if;
    end process;

    -- Next-state logic
    process (state_reg, warmup_done, ge8, ge10, ge35, ge40)
    begin
        state_next <= state_reg;               -- default: hold (hysteresis band)
        case state_reg is
            when ST_WARMUP =>
                if warmup_done = '1' then
                    state_next <= ST_SAFE;
                end if;

            when ST_SAFE =>
                if ge40 = '1' then
                    state_next <= ST_DANGER;
                elsif ge10 = '1' then
                    state_next <= ST_WARNING;
                end if;

            when ST_WARNING =>
                if ge40 = '1' then
                    state_next <= ST_DANGER;
                elsif ge8 = '0' then
                    state_next <= ST_SAFE;
                end if;

            when ST_DANGER =>
                if ge8 = '0' then
                    state_next <= ST_SAFE;
                elsif ge35 = '0' then
                    state_next <= ST_WARNING;
                end if;

            when others =>
                state_next <= ST_WARMUP;
        end case;
    end process;

    -- Moore output decoder (directly from the 2-bit code)
    state        <= state_reg;
    green_on     <= (not state_reg(1)) and state_reg(0);
    yellow_flash <= state_reg(1);
    red_flash    <= state_reg(1) and state_reg(0);
    buzzer_on    <= state_reg(1);
    buzzer_hi    <= state_reg(1) and state_reg(0);
end architecture rtl;
