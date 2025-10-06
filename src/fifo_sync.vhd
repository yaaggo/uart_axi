library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity fifo_sync is
    generic (
        g_data_width : integer := 8;
        g_addr_width : integer := 4
    );
    port (
        -- interface do sistema
        i_clk        : in  std_logic;
        i_rst        : in  std_logic;
        -- interface de escrita
        i_wr_en      : in  std_logic;
        i_wr_data    : in  std_logic_vector(g_data_width - 1 downto 0);
        o_full       : buffer std_logic;
        -- interface de leitura
        i_rd_en      : in  std_logic;
        o_rd_data    : out std_logic_vector(g_data_width - 1 downto 0);
        o_empty      : buffer std_logic
    );
end entity fifo_sync;

architecture rtl of fifo_sync is
    constant c_depth : integer := 2**g_addr_width;

    type t_memory is array (0 to c_depth - 1) of std_logic_vector(g_data_width - 1 downto 0);
    signal r_memory : t_memory;

    signal r_wr_ptr  : unsigned(g_addr_width - 1 downto 0) := (others => '0');
    signal r_rd_ptr  : unsigned(g_addr_width - 1 downto 0) := (others => '0');
    signal r_count   : integer range 0 to c_depth := 0;

    signal w_push    : std_logic;
    signal w_pop     : std_logic;

begin

    w_push <= i_wr_en and not o_full;
    w_pop  <= i_rd_en and not o_empty;

    process(i_clk)
    begin
        if rising_edge(i_clk) then
            if i_rst = '1' then
                r_wr_ptr <= (others => '0');
                r_rd_ptr <= (others => '0');
                r_count  <= 0;
            else
                -- logica de escrita
                if w_push = '1' then
                    r_memory(to_integer(r_wr_ptr)) <= i_wr_data;
                    r_wr_ptr <= r_wr_ptr + 1;
                end if;

                -- logica de leitura
                if w_pop = '1' then
                    r_rd_ptr <= r_rd_ptr + 1;
                end if;

                -- logica do contador de preenchimento
                if w_push = '1' and w_pop = '0' then
                    r_count <= r_count + 1;
                elsif w_push = '0' and w_pop = '1' then
                    r_count <= r_count - 1;
                end if;
            end if;
        end if;
    end process;

    o_rd_data <= r_memory(to_integer(r_rd_ptr));

    o_empty <= '1' when r_count = 0 else '0';
    o_full  <= '1' when r_count = c_depth else '0';

end architecture rtl;