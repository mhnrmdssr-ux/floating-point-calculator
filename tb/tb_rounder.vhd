--------------------------------------------------------------------------------
-- Testbench: tb_rounder
-- Description:
--   Self-checking testbench for rounder.vhd.
--   Verifies truncate, >0.5 round up, tie-to-even (both odd and even LSB),
--   and rounding carry-out incrementing the exponent.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_rounder is
end entity tb_rounder;

architecture sim of tb_rounder is
    signal mant_in  : std_logic_vector(9 downto 0) := (others => '0');
    signal grs_in   : std_logic_vector(2 downto 0) := (others => '0');
    signal exp_in   : std_logic_vector(7 downto 0) := (others => '0');
    signal mant_out : std_logic_vector(9 downto 0);
    signal exp_out  : std_logic_vector(7 downto 0);
begin

    dut : entity work.rounder
        port map (
            mant_in  => mant_in,
            grs_in   => grs_in,
            exp_in   => exp_in,
            mant_out => mant_out,
            exp_out  => exp_out
        );

    stim : process
    begin
        exp_in <= std_logic_vector(to_signed(31, 8));

        -- 1. G=0, R=1, S=1 -> truncate
        mant_in <= "1000000001";
        grs_in  <= "011";
        wait for 10 ns;
        assert mant_out = "1000000001" and signed(exp_out) = 31
            report "FAIL: G=0 truncate" severity failure;

        -- 2. Tie (G=1, R=0, S=0) with even LSB (0) -> truncate
        mant_in <= "1000000000";
        grs_in  <= "100";
        wait for 10 ns;
        assert mant_out = "1000000000" and signed(exp_out) = 31
            report "FAIL: Tie even LSB" severity failure;

        -- 3. Tie (G=1, R=0, S=0) with odd LSB (1) -> round up
        mant_in <= "1000000001";
        grs_in  <= "100";
        wait for 10 ns;
        assert mant_out = "1000000010" and signed(exp_out) = 31
            report "FAIL: Tie odd LSB" severity failure;

        -- 4. G=1, R=0, S=1 with even LSB -> round up
        mant_in <= "1000000000";
        grs_in  <= "101";
        wait for 10 ns;
        assert mant_out = "1000000001" and signed(exp_out) = 31
            report "FAIL: >0.5 round up" severity failure;

        -- 5. Rounding overflow: 1111111111 + 1 -> 1000000000, exp + 1
        mant_in <= "1111111111";
        grs_in  <= "110";
        wait for 10 ns;
        assert mant_out = "1000000000" and signed(exp_out) = 32
            report "FAIL: Rounding overflow" severity failure;

        report "PASS: tb_rounder all checks passed!" severity note;
        wait;
    end process;

end architecture sim;
