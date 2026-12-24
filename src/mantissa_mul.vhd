--------------------------------------------------------------------------------
-- Module: mantissa_mul
-- Description:
--   Multiplies two 10-bit normalized significands (1.M) and computes the
--   normalized 10-bit significand, 3-bit GRS, and signed 8-bit exponent
--   (exp_a + exp_b - 31 + norm_shift).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity mantissa_mul is
    port (
        mant_a    : in  std_logic_vector(9 downto 0);
        mant_b    : in  std_logic_vector(9 downto 0);
        exp_a     : in  std_logic_vector(5 downto 0);
        exp_b     : in  std_logic_vector(5 downto 0);
        mant_norm : out std_logic_vector(9 downto 0);
        grs_out   : out std_logic_vector(2 downto 0);
        exp_norm  : out std_logic_vector(7 downto 0) -- signed 8-bit
    );
end entity mantissa_mul;

architecture rtl of mantissa_mul is
begin

    process (mant_a, mant_b, exp_a, exp_b)
        variable v_prod   : unsigned(19 downto 0);
        variable v_exp    : signed(7 downto 0);
        variable v_sticky : std_logic;
    begin
        v_prod := unsigned(mant_a) * unsigned(mant_b);
        v_exp  := signed("00" & exp_a) + signed("00" & exp_b) - to_signed(31, 8);

        v_sticky := '0';
        if v_prod(19) = '1' then
            -- Product in [2.0, 4.0): shift right by 1 (exp + 1)
            mant_norm <= std_logic_vector(v_prod(19 downto 10));
            for i in 0 to 7 loop
                v_sticky := v_sticky or v_prod(i);
            end loop;
            grs_out  <= v_prod(9) & v_prod(8) & v_sticky;
            exp_norm <= std_logic_vector(v_exp + 1);
        else
            -- Product in [1.0, 2.0)
            mant_norm <= std_logic_vector(v_prod(18 downto 9));
            for i in 0 to 6 loop
                v_sticky := v_sticky or v_prod(i);
            end loop;
            grs_out  <= v_prod(8) & v_prod(7) & v_sticky;
            exp_norm <= std_logic_vector(v_exp);
        end if;
    end process;

end architecture rtl;
