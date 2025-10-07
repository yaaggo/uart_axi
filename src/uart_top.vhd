library ieee;
use ieee.std_logic_1164.all;

entity uart_top is
    generic (
        g_clk_freq      : integer := 25_000_000;
        g_baud_rate     : integer := 9600
    );
    port (
        i_clk           : in  std_logic;
        i_uart_rx       : in  std_logic;
        o_uart_tx       : out std_logic
    );
end entity uart_top;

architecture struct of uart_top is
    constant C_NACK_CHAR : std_logic_vector(7 downto 0) := x"15";

    signal w_rst : std_logic;
    
    signal w_rx_tdata       : std_logic_vector(7 downto 0);
    signal w_rx_tvalid      : std_logic;
    signal w_rx_tready      : std_logic;
    signal w_parity_error   : std_logic;

    signal w_tx_tdata       : std_logic_vector(7 downto 0);
    signal w_tx_tvalid      : std_logic;
    signal w_tx_tready      : std_logic;

    signal r_reset_counter  : integer range 0 to 100 := 0;
    
    type t_transfer_state is (IDLE, SENDING_NACK, SENDING_DATA);
    signal r_state : t_transfer_state := IDLE;

begin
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

    routing_proc: process(i_clk)
    begin
        if rising_edge(i_clk) then
            if w_rst = '1' then
                w_tx_tvalid <= '0';
                w_tx_tdata  <= (others => '0');
                w_rx_tready <= '0';
                r_state     <= IDLE;
            else
                case r_state is
                    when IDLE =>
                        w_tx_tvalid <= '0';
                        w_rx_tready <= '0';
                        
                        if w_parity_error = '1' then
                            w_tx_tdata  <= C_NACK_CHAR;
                            w_tx_tvalid <= '1';
                            r_state     <= SENDING_NACK;
                            
                        elsif w_rx_tvalid = '1' then
                            w_tx_tdata  <= w_rx_tdata;
                            w_tx_tvalid <= '1';
                            r_state     <= SENDING_DATA;
                        end if;
                    
                    when SENDING_NACK =>
                        if w_tx_tready = '1' then
                            w_tx_tvalid <= '0';
                            w_rx_tready <= '1';
                            r_state     <= IDLE;
                        end if;
                    
                    when SENDING_DATA =>
                        if w_tx_tready = '1' then
                            w_tx_tvalid <= '0';
                            w_rx_tready <= '1';
                            r_state     <= IDLE;
                        end if;
                        
                end case;
            end if;
        end if;
    end process routing_proc;
    
    inst_uart_rx_axi : entity work.uart_rx_axi
        generic map ( 
            g_clk_freq  => g_clk_freq, 
            g_baud_rate => g_baud_rate 
        )
        port map (
            i_clk          => i_clk,
            i_rst          => w_rst,
            i_rx_serial    => i_uart_rx,
            o_tdata        => w_rx_tdata,
            o_tvalid       => w_rx_tvalid,
            i_tready       => w_rx_tready,
            o_parity_error => w_parity_error
        );

    inst_uart_tx_axi : entity work.uart_tx_axi
        generic map ( 
            g_clk_freq  => g_clk_freq, 
            g_baud_rate => g_baud_rate 
        )
        port map (
            i_clk       => i_clk,
            i_rst       => w_rst,
            i_tdata     => w_tx_tdata,
            i_tvalid    => w_tx_tvalid,
            o_tready    => w_tx_tready,
            o_tx_serial => o_uart_tx
        );

end architecture struct;