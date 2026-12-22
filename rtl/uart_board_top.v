`timescale 1ns / 1ps
// ============================================================
// uart_board_top : PYNQ-Z2 wrapper (Phase 7/8)
//   125 MHz sysclk -> clk_wiz_0 (MMCM, 100 MHz, active-high reset,
//   locked) -> reset synchronizer -> uart_echo (8N1, baud selected by sw1)
//
//   btn0          reset
//   sw0           0 = ECHO (PC terminal)   1 = SELFTEST (internal loopback)
//   sw1           baud rate: 0 = 115200, 1 = 9600  (change while idle, then press btn0)
//   uart_rx_in    from USB-serial adapter TX
//   uart_tx_out   to USB-serial adapter RX
//   led[0]        MMCM locked
//   led[1]        toggles on every received byte
//   led[2]        error (parity / framing / overrun / selftest mismatch), sticky
//   led[3]        mode (1 = selftest)
//
// clk_wiz_0 is a Vivado IP (see scripts/create_project.tcl); it is not
// available to the plain-Verilog simulation, so uart_echo is what the
// testbenches exercise.
// ============================================================
module uart_board_top (
    input  wire       sysclk,        // 125 MHz
    input  wire       btn0,
    input  wire       sw0,
    input  wire       sw1,
    input  wire       uart_rx_in,
    output wire       uart_tx_out,
    output wire [3:0] led
);
    wire clk100, locked;

    clk_wiz_0 u_clk (
        .clk_in1 (sysclk),
        .reset   (1'b0),
        .clk_out1(clk100),
        .locked  (locked)
    );

    // reset: asserted asynchronously (button or PLL not locked), released synchronously
    wire       rst_async = btn0 | ~locked;
    reg  [2:0] rst_sr = 3'b111;
    always @(posedge clk100 or posedge rst_async) begin
        if (rst_async) rst_sr <= 3'b111;
        else           rst_sr <= {rst_sr[1:0], 1'b0};
    end
    wire rst = rst_sr[2];

    // inputs from outside the chip: 2-FF synchronizer for the switch
    // (uart_rx_in is synchronized inside uart_rx)
    reg [1:0] sw_s, sw1_s;
    always @(posedge clk100) begin sw_s <= {sw_s[0], sw0}; sw1_s <= {sw1_s[0], sw1}; end

    wire rx_toggle, err_sticky;
    wire [7:0] last_byte;

    uart_echo #(.CLK_FREQ(100_000_000), .DATA_BITS(8),
                .PARITY_MODE(0), .STOP_BITS(1)) u_echo (
        .clk(clk100), .rst(rst), .selftest(sw_s[1]),
        .baud_sel(sw1_s[1] ? 3'd0 : 3'd4), .div_override_en(1'b0), .div_override(16'd0),
        .rxd(uart_rx_in), .txd(uart_tx_out),
        .rx_toggle(rx_toggle), .err_sticky(err_sticky), .last_byte(last_byte));

    assign led = {sw_s[1], err_sticky, rx_toggle, locked};
endmodule
