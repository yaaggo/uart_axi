# Sistema UART com FIFO e Interface AXI Stream

## 1. Visão Geral da Arquitetura

A arquitetura principal consiste em:

*   **`uart_top`**: O módulo de nível superior que orquestra a comunicação entre o receptor e o transmissor, além de gerar um pulso de reset inicial.
*   **`uart_rx_axi`**: O módulo receptor UART, que encapsula o `uart_rx_core` e uma `fifo_sync`, apresentando uma interface AXI Stream Master para a saída de dados.
*   **`uart_tx_axi`**: O módulo transmissor UART, que encapsula o `uart_tx_core` e uma `fifo_sync`, apresentando uma interface AXI Stream Slave para a entrada de dados.
*   **`uart_rx_core`**: O núcleo do receptor UART, responsável pela decodificação dos bits seriais recebidos em bytes paralelos.
*   **`uart_tx_core`**: O núcleo do transmissor UART, responsável pela codificação de bytes paralelos em um fluxo de bits serial.
*   **`fifo_sync`**: Um módulo FIFO (First-In, First-Out) síncrono genérico, utilizado para armazenar temporariamente os dados entre os cores UART e as interfaces AXI Stream.
*   **`tb_uart_top_fifo`**: Um testbench para simular e verificar o funcionamento do sistema `uart_top` completo, incluindo testes de rajada de bytes e transbordamento da FIFO.
*   **`constraints.xdc`**: Arquivo de restrições para mapeamento de pinos e definição de clock em um FPGA.

A interconexão dos módulos `uart_rx_axi` e `uart_tx_axi` dentro do `uart_top` é feita através de sinais AXI Stream (`w_axis_tdata`, `w_axis_tvalid`, `w_axis_tready`), permitindo que os dados recebidos sejam imediatamente transmitidos de volta (loopback interno).

## 2. Análise Detalhada dos Módulos VHDL

### 2.1. `uart_top.vhd`

Este é o módulo de nível superior que integra o receptor e o transmissor UART. Ele gerencia o reset do sistema e a conexão entre os módulos RX e TX via uma interface AXI Stream interna.

**Entidades e Portas:**

| Porta         | Direção | Tipo        | Descrição                                  |
| :------------ | :------ | :---------- | :----------------------------------------- |
| `i_clk`       | `in`    | `std_logic` | Sinal de clock principal do sistema.       |
| `i_uart_rx`   | `in`    | `std_logic` | Entrada serial de dados UART.              |
| `o_uart_tx`   | `out`   | `std_logic` | Saída serial de dados UART.                |

**Genéricos:**

| Genérico        | Tipo      | Valor Padrão | Descrição                                  |
| :-------------- | :-------- | :----------- | :----------------------------------------- |
| `g_clk_freq`    | `integer` | `25_000_000` | Frequência do clock do sistema em Hz.      |
| `g_baud_rate`   | `integer` | `9600`       | Taxa de transmissão/recepção UART em bps.  |

**Funcionamento:**

1.  **Geração de Reset**: Um contador (`r_reset_counter`) é utilizado para gerar um pulso de reset (`w_rst`) de curta duração na inicialização. O reset é ativo alto e permanece por 100 ciclos de clock, garantindo que todos os módulos sejam inicializados corretamente.
2.  **Instanciação de `uart_rx_axi`**: O módulo receptor é instanciado, conectando a entrada serial `i_uart_rx` e fornecendo os dados recebidos através da interface AXI Stream Master (`o_tdata`, `o_tvalid`, `i_tready`).
3.  **Instanciação de `uart_tx_axi`**: O módulo transmissor é instanciado, recebendo os dados da interface AXI Stream Slave (`i_tdata`, `i_tvalid`, `o_tready`) e enviando-os pela saída serial `o_uart_tx`.
4.  **Loopback Interno**: Os sinais AXI Stream (`w_axis_tdata`, `w_axis_tvalid`, `w_axis_tready`) conectam diretamente a saída do `uart_rx_axi` à entrada do `uart_tx_axi`, criando um loopback onde os dados recebidos são imediatamente transmitidos de volta.

### 2.2. `uart_rx_axi.vhd`

