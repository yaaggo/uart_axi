library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_rx_core is
    generic (
        g_clk_freq      : integer := 25_000_000;
        g_baud_rate     : integer := 9600
    );
    port (
        i_clk           : in  std_logic;
        i_rst           : in  std_logic;
        i_rx_serial     : in  std_logic;
        o_data          : out std_logic_vector(7 downto 0);
        o_data_valid    : out std_logic;
        o_parity_error  : out std_logic
    );
end entity uart_rx_core;

architecture rtl of uart_rx_core is
    constant c_clks_per_bit     : integer := g_clk_freq / g_baud_rate;
    constant c_clk_sample_point : integer := c_clks_per_bit / 2;

    type t_state is (s_idle, s_start_bit, s_data_bits, s_parity_bit, s_stop_bit);
    signal r_state : t_state := s_idle;

    signal r_clk_counter  : integer range 0 to c_clks_per_bit := 0;
    signal r_bit_index    : integer range 0 to 7 := 0;
    signal r_rx_data      : std_logic_vector(7 downto 0) := (others => '0');
    signal r_parity_error : std_logic := '0';
    
    signal r_data_valid   : std_logic := '0';
    signal r_error_flag   : std_logic := '0';

begin
    o_data         <= r_rx_data;
    o_data_valid   <= r_data_valid;
    o_parity_error <= r_error_flag;

    process(i_clk)
        variable v_calculated_parity : std_logic;
    begin
        if rising_edge(i_clk) then
            r_data_valid <= '0';
            r_error_flag <= '0';

            if i_rst = '1' then
                r_state <= s_idle;
                r_clk_counter <= 0;
                r_bit_index <= 0;
                r_parity_error <= '0';
                r_rx_data <= (others => '0');
            else
                case r_state is
                    when s_idle =>
                        r_parity_error <= '0';
                        r_clk_counter <= 0;
                        if i_rx_serial = '0' then
                            r_state <= s_start_bit;
                        end if;

                    when s_start_bit =>
                        if r_clk_counter < c_clk_sample_point then
                            r_clk_counter <= r_clk_counter + 1;
                        else
                            if i_rx_serial = '0' then
                                r_clk_counter <= 0;
                                r_bit_index <= 0;
                                r_state <= s_data_bits;
                            else
                                r_state <= s_idle;
                            end if;
                        end if;

                    when s_data_bits =>
                        if r_clk_counter < c_clks_per_bit - 1 then
                            r_clk_counter <= r_clk_counter + 1;
                        else
                            r_clk_counter <= 0;
                            r_rx_data(r_bit_index) <= i_rx_serial;
                            if r_bit_index < 7 then
                                r_bit_index <= r_bit_index + 1;
                            else
                                r_state <= s_parity_bit;
                            end if;
                        end if;

                    when s_parity_bit =>
                        if r_clk_counter < c_clks_per_bit - 1 then
                            r_clk_counter <= r_clk_counter + 1;
                        else
                            r_clk_counter <= 0;
                            v_calculated_parity := r_rx_data(0) xor r_rx_data(1) xor 
                                                  r_rx_data(2) xor r_rx_data(3) xor
                                                  r_rx_data(4) xor r_rx_data(5) xor 
                                                  r_rx_data(6) xor r_rx_data(7);
                            
                            if i_rx_serial /= v_calculated_parity then
                                r_parity_error <= '1';
                            else
                                r_parity_error <= '0';
                            end if;
                            r_state <= s_stop_bit;
                        end if;

                    when s_stop_bit =>
                        if r_clk_counter < c_clks_per_bit - 1 then
                            r_clk_counter <= r_clk_counter + 1;
                        else
                            r_clk_counter <= 0;
                            if r_parity_error = '0' then
                                r_data_valid <= '1';
                            else
                                r_error_flag <= '1';
                            end if;
                            r_state <= s_idle;
                        end if;
                end case;
            end if;
        end if;
    end process;

end architecture rtl;