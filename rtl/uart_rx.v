`timescale 1ns / 1ps
`include "uart_config.vh"
// ============================================================
// uart_rx : UART receiver, 16x oversampling
//
//  - 2-FF synchronizer on rxd (metastability protection)
//  - falling-edge start detection; start bit re-checked at its middle
//    (8 ticks later) so glitches shorter than half a bit are rejected
//  - every following bit is sampled 16 ticks later, i.e. mid-bit
//  - receiver re-arms only after the line has been seen high, so a
//    framing error (line stuck low) is not mistaken for a new start
//
//  Outputs (all 1-clock pulses, produced together at mid stop bit):
//    rx_valid    new byte on rx_data
//    parity_err  parity mismatch      (reported with rx_valid)
//    frame_err   stop bit was 0       (reported with rx_valid)
//    overrun_err a byte finished while the previous one was not yet
//                acknowledged with rx_read; the NEW byte is dropped
//  rx_read : pulse after the byte on rx_data has been consumed.
// ============================================================
module uart_rx #(
    parameter DATA_BITS   = `DATA_BITS,
    parameter PARITY_MODE = `PARITY_MODE,
    parameter STOP_BITS   = `STOP_BITS
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       tick_16x,
    input  wire       rxd,
    input  wire       rx_read,
    output reg  [7:0] rx_data,
    output reg        rx_valid,
    output reg        parity_err,
    output reg        frame_err,
    output reg        overrun_err
);
    localparam [2:0] S_IDLE = 3'd0, S_START = 3'd1, S_DATA = 3'd2,
                     S_PARITY = 3'd3, S_STOP = 3'd4;

    // ---- input synchronizer ----
    reg rxd_s1, rxd_s2;
    always @(posedge clk) begin
        if (rst) begin rxd_s1 <= 1'b1; rxd_s2 <= 1'b1; end
        else     begin rxd_s1 <= rxd;  rxd_s2 <= rxd_s1; end
    end

    reg [2:0] state;
    reg [3:0] tick_cnt;
    reg [2:0] bit_idx;
    reg       stop_idx;
    reg       armed;        // line has been seen high since the last frame
    reg       pending;      // rx_data holds a byte not yet acknowledged
    reg [7:0] data_reg;
    reg       par_rx;
    reg       stop_bad;     // a stop bit sampled as 0

    wire par_err_w;
    parity_checker #(.DATA_BITS(DATA_BITS)) u_pc (
        .data(data_reg), .mode(PARITY_MODE[1:0]),
        .parity_rx(par_rx), .parity_err(par_err_w));

    always @(posedge clk) begin
        if (rst) begin
            state <= S_IDLE; tick_cnt <= 4'd0; bit_idx <= 3'd0; stop_idx <= 1'b0;
            armed <= 1'b0; pending <= 1'b0; data_reg <= 8'h00; par_rx <= 1'b0;
            stop_bad <= 1'b0; rx_data <= 8'h00;
            rx_valid <= 1'b0; parity_err <= 1'b0; frame_err <= 1'b0; overrun_err <= 1'b0;
        end else begin
            rx_valid <= 1'b0; parity_err <= 1'b0; frame_err <= 1'b0; overrun_err <= 1'b0;
            if (rx_read) pending <= 1'b0;

            case (state)
                S_IDLE: begin
                    if (rxd_s2)
                        armed <= 1'b1;
                    else if (armed && tick_16x) begin   // low level seen on a tick after being high
                        armed    <= 1'b0;
                        tick_cnt <= 4'd0;
                        state    <= S_START;
                    end
                end

                S_START: if (tick_16x) begin
                    if (tick_cnt == 4'd7) begin
                        if (!rxd_s2) begin               // still low at mid start bit: real start
                            tick_cnt <= 4'd0;
                            bit_idx  <= 3'd0;
                            data_reg <= 8'h00;
                            stop_bad <= 1'b0;
                            state    <= S_DATA;
                        end else
                            state <= S_IDLE;             // glitch: ignore
                    end else
                        tick_cnt <= tick_cnt + 4'd1;
                end

                S_DATA: if (tick_16x) begin
                    if (tick_cnt == 4'd15) begin
                        tick_cnt <= 4'd0;
                        data_reg[bit_idx] <= rxd_s2;     // LSB first, right-aligned
                        if (bit_idx == DATA_BITS - 1)
                            state <= (PARITY_MODE != 0) ? S_PARITY : S_STOP;
                        else
                            bit_idx <= bit_idx + 3'd1;
                        stop_idx <= 1'b0;
                    end else
                        tick_cnt <= tick_cnt + 4'd1;
                end

                S_PARITY: if (tick_16x) begin
                    if (tick_cnt == 4'd15) begin
                        tick_cnt <= 4'd0;
                        par_rx   <= rxd_s2;
                        state    <= S_STOP;
                    end else
                        tick_cnt <= tick_cnt + 4'd1;
                end

                S_STOP: if (tick_16x) begin
                    if (tick_cnt == 4'd15) begin
                        tick_cnt <= 4'd0;
                        if (!rxd_s2) stop_bad <= 1'b1;
                        if (stop_idx == (STOP_BITS == 2 ? 1'b1 : 1'b0)) begin
                            // ---- frame complete (mid last stop bit) ----
                            state <= S_IDLE;
                            if (pending && !rx_read)
                                overrun_err <= 1'b1;     // previous byte not read: drop this one
                            else begin
                                rx_data    <= data_reg;
                                rx_valid   <= 1'b1;
                                pending    <= 1'b1;
                                parity_err <= par_err_w;
                                frame_err  <= stop_bad | ~rxd_s2;
                            end
                        end else
                            stop_idx <= 1'b1;
                    end else
                        tick_cnt <= tick_cnt + 4'd1;
                end

                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
