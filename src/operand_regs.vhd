--------------------------------------------------------------------------------
-- Module: operand_regs
-- Description:
--   Stores 16-bit operands A and B, cycles the operation code on BTNU pulse,
--   and selects the 16-bit value to display on the 7-segment display
--   (shows A on load_a, B on load_b, and fpu_result on fpu_done_pulse).
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;

entity operand_regs is
    generic (
        G_ENABLE_PHASE2 : boolean := false
    );
    port (
        clk            : in  std_logic;
        rst            : in  std_logic;
        sw_in          : in  std_logic_vector(15 downto 0);
        load_a_pulse   : in  std_logic;
        load_b_pulse   : in  std_logic;
        op_cycle_pulse : in  std_logic;
        fpu_done_pulse : in  std_logic;
        fpu_result     : in  std_logic_vector(15 downto 0);
        op_a           : out std_logic_vector(15 downto 0);
        op_b           : out std_logic_vector(15 downto 0);
        op_sel         : out std_logic_vector(1 downto 0);
        disp_val       : out std_logic_vector(15 downto 0)
    );
end entity operand_regs;

architecture rtl of operand_regs is
    type t_disp_src is (DISP_A, DISP_B, DISP_RES);

    signal reg_a    : std_logic_vector(15 downto 0) := (others => '0');
    signal reg_b    : std_logic_vector(15 downto 0) := (others => '0');
    signal reg_op   : std_logic_vector(1 downto 0)  := "00";
    signal reg_res  : std_logic_vector(15 downto 0) := (others => '0');
    signal disp_src : t_disp_src := DISP_A;
begin

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                reg_a    <= (others => '0');
                reg_b    <= (others => '0');
                reg_op   <= "00";
                reg_res  <= (others => '0');
                disp_src <= DISP_A;
            else
                if load_a_pulse = '1' then
                    reg_a    <= sw_in;
                    disp_src <= DISP_A;
                end if;

                if load_b_pulse = '1' then
                    reg_b    <= sw_in;
                    disp_src <= DISP_B;
                end if;

                if fpu_done_pulse = '1' then
                    reg_res  <= fpu_result;
                    disp_src <= DISP_RES;
                end if;

                if op_cycle_pulse = '1' then
                    if G_ENABLE_PHASE2 then
                        case reg_op is
                            when "00"   => reg_op <= "01";
                            when "01"   => reg_op <= "10";
                            when "10"   => reg_op <= "11";
                            when others => reg_op <= "00";
                        end case;
                    else
                        if reg_op = "00" then
                            reg_op <= "01";
                        else
                            reg_op <= "00";
                        end if;
                    end if;
                end if;
            end if;
        end if;
    end process;

    op_a   <= reg_a;
    op_b   <= reg_b;
    op_sel <= reg_op;

    with disp_src select disp_val <=
        reg_a   when DISP_A,
        reg_b   when DISP_B,
        reg_res when DISP_RES;

end architecture rtl;
