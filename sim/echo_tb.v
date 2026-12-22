`timescale 1ns / 1ps
// ============================================================
// echo_tb : tests the hardware-test application uart_echo
//   A) ECHO mode: 16 bytes sent back-to-back into rxd must come back
//      on txd unchanged and in order; then a framing error must set
//      err_sticky.
//   B) SELFTEST mode: internal loopback must emit 0,1,2,... and
//      err_sticky must stay 0.
//   Fast baud (1 Mbaud) and short self-test period keep it quick.
// ============================================================
module echo_env #(parameter SELF = 0, parameter NAME = "echo")(
    output reg        done,
    output reg [31:0] errors
);
    localparam BIT_CLKS = 96;
    reg clk = 0, rst = 1, rxd = 1;
    always #5 clk = ~clk;
    wire txd, rx_toggle, err_sticky; wire [7:0] last_byte;

    uart_echo #(.CLK_FREQ(100_000_000), .DATA_BITS(8),
                .PARITY_MODE(0), .STOP_BITS(1), .SELFTEST_TICKS(3000)) dut (
        .clk(clk), .rst(rst), .selftest(SELF[0]),
        .baud_sel(3'd4), .div_override_en(1'b1), .div_override(16'd6),   // 1 Mbaud for a short simulation
        .rxd(rxd), .txd(txd),
        .rx_toggle(rx_toggle), .err_sticky(err_sticky), .last_byte(last_byte));

    // reference receiver on txd
    reg [7:0] cap [0:255]; integer cap_n = 0; reg [7:0] b; integer k;
    initial begin
        wait (!rst);
        forever begin
            @(negedge txd);
            repeat (BIT_CLKS/2) @(posedge clk);
            if (txd !== 1'b0) begin errors = errors + 1; $display("[%0s] FAIL bad start bit", NAME); end
            for (k = 0; k < 8; k = k + 1) begin repeat (BIT_CLKS) @(posedge clk); b[k] = txd; end
            repeat (BIT_CLKS) @(posedge clk);
            if (txd !== 1'b1) begin errors = errors + 1; $display("[%0s] FAIL bad stop bit", NAME); end
            cap[cap_n] = b; cap_n = cap_n + 1;
        end
    end

    task send(input [7:0] v, input bad_stop);
        integer j;
        begin
            rxd <= 1'b0; repeat (BIT_CLKS) @(posedge clk);
            for (j = 0; j < 8; j = j + 1) begin rxd <= v[j]; repeat (BIT_CLKS) @(posedge clk); end
            rxd <= bad_stop ? 1'b0 : 1'b1; repeat (BIT_CLKS) @(posedge clk);
            rxd <= 1'b1;
        end
    endtask

    integer i; reg [7:0] sent [0:15];
    initial begin
        done = 0; errors = 0;
        repeat (5) @(posedge clk); rst = 0; repeat (50) @(posedge clk);
        if (!SELF) begin
            for (i = 0; i < 16; i = i + 1) begin sent[i] = (i * 53 + 7) ^ 8'h5A; send(sent[i], 0); end   // no gap
            repeat (BIT_CLKS * 14) @(posedge clk);
            if (cap_n !== 16) begin errors = errors + 1; $display("[%0s] FAIL echoed %0d of 16 bytes", NAME, cap_n); end
            for (i = 0; i < cap_n && i < 16; i = i + 1)
                if (cap[i] !== sent[i]) begin errors = errors + 1; $display("[%0s] FAIL byte %0d echoed %02h expected %02h", NAME, i, cap[i], sent[i]); end
            if (err_sticky) begin errors = errors + 1; $display("[%0s] FAIL err_sticky set on clean traffic", NAME); end
            send(8'h11, 1);                                   // framing error
            repeat (BIT_CLKS * 3) @(posedge clk);
            if (!err_sticky) begin errors = errors + 1; $display("[%0s] FAIL framing error did not set err_sticky", NAME); end
        end else begin
            wait (cap_n >= 20);
            repeat (BIT_CLKS * 12) @(posedge clk);
            for (i = 0; i < 20; i = i + 1)
                if (cap[i] !== i[7:0]) begin errors = errors + 1; $display("[%0s] FAIL selftest byte %0d = %02h", NAME, i, cap[i]); end
            if (err_sticky) begin errors = errors + 1; $display("[%0s] FAIL selftest reported an error", NAME); end
        end
        done = 1;
    end
endmodule

module echo_tb;
    wire d0, d1; wire [31:0] e0, e1;
    echo_env #(0, "ECHO")     a (d0, e0);
    echo_env #(1, "SELFTEST") b (d1, e1);
    initial begin
        wait (d0 && d1);
        if (e0 + e1 == 0) $display("echo_tb: PASS (echo of 16 back-to-back bytes, framing-error flag, selftest sequence)");
        else $display("echo_tb: FAIL (%0d errors)", e0 + e1);
        $finish;
    end
    initial begin #50_000_000; $display("echo_tb: TIMEOUT"); $finish; end
endmodule
