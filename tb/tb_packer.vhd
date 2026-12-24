--------------------------------------------------------------------------------
-- Testbench: tb_packer
-- Description:
--   Self-checking testbench for packer.vhd.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_packer is
end entity tb_packer;

architecture sim of tb_packer is
    signal sign_in        : std_logic := '0';
    signal exp_in         : std_logic_vector(7 downto 0) := (others => '0');
    signal mant_in        : std_logic_vector(9 downto 0) := (others => '0');
    signal is_zero_res    : std_logic := '0';
    signal force_nan      : std_logic := '0';
    signal force_inf      : std_logic := '0';
    signal force_zero     : std_logic := '0';
    signal force_sign     : std_logic := '0';
    signal use_force_sign : std_logic := '0';
    signal fp_out         : std_logic_vector(15 downto 0);
    signal flag_zero      : std_logic;
    signal flag_inf       : std_logic;
    signal flag_nan       : std_logic;
begin

    dut : entity work.packer
        port map (
            sign_in        => sign_in,
            exp_in         => exp_in,
            mant_in        => mant_in,
            is_zero_res    => is_zero_res,
            force_nan      => force_nan,
            force_inf      => force_inf,
            force_zero     => force_zero,
            force_sign     => force_sign,
            use_force_sign => use_force_sign,
            fp_out         => fp_out,
            flag_zero      => flag_zero,
            flag_inf       => flag_inf,
            flag_nan       => flag_nan
        );

    stim : process
    begin
        -- Normal: +3.0 -> exp=32, mant=1.5 -> 0x4100
        sign_in <= '0'; exp_in <= std_logic_vector(to_signed(32, 8)); mant_in <= "1100000000";
        wait for 10 ns;
        assert fp_out = x"4100" and flag_zero = '0' and flag_inf = '0' and flag_nan = '0'
            report "FAIL: Normal 3.0 pack" severity failure;

        -- Overflow (exp=63) -> +inf (0x7E00)
        exp_in <= std_logic_vector(to_signed(63, 8));
        wait for 10 ns;
        assert fp_out = x"7E00" and flag_inf = '1'
            report "FAIL: Overflow -> +inf" severity failure;

        -- Underflow (exp=0) -> +0 (0x0000)
        exp_in <= std_logic_vector(to_signed(0, 8));
        wait for 10 ns;
        assert fp_out = x"0000" and flag_zero = '1'
            report "FAIL: Underflow -> +0" severity failure;

        -- Force NaN -> 0x7F00
        force_nan <= '1';
        wait for 10 ns;
        assert fp_out = x"7F00" and flag_nan = '1'
            report "FAIL: Force NaN" severity failure;
        force_nan <= '0';

        report "PASS: tb_packer all checks passed!" severity note;
        wait;
    end process;

end architecture sim;
