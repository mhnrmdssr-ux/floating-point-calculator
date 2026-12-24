--------------------------------------------------------------------------------
-- Testbench: tb_seven_seg_driver
-- Description:
--   Self-checking testbench for seven_seg_driver.vhd.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_seven_seg_driver is
end entity tb_seven_seg_driver;

architecture sim of tb_seven_seg_driver is
    constant C_CLK_PERIOD : time := 10 ns;

    signal clk      : std_logic := '0';
    signal rst      : std_logic := '0';
    signal disp_val : std_logic_vector(15 downto 0) := x"4100";
    signal op_sel   : std_logic_vector(1 downto 0)  := "00";
    signal an       : std_logic_vector(7 downto 0);
    signal seg      : std_logic_vector(6 downto 0);
    signal dp       : std_logic;
    signal sim_done : boolean := false;
begin

    clk <= not clk after C_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.seven_seg_driver
        generic map (
            G_REFRESH_BITS => 3
        )
        port map (
            clk      => clk,
            rst      => rst,
            disp_val => disp_val,
            op_sel   => op_sel,
            an       => an,
            seg      => seg,
            dp       => dp
        );

    stim : process
        variable seen_an0 : boolean := false;
        variable seen_an3 : boolean := false;
        variable seen_an7 : boolean := false;
    begin
        rst <= '1';
        wait for 2 * C_CLK_PERIOD;
        rst <= '0';

        for i in 0 to 7 loop
            wait for 1 ns;
            if an = "11111110" then
                assert seg = "1000000" report "FAIL: AN0 should show '0'" severity failure;
                seen_an0 := true;
            elsif an = "11110111" then
                assert seg = "0011001" report "FAIL: AN3 should show '4'" severity failure;
                seen_an3 := true;
            elsif an = "01111111" then
                assert seg = "0001000" report "FAIL: AN7 should show 'A'" severity failure;
                seen_an7 := true;
            end if;
            wait until rising_edge(clk);
        end loop;

        assert seen_an0 and seen_an3 and seen_an7
            report "FAIL: Not all expected digits were scanned" severity failure;

        report "PASS: tb_seven_seg_driver all checks passed!" severity note;
        sim_done <= true;
        wait;
    end process;

end architecture sim;
