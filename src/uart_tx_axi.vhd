library ieee;
use ieee.std_logic_1164.all;

entity uart_tx_axi is
    generic (
        g_clk_freq      : integer := 25_000_000;
        g_baud_rate     : integer := 9600;
        g_fifo_addr_w   : integer := 4
    );
    port (
        -- interface do sistema
        i_clk           : in  std_logic;
        i_rst           : in  std_logic;
        -- interface axi-stream slave
        i_tdata         : in  std_logic_vector(7 downto 0);
        i_tvalid        : in  std_logic;
        o_tready        : buffer std_logic; -- ALTERACAO AQUI: de 'out' para 'buffer'
        -- interface fisica
        o_tx_serial     : out std_logic
    );
end entity uart_tx_axi;

architecture struct of uart_tx_axi is
    -- sinais para conectar a interface axi a fifo
    signal w_fifo_wr_en     : std_logic;
    signal w_fifo_full      : std_logic;
    signal w_fifo_empty     : std_logic;

    -- sinais para conectar a fifo ao core_tx
    signal w_fifo_rd_en     : std_logic;
    signal w_fifo_rd_data   : std_logic_vector(7 downto 0);
    signal w_tx_core_busy   : std_logic;

begin
    -- instanciacao da fifo de transmissao
    inst_tx_fifo : entity work.fifo_sync
        generic map ( g_data_width => 8, g_addr_width => g_fifo_addr_w )
        port map (
            i_clk       => i_clk,
            i_rst       => i_rst,
            i_wr_en     => w_fifo_wr_en,
            i_wr_data   => i_tdata,
            o_full      => w_fifo_full,
            i_rd_en     => w_fifo_rd_en,
            o_rd_data   => w_fifo_rd_data,
            o_empty     => w_fifo_empty
        );

    -- instanciacao do core do transmissor uart
    inst_uart_tx_core : entity work.uart_tx_core
        generic map ( g_clk_freq => g_clk_freq, g_baud_rate => g_baud_rate )
        port map (
            i_clk       => i_clk,
            i_rst       => i_rst,
            i_data      => w_fifo_rd_data,
            i_start     => w_fifo_rd_en,
            o_tx_serial => o_tx_serial,
            o_busy      => w_tx_core_busy
        );

    -- logica de controle da interface axi-stream
    -- estamos prontos para receber dados se a fifo nao estiver cheia
    o_tready <= not w_fifo_full;
    -- escreve na fifo quando o produtor envia dados validos e estamos prontos
    -- agora esta linha funciona, pois 'o_tready' e do tipo 'buffer'
    w_fifo_wr_en <= i_tvalid and o_tready;

    -- logica de controle entre fifo e core_tx
    -- le um novo dado da fifo (e inicia a transmissao) se o core nao estiver ocupado e a fifo tiver dados
    w_fifo_rd_en <= (not w_tx_core_busy) and (not w_fifo_empty);
    
end architecture struct;