`timescale 1ns / 1ps
`include "uart_config.vh"
// ============================================================
// uart_echo : hardware-test application around uart_top
//
//  selftest = 0 (ECHO)     every byte received on rxd is sent back on txd
//                          (type in a PC terminal and see it echoed).
//                          A 1-byte buffer lets back-to-back bytes through.
//  selftest = 1 (SELFTEST) no cable needed: txd is looped to rxd internally,
//                          an incrementing byte is sent every SELFTEST_TICKS
//                          clocks and the received byte is checked.
//
//  baud_sel / div_override_en / div_override : runtime baud rate (see uart_top)
//  rx_toggle  : toggles on every received byte (traffic LED)
//  err_sticky : set by any parity / framing / overrun error or a self-test
//               mismatch; cleared only by rst
//  last_byte  : most recently received byte
// ============================================================
module uart_echo #(
    parameter CLK_FREQ       = `CLK_FREQ_HZ,
    parameter DATA_BITS      = `DATA_BITS,
    parameter PARITY_MODE    = `PARITY_MODE,
    parameter STOP_BITS      = `STOP_BITS,
    parameter SELFTEST_TICKS = 5_000_000          // 50 ms @ 100 MHz
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       selftest,
    input  wire [2:0] baud_sel,
    input  wire       div_override_en,
    input  wire [15:0] div_override,
    input  wire       rxd,
    output wire       txd,
    output reg        rx_toggle,
    output reg        err_sticky,
    output reg  [7:0] last_byte
);
    localparam [7:0] MASK = (8'd1 << DATA_BITS) - 8'd1;

    wire rxd_in = selftest ? txd : rxd;

    reg        tx_start;
    reg  [7:0] tx_data;
    wire       tx_busy, rx_valid, parity_err, frame_err, overrun_err;
    wire [7:0] rx_data;

    uart_top #(.CLK_FREQ(CLK_FREQ), .DATA_BITS(DATA_BITS),
               .PARITY_MODE(PARITY_MODE), .STOP_BITS(STOP_BITS)) u_uart (
        .clk(clk), .rst(rst),
        .baud_sel(baud_sel), .div_override_en(div_override_en), .div_override(div_override),
        .tx_start(tx_start), .tx_data(tx_data), .tx_busy(tx_busy), .tx_done(), .txd(txd),
        .rxd(rxd_in), .rx_read(rx_valid), .rx_data(rx_data), .rx_valid(rx_valid),
        .parity_err(parity_err), .frame_err(frame_err), .overrun_err(overrun_err));

    reg        have_buf;
    reg  [7:0] buf_byte;
    reg [31:0] timer;
    reg  [7:0] st_tx_byte, st_rx_exp;

    always @(posedge clk) begin
        if (rst) begin
            tx_start <= 1'b0; tx_data <= 8'h00; have_buf <= 1'b0; buf_byte <= 8'h00;
            timer <= 32'd0; st_tx_byte <= 8'h00; st_rx_exp <= 8'h00;
            rx_toggle <= 1'b0; err_sticky <= 1'b0; last_byte <= 8'h00;
        end else begin
            tx_start <= 1'b0;

            // ---- transmit side (before the receive side so a new byte wins the buffer) ----
            if (selftest) begin
                have_buf <= 1'b0;
                timer    <= timer + 32'd1;
                if (timer >= SELFTEST_TICKS && !tx_busy && !tx_start) begin
                    timer      <= 32'd0;
                    tx_data    <= st_tx_byte;
                    st_tx_byte <= st_tx_byte + 8'd1;
                    tx_start   <= 1'b1;
                end
            end else if (have_buf && !tx_busy && !tx_start) begin
                tx_data  <= buf_byte;
                tx_start <= 1'b1;
                have_buf <= 1'b0;
            end

            // ---- receive side ----
            if (rx_valid) begin
                rx_toggle <= ~rx_toggle;
                last_byte <= rx_data;
                if (parity_err || frame_err) err_sticky <= 1'b1;
                if (selftest) begin
                    if (rx_data !== (st_rx_exp & MASK)) err_sticky <= 1'b1;
                    st_rx_exp <= st_rx_exp + 8'd1;
                end else begin
                    buf_byte <= rx_data;
                    have_buf <= 1'b1;
                end
            end
            if (overrun_err) err_sticky <= 1'b1;
        end
    end
endmodule
