--------------------------------------------------------------------------------
-- Module: exp_compare
-- Description:
--   Compares magnitudes of unpacked operands A and B, orders them into
--   (large, small) so that mag(large) >= mag(small), computes the unsigned
--   6-bit exponent difference, and determines the effective add/sub operation
--   and preliminary result sign.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity exp_compare is
    port (
        sign_a   : in  std_logic;
        exp_a    : in  std_logic_vector(5 downto 0);
        mant_a   : in  std_logic_vector(9 downto 0);
        sign_b   : in  std_logic;
        exp_b    : in  std_logic_vector(5 downto 0);
        mant_b   : in  std_logic_vector(9 downto 0);
        op_sub   : in  std_logic; -- '0' = ADD, '1' = SUB
        sign_res : out std_logic;
        eff_sub  : out std_logic; -- '1' = effective magnitude subtraction
        exp_lg   : out std_logic_vector(5 downto 0);
        exp_diff : out std_logic_vector(5 downto 0);
        mant_lg  : out std_logic_vector(9 downto 0);
        mant_sm  : out std_logic_vector(9 downto 0)
    );
end entity exp_compare;

architecture rtl of exp_compare is
begin

    process (sign_a, exp_a, mant_a, sign_b, exp_b, mant_b, op_sub)
        variable v_eff_sign_b : std_logic;
        variable v_mag_a      : unsigned(15 downto 0);
        variable v_mag_b      : unsigned(15 downto 0);
    begin
        v_eff_sign_b := sign_b xor op_sub;
        eff_sub      <= sign_a xor v_eff_sign_b;

        v_mag_a := unsigned(exp_a & mant_a);
        v_mag_b := unsigned(exp_b & mant_b);

        if v_mag_a >= v_mag_b then
            sign_res <= sign_a;
            exp_lg   <= exp_a;
            exp_diff <= std_logic_vector(unsigned(exp_a) - unsigned(exp_b));
            mant_lg  <= mant_a;
            mant_sm  <= mant_b;
        else
            sign_res <= v_eff_sign_b;
            exp_lg   <= exp_b;
            exp_diff <= std_logic_vector(unsigned(exp_b) - unsigned(exp_a));
            mant_lg  <= mant_b;
            mant_sm  <= mant_a;
        end if;
    end process;

end architecture rtl;
