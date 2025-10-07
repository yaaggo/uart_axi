library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_tx_core is
    generic (
        g_clk_freq      : integer := 25_000_000;
        g_baud_rate     : integer := 9600
    );
    port (
        i_clk           : in  std_logic;
        i_rst           : in  std_logic;
        i_data          : in  std_logic_vector(7 downto 0);
        i_start         : in  std_logic;
        o_tx_serial     : out std_logic;
        o_busy          : out std_logic
    );
end entity uart_tx_core;

architecture rtl of uart_tx_core is
    constant c_clks_per_bit : integer := g_clk_freq / g_baud_rate;

    type t_state is (s_idle, s_start_bit, s_data_bits, s_parity_bit, s_stop_bit);
    signal r_state : t_state := s_idle;

    signal r_clk_counter  : integer range 0 to c_clks_per_bit - 1 := 0;
    signal r_bit_index    : integer range 0 to 7 := 0;
    signal r_tx_data      : std_logic_vector(7 downto 0) := (others => '0');
    signal r_parity_bit   : std_logic := '0'; -- Sinal para armazenar a paridade

begin
    process(i_clk)
    begin
        if rising_edge(i_clk) then
            if i_rst = '1' then
                r_state <= s_idle;
                r_clk_counter <= 0;
                r_bit_index <= 0;
                o_tx_serial <= '1';
                o_busy <= '0';
            else
                case r_state is
                    when s_idle =>
                        o_tx_serial <= '1';
                        o_busy <= '0';
                        if i_start = '1' then
                            r_tx_data <= i_data;
                            r_parity_bit <= i_data(0) xor i_data(1) xor i_data(2) xor i_data(3) xor
                                            i_data(4) xor i_data(5) xor i_data(6) xor i_data(7);
                            r_clk_counter <= 0;
                            o_busy <= '1';
                            r_state <= s_start_bit;
                        end if;

                    when s_start_bit =>
                        o_tx_serial <= '0';
                        if r_clk_counter < c_clks_per_bit - 1 then
                            r_clk_counter <= r_clk_counter + 1;
                        else
                            r_clk_counter <= 0;
                            r_state <= s_data_bits;
                        end if;

                    when s_data_bits =>
                        o_tx_serial <= r_tx_data(r_bit_index);
                        if r_clk_counter < c_clks_per_bit - 1 then
                            r_clk_counter <= r_clk_counter + 1;
                        else
                            r_clk_counter <= 0;
                            if r_bit_index < 7 then
                                r_bit_index <= r_bit_index + 1;
                            else
                                r_bit_index <= 0;
                                r_state <= s_parity_bit;
                            end if;
                        end if;

                    when s_parity_bit =>
                        o_tx_serial <= r_parity_bit;
                        if r_clk_counter < c_clks_per_bit - 1 then
                            r_clk_counter <= r_clk_counter + 1;
                        else
                            r_clk_counter <= 0;
                            r_state <= s_stop_bit;
                        end if;

                    when s_stop_bit =>
                        o_tx_serial <= '1';
                        if r_clk_counter < c_clks_per_bit - 1 then
                            r_clk_counter <= r_clk_counter + 1;
                        else
                            r_clk_counter <= 0;
                            r_state <= s_idle;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture rtl;