Este módulo atua como um receptor UART completo, incluindo o core de recepção e uma FIFO para armazenar os dados recebidos, expondo-os através de uma interface AXI Stream Master.

**Entidades e Portas:**

| Porta           | Direção | Tipo                     | Descrição                                      |
| :-------------- | :------ | :----------------------- | :--------------------------------------------- |
| `i_clk`         | `in`    | `std_logic`              | Sinal de clock principal.                      |
| `i_rst`         | `in`    | `std_logic`              | Sinal de reset.                                |
| `i_rx_serial`   | `in`    | `std_logic`              | Entrada serial de dados UART.                  |
| `o_tdata`       | `out`   | `std_logic_vector(7 downto 0)` | Dados de saída AXI Stream (8 bits).            |
| `o_tvalid`      | `out`   | `std_logic`              | Sinal de validade de dados AXI Stream.         |
| `i_tready`      | `in`    | `std_logic`              | Sinal de pronto para receber dados AXI Stream. |

**Genéricos:**

| Genérico        | Tipo      | Valor Padrão | Descrição                                  |
| :-------------- | :-------- | :----------- | :----------------------------------------- |
| `g_clk_freq`    | `integer` | `25_000_000` | Frequência do clock do sistema em Hz.      |
| `g_baud_rate`   | `integer` | `9600`       | Taxa de transmissão/recepção UART em bps.  |
| `g_fifo_addr_w` | `integer` | `4`          | Largura do endereço da FIFO (profundidade = 2^`g_fifo_addr_w`). |

**Funcionamento:**

1.  **Instanciação de `uart_rx_core`**: O core do receptor UART é instanciado para converter o fluxo serial `i_rx_serial` em bytes paralelos (`w_rx_core_data`) e um sinal de validade (`w_rx_core_valid`).
2.  **Instanciação de `fifo_sync`**: Uma FIFO síncrona é usada para armazenar os bytes recebidos do `uart_rx_core`. A escrita na FIFO (`i_wr_en`) é ativada quando `w_rx_core_valid` é alto. A leitura da FIFO (`i_rd_en`) é controlada pela lógica AXI Stream.
3.  **Lógica AXI Stream Master**: 
    *   `o_tvalid` é alto quando a FIFO não está vazia (`not w_fifo_empty`), indicando que há dados disponíveis para o consumidor.
    *   `w_fifo_rd_en` é ativado quando o consumidor está pronto (`i_tready`) e a FIFO não está vazia, lendo um byte da FIFO.
    *   `o_tdata` é a saída de dados da FIFO (`w_fifo_rd_data`).

### 2.3. `uart_rx_core.vhd`

Este módulo implementa a lógica fundamental para a recepção de dados UART, incluindo a detecção do bit de start, amostragem dos bits de dados e verificação do bit de stop.

**Entidades e Portas:**

| Porta           | Direção | Tipo                     | Descrição                                      |
| :-------------- | :------ | :----------------------- | :--------------------------------------------- |
| `i_clk`         | `in`    | `std_logic`              | Sinal de clock principal.                      |
| `i_rst`         | `in`    | `std_logic`              | Sinal de reset.                                |
| `i_rx_serial`   | `in`    | `std_logic`              | Entrada serial de dados UART.                  |
| `o_data`        | `out`   | `std_logic_vector(7 downto 0)` | Byte de dados recebido.                        |
| `o_data_valid`  | `out`   | `std_logic`              | Sinal que indica que um novo byte é válido.    |

**Genéricos:**

| Genérico        | Tipo      | Valor Padrão | Descrição                                  |
| :-------------- | :-------- | :----------- | :----------------------------------------- |
| `g_clk_freq`    | `integer` | `25_000_000` | Frequência do clock do sistema em Hz.      |
| `g_baud_rate`   | `integer` | `9600`       | Taxa de transmissão/recepção UART em bps.  |

**Funcionamento:**

