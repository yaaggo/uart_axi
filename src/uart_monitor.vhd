library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;


entity uart_monitor is
    generic (
        g_clk_freq      : integer := 25_000_000;
        g_baud_rate     : integer := 9600
    );
    port (
        i_clk           : in  std_logic;
        i_rst           : in  std_logic;
        i_serial        : in  std_logic;

        o_debug_data    : out std_logic_vector(7 downto 0);
        o_debug_valid   : out std_logic;
        o_debug_parity  : out std_logic;
        o_debug_error   : out std_logic;
        o_debug_frame   : out std_logic_vector(10 downto 0)  -- START+8DATA+PARITY+STOP
    );
end entity uart_monitor;

architecture rtl of uart_monitor is
    constant c_clks_per_bit     : integer := g_clk_freq / g_baud_rate;
    constant c_clk_sample_point : integer := c_clks_per_bit / 2;

    type t_state is (s_idle, s_start_bit, s_data_bits, s_parity_bit, s_stop_bit);
    signal r_state : t_state := s_idle;

    signal r_clk_counter  : integer range 0 to c_clks_per_bit := 0;
    signal r_bit_index    : integer range 0 to 7 := 0;
    signal r_rx_data      : std_logic_vector(7 downto 0) := (others => '0');
    signal r_parity_bit   : std_logic := '0';
    signal r_frame        : std_logic_vector(10 downto 0) := (others => '1');
    signal r_frame_count  : integer range 0 to 10 := 0;
    
    signal r_debug_valid  : std_logic := '0';
    signal r_debug_error  : std_logic := '0';
    
    signal r_captured_data : std_logic_vector(7 downto 0) := (others => '0');
    signal r_captured_parity : std_logic := '0';

begin

    o_debug_data   <= r_captured_data;
    o_debug_valid  <= r_debug_valid;
    o_debug_parity <= r_captured_parity;
    o_debug_error  <= r_debug_error;
    o_debug_frame  <= r_frame;

    process(i_clk)
        variable v_calculated_parity : std_logic;
    begin
        if rising_edge(i_clk) then

            r_debug_valid <= '0';
            r_debug_error <= '0';

            if i_rst = '1' then
                r_state <= s_idle;
                r_clk_counter <= 0;
                r_bit_index <= 0;
                r_rx_data <= (others => '0');
                r_frame <= (others => '1');
                r_frame_count <= 0;
                r_captured_data <= (others => '0');
                r_captured_parity <= '0';
            else
                case r_state is
                    when s_idle =>
                        r_frame <= (others => '1');
                        r_frame_count <= 0;
                        if i_serial = '0' then
                            r_clk_counter <= 0;
                            r_state <= s_start_bit;
                            r_frame(0) <= '0';  -- START bit
                            r_frame_count <= 1;
                        end if;

                    when s_start_bit =>
                        if r_clk_counter < c_clk_sample_point then
                            r_clk_counter <= r_clk_counter + 1;
                        else
                            if i_serial = '0' then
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
                            r_rx_data(r_bit_index) <= i_serial;
                            r_frame(r_frame_count) <= i_serial;
                            r_frame_count <= r_frame_count + 1;
                            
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
                            r_parity_bit <= i_serial;
                            r_frame(r_frame_count) <= i_serial;
                            r_frame_count <= r_frame_count + 1;
                            r_state <= s_stop_bit;
                        end if;

                    when s_stop_bit =>
                        if r_clk_counter < c_clks_per_bit - 1 then
                            r_clk_counter <= r_clk_counter + 1;
                        else
                            r_clk_counter <= 0;
                            r_frame(r_frame_count) <= i_serial;
                            
                            v_calculated_parity := r_rx_data(0) xor r_rx_data(1) xor 
                                                  r_rx_data(2) xor r_rx_data(3) xor
                                                  r_rx_data(4) xor r_rx_data(5) xor 
                                                  r_rx_data(6) xor r_rx_data(7);
                            
                            r_captured_data <= r_rx_data;
                            r_captured_parity <= r_parity_bit;
                            
                            if r_parity_bit = v_calculated_parity and i_serial = '1' then
                                r_debug_valid <= '1';
                            else
                                r_debug_error <= '1';
                            end if;
                            
                            r_state <= s_idle;
                        end if;
                end case;
            end if;
        end if;
    end process;

end architecture rtl;