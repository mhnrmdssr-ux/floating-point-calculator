--------------------------------------------------------------------------------
-- Testbench: tb_align_shifter
-- Description:
--   Self-checking testbench for align_shifter.vhd.
--   Verifies shift=0, shift=1,2,3 (G/R/S boundary), and large shifts (>=12).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_align_shifter is
end entity tb_align_shifter;

architecture sim of tb_align_shifter is
    signal mant_in      : std_logic_vector(9 downto 0) := (others => '0');
    signal exp_diff     : std_logic_vector(5 downto 0) := (others => '0');
    signal mant_aligned : std_logic_vector(12 downto 0);
begin

    dut : entity work.align_shifter
        port map (
            mant_in      => mant_in,
            exp_diff     => exp_diff,
            mant_aligned => mant_aligned
        );

    stim : process
    begin
        -- Shift 0
        mant_in  <= "1000000001";
        exp_diff <= "000000";
        wait for 10 ns;
        assert mant_aligned = "1000000001000"
            report "FAIL: shift 0" severity failure;

        -- Shift 1: LSB '1' moves into G (bit 2)
        exp_diff <= "000001";
        wait for 10 ns;
        assert mant_aligned = "0100000000100"
            report "FAIL: shift 1" severity failure;

        -- Shift 2: LSB '1' moves into R (bit 1)
        exp_diff <= "000010";
        wait for 10 ns;
        assert mant_aligned = "0010000000010"
            report "FAIL: shift 2" severity failure;

        -- Shift 3: LSB '1' moves into S (bit 0)
        exp_diff <= "000011";
        wait for 10 ns;
        assert mant_aligned = "0001000000001"
            report "FAIL: shift 3" severity failure;

        -- Shift 15 (large shift): all 0s except S = 1
        exp_diff <= "001111";
        wait for 10 ns;
        assert mant_aligned = "0000000000001"
            report "FAIL: shift 15 sticky" severity failure;

        -- Zero mantissa with large shift -> all 0s including S=0
        mant_in  <= "0000000000";
        exp_diff <= "001111";
        wait for 10 ns;
        assert mant_aligned = "0000000000000"
            report "FAIL: shift 15 zero mantissa" severity failure;

        report "PASS: tb_align_shifter all checks passed!" severity note;
        wait;
    end process;

end architecture sim;
