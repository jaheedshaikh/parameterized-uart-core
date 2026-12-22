`timescale 1ns / 1ps
// ============================================================
// baud_generator : runtime-programmable tick generator
//
//   tick = 1-clock pulse every div_val clock cycles
//   div_val = round( CLK_FREQ / (baud * 16) )      (16x oversampling tick)
//
//   div_val may change at any time; the new value takes effect within
//   one tick period (a smaller value applies immediately). Values below
//   2 are treated as 2.   @100 MHz: 115200 -> 54, 9600 -> 651, 921600 -> 7
// ============================================================
module baud_generator (
    input  wire        clk,
    input  wire        rst,        // synchronous, active high
    input  wire        enable,     // tie to 1'b1 for free-running
    input  wire [15:0] div_val,    // programmable divisor
    output reg         tick        // 1-cycle pulse every div_val clocks
);
    wire [15:0] div_eff = (div_val < 16'd2) ? 16'd2 : div_val;
    reg  [15:0] cnt;

    always @(posedge clk) begin
        if (rst || !enable) begin
            cnt  <= 16'd0;
            tick <= 1'b0;
        end else if (cnt >= div_eff - 16'd1) begin   // >= so a smaller div_val applies at once
            cnt  <= 16'd0;
            tick <= 1'b1;
        end else begin
            cnt  <= cnt + 16'd1;
            tick <= 1'b0;
        end
    end
endmodule
