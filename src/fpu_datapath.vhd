--------------------------------------------------------------------------------
-- Module: fpu_datapath
-- Description:
--   Pipelined/multi-cycle datapath for the 16-bit FPU (Phase 1: Add/Sub).
--   Instantiates unpack_detect (A/B), exp_compare, align_shifter,
--   mantissa_alu, normalizer, rounder, and packer, controlled by fpu_fsm.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity fpu_datapath is
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;
        op_a         : in  std_logic_vector(15 downto 0);
        op_b         : in  std_logic_vector(15 downto 0);
        op_sel       : in  std_logic_vector(1 downto 0); -- "00"=ADD, "01"=SUB
        en_unpack    : in  std_logic;
        en_align     : in  std_logic;
        en_exec      : in  std_logic;
        en_norm      : in  std_logic;
        en_round     : in  std_logic;
        en_pack      : in  std_logic;
        special_case : out std_logic;
        result       : out std_logic_vector(15 downto 0);
        flag_zero    : out std_logic;
        flag_inf     : out std_logic;
        flag_nan     : out std_logic
    );
end entity fpu_datapath;

architecture rtl of fpu_datapath is
    -- Combinational outputs of submodules
    signal a_sign, a_zero, a_inf, a_nan : std_logic;
    signal a_exp                        : std_logic_vector(5 downto 0);
    signal a_mant                       : std_logic_vector(9 downto 0);

    signal b_sign, b_zero, b_inf, b_nan : std_logic;
    signal b_exp                        : std_logic_vector(5 downto 0);
    signal b_mant                       : std_logic_vector(9 downto 0);

    signal cmp_sign_res, cmp_eff_sub    : std_logic;
    signal cmp_exp_lg, cmp_exp_diff     : std_logic_vector(5 downto 0);
    signal cmp_mant_lg, cmp_mant_sm     : std_logic_vector(9 downto 0);

    signal aln_mant_sm                  : std_logic_vector(12 downto 0);
    signal alu_mant_raw                 : std_logic_vector(13 downto 0);
    signal alu_zero_res                 : std_logic;

    signal nrm_mant                     : std_logic_vector(9 downto 0);
    signal nrm_grs                      : std_logic_vector(2 downto 0);
    signal nrm_exp                      : std_logic_vector(7 downto 0);

    signal rnd_mant                     : std_logic_vector(9 downto 0);
    signal rnd_exp                      : std_logic_vector(7 downto 0);

    signal pck_fp_out                   : std_logic_vector(15 downto 0);
    signal pck_zero, pck_inf, pck_nan   : std_logic;

    -- Stage registers
    signal r_sign_res       : std_logic := '0';
    signal r_eff_sub        : std_logic := '0';
    signal r_exp_lg         : std_logic_vector(5 downto 0) := (others => '0');
    signal r_exp_diff       : std_logic_vector(5 downto 0) := (others => '0');
    signal r_mant_lg        : std_logic_vector(9 downto 0) := (others => '0');
    signal r_mant_sm        : std_logic_vector(9 downto 0) := (others => '0');

    signal r_mant_sm_aln    : std_logic_vector(12 downto 0) := (others => '0');
    signal r_mant_raw       : std_logic_vector(13 downto 0) := (others => '0');
    signal r_zero_res       : std_logic := '0';

    signal r_mant_norm      : std_logic_vector(9 downto 0) := (others => '0');
    signal r_grs_norm       : std_logic_vector(2 downto 0) := (others => '0');
    signal r_exp_norm       : std_logic_vector(7 downto 0) := (others => '0');

    signal r_mant_rnd       : std_logic_vector(9 downto 0) := (others => '0');
    signal r_exp_rnd        : std_logic_vector(7 downto 0) := (others => '0');

    signal r_force_nan      : std_logic := '0';
    signal r_force_inf      : std_logic := '0';
    signal r_force_zero     : std_logic := '0';
    signal r_force_sign     : std_logic := '0';
    signal r_use_force_sign : std_logic := '0';

    signal r_result         : std_logic_vector(15 downto 0) := (others => '0');
    signal r_flag_zero      : std_logic := '0';
    signal r_flag_inf       : std_logic := '0';
    signal r_flag_nan       : std_logic := '0';

    signal w_special_case   : std_logic;