1.  **Constantes**: `c_clks_per_bit` calcula o número de ciclos de clock por bit UART. `c_clk_sample_point` define o ponto médio para amostragem de cada bit.
2.  **Máquina de Estados**: O módulo opera através de uma máquina de estados finita (`t_state`) com os seguintes estados:
    *   `s_idle`: Espera pela detecção de um bit de start (transição de `1` para `0` em `i_rx_serial`).
    *   `s_start_bit`: Após detectar o bit de start, aguarda até o ponto de amostragem para confirmar o bit de start e transiciona para `s_data_bits`.
    *   `s_data_bits`: Amostra os 8 bits de dados (LSB primeiro) em intervalos de `c_clks_per_bit`, armazenando-os em `r_rx_data`.
    *   `s_stop_bit`: Após receber todos os bits de dados, aguarda o bit de stop. Ao final do bit de stop, `o_data_valid` é ativado e o estado retorna para `s_idle`.
3.  **Contadores**: `r_clk_counter` conta os ciclos de clock dentro de cada período de bit. `r_bit_index` rastreia qual bit de dados está sendo recebido.

### 2.4. `uart_tx_axi.vhd`

Este módulo atua como um transmissor UART completo, incluindo o core de transmissão e uma FIFO para armazenar os dados a serem transmitidos, recebendo-os através de uma interface AXI Stream Slave.

**Entidades e Portas:**

| Porta           | Direção | Tipo                     | Descrição                                      |
| :-------------- | :------ | :----------------------- | :--------------------------------------------- |
| `i_clk`         | `in`    | `std_logic`              | Sinal de clock principal.                      |
| `i_rst`         | `in`    | `std_logic`              | Sinal de reset.                                |
| `i_tdata`       | `in`    | `std_logic_vector(7 downto 0)` | Dados de entrada AXI Stream (8 bits).          |
| `i_tvalid`      | `in`    | `std_logic`              | Sinal de validade de dados AXI Stream.         |
| `o_tready`      | `buffer`| `std_logic`              | Sinal de pronto para receber dados AXI Stream. |
| `o_tx_serial`   | `out`   | `std_logic`              | Saída serial de dados UART.                    |

**Genéricos:**

| Genérico        | Tipo      | Valor Padrão | Descrição                                  |
| :-------------- | :-------- | :----------- | :----------------------------------------- |
| `g_clk_freq`    | `integer` | `25_000_000` | Frequência do clock do sistema em Hz.      |
| `g_baud_rate`   | `integer` | `9600`       | Taxa de transmissão/recepção UART em bps.  |
| `g_fifo_addr_w` | `integer` | `4`          | Largura do endereço da FIFO (profundidade = 2^`g_fifo_addr_w`). |

**Funcionamento:**

1.  **Instanciação de `fifo_sync`**: Uma FIFO síncrona é usada para armazenar os bytes a serem transmitidos. A escrita na FIFO (`i_wr_en`) é controlada pela lógica AXI Stream. A leitura da FIFO (`i_rd_en`) é ativada quando o `uart_tx_core` não está ocupado e a FIFO não está vazia.
2.  **Instanciação de `uart_tx_core`**: O core do transmissor UART é instanciado para converter bytes paralelos (`w_fifo_rd_data`) em um fluxo serial `o_tx_serial`. O sinal `i_start` do core é ativado para iniciar a transmissão de um byte.
3.  **Lógica AXI Stream Slave**: 
    *   `o_tready` é alto quando a FIFO não está cheia (`not w_fifo_full`), indicando que o módulo está pronto para receber dados do master AXI Stream.
    *   `w_fifo_wr_en` é ativado quando o master envia dados válidos (`i_tvalid`) e o slave está pronto (`o_tready`), escrevendo um byte na FIFO.
4.  **Controle FIFO e Core TX**: 
    *   `w_fifo_rd_en` é ativado quando o `uart_tx_core` não está ocupado (`not w_tx_core_busy`) e a FIFO não está vazia (`not w_fifo_empty`), lendo um byte da FIFO e iniciando a transmissão pelo core.

### 2.5. `uart_tx_core.vhd`

Este módulo implementa a lógica fundamental para a transmissão de dados UART, incluindo a geração do bit de start, bits de dados e bit de stop.

**Entidades e Portas:**

