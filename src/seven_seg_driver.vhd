--------------------------------------------------------------------------------
-- Module: seven_seg_driver
-- Description:
--   8-digit multiplexed 7-segment display driver for Digilent Nexys A7-100T.
--   Active-low anodes an(7 downto 0) and active-low cathodes seg(6 downto 0)
--   ordered as (CG, CF, CE, CD, CC, CB, CA).
--     AN3..AN0 : 4-digit hex value (disp_val)
--     AN6..AN4 : blanked
--     AN7      : operation indicator ('A'=Add, 'S'=Sub, 'P'=Mul, 'd'=Div)
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity seven_seg_driver is
    generic (
        G_REFRESH_BITS : positive := 19  -- 100 MHz / 2^19 ~ 190 Hz per digit (1.5 kHz mux)
    );
    port (
        clk      : in  std_logic;
        rst      : in  std_logic;
        disp_val : in  std_logic_vector(15 downto 0);
        op_sel   : in  std_logic_vector(1 downto 0);
        an       : out std_logic_vector(7 downto 0);
        seg      : out std_logic_vector(6 downto 0); -- g,f,e,d,c,b,a (active low)
        dp       : out std_logic
    );
end entity seven_seg_driver;

architecture rtl of seven_seg_driver is
    signal refresh_cnt : unsigned(G_REFRESH_BITS - 1 downto 0) := (others => '0');
    signal digit_sel   : std_logic_vector(2 downto 0);
    signal hex_nibble  : std_logic_vector(3 downto 0);

    function hex_to_7seg(nib : std_logic_vector(3 downto 0)) return std_logic_vector is
    begin
        -- bit order: g f e d c b a (active low: '0' = ON)
        case nib is
            when x"0"   => return "1000000"; -- 0
            when x"1"   => return "1111001"; -- 1
            when x"2"   => return "0100100"; -- 2
            when x"3"   => return "0110000"; -- 3
            when x"4"   => return "0011001"; -- 4
            when x"5"   => return "0010010"; -- 5
            when x"6"   => return "0000010"; -- 6
            when x"7"   => return "1111000"; -- 7
            when x"8"   => return "0000000"; -- 8
            when x"9"   => return "0010000"; -- 9
            when x"A"   => return "0001000"; -- A
            when x"B"   => return "0000011"; -- b
            when x"C"   => return "1000110"; -- C
            when x"D"   => return "0100001"; -- d
            when x"E"   => return "0000110"; -- E
            when others => return "0001110"; -- F
        end case;
    end function hex_to_7seg;

    function op_to_7seg(op : std_logic_vector(1 downto 0)) return std_logic_vector is
    begin
        case op is
            when "00"   => return "0001000"; -- 'A' (Add)
            when "01"   => return "0010010"; -- 'S' (Sub)
            when "10"   => return "0001100"; -- 'P' (Product/Mul)
            when others => return "0100001"; -- 'd' (Divide)
        end case;
    end function op_to_7seg;

begin

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                refresh_cnt <= (others => '0');
            else
                refresh_cnt <= refresh_cnt + 1;
            end if;
        end if;
    end process;

    digit_sel <= std_logic_vector(refresh_cnt(G_REFRESH_BITS - 1 downto G_REFRESH_BITS - 3));
    dp        <= '1'; -- decimal point off

    process (digit_sel, disp_val, op_sel)
    begin
        an         <= (others => '1');
        seg        <= (others => '1');
        hex_nibble <= x"0";

        case digit_sel is
            when "000" =>
                an         <= "11111110"; -- AN0
                hex_nibble <= disp_val(3 downto 0);
                seg        <= hex_to_7seg(disp_val(3 downto 0));
            when "001" =>
                an         <= "11111101"; -- AN1
                hex_nibble <= disp_val(7 downto 4);
                seg        <= hex_to_7seg(disp_val(7 downto 4));
            when "010" =>
                an         <= "11111011"; -- AN2
                hex_nibble <= disp_val(11 downto 8);
                seg        <= hex_to_7seg(disp_val(11 downto 8));
            when "011" =>
                an         <= "11110111"; -- AN3
                hex_nibble <= disp_val(15 downto 12);
                seg        <= hex_to_7seg(disp_val(15 downto 12));
            when "111" =>
                an  <= "01111111"; -- AN7 (operation)
                seg <= op_to_7seg(op_sel);
            when others =>
                an  <= "11111111"; -- AN6..AN4 blanked
                seg <= "1111111";
        end case;
    end process;

end architecture rtl;
