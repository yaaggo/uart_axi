library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_uart_parity is
end entity tb_uart_parity;

architecture sim of tb_uart_parity is
    constant c_clk_freq      : integer := 25_000_000;
    constant c_baud_rate     : integer := 9600;
    constant c_clk_period    : time := 1 sec / c_clk_freq;
    constant c_bit_period    : time := 1 sec / c_baud_rate;

    signal s_clk       : std_logic := '0';
    signal s_uart_rx   : std_logic := '1';
    signal s_uart_tx   : std_logic;

    component uart_top is
        generic ( g_clk_freq : integer; g_baud_rate : integer );
        port (
            i_clk       : in  std_logic;
            i_uart_rx   : in  std_logic;
            o_uart_tx   : out std_logic );
    end component uart_top;

    -- procedimento para enviar byte com paridade correta
    procedure send_byte (
        signal serial_pin   : out std_logic;
        constant data       : in  std_logic_vector(7 downto 0);
        constant bit_period : in  time
    ) is
        variable v_parity : std_logic := '0';
    begin
        -- start bit
        serial_pin <= '0';
        wait for bit_period;
        -- 8 data bits (lsb first)
        v_parity := '0';
        for i in 0 to 7 loop
            serial_pin <= data(i);
            v_parity := v_parity xor data(i);
            wait for bit_period;
        end loop;
        -- parity bit
        serial_pin <= v_parity;
        wait for bit_period;
        -- stop bit
        serial_pin <= '1';
        wait for bit_period;
    end procedure send_byte;

begin
    dut_inst : uart_top
        generic map ( g_clk_freq => c_clk_freq, g_baud_rate => c_baud_rate )
        port map ( i_clk => s_clk, i_uart_rx => s_uart_rx, o_uart_tx => s_uart_tx );

    clk_gen_proc : process
    begin
        loop
            s_clk <= '0'; wait for c_clk_period / 2;
            s_clk <= '1'; wait for c_clk_period / 2;
        end loop;
    end process clk_gen_proc;

    stim_proc : process

    constant C_DATA_W : std_logic_vector(7 downto 0) := x"57";
    
    begin
        report "iniciando simulacao com paridade e retransmissao...";
        wait for c_clk_period * 200;

        report "teste 1: enviando byte 'H' (x48) com paridade correta...";
        send_byte(s_uart_rx, x"48", c_bit_period); -- 'H'
        report "aguardando eco de 'H'...";
        wait for 11 * c_bit_period; 

        report "teste 2: enviando byte 'W' (x57) com paridade errada...";
        
        s_uart_rx <= '0'; wait for c_bit_period;
        for i in 0 to 7 loop
            s_uart_rx <= C_DATA_W(i); wait for c_bit_period;
        end loop;
        
        s_uart_rx <= '0'; wait for c_bit_period;
        s_uart_rx <= '1'; wait for c_bit_period;
        
        report "aguardando NACK (x15)...";
        wait for 11 * c_bit_period; 

        report "reenviando byte 'W' (x57) com paridade correta...";
        send_byte(s_uart_rx, C_DATA_W, c_bit_period); -- 'W'
        report "aguardando eco de 'W'...";
        wait for 11 * c_bit_period;

        report "simulacao concluida.";
        wait;
    end process stim_proc;

end architecture sim;