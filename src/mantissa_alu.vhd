--------------------------------------------------------------------------------
-- Module: mantissa_alu
-- Description:
--   Adds or subtracts the 10-bit larger significand (extended with GRS="000")
--   and the 13-bit aligned smaller significand.
--   Output mant_raw(13 downto 0):
--     bit 13      : carry-out (addition overflow into 2^1 place)
--     bits 12..3  : 10-bit significand
--     bits 2..0   : G, R, S
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity mantissa_alu is
    port (
        mant_lg         : in  std_logic_vector(9 downto 0);
        mant_sm_aligned : in  std_logic_vector(12 downto 0);
        eff_sub         : in  std_logic;
        mant_raw        : out std_logic_vector(13 downto 0);
        is_zero_res     : out std_logic
    );
end entity mantissa_alu;

architecture rtl of mantissa_alu is
begin

    process (mant_lg, mant_sm_aligned, eff_sub)
        variable v_lg  : unsigned(13 downto 0);
        variable v_sm  : unsigned(13 downto 0);
        variable v_res : unsigned(13 downto 0);
    begin
        v_lg := unsigned('0' & mant_lg & "000");
        v_sm := unsigned('0' & mant_sm_aligned);

        if eff_sub = '0' then
            v_res := v_lg + v_sm;
        else
            v_res := v_lg - v_sm;
        end if;

        mant_raw <= std_logic_vector(v_res);
        if v_res = 0 then
            is_zero_res <= '1';
        else
            is_zero_res <= '0';
        end if;
    end process;

end architecture rtl;
