`timescale 1ns / 1ps
// ============================================================
// parity_checker : combinational parity error detector
//   parity_err = 1 when the received parity bit differs from the
//   parity computed (even/odd per `mode`) over the received data.
//   mode 0 (no parity) never reports an error.
// ============================================================
module parity_checker #(
    parameter DATA_BITS = 8
)(
    input  wire [7:0] data,
    input  wire [1:0] mode,       // 0 none, 1 even, 2 odd
    input  wire       parity_rx,  // received parity bit
    output wire       parity_err
);
    wire expected;
    parity_generator #(.DATA_BITS(DATA_BITS)) u_pg (
        .data(data), .mode(mode), .parity_bit(expected));

    assign parity_err = (mode != 2'd0) && (parity_rx != expected);
endmodule
