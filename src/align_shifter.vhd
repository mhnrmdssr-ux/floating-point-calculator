--------------------------------------------------------------------------------
-- Module: align_shifter
-- Description:
--   Right-shifts the smaller 10-bit significand by exp_diff (0..63) and
--   appends Guard (G), Round (R), and Sticky (S) bits into a 13-bit vector:
--     mant_aligned(12 downto 3) : aligned 10-bit significand
--     mant_aligned(2)           : Guard (G)
--     mant_aligned(1)           : Round (R)
--     mant_aligned(0)           : Sticky (S)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity align_shifter is
    port (
        mant_in      : in  std_logic_vector(9 downto 0);
        exp_diff     : in  std_logic_vector(5 downto 0);
        mant_aligned : out std_logic_vector(12 downto 0)
    );
end entity align_shifter;

architecture rtl of align_shifter is
begin

    process (mant_in, exp_diff)
        variable v_shift  : integer range 0 to 63;
        variable v_ext    : unsigned(11 downto 0); -- mant_in & G & R
        variable v_sticky : std_logic;
    begin
        v_shift  := to_integer(unsigned(exp_diff));
        v_ext    := unsigned(mant_in & "00");
        v_sticky := '0';

        if v_shift = 0 then
            mant_aligned <= mant_in & "000";
        elsif v_shift >= 12 then
            if unsigned(mant_in) /= 0 then
                v_sticky := '1';
            else
                v_sticky := '0';
            end if;
            mant_aligned <= (12 downto 1 => '0') & v_sticky;
        else
            -- Shift mant_in & "00" right by v_shift for bits [12:1]
            v_ext := shift_right(v_ext, v_shift);
            -- Sticky = OR of all bits shifted past R (bits 0 .. v_shift-3 of mant_in)
            if v_shift >= 3 then
                for i in 0 to 9 loop
                    if i <= (v_shift - 3) then
                        v_sticky := v_sticky or mant_in(i);
                    end if;
                end loop;
            end if;
            mant_aligned <= std_logic_vector(v_ext) & v_sticky;
        end if;
    end process;

end architecture rtl;
