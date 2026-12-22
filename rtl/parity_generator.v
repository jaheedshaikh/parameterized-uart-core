`timescale 1ns / 1ps
// ============================================================
// parity_generator : combinational parity of the data word
//   mode 0 : none (output 0)
//   mode 1 : even parity (total number of 1s incl. parity is even)
//   mode 2 : odd  parity (total number of 1s incl. parity is odd)
// Only the lower DATA_BITS bits are used.
// ============================================================
module parity_generator #(
    parameter DATA_BITS = 8
)(
    input  wire [7:0] data,
    input  wire [1:0] mode,
    output reg        parity_bit
);
    reg [7:0] masked;
    integer   i;

    always @(*) begin
        masked = 8'h00;
        for (i = 0; i < 8; i = i + 1)
            if (i < DATA_BITS) masked[i] = data[i];

        case (mode)
            2'd1:    parity_bit =  (^masked);
            2'd2:    parity_bit = ~(^masked);
            default: parity_bit = 1'b0;
        endcase
    end
endmodule
