--------------------------------------------------------------------------------
-- Testbench: tb_unpack_detect
-- Description:
--   Self-checking testbench for unpack_detect.vhd.
--   Tests +0, -0, subnormal-as-zero, normal numbers, +inf, -inf, and NaN.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_unpack_detect is
end entity tb_unpack_detect;

architecture sim of tb_unpack_detect is
    signal fp_in    : std_logic_vector(15 downto 0) := (others => '0');
    signal sign_out : std_logic;
    signal exp_out  : std_logic_vector(5 downto 0);
    signal mant_out : std_logic_vector(9 downto 0);
    signal is_zero  : std_logic;
    signal is_inf   : std_logic;
    signal is_nan   : std_logic;
begin

    dut : entity work.unpack_detect
        port map (
            fp_in    => fp_in,
            sign_out => sign_out,
            exp_out  => exp_out,
            mant_out => mant_out,
            is_zero  => is_zero,
            is_inf   => is_inf,
            is_nan   => is_nan
        );

    stim : process
    begin
        -- +0 (0x0000)
        fp_in <= x"0000";
        wait for 10 ns;
        assert sign_out = '0' and is_zero = '1' and is_inf = '0' and is_nan = '0' and mant_out = "0000000000"
            report "FAIL: +0 unpack" severity failure;

        -- -0 (0x8000)
        fp_in <= x"8000";
        wait for 10 ns;
        assert sign_out = '1' and is_zero = '1' and is_inf = '0' and is_nan = '0'
            report "FAIL: -0 unpack" severity failure;

        -- Subnormal treated as zero (0x0055 -> exp=0, frac=0x055)
        fp_in <= x"0055";
        wait for 10 ns;
        assert is_zero = '1' and is_inf = '0' and is_nan = '0' and mant_out = "0000000000"
            report "FAIL: Subnormal should be treated as zero" severity failure;

        -- Normal: 1.5 = 0x3F00 (S=0, E=31=011111, M=100000000 -> 1.100000000)
        fp_in <= x"3F00";
        wait for 10 ns;
        assert sign_out = '0' and exp_out = "011111" and mant_out = "1100000000"
               and is_zero = '0' and is_inf = '0' and is_nan = '0'
            report "FAIL: 1.5 (0x3F00) unpack" severity failure;

        -- +inf (0x7E00)
        fp_in <= x"7E00";
        wait for 10 ns;
        assert sign_out = '0' and is_inf = '1' and is_zero = '0' and is_nan = '0'
            report "FAIL: +inf unpack" severity failure;

        -- -inf (0xFE00)
        fp_in <= x"FE00";
        wait for 10 ns;
        assert sign_out = '1' and is_inf = '1' and is_zero = '0' and is_nan = '0'
            report "FAIL: -inf unpack" severity failure;

        -- Canonical NaN (0x7F00)
        fp_in <= x"7F00";
        wait for 10 ns;
        assert is_nan = '1' and is_inf = '0' and is_zero = '0'
            report "FAIL: NaN (0x7F00) unpack" severity failure;

        report "PASS: tb_unpack_detect all checks passed!" severity note;
        wait;
    end process;

end architecture sim;
