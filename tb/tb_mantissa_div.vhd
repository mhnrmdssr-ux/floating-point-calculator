--------------------------------------------------------------------------------
-- Testbench: tb_mantissa_div
-- Description:
--   Self-checking testbench for mantissa_div.vhd.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_mantissa_div is
end entity tb_mantissa_div;

architecture sim of tb_mantissa_div is
    constant C_CLK_PERIOD : time := 10 ns;

    signal clk       : std_logic := '0';
    signal rst       : std_logic := '0';
    signal start     : std_logic := '0';
    signal mant_a    : std_logic_vector(9 downto 0) := (others => '0');
    signal mant_b    : std_logic_vector(9 downto 0) := (others => '0');
    signal exp_a     : std_logic_vector(5 downto 0) := (others => '0');
    signal exp_b     : std_logic_vector(5 downto 0) := (others => '0');
    signal done      : std_logic;
    signal mant_norm : std_logic_vector(9 downto 0);
    signal grs_out   : std_logic_vector(2 downto 0);
    signal exp_norm  : std_logic_vector(7 downto 0);
    signal sim_done  : boolean := false;
begin

    clk <= not clk after C_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.mantissa_div
        port map (
            clk       => clk,
            rst       => rst,
            start     => start,
            mant_a    => mant_a,
            mant_b    => mant_b,
            exp_a     => exp_a,
            exp_b     => exp_b,
            done      => done,
            mant_norm => mant_norm,
            grs_out   => grs_out,
            exp_norm  => exp_norm
        );

    stim : process
    begin
        rst <= '1';
        wait for 3 * C_CLK_PERIOD;
        rst <= '0';
        wait until rising_edge(clk);

        -- 1. 3.0 / 2.0 = 1.5 -> exp=31, mant=1100000000, grs=000
        mant_a <= "1100000000"; exp_a <= "100000";
        mant_b <= "1000000000"; exp_b <= "100000";
        start  <= '1';
        wait until rising_edge(clk);
        start  <= '0';
        wait until done = '1';
        wait for 1 ns;
        assert mant_norm = "1100000000" and grs_out = "000" and signed(exp_norm) = 31
            report "FAIL: 3.0 / 2.0" severity failure;

        -- 2. 2.0 / 3.0 = 1.333... * 2^-1 -> exp=30, mant=1010101010, grs=101
        wait until rising_edge(clk);
        mant_a <= "1000000000"; exp_a <= "100000";
        mant_b <= "1100000000"; exp_b <= "100000";
        start  <= '1';
        wait until rising_edge(clk);
        start  <= '0';
        wait until done = '1';
        wait for 1 ns;
        assert mant_norm = "1010101010" and grs_out = "101" and signed(exp_norm) = 30
            report "FAIL: 2.0 / 3.0" severity failure;

        report "PASS: tb_mantissa_div all checks passed!" severity note;
        sim_done <= true;
        wait;
    end process;

end architecture sim;