begin

    u_unpack_a : entity work.unpack_detect
        port map (
            fp_in    => op_a,
            sign_out => a_sign,
            exp_out  => a_exp,
            mant_out => a_mant,
            is_zero  => a_zero,
            is_inf   => a_inf,
            is_nan   => a_nan
        );

    u_unpack_b : entity work.unpack_detect
        port map (
            fp_in    => op_b,
            sign_out => b_sign,
            exp_out  => b_exp,
            mant_out => b_mant,
            is_zero  => b_zero,
            is_inf   => b_inf,
            is_nan   => b_nan
        );

    w_special_case <= a_nan or b_nan or a_inf or b_inf or a_zero or b_zero;
    special_case   <= w_special_case;

    u_exp_cmp : entity work.exp_compare
        port map (
            sign_a   => a_sign,
            exp_a    => a_exp,
            mant_a   => a_mant,
            sign_b   => b_sign,
            exp_b    => b_exp,
            mant_b   => b_mant,
            op_sub   => op_sel(0),
            sign_res => cmp_sign_res,
            eff_sub  => cmp_eff_sub,
            exp_lg   => cmp_exp_lg,
            exp_diff => cmp_exp_diff,
            mant_lg  => cmp_mant_lg,
            mant_sm  => cmp_mant_sm
        );

    u_align : entity work.align_shifter
        port map (
            mant_in      => r_mant_sm,
            exp_diff     => r_exp_diff,
            mant_aligned => aln_mant_sm
        );

    u_mant_alu : entity work.mantissa_alu
        port map (
            mant_lg         => r_mant_lg,
            mant_sm_aligned => r_mant_sm_aln,
            eff_sub         => r_eff_sub,
            mant_raw        => alu_mant_raw,
            is_zero_res     => alu_zero_res
        );

    u_norm : entity work.normalizer
        port map (
            mant_raw    => r_mant_raw,
            exp_in      => r_exp_lg,
            is_zero_res => r_zero_res,
            mant_norm   => nrm_mant,
            grs_out     => nrm_grs,
            exp_norm    => nrm_exp
        );

    u_round : entity work.rounder
        port map (
            mant_in  => r_mant_norm,
            grs_in   => r_grs_norm,
            exp_in   => r_exp_norm,
            mant_out => rnd_mant,
            exp_out  => rnd_exp
        );

    u_pack : entity work.packer
        port map (
            sign_in        => r_sign_res,
            exp_in         => r_exp_rnd,
            mant_in        => r_mant_rnd,
            is_zero_res    => r_zero_res,
            force_nan      => r_force_nan,
            force_inf      => r_force_inf,
            force_zero     => r_force_zero,
            force_sign     => r_force_sign,
            use_force_sign => r_use_force_sign,
            fp_out         => pck_fp_out,
            flag_zero      => pck_zero,
            flag_inf       => pck_inf,
            flag_nan       => pck_nan
        );

    process (clk)
        variable v_eff_sign_b : std_logic;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                r_sign_res       <= '0';
                r_eff_sub        <= '0';
                r_exp_lg         <= (others => '0');
                r_exp_diff       <= (others => '0');
                r_mant_lg        <= (others => '0');
                r_mant_sm        <= (others => '0');
                r_mant_sm_aln    <= (others => '0');
                r_mant_raw       <= (others => '0');
                r_zero_res       <= '0';
                r_mant_norm      <= (others => '0');
                r_grs_norm       <= (others => '0');
                r_exp_norm       <= (others => '0');
                r_mant_rnd       <= (others => '0');
                r_exp_rnd        <= (others => '0');
                r_force_nan      <= '0';
                r_force_inf      <= '0';
                r_force_zero     <= '0';
                r_force_sign     <= '0';
                r_use_force_sign <= '0';
                r_result         <= (others => '0');
                r_flag_zero      <= '0';
                r_flag_inf       <= '0';
                r_flag_nan       <= '0';
            else
                if en_unpack = '1' then
                    v_eff_sign_b     := b_sign xor op_sel(0);
                    r_force_nan      <= '0';
                    r_force_inf      <= '0';
                    r_force_zero     <= '0';
                    r_force_sign     <= '0';
                    r_use_force_sign <= '0';
                    r_zero_res       <= '0';

                    if w_special_case = '1' then
                        if (a_nan = '1') or (b_nan = '1') then
                            r_force_nan <= '1';
                        elsif (a_inf = '1') and (b_inf = '1') then
                            if a_sign /= v_eff_sign_b then
                                r_force_nan <= '1';
                            else
                                r_force_inf      <= '1';
                                r_force_sign     <= a_sign;
                                r_use_force_sign <= '1';
                            end if;
                        elsif a_inf = '1' then
                            r_force_inf      <= '1';
                            r_force_sign     <= a_sign;
                            r_use_force_sign <= '1';
                        elsif b_inf = '1' then
                            r_force_inf      <= '1';
                            r_force_sign     <= v_eff_sign_b;
                            r_use_force_sign <= '1';
                        elsif (a_zero = '1') and (b_zero = '1') then
                            r_force_zero     <= '1';
                            r_force_sign     <= a_sign and v_eff_sign_b;
                            r_use_force_sign <= '1';
                        elsif a_zero = '1' then
                            -- Result is effective B
                            r_sign_res <= v_eff_sign_b;
                            r_exp_rnd  <= "00" & b_exp;
                            r_mant_rnd <= b_mant;
                        else
                            -- b_zero = '1': result is A
                            r_sign_res <= a_sign;
                            r_exp_rnd  <= "00" & a_exp;
                            r_mant_rnd <= a_mant;
                        end if;
                    else
                        r_sign_res <= cmp_sign_res;
                        r_eff_sub  <= cmp_eff_sub;
                        r_exp_lg   <= cmp_exp_lg;
                        r_exp_diff <= cmp_exp_diff;
                        r_mant_lg  <= cmp_mant_lg;
                        r_mant_sm  <= cmp_mant_sm;
                    end if;
                end if;

                if en_align = '1' then
                    r_mant_sm_aln <= aln_mant_sm;
                end if;

                if en_exec = '1' then
                    r_mant_raw <= alu_mant_raw;
                    r_zero_res <= alu_zero_res;
                    if alu_zero_res = '1' then
                        r_sign_res <= '0'; -- exact cancellation yields +0
                    end if;
                end if;

                if en_norm = '1' then
                    r_mant_norm <= nrm_mant;
                    r_grs_norm  <= nrm_grs;
                    r_exp_norm  <= nrm_exp;
                end if;

                if en_round = '1' then
                    r_mant_rnd <= rnd_mant;
                    r_exp_rnd  <= rnd_exp;
                end if;

                if en_pack = '1' then
                    r_result    <= pck_fp_out;
                    r_flag_zero <= pck_zero;
                    r_flag_inf  <= pck_inf;
                    r_flag_nan  <= pck_nan;
                end if;
            end if;
        end if;
    end process;

    result    <= r_result;
    flag_zero <= r_flag_zero;
    flag_inf  <= r_flag_inf;
    flag_nan  <= r_flag_nan;

end architecture rtl;