| Porta           | Direção | Tipo                     | Descrição                                      |
| :-------------- | :------ | :----------------------- | :--------------------------------------------- |
| `i_clk`         | `in`    | `std_logic`              | Sinal de clock principal.                      |
| `i_rst`         | `in`    | `std_logic`              | Sinal de reset.                                |
| `i_data`        | `in`    | `std_logic_vector(7 downto 0)` | Byte de dados a ser transmitido.               |
| `i_start`       | `in`    | `std_logic`              | Sinal para iniciar a transmissão de um byte.   |
| `o_tx_serial`   | `out`   | `std_logic`              | Saída serial de dados UART.                    |
| `o_busy`        | `out`   | `std_logic`              | Sinal que indica que o transmissor está ocupado. |

**Genéricos:**

| Genérico        | Tipo      | Valor Padrão | Descrição                                  |
| :-------------- | :-------- | :----------- | :----------------------------------------- |
| `g_clk_freq`    | `integer` | `25_000_000` | Frequência do clock do sistema em Hz.      |
| `g_baud_rate`   | `integer` | `9600`       | Taxa de transmissão/recepção UART em bps.  |

**Funcionamento:**

1.  **Constantes**: `c_clks_per_bit` calcula o número de ciclos de clock por bit UART.
2.  **Máquina de Estados**: O módulo opera através de uma máquina de estados finita (`t_state`) com os seguintes estados:
    *   `s_idle`: Espera pelo sinal `i_start`. Quando `i_start` é alto, carrega `i_data` em `r_tx_data`, ativa `o_busy` e transiciona para `s_start_bit`.
    *   `s_start_bit`: Gera o bit de start (`'0'`) por `c_clks_per_bit` ciclos de clock e transiciona para `s_data_bits`.
    *   `s_data_bits`: Transmite os 8 bits de dados (LSB primeiro) em intervalos de `c_clks_per_bit`.
    *   `s_stop_bit`: Gera o bit de stop (`'1'`) por `c_clks_per_bit` ciclos de clock. Ao final, desativa `o_busy` e retorna para `s_idle`.
3.  **Contadores**: `r_clk_counter` conta os ciclos de clock dentro de cada período de bit. `r_bit_index` rastreia qual bit de dados está sendo transmitido.

### 2.6. `fifo_sync.vhd`

Este é um módulo FIFO síncrono genérico, que pode ser configurado para diferentes larguras de dados e profundidades. Ele gerencia a escrita e leitura de dados de forma assíncrona em relação aos sinais de habilitação, mas síncrona ao clock.

**Entidades e Portas:**

| Porta         | Direção | Tipo                     | Descrição                                  |
| :------------ | :------ | :----------------------- | :----------------------------------------- |
| `i_clk`       | `in`    | `std_logic`              | Sinal de clock principal.                  |
| `i_rst`       | `in`    | `std_logic`              | Sinal de reset.                            |
| `i_wr_en`     | `in`    | `std_logic`              | Habilita a escrita na FIFO.                |
| `i_wr_data`   | `in`    | `std_logic_vector(g_data_width - 1 downto 0)` | Dados a serem escritos na FIFO.            |
| `o_full`      | `buffer`| `std_logic`              | Indica se a FIFO está cheia.               |
| `i_rd_en`     | `in`    | `std_logic`              | Habilita a leitura da FIFO.                |
| `o_rd_data`   | `out`   | `std_logic_vector(g_data_width - 1 downto 0)` | Dados lidos da FIFO.                       |
| `o_empty`     | `buffer`| `std_logic`              | Indica se a FIFO está vazia.               |

**Genéricos:**

| Genérico        | Tipo      | Valor Padrão | Descrição                                  |
| :-------------- | :-------- | :----------- | :----------------------------------------- |
| `g_data_width`  | `integer` | `8`          | Largura dos dados armazenados na FIFO.     |
| `g_addr_width`  | `integer` | `4`          | Largura do endereço da FIFO (profundidade = 2^`g_addr_width`). |

**Funcionamento:**

