--------------------------------------------------------------------------------
-- EE2003 Group S2.G12 - Gas Leak Detector
-- File    : countdown_fsm.vhd                  Owner: Yusuf Asaf Yigit
-- Purpose : Extension 1 countdown FSM:  IDLE -> 3 -> 2 -> 1 -> RUN  (1 Hz)
--           Starts when SW0 = 1 and the main FSM is in WARNING.
--           Returns to IDLE immediately if WARNING is left or SW0 = 0.
--           A local 1 s counter restarts on entry so each digit lasts 1 s.
--           'fan_run' selects the fixed 30 % fan duty; 'digit' feeds the
--           7-segment decoder (shown while 'show_digit' = 1).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.gas_detector_pkg.all;

entity countdown_fsm is
    generic (
        SEC_MAX : natural := C_TICK_1S_MAX     -- clocks per second - 1
    );
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        sw0        : in  std_logic;            -- synchronized
        in_warning : in  std_logic;            -- main state = "10"
        digit      : out unsigned(1 downto 0); -- 3, 2, 1 (0 otherwise)
        show_digit : out std_logic;
        fan_run    : out std_logic
    );
end entity countdown_fsm;

architecture rtl of countdown_fsm is
    type cd_state_t is (IDLE, C3, C2, C1, RUN);
    signal st      : cd_state_t := IDLE;
    signal sec_cnt : natural range 0 to SEC_MAX := 0;
    signal enable  : std_logic;
begin
    enable <= sw0 and in_warning;

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' or enable = '0' then
                st      <= IDLE;
                sec_cnt <= 0;
            else
                case st is
                    when IDLE =>
                        st      <= C3;
                        sec_cnt <= 0;
                    when C3 | C2 | C1 =>
                        if sec_cnt = SEC_MAX then
                            sec_cnt <= 0;
                            if st = C3 then
                                st <= C2;
                            elsif st = C2 then
                                st <= C1;
                            else
                                st <= RUN;
                            end if;
                        else
                            sec_cnt <= sec_cnt + 1;
                        end if;
                    when RUN =>
                        null;                  -- stay until WARNING / SW0 ends
                end case;
            end if;
        end if;
    end process;

    with st select digit <=
        "11" when C3,
        "10" when C2,
        "01" when C1,
        "00" when others;

    show_digit <= '1' when (st = C3 or st = C2 or st = C1) else '0';
    fan_run    <= '1' when st = RUN else '0';
end architecture rtl;
