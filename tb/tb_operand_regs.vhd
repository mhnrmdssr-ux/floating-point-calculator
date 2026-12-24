--------------------------------------------------------------------------------
-- Testbench: tb_operand_regs
-- Description:
--   Self-checking testbench for operand_regs.vhd.
--   Verifies loading A and B, cycling op_sel in Phase 1 mode, and display mux.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_operand_regs is
end entity tb_operand_regs;

architecture sim of tb_operand_regs is
    constant C_CLK_PERIOD : time := 10 ns;

    signal clk            : std_logic := '0';
    signal rst            : std_logic := '0';
    signal sw_in          : std_logic_vector(15 downto 0) := (others => '0');
    signal load_a_pulse   : std_logic := '0';
    signal load_b_pulse   : std_logic := '0';
    signal op_cycle_pulse : std_logic := '0';
    signal fpu_done_pulse : std_logic := '0';
    signal fpu_result     : std_logic_vector(15 downto 0) := (others => '0');
    signal op_a           : std_logic_vector(15 downto 0);
    signal op_b           : std_logic_vector(15 downto 0);
    signal op_sel         : std_logic_vector(1 downto 0);
    signal disp_val       : std_logic_vector(15 downto 0);
    signal sim_done       : boolean := false;
begin

    clk <= not clk after C_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.operand_regs
        generic map (
            G_ENABLE_PHASE2 => false
        )
        port map (
            clk            => clk,
            rst            => rst,
            sw_in          => sw_in,
            load_a_pulse   => load_a_pulse,
            load_b_pulse   => load_b_pulse,
            op_cycle_pulse => op_cycle_pulse,
            fpu_done_pulse => fpu_done_pulse,
            fpu_result     => fpu_result,
            op_a           => op_a,
            op_b           => op_b,
            op_sel         => op_sel,
            disp_val       => disp_val
        );

    stim : process
    begin
        rst <= '1';
        wait for 2 * C_CLK_PERIOD;
        rst <= '0';
        wait until rising_edge(clk);
        wait for 1 ns;
        assert op_a = x"0000" and op_b = x"0000" and op_sel = "00" and disp_val = x"0000"
            report "FAIL: Reset state mismatch" severity failure;

        -- Load A = 0x3F00
        sw_in        <= x"3F00";
        load_a_pulse <= '1';
        wait until rising_edge(clk);
        load_a_pulse <= '0';
        wait for 1 ns;
        assert op_a = x"3F00" and disp_val = x"3F00"
            report "FAIL: Load A mismatch" severity failure;

        -- Load B = 0x3E00
        sw_in        <= x"3E00";
        load_b_pulse <= '1';
        wait until rising_edge(clk);
        load_b_pulse <= '0';
        wait for 1 ns;
        assert op_b = x"3E00" and disp_val = x"3E00"
            report "FAIL: Load B mismatch" severity failure;

        -- Cycle op (00 -> 01 -> 00 in Phase 1)
        op_cycle_pulse <= '1';
        wait until rising_edge(clk);
        op_cycle_pulse <= '0';
        wait for 1 ns;
        assert op_sel = "01" report "FAIL: Expected op_sel = 01" severity failure;

        op_cycle_pulse <= '1';
        wait until rising_edge(clk);
        op_cycle_pulse <= '0';
        wait for 1 ns;
        assert op_sel = "00" report "FAIL: Expected op_sel = 00" severity failure;

        -- Latch FPU result = 0x4100
        fpu_result     <= x"4100";
        fpu_done_pulse <= '1';
        wait until rising_edge(clk);
        fpu_done_pulse <= '0';
        wait for 1 ns;
        assert disp_val = x"4100" report "FAIL: Expected disp_val = 0x4100" severity failure;

        report "PASS: tb_operand_regs all checks passed!" severity note;
        sim_done <= true;
        wait;
    end process;

end architecture sim;
