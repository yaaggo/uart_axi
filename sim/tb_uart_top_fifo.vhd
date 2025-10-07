library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_uart_top_fifo is
end entity tb_uart_top_fifo;

architecture sim of tb_uart_top_fifo is
    constant c_clk_freq      : integer := 25_000_000;
    constant c_baud_rate     : integer := 9600;
    constant c_clk_period    : time := 1 sec / c_clk_freq;
    constant c_bit_period    : time := 1 sec / c_baud_rate;

    signal s_clk       : std_logic := '0';
    signal s_rst       : std_logic := '1';
    signal s_uart_rx   : std_logic := '1';
    signal s_uart_tx   : std_logic;

    -- Sinais de debug do monitor RX
    signal s_rx_debug_data    : std_logic_vector(7 downto 0);
    signal s_rx_debug_valid   : std_logic;
    signal s_rx_debug_parity  : std_logic;
    signal s_rx_debug_error   : std_logic;
    signal s_rx_debug_frame   : std_logic_vector(10 downto 0);
    
    -- Sinais de debug do monitor TX
    signal s_tx_debug_data    : std_logic_vector(7 downto 0);
    signal s_tx_debug_valid   : std_logic;
    signal s_tx_debug_parity  : std_logic;
    signal s_tx_debug_error   : std_logic;
    signal s_tx_debug_frame   : std_logic_vector(10 downto 0);

    procedure send_byte (
        signal serial_pin   : out std_logic;
        constant data       : in  std_logic_vector(7 downto 0);
        constant bit_period : in  time
    ) is
        variable v_parity : std_logic;
    begin
        serial_pin <= '0';
        wait for bit_period;
        
        v_parity := '0';
        for i in 0 to 7 loop
            serial_pin <= data(i);
            v_parity := v_parity xor data(i);
            wait for bit_period;
        end loop;
        
        serial_pin <= v_parity;
        wait for bit_period;
        
        serial_pin <= '1';
        wait for bit_period;
    end procedure send_byte;

begin

    -- DUT
    dut_inst : entity work.uart_top
        generic map ( g_clk_freq => c_clk_freq, g_baud_rate => c_baud_rate )
        port map (
            i_clk       => s_clk,
            i_uart_rx   => s_uart_rx,
            o_uart_tx   => s_uart_tx );

    -- Monitor RX
    monitor_rx_inst : entity work.uart_monitor
        generic map (
            g_clk_freq  => c_clk_freq,
            g_baud_rate => c_baud_rate
        )
        port map (
            i_clk          => s_clk,
            i_rst          => s_rst,
            i_serial       => s_uart_rx,
            o_debug_data   => s_rx_debug_data,
            o_debug_valid  => s_rx_debug_valid,
            o_debug_parity => s_rx_debug_parity,
            o_debug_error  => s_rx_debug_error,
            o_debug_frame  => s_rx_debug_frame
        );
    
    -- Monitor TX
    monitor_tx_inst : entity work.uart_monitor
        generic map (
            g_clk_freq  => c_clk_freq,
            g_baud_rate => c_baud_rate
        )
        port map (
            i_clk          => s_clk,
            i_rst          => s_rst,
            i_serial       => s_uart_tx,
            o_debug_data   => s_tx_debug_data,
            o_debug_valid  => s_tx_debug_valid,
            o_debug_parity => s_tx_debug_parity,
            o_debug_error  => s_tx_debug_error,
            o_debug_frame  => s_tx_debug_frame
        );

    clk_gen_proc : process
    begin
        loop
            s_clk <= '0'; wait for c_clk_period / 2;
            s_clk <= '1'; wait for c_clk_period / 2;
        end loop;
    end process clk_gen_proc;
    
    reset_proc : process
    begin
        s_rst <= '1';
        wait for c_clk_period * 200;
        s_rst <= '0';
        wait;
    end process;

    stim_proc : process
    begin
        wait until s_rst = '0';
        wait for c_clk_period * 10;

        -- Teste 1: 'TEST'
        send_byte(s_uart_rx, x"54", c_bit_period); -- 'T'
        send_byte(s_uart_rx, x"45", c_bit_period); -- 'E'
        send_byte(s_uart_rx, x"53", c_bit_period); -- 'S'
        send_byte(s_uart_rx, x"54", c_bit_period); -- 'T'
        wait for 4 * 11 * c_bit_period + (15 * c_bit_period);

        wait for 2 ms;

        -- Teste 2: 18 bytes
        for i in 0 to 17 loop
            send_byte(s_uart_rx, std_logic_vector(to_unsigned(160 + i, 8)), c_bit_period);
        end loop;
        wait for 18 * 11 * c_bit_period + (25 * c_bit_period);

        wait;
    end process stim_proc;

end architecture sim;