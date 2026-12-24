--------------------------------------------------------------------------------
-- Testbench: tb_exp_compare
-- Description:
--   Self-checking testbench for exp_compare.vhd.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_exp_compare is
end entity tb_exp_compare;

architecture sim of tb_exp_compare is
    signal sign_a   : std_logic := '0';
    signal exp_a    : std_logic_vector(5 downto 0) := (others => '0');
    signal mant_a   : std_logic_vector(9 downto 0) := (others => '0');
    signal sign_b   : std_logic := '0';
    signal exp_b    : std_logic_vector(5 downto 0) := (others => '0');
    signal mant_b   : std_logic_vector(9 downto 0) := (others => '0');
    signal op_sub   : std_logic := '0';
    signal sign_res : std_logic;
    signal eff_sub  : std_logic;
    signal exp_lg   : std_logic_vector(5 downto 0);
    signal exp_diff : std_logic_vector(5 downto 0);
    signal mant_lg  : std_logic_vector(9 downto 0);
    signal mant_sm  : std_logic_vector(9 downto 0);
begin

    dut : entity work.exp_compare
        port map (
            sign_a   => sign_a,
            exp_a    => exp_a,
            mant_a   => mant_a,
            sign_b   => sign_b,
            exp_b    => exp_b,
            mant_b   => mant_b,
            op_sub   => op_sub,
            sign_res => sign_res,
            eff_sub  => eff_sub,
            exp_lg   => exp_lg,
            exp_diff => exp_diff,
            mant_lg  => mant_lg,
            mant_sm  => mant_sm
        );

    stim : process
    begin
        -- Case 1: 3.0 (exp=32, mant=1.5) - 1.0 (exp=31, mant=1.0)
        sign_a <= '0'; exp_a <= "100000"; mant_a <= "1100000000";
        sign_b <= '0'; exp_b <= "011111"; mant_b <= "1000000000";
        op_sub <= '1';
        wait for 10 ns;
        assert sign_res = '0' and eff_sub = '1' and exp_lg = "100000" and exp_diff = "000001"
               and mant_lg = "1100000000" and mant_sm = "1000000000"
            report "FAIL: Case 1 (3.0 - 1.0)" severity failure;

        -- Case 2: 1.0 - 3.0 = -2.0 (B > A)
        sign_a <= '0'; exp_a <= "011111"; mant_a <= "1000000000";
        sign_b <= '0'; exp_b <= "100000"; mant_b <= "1100000000";
        op_sub <= '1';
        wait for 10 ns;
        assert sign_res = '1' and eff_sub = '1' and exp_lg = "100000" and exp_diff = "000001"
               and mant_lg = "1100000000" and mant_sm = "1000000000"
            report "FAIL: Case 2 (1.0 - 3.0)" severity failure;

        -- Case 3: Same exp, mant_b > mant_a: 1.25 + (-1.5)
        sign_a <= '0'; exp_a <= "011111"; mant_a <= "1010000000";
        sign_b <= '1'; exp_b <= "011111"; mant_b <= "1100000000";
        op_sub <= '0';
        wait for 10 ns;
        assert sign_res = '1' and eff_sub = '1' and exp_diff = "000000"
               and mant_lg = "1100000000" and mant_sm = "1010000000"
            report "FAIL: Case 3 (same exp, mant_b > mant_a)" severity failure;

        report "PASS: tb_exp_compare all checks passed!" severity note;
        wait;
    end process;

end architecture sim;
