// ============================================================
// uart_config.vh : default configuration for the UART core
// Frame settings are Verilog parameters (build time).
// Baud rate is programmable at RUN time (baud_sel / div_override).
// ============================================================
`ifndef UART_CONFIG_VH
`define UART_CONFIG_VH

`define CLK_FREQ_HZ     100_000_000
`define DATA_BITS       8
`define PARITY_MODE     0   // 0 = none, 1 = even, 2 = odd
`define STOP_BITS       1   // 1 or 2
`define DEFAULT_BAUD_SEL 4  // 4 = 115200 (see baud_divisor_lut)

`endif
