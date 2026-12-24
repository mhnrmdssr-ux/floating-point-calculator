--------------------------------------------------------------------------------
-- Module: debouncer
-- Description:
--   2-FF input synchronizer, programmable-length glitch filter (debouncer),
--   and rising-edge one-pulse generator for mechanical pushbuttons.
--   Single 100 MHz clock, synchronous active-high reset, no latches.
--------------------------------------------------------------------------------
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity debouncer is
    generic (
        G_DEBOUNCE_CYCLES : positive := 1000000  -- 10 ms at 100 MHz
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        btn_in    : in  std_logic;
        btn_level : out std_logic;
        btn_pulse : out std_logic
    );
end entity debouncer;

architecture rtl of debouncer is
    signal sync_0       : std_logic := '0';
    signal sync_1       : std_logic := '0';
    signal stable_state : std_logic := '0';
    signal prev_state   : std_logic := '0';
    signal cnt          : integer range 0 to G_DEBOUNCE_CYCLES - 1 := 0;
begin

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                sync_0       <= '0';
                sync_1       <= '0';
                stable_state <= '0';
                prev_state   <= '0';
                cnt          <= 0;
                btn_pulse    <= '0';
            else
                -- 2-FF synchronizer to prevent metastability
                sync_0 <= btn_in;
                sync_1 <= sync_0;

                -- Debounce counter
                if sync_1 /= stable_state then
                    if cnt = G_DEBOUNCE_CYCLES - 1 then
                        stable_state <= sync_1;
                        cnt          <= 0;
                    else
                        cnt <= cnt + 1;
                    end if;
                else
                    cnt <= 0;
                end if;

                -- Rising-edge one-pulse detection
                prev_state <= stable_state;
                if (stable_state = '1') and (prev_state = '0') then
                    btn_pulse <= '1';
                else
                    btn_pulse <= '0';
                end if;
            end if;
        end if;
    end process;

    btn_level <= stable_state;

end architecture rtl;
