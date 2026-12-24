--------------------------------------------------------------------------------
-- Testbench: tb_normalizer
-- Description:
--   Self-checking testbench for normalizer.vhd.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_normalizer is
end entity tb_normalizer;

architecture sim of tb_normalizer is
    signal mant_raw    : std_logic_vector(13 downto 0) := (others => '0');
    signal exp_in      : std_logic_vector(5 downto 0) := (others => '0');
    signal is_zero_res : std_logic := '0';
    signal mant_norm   : std_logic_vector(9 downto 0);
    signal grs_out     : std_logic_vector(2 downto 0);
    signal exp_norm    : std_logic_vector(7 downto 0);
begin

    dut : entity work.normalizer
        port map (
            mant_raw    => mant_raw,
            exp_in      => exp_in,
            is_zero_res => is_zero_res,
            mant_norm   => mant_norm,
            grs_out     => grs_out,
            exp_norm    => exp_norm
        );

    stim : process
    begin
        -- 1. Carry-out (1.5 + 1.5 = 3.0): mant_raw = 11000000000000, exp=31 -> exp=32, mant=1100000000
        mant_raw    <= "11000000000000";
        exp_in      <= "011111"; -- 31
        is_zero_res <= '0';
        wait for 10 ns;
        assert mant_norm = "1100000000" and grs_out = "000" and signed(exp_norm) = 32
            report "FAIL: Carry-out norm" severity failure;

        -- 2. Carry-out with sticky preservation
        mant_raw    <= "10000000001101"; -- bit3=1(G), bit2=1(R), bit1=0, bit0=1 -> S=1
        exp_in      <= "011111";
        is_zero_res <= '0';
        wait for 10 ns;
        assert mant_norm = "1000000000" and grs_out = "111" and signed(exp_norm) = 32
            report "FAIL: Carry-out GRS" severity failure;

        -- 3. Cancellation left-shift by 2: 00010000000000, exp=31 -> exp=29, mant=1000000000
        mant_raw    <= "00010000000000";
        exp_in      <= "011111";
        is_zero_res <= '0';
        wait for 10 ns;
        assert mant_norm = "1000000000" and grs_out = "000" and signed(exp_norm) = 29
            report "FAIL: Left-shift by 2" severity failure;

        -- 4. Zero result
        mant_raw    <= (others => '0');
        exp_in      <= "011111";
        is_zero_res <= '1';
        wait for 10 ns;
        assert mant_norm = "0000000000" and signed(exp_norm) = 0
            report "FAIL: Zero result" severity failure;

        report "PASS: tb_normalizer all checks passed!" severity note;
        wait;
    end process;

end architecture sim;
