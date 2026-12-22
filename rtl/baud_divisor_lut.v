`timescale 1ns / 1ps
`include "uart_config.vh"
// ============================================================
// baud_divisor_lut : baud_sel -> div_val for baud_generator
//   div_val = round(CLK_FREQ / (baud * 16))
//   sel : 0=9600  1=19200  2=38400  3=57600
//         4=115200 5=230400 6=460800 7=921600
//   At 100 MHz the divisors are 651 326 163 109 54 27 14 7.
//   Note: 460800 and 921600 have about -3.1 % baud error at 100 MHz.
// ============================================================
module baud_divisor_lut #(
    parameter CLK_FREQ = `CLK_FREQ_HZ
)(
    input  wire [2:0]  baud_sel,
    output reg  [15:0] div_val
);
    function [15:0] calc;
        input integer baud;
        begin
            calc = (CLK_FREQ + baud * 8) / (baud * 16);
        end
    endfunction

    always @(*) begin
        case (baud_sel)
            3'd0:    div_val = calc(9600);
            3'd1:    div_val = calc(19200);
            3'd2:    div_val = calc(38400);
            3'd3:    div_val = calc(57600);
            3'd4:    div_val = calc(115200);
            3'd5:    div_val = calc(230400);
            3'd6:    div_val = calc(460800);
            default: div_val = calc(921600);
        endcase
    end
endmodule
