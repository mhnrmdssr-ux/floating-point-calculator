--------------------------------------------------------------------------------
-- Testbench: tb_mantissa_alu
-- Description:
--   Self-checking testbench for mantissa_alu.vhd.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_mantissa_alu is
end entity tb_mantissa_alu;

architecture sim of tb_mantissa_alu is
    signal mant_lg         : std_logic_vector(9 downto 0) := (others => '0');
    signal mant_sm_aligned : std_logic_vector(12 downto 0) := (others => '0');
    signal eff_sub         : std_logic := '0';
    signal mant_raw        : std_logic_vector(13 downto 0);
    signal is_zero_res     : std_logic;
begin

    dut : entity work.mantissa_alu
        port map (
            mant_lg         => mant_lg,
            mant_sm_aligned => mant_sm_aligned,
            eff_sub         => eff_sub,
            mant_raw        => mant_raw,
            is_zero_res     => is_zero_res
        );

    stim : process
    begin
        -- 1.5 + 1.5 = 3.0 -> "1100000000" + "1100000000000" = "11000000000000" (carry=1)
        mant_lg         <= "1100000000";
        mant_sm_aligned <= "1100000000000";
        eff_sub         <= '0';
        wait for 10 ns;
        assert mant_raw = "11000000000000" and is_zero_res = '0'
            report "FAIL: 1.5 + 1.5" severity failure;

        -- 1.0 - 1.0 = 0
        mant_lg         <= "1000000000";
        mant_sm_aligned <= "1000000000000";
        eff_sub         <= '1';
        wait for 10 ns;
        assert mant_raw = "00000000000000" and is_zero_res = '1'
            report "FAIL: 1.0 - 1.0" severity failure;

        -- Subtraction with GRS borrow: 1.000000000 - 0.000000000_001 (S=1)
        mant_lg         <= "1000000000";
        mant_sm_aligned <= "0000000000001";
        eff_sub         <= '1';
        wait for 10 ns;
        assert mant_raw = "00111111111111" and is_zero_res = '0'
            report "FAIL: subtraction with GRS borrow" severity failure;

        report "PASS: tb_mantissa_alu all checks passed!" severity note;
        wait;
    end process;

end architecture sim;
