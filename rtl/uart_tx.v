`timescale 1ns / 1ps
`include "uart_config.vh"
// ============================================================
// uart_tx : UART transmitter
//   Frame : idle(1) | start(0) | D0..Dn-1 (LSB first) |
//           [parity] | stop(1) x STOP_BITS
//   Timing: every bit lasts exactly 16 tick_16x pulses.
//   Handshake: pulse tx_start while tx_busy = 0.
//              tx_busy is high for the whole frame,
//              tx_done is a 1-cycle pulse after the last stop bit.
// ============================================================
module uart_tx #(
    parameter DATA_BITS   = `DATA_BITS,    // 5..8
    parameter PARITY_MODE = `PARITY_MODE,  // 0 none, 1 even, 2 odd
    parameter STOP_BITS   = `STOP_BITS     // 1 or 2
)(
    input  wire       clk,
    input  wire       rst,        // synchronous, active high
    input  wire       tick_16x,   // from baud_generator
    input  wire       tx_start,
    input  wire [7:0] tx_data,
    output reg        tx_busy,
    output reg        tx_done,
    output reg        txd
);
    localparam [2:0] S_IDLE   = 3'd0,
                     S_LOAD   = 3'd1,   // wait for tick boundary
                     S_START  = 3'd2,
                     S_DATA   = 3'd3,
                     S_PARITY = 3'd4,
                     S_STOP   = 3'd5;

    reg [2:0] state;
    reg [3:0] tick_cnt;     // 0..15 within one bit
    reg [2:0] bit_idx;
    reg       stop_idx;
    reg [7:0] data_reg;

    wire parity_bit;
    parity_generator #(.DATA_BITS(DATA_BITS)) u_pg (
        .data       (data_reg),
        .mode       (PARITY_MODE[1:0]),
        .parity_bit (parity_bit)
    );

    wire bit_end = tick_16x && (tick_cnt == 4'd15);

    always @(posedge clk) begin
        if (rst) begin
            state    <= S_IDLE;
            tick_cnt <= 4'd0;
            bit_idx  <= 3'd0;
            stop_idx <= 1'b0;
            data_reg <= 8'h00;
            tx_busy  <= 1'b0;
            tx_done  <= 1'b0;
            txd      <= 1'b1;
        end else begin
            tx_done <= 1'b0;

            case (state)
                S_IDLE: begin
                    txd <= 1'b1;
                    if (tx_start) begin
                        data_reg <= tx_data;
                        tx_busy  <= 1'b1;
                        state    <= S_LOAD;
                    end
                end

                // align start bit to a tick so every bit is exactly 16 ticks
                S_LOAD: begin
                    if (tick_16x) begin
                        txd      <= 1'b0;
                        tick_cnt <= 4'd0;
                        state    <= S_START;
                    end
                end

                S_START: begin
                    if (tick_16x) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt <= 4'd0;
                            bit_idx  <= 3'd0;
                            txd      <= data_reg[0];
                            state    <= S_DATA;
                        end else
                            tick_cnt <= tick_cnt + 4'd1;
                    end
                end

                S_DATA: begin
                    if (tick_16x) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt <= 4'd0;
                            if (bit_idx == DATA_BITS - 1) begin
                                stop_idx <= 1'b0;
                                if (PARITY_MODE != 0) begin
                                    txd   <= parity_bit;
                                    state <= S_PARITY;
                                end else begin
                                    txd   <= 1'b1;
                                    state <= S_STOP;
                                end
                            end else begin
                                bit_idx <= bit_idx + 3'd1;
                                txd     <= data_reg[bit_idx + 3'd1];
                            end
                        end else
                            tick_cnt <= tick_cnt + 4'd1;
                    end
                end

                S_PARITY: begin
                    if (tick_16x) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt <= 4'd0;
                            stop_idx <= 1'b0;
                            txd      <= 1'b1;
                            state    <= S_STOP;
                        end else
                            tick_cnt <= tick_cnt + 4'd1;
                    end
                end

                S_STOP: begin
                    txd <= 1'b1;
                    if (tick_16x) begin
                        if (tick_cnt == 4'd15) begin
                            tick_cnt <= 4'd0;
                            if (stop_idx == (STOP_BITS == 2 ? 1'b1 : 1'b0)) begin
                                tx_busy <= 1'b0;
                                tx_done <= 1'b1;
                                state   <= S_IDLE;
                            end else
                                stop_idx <= stop_idx + 1'b1;
                        end else
                            tick_cnt <= tick_cnt + 4'd1;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end
endmodule
