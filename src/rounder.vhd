--------------------------------------------------------------------------------
-- Module: rounder
-- Description:
--   Implements IEEE-style Round-to-Nearest-Even (RNE) using Guard (G),
--   Round (R), and Sticky (S) bits. Handles mantissa rounding overflow by
--   renormalizing right and incrementing the signed 8-bit exponent.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity rounder is
    port (
        mant_in  : in  std_logic_vector(9 downto 0);
        grs_in   : in  std_logic_vector(2 downto 0); -- G & R & S
        exp_in   : in  std_logic_vector(7 downto 0); -- signed 8-bit
        mant_out : out std_logic_vector(9 downto 0);
        exp_out  : out std_logic_vector(7 downto 0)  -- signed 8-bit
    );
end entity rounder;

architecture rtl of rounder is
begin

    process (mant_in, grs_in, exp_in)
        variable v_g        : std_logic;
        variable v_r        : std_logic;
        variable v_s        : std_logic;
        variable v_lsb      : std_logic;
        variable v_round_up : std_logic;
        variable v_sum      : unsigned(10 downto 0);
    begin
        v_g   := grs_in(2);
        v_r   := grs_in(1);
        v_s   := grs_in(0);
        v_lsb := mant_in(0);

        -- Round-to-nearest-even condition
        v_round_up := v_g and (v_r or v_s or v_lsb);

        if v_round_up = '1' then
            v_sum := unsigned('0' & mant_in) + 1;
            if v_sum(10) = '1' then
                -- Mantissa overflowed 1.111111111 -> 10.000000000
                mant_out <= std_logic_vector(v_sum(10 downto 1));
                exp_out  <= std_logic_vector(signed(exp_in) + 1);
            else
                mant_out <= std_logic_vector(v_sum(9 downto 0));
                exp_out  <= exp_in;
            end if;
        else
            mant_out <= mant_in;
            exp_out  <= exp_in;
        end if;
    end process;

end architecture rtl;
