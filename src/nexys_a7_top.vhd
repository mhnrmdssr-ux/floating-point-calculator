--------------------------------------------------------------------------------
-- Module: nexys_a7_top
-- Description:
--   Top-level entity for the 16-bit Floating-Point Calculator on the
--   Digilent Nexys A7-100T (xc7a100tcsg324-1).
--   Single 100 MHz clock (CLK100MHZ), active-low CPU_RESETN synchronized to
--   synchronous active-high reset.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity nexys_a7_top is
    generic (
        G_DEBOUNCE_CYCLES : positive := 1000000; -- 10 ms at 100 MHz
        G_REFRESH_BITS    : positive := 19;      -- ~1.5 kHz 7-seg mux at 100 MHz
        G_ENABLE_PHASE2   : boolean  := false
    );
    port (
        CLK100MHZ  : in  std_logic;
        CPU_RESETN : in  std_logic;
        SW         : in  std_logic_vector(15 downto 0);
        BTNL       : in  std_logic;
        BTNR       : in  std_logic;
        BTNU       : in  std_logic;
        BTNC       : in  std_logic;
        LED        : out std_logic_vector(3 downto 0); -- 3:NaN, 2:Inf, 1:Zero, 0:Done
        AN         : out std_logic_vector(7 downto 0);
        CA         : out std_logic;
        CB         : out std_logic;
        CC         : out std_logic;
        CD         : out std_logic;
        CE         : out std_logic;
        CF         : out std_logic;
        CG         : out std_logic;
        DP         : out std_logic
    );
end entity nexys_a7_top;

architecture rtl of nexys_a7_top is
    -- Synchronized active-high reset
    signal rst_sync_0 : std_logic := '1';
    signal rst_sync_1 : std_logic := '1';
    signal rst        : std_logic := '1';

    -- Debounced one-pulse button signals
    signal pulse_a     : std_logic;
    signal pulse_b     : std_logic;
    signal pulse_op    : std_logic;
    signal pulse_start : std_logic;

    -- Operand registers & display mux
    signal op_a     : std_logic_vector(15 downto 0);
    signal op_b     : std_logic_vector(15 downto 0);
    signal op_sel   : std_logic_vector(1 downto 0);
    signal disp_val : std_logic_vector(15 downto 0);

    -- FPU core signals
    signal fpu_done_tick : std_logic;
    signal fpu_done_flag : std_logic;
    signal fpu_result    : std_logic_vector(15 downto 0);
    signal fpu_zero      : std_logic;
    signal fpu_inf       : std_logic;
    signal fpu_nan       : std_logic;

    -- 7-segment cathode bus (g,f,e,d,c,b,a)
    signal seg_bus : std_logic_vector(6 downto 0);
begin

    -- Synchronize active-low CPU_RESETN into synchronous active-high rst
    process (CLK100MHZ)
    begin
        if rising_edge(CLK100MHZ) then
            rst_sync_0 <= not CPU_RESETN;
            rst_sync_1 <= rst_sync_0;
            rst        <= rst_sync_1;
        end if;
    end process;

    u_db_btnl : entity work.debouncer
        generic map (G_DEBOUNCE_CYCLES => G_DEBOUNCE_CYCLES)
        port map (clk => CLK100MHZ, rst => rst, btn_in => BTNL, btn_level => open, btn_pulse => pulse_a);

    u_db_btnr : entity work.debouncer
        generic map (G_DEBOUNCE_CYCLES => G_DEBOUNCE_CYCLES)
        port map (clk => CLK100MHZ, rst => rst, btn_in => BTNR, btn_level => open, btn_pulse => pulse_b);

    u_db_btnu : entity work.debouncer
        generic map (G_DEBOUNCE_CYCLES => G_DEBOUNCE_CYCLES)
        port map (clk => CLK100MHZ, rst => rst, btn_in => BTNU, btn_level => open, btn_pulse => pulse_op);

    u_db_btnc : entity work.debouncer
        generic map (G_DEBOUNCE_CYCLES => G_DEBOUNCE_CYCLES)
        port map (clk => CLK100MHZ, rst => rst, btn_in => BTNC, btn_level => open, btn_pulse => pulse_start);

    u_regs : entity work.operand_regs
        generic map (G_ENABLE_PHASE2 => G_ENABLE_PHASE2)
        port map (
            clk            => CLK100MHZ,
            rst            => rst,
            sw_in          => SW,
            load_a_pulse   => pulse_a,
            load_b_pulse   => pulse_b,
            op_cycle_pulse => pulse_op,
            fpu_done_pulse => fpu_done_tick,
            fpu_result     => fpu_result,
            op_a           => op_a,
            op_b           => op_b,
            op_sel         => op_sel,
            disp_val       => disp_val
        );

    u_fpu : entity work.fpu_core
        port map (
            clk       => CLK100MHZ,
            rst       => rst,
            start     => pulse_start,
            op_a      => op_a,
            op_b      => op_b,
            op_sel    => op_sel,
            done_tick => fpu_done_tick,
            done_flag => fpu_done_flag,
            result    => fpu_result,
            flag_zero => fpu_zero,
            flag_inf  => fpu_inf,
            flag_nan  => fpu_nan
        );

    u_seg : entity work.seven_seg_driver
        generic map (G_REFRESH_BITS => G_REFRESH_BITS)
        port map (
            clk      => CLK100MHZ,
            rst      => rst,
            disp_val => disp_val,
            op_sel   => op_sel,
            an       => AN,
            seg      => seg_bus,
            dp       => DP
        );

    CA <= seg_bus(0);
    CB <= seg_bus(1);
    CC <= seg_bus(2);
    CD <= seg_bus(3);
    CE <= seg_bus(4);
    CF <= seg_bus(5);
    CG <= seg_bus(6);

    LED(0) <= fpu_done_flag;
    LED(1) <= fpu_zero;
    LED(2) <= fpu_inf;
    LED(3) <= fpu_nan;

end architecture rtl;
