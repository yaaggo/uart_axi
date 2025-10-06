# clock do sistema (25 mhz)
set_property -dict {PACKAGE_PIN K4 IOSTANDARD LVCMOS33} [get_ports i_clk]
create_clock -name dev_clk -period 40.000 [get_ports i_clk]

# pinos da uart
set_property -dict {PACKAGE_PIN M3 IOSTANDARD LVCMOS33} [get_ports i_uart_rx]
set_property -dict {PACKAGE_PIN R3 IOSTANDARD LVCMOS33} [get_ports o_uart_tx]