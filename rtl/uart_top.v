`timescale 1ns / 1ps
`include "uart_config.vh"
// ============================================================
// uart_top : baud generator + transmitter + receiver
//
// Frame format : parameters (build time)
// Baud rate    : programmable at run time
//     baud_sel         0..7 = 9600 19200 38400 57600 115200 230400 460800 921600
//     div_override_en  1 = use div_override instead of baud_sel
//     div_override     any divisor = round(clk / (baud * 16))
//   Change the baud rate only while the link is idle (tx_busy = 0 and no
//   frame being received); a frame in progress would be corrupted.
// rx_read : pulse (or tie to rx_valid) once rx_data has been consumed.
// ============================================================
module uart_top #(
    parameter CLK_FREQ    = `CLK_FREQ_HZ,
    parameter DATA_BITS   = `DATA_BITS,
    parameter PARITY_MODE = `PARITY_MODE,
    parameter STOP_BITS   = `STOP_BITS
)(
    input  wire        clk,
    input  wire        rst,
    // baud rate control
    input  wire [2:0]  baud_sel,
    input  wire        div_override_en,
    input  wire [15:0] div_override,
    // transmit side
    input  wire        tx_start,
    input  wire [7:0]  tx_data,
    output wire        tx_busy,
    output wire        tx_done,
    output wire        txd,
    // receive side
    input  wire        rxd,
    input  wire        rx_read,
    output wire [7:0]  rx_data,
    output wire        rx_valid,
    output wire        parity_err,
    output wire        frame_err,
    output wire        overrun_err
);
    wire [15:0] lut_div;
    wire [15:0] div_val = div_override_en ? div_override : lut_div;
    wire        tick_16x;

    baud_divisor_lut #(.CLK_FREQ(CLK_FREQ)) u_lut (.baud_sel(baud_sel), .div_val(lut_div));

    baud_generator u_baud (
        .clk(clk), .rst(rst), .enable(1'b1), .div_val(div_val), .tick(tick_16x));

    uart_tx #(.DATA_BITS(DATA_BITS), .PARITY_MODE(PARITY_MODE), .STOP_BITS(STOP_BITS)) u_tx (
        .clk(clk), .rst(rst), .tick_16x(tick_16x),
        .tx_start(tx_start), .tx_data(tx_data),
        .tx_busy(tx_busy), .tx_done(tx_done), .txd(txd));

    uart_rx #(.DATA_BITS(DATA_BITS), .PARITY_MODE(PARITY_MODE), .STOP_BITS(STOP_BITS)) u_rx (
        .clk(clk), .rst(rst), .tick_16x(tick_16x), .rxd(rxd), .rx_read(rx_read),
        .rx_data(rx_data), .rx_valid(rx_valid),
        .parity_err(parity_err), .frame_err(frame_err), .overrun_err(overrun_err));
endmodule
