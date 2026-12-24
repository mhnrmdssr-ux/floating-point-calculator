--------------------------------------------------------------------------------
-- Module: normalizer
-- Description:
--   Normalizes the 14-bit raw mantissa from mantissa_alu (or mul/div):
--   - If carry-out bit 13 is '1', shifts right by 1, updates GRS, increments exp.
--   - Otherwise shifts left by leading-zero count (LZC) of bits 12..0 and
--     decrements exp by LZC.
--   Outputs 10-bit normalized significand, 3-bit GRS, and signed 8-bit exp.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity normalizer is
    port (
        mant_raw    : in  std_logic_vector(13 downto 0);
        exp_in      : in  std_logic_vector(5 downto 0);
        is_zero_res : in  std_logic;
        mant_norm   : out std_logic_vector(9 downto 0);
        grs_out     : out std_logic_vector(2 downto 0);
        exp_norm    : out std_logic_vector(7 downto 0) -- signed 8-bit
    );
end entity normalizer;

architecture rtl of normalizer is
begin

    process (mant_raw, exp_in, is_zero_res)
        variable v_exp     : signed(7 downto 0);
        variable v_lzc     : integer range 0 to 13;
        variable v_found   : boolean;
        variable v_shifted : unsigned(12 downto 0);
        variable v_sticky  : std_logic;
    begin
        v_exp := signed("00" & exp_in);

        if is_zero_res = '1' then
            mant_norm <= (others => '0');
            grs_out   <= "000";
            exp_norm  <= (others => '0');
        elsif mant_raw(13) = '1' then
            -- Carry-out: shift right by 1
            mant_norm <= mant_raw(13 downto 4);
            v_sticky  := mant_raw(1) or mant_raw(0);
            grs_out   <= mant_raw(3) & mant_raw(2) & v_sticky;
            exp_norm  <= std_logic_vector(v_exp + 1);
        else
            -- Find leading '1' in mant_raw(12 downto 0)
            v_lzc   := 0;
            v_found := false;
            for i in 12 downto 0 loop
                if (not v_found) and (mant_raw(i) = '1') then
                    v_lzc   := 12 - i;
                    v_found := true;
                end if;
            end loop;

            if not v_found then
                mant_norm <= (others => '0');
                grs_out   <= "000";
                exp_norm  <= (others => '0');
            else
                v_shifted := shift_left(unsigned(mant_raw(12 downto 0)), v_lzc);
                mant_norm <= std_logic_vector(v_shifted(12 downto 3));
                grs_out   <= std_logic_vector(v_shifted(2 downto 0));
                exp_norm  <= std_logic_vector(v_exp - to_signed(v_lzc, 8));
            end if;
        end if;
    end process;

end architecture rtl;
