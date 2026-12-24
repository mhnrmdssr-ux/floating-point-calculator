--------------------------------------------------------------------------------
-- Testbench: tb_debouncer
-- Description:
--   Self-checking testbench for debouncer.vhd.
--   Verifies reset, bounce rejection, single-cycle one-pulse on press,
--   and no spurious pulses while held or released.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_debouncer is
end entity tb_debouncer;

architecture sim of tb_debouncer is
    constant C_CLK_PERIOD : time := 10 ns;
    constant C_DEB_CYCLES : positive := 4;

    signal clk       : std_logic := '0';
    signal rst       : std_logic := '0';
    signal btn_in    : std_logic := '0';
    signal btn_level : std_logic;
    signal btn_pulse : std_logic;
    signal sim_done  : boolean := false;
begin

    clk <= not clk after C_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.debouncer
        generic map (
            G_DEBOUNCE_CYCLES => C_DEB_CYCLES
        )
        port map (
            clk       => clk,
            rst       => rst,
            btn_in    => btn_in,
            btn_level => btn_level,
            btn_pulse => btn_pulse
        );

    stim : process
        variable pulse_count : integer := 0;
    begin
        -- 1. Synchronous reset
        rst    <= '1';
        btn_in <= '0';
        wait for 3 * C_CLK_PERIOD;
        rst <= '0';
        wait for 2 * C_CLK_PERIOD;
        assert btn_level = '0' and btn_pulse = '0'
            report "FAIL: Expected 0 after reset" severity failure;

        -- 2. Short bounce glitch (2 cycles) must be ignored
        btn_in <= '1';
        wait for 2 * C_CLK_PERIOD;
        btn_in <= '0';
        wait for 6 * C_CLK_PERIOD;
        assert btn_level = '0' and btn_pulse = '0'
            report "FAIL: Short glitch should not trigger debouncer" severity failure;

        -- 3. Valid button press (held for 10 cycles) -> exactly 1 pulse
        pulse_count := 0;
        btn_in <= '1';
        for i in 1 to 12 loop
            wait until rising_edge(clk);
            wait for 1 ns;
            if btn_pulse = '1' then
                pulse_count := pulse_count + 1;
            end if;
        end loop;
        assert pulse_count = 1
            report "FAIL: Expected exactly 1 pulse on valid press" severity failure;
        assert btn_level = '1'
            report "FAIL: Expected btn_level = 1 while held" severity failure;

        -- 4. Release with bounce -> no pulse on release
        btn_in <= '0';
        wait for 2 * C_CLK_PERIOD;
        btn_in <= '1';
        wait for 1 * C_CLK_PERIOD;
        btn_in <= '0';
        for i in 1 to 10 loop
            wait until rising_edge(clk);
            wait for 1 ns;
            assert btn_pulse = '0'
                report "FAIL: Unexpected pulse during/after release" severity failure;
        end loop;
        assert btn_level = '0'
            report "FAIL: Expected btn_level = 0 after release" severity failure;

        report "PASS: tb_debouncer all checks passed!" severity note;
        sim_done <= true;
        wait;
    end process;

end architecture sim;
