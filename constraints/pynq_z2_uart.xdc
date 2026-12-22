## ============================================================
## pynq_z2_uart.xdc : constraints for uart_board_top (PYNQ-Z2)
##
## VERIFY EVERY PIN against the official PYNQ-Z2 master XDC
## (TUL / Xilinx university program) before generating the bitstream.
## These were written from memory of that file.
## ============================================================

## 125 MHz system clock
set_property -dict { PACKAGE_PIN H16 IOSTANDARD LVCMOS33 } [get_ports { sysclk }]
create_clock -add -name sys_clk_pin -period 8.000 -waveform {0 4} [get_ports { sysclk }]

## Reset button (BTN0), mode switch (SW0) and baud-rate switch (SW1: 0 = 115200, 1 = 9600)
set_property -dict { PACKAGE_PIN D19 IOSTANDARD LVCMOS33 } [get_ports { btn0 }]
set_property -dict { PACKAGE_PIN M20 IOSTANDARD LVCMOS33 } [get_ports { sw0 }]
set_property -dict { PACKAGE_PIN M19 IOSTANDARD LVCMOS33 } [get_ports { sw1 }]

## LEDs LD0..LD3
set_property -dict { PACKAGE_PIN R14 IOSTANDARD LVCMOS33 } [get_ports { led[0] }]
set_property -dict { PACKAGE_PIN P14 IOSTANDARD LVCMOS33 } [get_ports { led[1] }]
set_property -dict { PACKAGE_PIN N16 IOSTANDARD LVCMOS33 } [get_ports { led[2] }]
set_property -dict { PACKAGE_PIN M14 IOSTANDARD LVCMOS33 } [get_ports { led[3] }]

## UART on PMODA (JA): pin 1 = FPGA TX out, pin 2 = FPGA RX in.
## Connect a 3.3 V USB-serial adapter: adapter RX -> JA pin 1, adapter TX -> JA pin 2, GND -> GND.
## (The board's on-board USB-UART goes to the Zynq PS, not to the PL.)
set_property -dict { PACKAGE_PIN Y18 IOSTANDARD LVCMOS33 } [get_ports { uart_tx_out }]
set_property -dict { PACKAGE_PIN Y19 IOSTANDARD LVCMOS33 } [get_ports { uart_rx_in }]

## asynchronous, human-speed / external inputs: no timing relationship to the clock
set_false_path -from [get_ports { btn0 sw0 sw1 uart_rx_in }]
set_false_path -to   [get_ports { led[*] uart_tx_out }]
