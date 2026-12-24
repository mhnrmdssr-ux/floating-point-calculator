--------------------------------------------------------------------------------
-- Module: fpu_core
-- Description:
--   Top-level of the 16-bit FPU combining fpu_fsm and fpu_datapath (Phase 1+2).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity fpu_core is
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        start     : in  std_logic;
        op_a      : in  std_logic_vector(15 downto 0);
        op_b      : in  std_logic_vector(15 downto 0);
        op_sel    : in  std_logic_vector(1 downto 0);
        done_tick : out std_logic;
        done_flag : out std_logic;
        result    : out std_logic_vector(15 downto 0);
        flag_zero : out std_logic;
        flag_inf  : out std_logic;
        flag_nan  : out std_logic
    );
end entity fpu_core;

architecture rtl of fpu_core is
    signal special_case : std_logic;
    signal div_done     : std_logic;
    signal en_unpack    : std_logic;
    signal en_align     : std_logic;
    signal en_exec      : std_logic;
    signal en_norm      : std_logic;
    signal en_mul       : std_logic;
    signal div_start    : std_logic;
    signal en_div       : std_logic;
    signal en_round     : std_logic;
    signal en_pack      : std_logic;
begin

    u_fsm : entity work.fpu_fsm
        port map (
            clk          => clk,
            rst          => rst,
            start        => start,
            op_sel       => op_sel,
            special_case => special_case,
            div_done     => div_done,
            en_unpack    => en_unpack,
            en_align     => en_align,
            en_exec      => en_exec,
            en_norm      => en_norm,
            en_mul       => en_mul,
            div_start    => div_start,
            en_div       => en_div,
            en_round     => en_round,
            en_pack      => en_pack,
            done_tick    => done_tick,
            done_flag    => done_flag
        );

    u_datapath : entity work.fpu_datapath
        port map (
            clk          => clk,
            rst          => rst,
            op_a         => op_a,
            op_b         => op_b,
            op_sel       => op_sel,
            en_unpack    => en_unpack,
            en_align     => en_align,
            en_exec      => en_exec,
            en_norm      => en_norm,
            en_mul       => en_mul,
            div_start    => div_start,
            en_div       => en_div,
            en_round     => en_round,
            en_pack      => en_pack,
            special_case => special_case,
            div_done     => div_done,
            result       => result,
            flag_zero    => flag_zero,
            flag_inf     => flag_inf,
            flag_nan     => flag_nan
        );

end architecture rtl;
