--------------------------------------------------------------------------------
-- Testbench: tb_mantissa_mul
-- Description:
--   Self-checking testbench for mantissa_mul.vhd.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_mantissa_mul is
end entity tb_mantissa_mul;

architecture sim of tb_mantissa_mul is
    signal mant_a    : std_logic_vector(9 downto 0) := (others => '0');
    signal mant_b    : std_logic_vector(9 downto 0) := (others => '0');
    signal exp_a     : std_logic_vector(5 downto 0) := (others => '0');
    signal exp_b     : std_logic_vector(5 downto 0) := (others => '0');
    signal mant_norm : std_logic_vector(9 downto 0);
    signal grs_out   : std_logic_vector(2 downto 0);
    signal exp_norm  : std_logic_vector(7 downto 0);
begin

    dut : entity work.mantissa_mul
        port map (
            mant_a    => mant_a,
            mant_b    => mant_b,
            exp_a     => exp_a,
            exp_b     => exp_b,
            mant_norm => mant_norm,
            grs_out   => grs_out,
            exp_norm  => exp_norm
        );

    stim : process
    begin
        -- 2.0 * 3.0 = 6.0 (exp=32, mant=1.0) * (exp=32, mant=1.5) -> exp=33, mant=1.5
        mant_a <= "1000000000"; exp_a <= "100000";
        mant_b <= "1100000000"; exp_b <= "100000";
        wait for 10 ns;
        assert mant_norm = "1100000000" and grs_out = "000" and signed(exp_norm) = 33
            report "FAIL: 2.0 * 3.0" severity failure;

        -- 1.5 * 1.5 = 2.25 = 1.125 * 2^1 -> prod(19)=1 -> exp=32, mant=1.001000000
        mant_a <= "1100000000"; exp_a <= "011111";
        mant_b <= "1100000000"; exp_b <= "011111";
        wait for 10 ns;
        assert mant_norm = "1001000000" and grs_out = "000" and signed(exp_norm) = 32
            report "FAIL: 1.5 * 1.5" severity failure;

        report "PASS: tb_mantissa_mul all checks passed!" severity note;
        wait;
    end process;

end architecture sim;
