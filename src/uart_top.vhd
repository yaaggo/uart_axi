library ieee;
use ieee.std_logic_1164.all;

entity uart_top is
    generic (
        g_clk_freq      : integer := 25_000_000;
        g_baud_rate     : integer := 9600
    );
    port (
        -- pinos fisicos da placa
        i_clk           : in  std_logic;
        i_uart_rx       : in  std_logic;
        o_uart_tx       : out std_logic
    );
end entity uart_top;

architecture struct of uart_top is
    -- sinal de reset interno
    signal w_rst : std_logic;

    -- sinais da interface axi-stream para conectar rx e tx
    signal w_axis_tdata  : std_logic_vector(7 downto 0);
    signal w_axis_tvalid : std_logic;
    signal w_axis_tready : std_logic;

    -- contador para gerar o pulso de reset inicial
    signal r_reset_counter : integer range 0 to 100 := 0;

begin
    -- processo para gerar um pulso de reset na inicializacao
    reset_proc: process(i_clk)
    begin
        if rising_edge(i_clk) then
            if r_reset_counter < 100 then
                r_reset_counter <= r_reset_counter + 1;
                w_rst <= '1';
            else
                w_rst <= '0';
            end if;
        end if;
    end process reset_proc;

    -- instanciacao do modulo receptor (rx) com fifo e axi
    inst_uart_rx_axi : entity work.uart_rx_axi
        generic map ( g_clk_freq => g_clk_freq, g_baud_rate => g_baud_rate )
        port map (
            i_clk       => i_clk,
            i_rst       => w_rst,
            i_rx_serial => i_uart_rx,
            o_tdata     => w_axis_tdata,
            o_tvalid    => w_axis_tvalid,
            i_tready    => w_axis_tready
        );

    -- instanciacao do modulo transmissor (tx) com fifo e axi
    inst_uart_tx_axi : entity work.uart_tx_axi
        generic map ( g_clk_freq => g_clk_freq, g_baud_rate => g_baud_rate )
        port map (
            i_clk       => i_clk,
            i_rst       => w_rst,
            i_tdata     => w_axis_tdata,
            i_tvalid    => w_axis_tvalid,
            o_tready    => w_axis_tready,
            o_tx_serial => o_uart_tx
        );  
end architecture struct;