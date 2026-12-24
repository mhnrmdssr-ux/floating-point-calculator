--------------------------------------------------------------------------------
-- Module: mantissa_div
-- Description:
--   Multi-cycle restoring divider (13 iterations) for two 10-bit normalized
--   significands (1.M). Produces normalized 10-bit significand, 3-bit GRS,
--   and signed 8-bit exponent (exp_a - exp_b + 31 - norm_shift).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity mantissa_div is
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        start     : in  std_logic;
        mant_a    : in  std_logic_vector(9 downto 0);
        mant_b    : in  std_logic_vector(9 downto 0);
        exp_a     : in  std_logic_vector(5 downto 0);
        exp_b     : in  std_logic_vector(5 downto 0);
        done      : out std_logic;
        mant_norm : out std_logic_vector(9 downto 0);
        grs_out   : out std_logic_vector(2 downto 0);
        exp_norm  : out std_logic_vector(7 downto 0)
    );
end entity mantissa_div;

architecture rtl of mantissa_div is
    signal busy      : std_logic := '0';
    signal iter      : integer range 0 to 12 := 0;
    signal rem_reg   : unsigned(10 downto 0) := (others => '0');
    signal div_reg   : unsigned(10 downto 0) := (others => '0');
    signal q_reg     : std_logic_vector(12 downto 0) := (others => '0');
    signal exp_diff  : signed(7 downto 0) := (others => '0');
begin

    process (clk)
        variable v_rem_next : unsigned(10 downto 0);
        variable v_q_bit    : std_logic;
        variable v_q_final  : std_logic_vector(12 downto 0);
        variable v_sticky   : std_logic;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                busy      <= '0';
                iter      <= 0;
                rem_reg   <= (others => '0');
                div_reg   <= (others => '0');
                q_reg     <= (others => '0');
                exp_diff  <= (others => '0');
                done      <= '0';
                mant_norm <= (others => '0');
                grs_out   <= "000";
                exp_norm  <= (others => '0');
            else
                done <= '0';

                if (start = '1') and (busy = '0') then
                    busy     <= '1';
                    iter     <= 12;
                    rem_reg  <= unsigned('0' & mant_a);
                    div_reg  <= unsigned('0' & mant_b);
                    q_reg    <= (others => '0');
                    exp_diff <= signed("00" & exp_a) - signed("00" & exp_b) + to_signed(31, 8);
                elsif busy = '1' then
                    if rem_reg >= div_reg then
                        v_q_bit    := '1';
                        v_rem_next := shift_left(rem_reg - div_reg, 1);
                    else
                        v_q_bit    := '0';
                        v_rem_next := shift_left(rem_reg, 1);
                    end if;

                    v_q_final := q_reg(11 downto 0) & v_q_bit;
                    q_reg     <= v_q_final;
                    rem_reg   <= v_rem_next;

                    if iter = 0 then
                        busy <= '0';
                        done <= '1';
                        if v_rem_next /= 0 then
                            v_sticky := '1';
                        else
                            v_sticky := '0';
                        end if;

                        if v_q_final(12) = '1' then
                            mant_norm <= v_q_final(12 downto 3);
                            grs_out   <= v_q_final(2) & v_q_final(1) & (v_q_final(0) or v_sticky);
                            exp_norm  <= std_logic_vector(exp_diff);
                        else
                            -- Quotient in (0.5, 1.0): shift left by 1 (exp - 1)
                            mant_norm <= v_q_final(11 downto 2);
                            grs_out   <= v_q_final(1) & v_q_final(0) & v_sticky;
                            exp_norm  <= std_logic_vector(exp_diff - 1);
                        end if;
                    else
                        iter <= iter - 1;
                    end if;
                end if;
            end if;
        end if;
    end process;

end architecture rtl;
