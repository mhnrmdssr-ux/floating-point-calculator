--------------------------------------------------------------------------------
-- Module: fpu_fsm
-- Description:
--   FSM controller for the 16-bit floating-point unit (Phase 1: Add/Sub).
--   Generates single-cycle datapath stage enables and start/done handshaking.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity fpu_fsm is
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;
        start        : in  std_logic;
        special_case : in  std_logic;
        en_unpack    : out std_logic;
        en_align     : out std_logic;
        en_exec      : out std_logic;
        en_norm      : out std_logic;
        en_round     : out std_logic;
        en_pack      : out std_logic;
        done_tick    : out std_logic;
        done_flag    : out std_logic
    );
end entity fpu_fsm;

architecture rtl of fpu_fsm is
    type t_state is (
        ST_IDLE,
        ST_UNPACK,
        ST_ALIGN,
        ST_EXEC_ADDSUB,
        ST_NORMALIZE,
        ST_ROUND,
        ST_PACK,
        ST_DONE
    );

    signal state     : t_state := ST_IDLE;
    signal done_reg  : std_logic := '0';
begin

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state    <= ST_IDLE;
                done_reg <= '0';
            else
                case state is
                    when ST_IDLE =>
                        if start = '1' then
                            done_reg <= '0';
                            state    <= ST_UNPACK;
                        end if;

                    when ST_UNPACK =>
                        if special_case = '1' then
                            state <= ST_PACK;
                        else
                            state <= ST_ALIGN;
                        end if;

                    when ST_ALIGN =>
                        state <= ST_EXEC_ADDSUB;

                    when ST_EXEC_ADDSUB =>
                        state <= ST_NORMALIZE;

                    when ST_NORMALIZE =>
                        state <= ST_ROUND;

                    when ST_ROUND =>
                        state <= ST_PACK;

                    when ST_PACK =>
                        state <= ST_DONE;

                    when ST_DONE =>
                        done_reg <= '1';
                        state    <= ST_IDLE;
                end case;
            end if;
        end if;
    end process;

    en_unpack <= '1' when state = ST_UNPACK      else '0';
    en_align  <= '1' when state = ST_ALIGN       else '0';
    en_exec   <= '1' when state = ST_EXEC_ADDSUB else '0';
    en_norm   <= '1' when state = ST_NORMALIZE   else '0';
    en_round  <= '1' when state = ST_ROUND       else '0';
    en_pack   <= '1' when state = ST_PACK        else '0';
    done_tick <= '1' when state = ST_DONE        else '0';
    done_flag <= done_reg;

end architecture rtl;
