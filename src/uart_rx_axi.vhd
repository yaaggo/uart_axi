library ieee;
use ieee.std_logic_1164.all;

entity uart_rx_axi is
    generic (
        g_clk_freq      : integer := 25_000_000;
        g_baud_rate     : integer := 9600;
        g_fifo_addr_w   : integer := 4
    );
    port (
        i_clk           : in  std_logic;
        i_rst           : in  std_logic;
        -- interface fisica
        i_rx_serial     : in  std_logic;
        -- interface axi-stream master
        o_tdata         : out std_logic_vector(7 downto 0);
        o_tvalid        : out std_logic;
        i_tready        : in  std_logic;
        -- Sinal de erro
        o_parity_error  : out std_logic
    );
end entity uart_rx_axi;

architecture struct of uart_rx_axi is
    signal w_rx_core_data     : std_logic_vector(7 downto 0);
    signal w_rx_core_valid    : std_logic;
    signal w_rx_parity_error  : std_logic;
    
    signal w_fifo_empty       : std_logic;
    signal w_fifo_full        : std_logic;
    signal w_fifo_rd_en       : std_logic;
    signal w_fifo_rd_data     : std_logic_vector(7 downto 0);
    signal w_fifo_wr_en       : std_logic;
    
    signal r_parity_error     : std_logic := '0';

begin
    inst_uart_rx_core : entity work.uart_rx_core
        generic map ( 
            g_clk_freq  => g_clk_freq, 
            g_baud_rate => g_baud_rate 
        )
        port map (
            i_clk           => i_clk,
            i_rst           => i_rst,
            i_rx_serial     => i_rx_serial,
            o_data          => w_rx_core_data,
            o_data_valid    => w_rx_core_valid,
            o_parity_error  => w_rx_parity_error
        );

    process(i_clk)
    begin
        if rising_edge(i_clk) then
            if i_rst = '1' then
                r_parity_error <= '0';
            else
                if w_rx_parity_error = '1' then
                    r_parity_error <= '1';
                elsif i_tready = '1' then
                    r_parity_error <= '0';
                end if;
            end if;
        end if;
    end process;

    inst_rx_fifo : entity work.fifo_sync
        generic map ( 
            g_data_width => 8, 
            g_addr_width => g_fifo_addr_w 
        )
        port map (
            i_clk       => i_clk,
            i_rst       => i_rst,
            i_wr_en     => w_fifo_wr_en,
            i_wr_data   => w_rx_core_data,
            o_full      => w_fifo_full,
            i_rd_en     => w_fifo_rd_en,
            o_rd_data   => w_fifo_rd_data,
            o_empty     => w_fifo_empty
        );

    w_fifo_wr_en <= w_rx_core_valid and not w_rx_parity_error;

    o_tvalid <= not w_fifo_empty;
    w_fifo_rd_en <= i_tready and (not w_fifo_empty);
    o_tdata <= w_fifo_rd_data;
    
    o_parity_error <= r_parity_error;
    
end architecture struct;