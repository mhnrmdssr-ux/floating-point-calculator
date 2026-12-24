--------------------------------------------------------------------------------
-- Module: packer
-- Description:
--   Packs sign, signed 8-bit exponent, and 10-bit significand into the 16-bit
--   floating-point format (1 sign, 6 exp excess-31, 9 mantissa).
--   Handles special-case overrides (NaN -> 0x7F00, Inf, Zero),
--   overflow (exp >= 63 -> Inf), and underflow (exp <= 0 -> Zero).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity packer is
    port (
        sign_in        : in  std_logic;
        exp_in         : in  std_logic_vector(7 downto 0); -- signed 8-bit
        mant_in        : in  std_logic_vector(9 downto 0);
        is_zero_res    : in  std_logic;
        force_nan      : in  std_logic;
        force_inf      : in  std_logic;
        force_zero     : in  std_logic;
        force_sign     : in  std_logic;
        use_force_sign : in  std_logic;
        fp_out         : out std_logic_vector(15 downto 0);
        flag_zero      : out std_logic;
        flag_inf       : out std_logic;
        flag_nan       : out std_logic
    );
end entity packer;

architecture rtl of packer is
    constant C_CANON_NAN : std_logic_vector(15 downto 0) := x"7F00";
begin

    process (sign_in, exp_in, mant_in, is_zero_res,
             force_nan, force_inf, force_zero, force_sign, use_force_sign)
        variable v_sign : std_logic;
        variable v_exp  : signed(7 downto 0);
    begin
        if use_force_sign = '1' then
            v_sign := force_sign;
        else
            v_sign := sign_in;
        end if;
        v_exp := signed(exp_in);

        fp_out    <= (others => '0');
        flag_zero <= '0';
        flag_inf  <= '0';
        flag_nan  <= '0';

        if force_nan = '1' then
            fp_out   <= C_CANON_NAN;
            flag_nan <= '1';
        elsif force_inf = '1' then
            fp_out   <= v_sign & "111111" & "000000000";
            flag_inf <= '1';
        elsif (force_zero = '1') or (is_zero_res = '1') then
            fp_out    <= v_sign & "000000" & "000000000";
            flag_zero <= '1';
        elsif v_exp >= 63 then
            -- Overflow -> Infinity
            fp_out   <= v_sign & "111111" & "000000000";
            flag_inf <= '1';
        elsif v_exp <= 0 then
            -- Underflow -> Zero
            fp_out    <= v_sign & "000000" & "000000000";
            flag_zero <= '1';
        else
            -- Normal
            fp_out <= v_sign & std_logic_vector(v_exp(5 downto 0)) & mant_in(8 downto 0);
        end if;
    end process;

end architecture rtl;