1.  **Memória Interna**: Um array (`r_memory`) é usado para armazenar os dados. O tamanho do array é determinado por `c_depth = 2**g_addr_width`.
2.  **Ponteiros de Escrita e Leitura**: `r_wr_ptr` e `r_rd_ptr` são ponteiros que indicam a próxima posição de escrita e leitura, respectivamente. Eles são incrementados em cada operação de escrita ou leitura bem-sucedida.
3.  **Contador de Elementos**: `r_count` mantém o número atual de elementos na FIFO. É incrementado na escrita e decrementado na leitura.
4.  **Sinais de Controle**: 
    *   `w_push` é ativado quando `i_wr_en` é alto e a FIFO não está cheia (`not o_full`).
    *   `w_pop` é ativado quando `i_rd_en` é alto e a FIFO não está vazia (`not o_empty`).
5.  **Lógica Síncrona**: Todas as operações de escrita, leitura e atualização dos ponteiros e do contador ocorrem na borda de subida do clock (`rising_edge(i_clk)`).
6.  **Sinais `o_full` e `o_empty`**: São gerados com base no valor de `r_count` e `c_depth`.

### 2.7. `tb_uart_top_fifo.vhd`

Este é o testbench para verificar o funcionamento do módulo `uart_top`. Ele simula a entrada serial de dados e verifica a saída, incluindo testes de rajada de bytes e transbordamento da FIFO.

**Constantes:**

| Constante         | Tipo      | Valor         | Descrição                                  |
| :---------------- | :-------- | :------------ | :----------------------------------------- |
| `c_clk_freq`      | `integer` | `25_000_000`  | Frequência do clock do DUT.                |
| `c_baud_rate`     | `integer` | `9600`        | Taxa de transmissão/recepção do DUT.       |
| `c_clk_period`    | `time`    | `1 sec / c_clk_freq` | Período do clock.                          |
| `c_bit_period`    | `time`    | `1 sec / c_baud_rate` | Período de um bit UART.                    |
| `c_fifo_depth`    | `integer` | `16`          | Profundidade da FIFO (2^4).                |

**Procedimentos:**

*   **`send_byte`**: Um procedimento que simula o envio de um byte de dados serialmente, incluindo o bit de start, 8 bits de dados (LSB primeiro) e o bit de stop. Ele controla o sinal `serial_pin` e aguarda os `bit_period` apropriados.

**Funcionamento:**

1.  **Instanciação do DUT**: O módulo `uart_top` é instanciado como `dut_inst` e conectado aos sinais de teste.
2.  **Geração de Clock**: Um processo (`clk_gen_proc`) gera um sinal de clock contínuo com o período definido por `c_clk_period`.
3.  **Processo de Estímulo (`stim_proc`)**: 
    *   **Inicialização**: Aguarda um tempo para o reset interno do DUT ser concluído.
    *   **Teste 1 (Rajada Curta)**: Envia 4 bytes (`'T'`, `'E'`, `'S'`, `'T'`) em sequência. O objetivo é verificar se o receptor armazena os bytes na FIFO enquanto o transmissor começa a ecoar o primeiro. O testbench aguarda um tempo suficiente para que todos os bytes sejam transmitidos e ecoados.
    *   **Teste 2 (Transbordamento da FIFO)**: Envia 18 bytes (mais do que a capacidade da FIFO de 16 bytes). O objetivo é verificar se o handshake AXI Stream funciona corretamente, pausando a recepção quando a FIFO está cheia e garantindo que todos os bytes sejam transmitidos sem perdas. O testbench aguarda um tempo para a transmissão completa.
    *   **Finalização**: Após os testes, a simulação é concluída.

### 2.8. `constraints.xdc`

Este arquivo define as restrições físicas para o projeto, mapeando os pinos de E/S do FPGA e definindo as características do clock.

**Restrições:**

*   **Clock do Sistema**: 
    *   O pino `i_clk` é mapeado para o pino físico `K4` do FPGA com padrão de E/S `LVCMOS33`.
    *   Um clock com nome `dev_clk` e período de `40.000 ns` (equivalente a 25 MHz) é criado e associado ao pino `i_clk`.
*   **Pinos UART**: 
    *   O pino `i_uart_rx` é mapeado para o pino físico `M3` com padrão de E/S `LVCMOS33`.
    *   O pino `o_uart_tx` é mapeado para o pino físico `R3` com padrão de E/S `LVCMOS33`.