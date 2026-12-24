--------------------------------------------------------------------------------
-- Module: unpack_detect
-- Description:
--   Unpacks a 16-bit custom floating-point number (1 sign, 6 exp excess-31,
--   9 mantissa) into sign, 6-bit exponent, 10-bit significand (1.M for normal),
--   and special-case flags (is_zero, is_inf, is_nan).
--   Design choice: subnormal inputs (exp = 0, frac /= 0) are treated as zero.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity unpack_detect is
    port (
        fp_in    : in  std_logic_vector(15 downto 0);
        sign_out : out std_logic;
        exp_out  : out std_logic_vector(5 downto 0);
        mant_out : out std_logic_vector(9 downto 0); -- implicit '1' & 9-bit frac
        is_zero  : out std_logic;
        is_inf   : out std_logic;
        is_nan   : out std_logic
    );
end entity unpack_detect;

architecture rtl of unpack_detect is
    constant C_EXP_ZERO : std_logic_vector(5 downto 0) := "000000";
    constant C_EXP_MAX  : std_logic_vector(5 downto 0) := "111111";
    constant C_FRAC_Z   : std_logic_vector(8 downto 0) := (others => '0');
begin

    process (fp_in)
        variable v_sign : std_logic;
        variable v_exp  : std_logic_vector(5 downto 0);
        variable v_frac : std_logic_vector(8 downto 0);
    begin
        v_sign := fp_in(15);
        v_exp  := fp_in(14 downto 9);
        v_frac := fp_in(8 downto 0);

        sign_out <= v_sign;
        exp_out  <= v_exp;
        mant_out <= (others => '0');
        is_zero  <= '0';
        is_inf   <= '0';
        is_nan   <= '0';

        if v_exp = C_EXP_ZERO then
            -- Zero and subnormal inputs are both treated as zero
            is_zero  <= '1';
            exp_out  <= (others => '0');
            mant_out <= (others => '0');
        elsif v_exp = C_EXP_MAX then
            if v_frac = C_FRAC_Z then
                is_inf <= '1';
            else
                is_nan <= '1';
            end if;
            mant_out <= '0' & v_frac;
        else
            -- Normal number: prepend implicit leading 1
            mant_out <= '1' & v_frac;
        end if;
    end process;

end architecture rtl;
