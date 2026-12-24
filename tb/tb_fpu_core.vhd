--------------------------------------------------------------------------------
-- Testbench: tb_fpu_core
-- Description:
--   Self-checking testbench for Phase 1 fpu_core (Add & Subtract).
--   Covers all required vectors plus NaN, signed zero, rounding, overflow,
--   and underflow.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_fpu_core is
end entity tb_fpu_core;

architecture sim of tb_fpu_core is
    constant C_CLK_PERIOD : time := 10 ns;

    signal clk       : std_logic := '0';
    signal rst       : std_logic := '0';
    signal start     : std_logic := '0';
    signal op_a      : std_logic_vector(15 downto 0) := (others => '0');
    signal op_b      : std_logic_vector(15 downto 0) := (others => '0');
    signal op_sel    : std_logic_vector(1 downto 0)  := "00";
    signal done_tick : std_logic;
    signal done_flag : std_logic;
    signal result    : std_logic_vector(15 downto 0);
    signal flag_zero : std_logic;
    signal flag_inf  : std_logic;
    signal flag_nan  : std_logic;
    signal sim_done  : boolean := false;
begin

    clk <= not clk after C_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.fpu_core
        port map (
            clk       => clk,
            rst       => rst,
            start     => start,
            op_a      => op_a,
            op_b      => op_b,
            op_sel    => op_sel,
            done_tick => done_tick,
            done_flag => done_flag,
            result    => result,
            flag_zero => flag_zero,
            flag_inf  => flag_inf,
            flag_nan  => flag_nan
        );

    stim : process
        procedure run_case(
            constant a_in   : in std_logic_vector(15 downto 0);
            constant b_in   : in std_logic_vector(15 downto 0);
            constant op_in  : in std_logic_vector(1 downto 0);
            constant exp_r  : in std_logic_vector(15 downto 0);
            constant exp_z  : in std_logic;
            constant exp_i  : in std_logic;
            constant exp_n  : in std_logic;
            constant label_s : in string
        ) is
        begin
            op_a   <= a_in;
            op_b   <= b_in;
            op_sel <= op_in;
            start  <= '1';
            wait until rising_edge(clk);
            start  <= '0';

            wait until done_tick = '1';
            wait until rising_edge(clk);
            wait for 1 ns;

            assert done_flag = '1'
                report "FAIL [" & label_s & "]: done_flag not asserted" severity failure;
            assert result = exp_r
                report "FAIL [" & label_s & "]: result mismatch" severity failure;
            assert flag_zero = exp_z and flag_inf = exp_i and flag_nan = exp_n
                report "FAIL [" & label_s & "]: flag mismatch" severity failure;
        end procedure run_case;
    begin
        rst <= '1';
        wait for 3 * C_CLK_PERIOD;
        rst <= '0';
        wait until rising_edge(clk);

        -- Required Phase 1 vectors
        -- 1. 0x3F00 + 0x3F00 = 0x4100 (1.5 + 1.5 = 3.0)
        run_case(x"3F00", x"3F00", "00", x"4100", '0', '0', '0', "1.5 + 1.5 = 3.0");

        -- 2. 0x4100 - 0x3E00 = 0x4000 (3.0 - 1.0 = 2.0)
        run_case(x"4100", x"3E00", "01", x"4000", '0', '0', '0', "3.0 - 1.0 = 2.0");

        -- 3. 0x3E00 - 0x3E00 = 0x0000 (1.0 - 1.0 = +0)
        run_case(x"3E00", x"3E00", "01", x"0000", '1', '0', '0', "1.0 - 1.0 = +0");

        -- 4. +inf (0x7E00) - +inf (0x7E00) = NaN (0x7F00)
        run_case(x"7E00", x"7E00", "01", x"7F00", '0', '0', '1', "+inf - +inf = NaN");

        -- NaN input propagation
        run_case(x"7F01", x"3E00", "00", x"7F00", '0', '0', '1', "NaN + 1.0 = NaN");

        -- Signed zero: (-0) + (-0) = -0 (0x8000)
        run_case(x"8000", x"8000", "00", x"8000", '1', '0', '0', "-0 + -0 = -0");

        -- Signed zero: (-0) + (+0) = +0 (0x0000)
        run_case(x"8000", x"0000", "00", x"0000", '1', '0', '0', "-0 + +0 = +0");

        -- Rounding (tie to even): 1.0 (0x3E00) + 2^-10 (exp=21 -> 0x2A00) -> 1.0 (even LSB)
        -- exp=31 (1.0), 2^-10 has exp=21 (010101 & 000000000 = 0x2A00) -> G=1,R=0,S=0, LSB=0 -> 0x3E00
        run_case(x"3E00", x"2A00", "00", x"3E00", '0', '0', '0', "RNE tie even -> 1.0");

        -- Rounding (tie to even): (1.0 + 2^-9 = 0x3E01) + 2^-10 (0x2A00) -> 0x3E02 (odd LSB rounds up)
        run_case(x"3E01", x"2A00", "00", x"3E02", '0', '0', '0', "RNE tie odd -> +1 ulp");

        -- Overflow: max normal (E=62, M=0x1FF -> 0x7DFF) + max normal -> +inf (0x7E00)
        run_case(x"7DFF", x"7DFF", "00", x"7E00", '0', '1', '0', "Overflow -> +inf");

        -- Underflow: min normal (E=1, M=0 -> 0x0200) - (E=1, M=1 -> 0x0201) -> -2^-39 -> exp <= 0 -> -0 (0x8000)
        run_case(x"0200", x"0201", "01", x"8000", '1', '0', '0', "Underflow -> -0");

        -- Phase 2: Multiply & Divide
        -- 0x4000 * 0x4100 = 0x4300 (2.0 * 3.0 = 6.0)
        run_case(x"4000", x"4100", "10", x"4300", '0', '0', '0', "2.0 * 3.0 = 6.0");

        -- (-2.0) * 3.0 = -6.0 (0xC000 * 0x4100 = 0xC300)
        run_case(x"C000", x"4100", "10", x"C300", '0', '0', '0', "-2.0 * 3.0 = -6.0");

        -- 0.0 * +inf = NaN (0x7F00)
        run_case(x"0000", x"7E00", "10", x"7F00", '0', '0', '1', "0 * inf = NaN");

        -- Mul overflow -> +inf
        run_case(x"7C00", x"7C00", "10", x"7E00", '0', '1', '0', "Mul overflow -> +inf");

        -- Mul underflow -> +0
        run_case(x"0400", x"0400", "10", x"0000", '1', '0', '0', "Mul underflow -> +0");

        -- Divide: 6.0 / 3.0 = 2.0 (0x4300 / 0x4100 = 0x4000)
        run_case(x"4300", x"4100", "11", x"4000", '0', '0', '0', "6.0 / 3.0 = 2.0");

        -- Divide by zero: 2.0 / 0.0 = +inf (0x7E00)
        run_case(x"4000", x"0000", "11", x"7E00", '0', '1', '0', "2.0 / 0.0 = +inf");

        -- 0.0 / 0.0 = NaN (0x7F00)
        run_case(x"0000", x"0000", "11", x"7F00", '0', '0', '1', "0 / 0 = NaN");

        report "PASS: tb_fpu_core all Phase 1 & Phase 2 checks passed!" severity note;
        sim_done <= true;
        wait;
    end process;

end architecture sim;
