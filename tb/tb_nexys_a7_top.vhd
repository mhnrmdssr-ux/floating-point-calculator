--------------------------------------------------------------------------------
-- Testbench: tb_nexys_a7_top
-- Description:
--   Self-checking top-level testbench simulating hardware button/switch
--   sequences on Nexys A7-100T:
--     1. Load A = 0x3F00 (BTNL), Load B = 0x3F00 (BTNR), Start (BTNC) -> 0x4100
--     2. Cycle op to SUB (BTNU), Load A = 0x4100, Load B = 0x3E00, Start -> 0x4000
--     3. Load A = 0x7E00 (+inf), Load B = 0x7E00 (+inf), Start (SUB) -> NaN (LED3=1)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity tb_nexys_a7_top is
end entity tb_nexys_a7_top;

architecture sim of tb_nexys_a7_top is
    constant C_CLK_PERIOD : time := 10 ns;

    signal CLK100MHZ  : std_logic := '0';
    signal CPU_RESETN : std_logic := '0';
    signal SW         : std_logic_vector(15 downto 0) := (others => '0');
    signal BTNL       : std_logic := '0';
    signal BTNR       : std_logic := '0';
    signal BTNU       : std_logic := '0';
    signal BTNC       : std_logic := '0';
    signal LED        : std_logic_vector(3 downto 0);
    signal AN         : std_logic_vector(7 downto 0);
    signal CA, CB, CC, CD, CE, CF, CG, DP : std_logic;
    signal sim_done   : boolean := false;
begin

    CLK100MHZ <= not CLK100MHZ after C_CLK_PERIOD / 2 when not sim_done else '0';

    dut : entity work.nexys_a7_top
        generic map (
            G_DEBOUNCE_CYCLES => 4,
            G_REFRESH_BITS    => 3,
            G_ENABLE_PHASE2   => false
        )
        port map (
            CLK100MHZ  => CLK100MHZ,
            CPU_RESETN => CPU_RESETN,
            SW         => SW,
            BTNL       => BTNL,
            BTNR       => BTNR,
            BTNU       => BTNU,
            BTNC       => BTNC,
            LED        => LED,
            AN         => AN,
            CA         => CA,
            CB         => CB,
            CC         => CC,
            CD         => CD,
            CE         => CE,
            CF         => CF,
            CG         => CG,
            DP         => DP
        );

    stim : process
        procedure press_btn(signal btn : out std_logic) is
        begin
            btn <= '1';
            wait for 8 * C_CLK_PERIOD;
            btn <= '0';
            wait for 8 * C_CLK_PERIOD;
        end procedure press_btn;

        variable seg_vec : std_logic_vector(6 downto 0);
        variable seen_d3 : boolean;
        variable seen_d2 : boolean;
        variable seen_d0 : boolean;
    begin
        CPU_RESETN <= '0';
        wait for 6 * C_CLK_PERIOD;
        CPU_RESETN <= '1';
        wait for 4 * C_CLK_PERIOD;

        -- 1. 0x3F00 + 0x3F00 = 0x4100
        SW <= x"3F00";
        press_btn(BTNL);
        SW <= x"3F00";
        press_btn(BTNR);
        press_btn(BTNC);
        wait for 20 * C_CLK_PERIOD;

        assert LED = "0001"
            report "FAIL: Expected LED = 0001 (done=1) for 1.5+1.5" severity failure;

        -- Scan 8 display cycles to verify 0x4100 on AN3..AN0
        seen_d3 := false; seen_d2 := false; seen_d0 := false;
        for i in 0 to 7 loop
            wait until rising_edge(CLK100MHZ);
            wait for 1 ns;
            seg_vec := CG & CF & CE & CD & CC & CB & CA;
            if AN = "11110111" and seg_vec = "0011001" then seen_d3 := true; end if; -- '4'
            if AN = "11111011" and seg_vec = "1111001" then seen_d2 := true; end if; -- '1'
            if AN = "11111110" and seg_vec = "1000000" then seen_d0 := true; end if; -- '0'
        end loop;
        assert seen_d3 and seen_d2 and seen_d0
            report "FAIL: Expected 0x4100 on 7-seg" severity failure;

        -- 2. Cycle to SUB (BTNU), compute 0x4100 - 0x3E00 = 0x4000
        press_btn(BTNU);
        SW <= x"4100";
        press_btn(BTNL);
        SW <= x"3E00";
        press_btn(BTNR);
        press_btn(BTNC);
        wait for 20 * C_CLK_PERIOD;
        assert LED = "0001"
            report "FAIL: Expected LED = 0001 (done=1) for 3.0-1.0" severity failure;

        -- 3. +inf - +inf = NaN -> LED(3) = '1'
        SW <= x"7E00";
        press_btn(BTNL);
        press_btn(BTNR);
        press_btn(BTNC);
        wait for 20 * C_CLK_PERIOD;
        assert LED = "1001"
            report "FAIL: Expected LED = 1001 (NaN=1, done=1)" severity failure;

        report "PASS: tb_nexys_a7_top all checks passed!" severity note;
        sim_done <= true;
        wait;
    end process;

end architecture sim;
