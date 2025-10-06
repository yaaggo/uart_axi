library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_uart_top_fifo is
end entity tb_uart_top_fifo;

architecture sim of tb_uart_top_fifo is
    -- constantes para o dut (device under test)
    constant c_clk_freq      : integer := 25_000_000;
    constant c_baud_rate     : integer := 9600;
    constant c_clk_period    : time := 1 sec / c_clk_freq;
    constant c_bit_period    : time := 1 sec / c_baud_rate;
    -- a profundidade da fifo e 2^4 = 16
    constant c_fifo_depth    : integer := 16; 

    -- sinais para conectar ao dut
    signal s_clk       : std_logic := '0';
    signal s_uart_rx   : std_logic := '1'; -- linha em idle
    signal s_uart_tx   : std_logic;

    -- declaracao do componente a ser testado
    component uart_top is
        generic ( g_clk_freq : integer; g_baud_rate : integer );
        port (
            i_clk       : in  std_logic;
            i_uart_rx   : in  std_logic;
            o_uart_tx   : out std_logic );
    end component uart_top;

    -- procedimento para enviar um byte serialmente
    procedure send_byte (
        signal serial_pin   : out std_logic;
        constant data       : in  std_logic_vector(7 downto 0);
        constant bit_period : in  time
    ) is
    begin
        -- start bit
        serial_pin <= '0'; wait for bit_period;
        -- 8 data bits (lsb first)
        for i in 0 to 7 loop
            serial_pin <= data(i); wait for bit_period;
        end loop;
        -- stop bit
        serial_pin <= '1'; wait for bit_period;

        wait for bit_period / 2;
    end procedure send_byte;

begin

    -- instanciacao do dut
    dut_inst : uart_top
        generic map ( g_clk_freq => c_clk_freq, g_baud_rate => c_baud_rate )
        port map (
            i_clk       => s_clk,
            i_uart_rx   => s_uart_rx,
            o_uart_tx   => s_uart_tx );

    -- processo para gerar o clock
    clk_gen_proc : process
    begin
        loop
            s_clk <= '0'; wait for c_clk_period / 2;
            s_clk <= '1'; wait for c_clk_period / 2;
        end loop;
    end process clk_gen_proc;

    -- processo de estimulo para o teste
    stim_proc : process
    begin
        report "iniciando simulacao do uart com fifo...";

        -- aguarda o reset interno do dut terminar
        wait for c_clk_period * 200;

        -- --- teste 1: rajada curta de bytes (teste de buffer) ---
        -- envia 4 bytes seguidos. o rx deve armazena-los na fifo enquanto
        -- o tx comeca a transmitir o primeiro.
        report "iniciando teste 1: rajada de 4 bytes ('TEST')...";
        
        send_byte(s_uart_rx, x"54", c_bit_period); -- 'T'
        send_byte(s_uart_rx, x"45", c_bit_period); -- 'E'
        send_byte(s_uart_rx, x"53", c_bit_period); -- 'S'
        send_byte(s_uart_rx, x"54", c_bit_period); -- 'T'

        -- aguarda tempo suficiente para todos os 4 bytes serem ecoados
        -- cada byte leva 10 bit_periods para ser transmitido (1 start + 8 data + 1 stop)
        report "aguardando eco da rajada...";
        wait for 4 * 10 * c_bit_period + (10 * c_bit_period); -- tempo para 4 bytes + margem

        report "teste 1 concluido.";
        wait for 1 ms; -- pausa entre os testes

        -- --- teste 2: teste de transbordamento da fifo ---
        -- envia mais bytes do que a capacidade da fifo (16).
        -- o esperado e que o handshake (tready) pause a recepcao e
        -- todos os bytes sejam ecoados corretamente, sem perdas.
        report "iniciando teste 2: enviando 18 bytes para testar o handshake...";

        for i in 0 to 17 loop
            -- envia dados de x"A0" a x"B1"
            send_byte(s_uart_rx, std_logic_vector(to_unsigned(160 + i, 8)), c_bit_period);
        end loop;
        
        report "aguardando eco dos 18 bytes...";
        wait for 18 * 10 * c_bit_period + (20 * c_bit_period);

        report "teste 2 concluido.";
        
        report "simulacao concluida com sucesso.";
        wait;
    end process stim_proc;

end architecture sim;