`timescale 1ns / 1ps
// ============================================================
// tx_tb : self-checking test for uart_tx
//   tx_case instantiates one TX + baud generator for a given
//   frame format. A behavioural receiver samples txd at the
//   middle of every bit and compares start, data, parity and
//   stop bits, plus tx_busy / tx_done behaviour.
//   A fast baud (1 Mbaud @ 100 MHz) keeps simulation short.
// ============================================================
module tx_case #(
    parameter DATA_BITS   = 8,
    parameter PARITY_MODE = 0,
    parameter STOP_BITS   = 1,
    parameter NAME = "case",
    parameter SWEEP = 0        // 1 = also change the baud divisor at runtime
)(
    output reg        done,
    output reg [31:0] errors
);
    localparam CLK_FREQ  = 100_000_000;
    localparam BAUD      = 1_000_000;
    localparam DIV0      = (CLK_FREQ + (BAUD*16)/2) / (BAUD*16);   // 6
    reg [15:0] div_val = DIV0;
    integer    BIT_CLKS = DIV0 * 16;                               // 96

    reg clk = 0, rst = 1;
    always #5 clk = ~clk;

    wire tick;
    reg        tx_start = 0;
    reg  [7:0] tx_data  = 0;
    wire       tx_busy, tx_done, txd;

    baud_generator u_baud (
        .clk(clk), .rst(rst), .enable(1'b1), .div_val(div_val), .tick(tick));

    uart_tx #(.DATA_BITS(DATA_BITS), .PARITY_MODE(PARITY_MODE), .STOP_BITS(STOP_BITS)) dut (
        .clk(clk), .rst(rst), .tick_16x(tick),
        .tx_start(tx_start), .tx_data(tx_data),
        .tx_busy(tx_busy), .tx_done(tx_done), .txd(txd));

    // ---------------- monitor / reference receiver ----------------
    reg [7:0] exp_byte;
    reg [7:0] got;
    reg       got_par, exp_par;
    integer   k, s;

    task fail(input [255:0] msg);
        begin
            errors = errors + 1;
            $display("[%0s] FAIL @%0t : %0s (byte=%02h)", NAME, $time, msg, exp_byte);
        end
    endtask

    task check_frame(input [7:0] value);
        reg [7:0] mask;
        begin
            mask     = (8'd1 << DATA_BITS) - 8'd1;
            exp_byte = value & mask;
            got      = 8'h00;

            // fire start pulse
            @(posedge clk); tx_data <= value; tx_start <= 1'b1;
            @(posedge clk); tx_start <= 1'b0;

            // wait start bit
            @(negedge txd);
            if (!tx_busy) fail("tx_busy low during frame");
            repeat (BIT_CLKS/2) @(posedge clk);
            if (txd !== 1'b0) fail("start bit not 0");

            // data bits, LSB first
            for (k = 0; k < DATA_BITS; k = k + 1) begin
                repeat (BIT_CLKS) @(posedge clk);
                got[k] = txd;
            end
            if (got !== exp_byte) fail("data mismatch");

            // parity
            if (PARITY_MODE != 0) begin
                repeat (BIT_CLKS) @(posedge clk);
                got_par = txd;
                exp_par = (PARITY_MODE == 1) ? (^exp_byte) : ~(^exp_byte);
                if (got_par !== exp_par) fail("parity bit wrong");
            end

            // stop bits
            for (s = 0; s < STOP_BITS; s = s + 1) begin
                repeat (BIT_CLKS) @(posedge clk);
                if (txd !== 1'b1) fail("stop bit not 1");
            end

            // done pulse then idle
            repeat (BIT_CLKS/2 + 4) @(posedge clk);
            if (tx_busy) fail("tx_busy still high after frame");
            if (txd !== 1'b1) fail("txd not idle-high after frame");
        end
    endtask

    // tx_done must pulse exactly once per frame
    integer done_cnt = 0;
    always @(posedge clk) if (tx_done) done_cnt = done_cnt + 1;

    integer i, exp_done;
    reg [7:0] vec [0:7];
    initial begin
        done = 0; errors = 0;
        vec[0] = 8'h55; vec[1] = 8'hAA; vec[2] = 8'h00; vec[3] = 8'hFF;
        vec[4] = 8'h01; vec[5] = 8'h80; vec[6] = 8'hA5; vec[7] = 8'h3C;
        repeat (5) @(posedge clk);
        rst = 0;
        repeat (20) @(posedge clk);
        if (txd !== 1'b1) fail("txd not high at idle");

        for (i = 0; i < 8; i = i + 1) begin
            check_frame(vec[i]);
            repeat (10) @(posedge clk);
        end

        // back-to-back: start again immediately after tx_busy falls
        @(posedge clk); tx_data <= 8'h96; tx_start <= 1'b1;
        @(posedge clk); tx_start <= 1'b0;
        wait (tx_busy); wait (!tx_busy);
        check_frame(8'h69);

        // runtime baud change: new divisors applied while idle, frames re-checked
        if (SWEEP) begin
            for (i = 0; i < 4; i = i + 1) begin
                @(negedge clk);
                div_val  = (i == 0) ? 16'd13 : (i == 1) ? 16'd8 : (i == 2) ? 16'd27 : 16'd6;
                BIT_CLKS = div_val * 16;
                repeat (40) @(posedge clk);
                check_frame(8'hC3);
                repeat (10) @(posedge clk);
                check_frame(8'h5A);
                repeat (10) @(posedge clk);
            end
        end

        exp_done = 10 + (SWEEP ? 8 : 0);
        if (done_cnt !== exp_done) begin
            errors = errors + 1;
            $display("[%0s] FAIL tx_done pulse count %0d, expected %0d", NAME, done_cnt, exp_done);
        end
        done = 1;
    end
endmodule

module tx_tb;
    wire [5:0] d;
    wire [31:0] e0, e1, e2, e3, e4, e5;

    //                      DATA PAR STOP
    tx_case #(8, 0, 1, "8N1", 1) c0 (d[0], e0);
    tx_case #(8, 1, 1, "8E1") c1 (d[1], e1);
    tx_case #(8, 2, 1, "8O1") c2 (d[2], e2);
    tx_case #(8, 0, 2, "8N2") c3 (d[3], e3);
    tx_case #(7, 1, 2, "7E2") c4 (d[4], e4);
    tx_case #(5, 2, 1, "5O1") c5 (d[5], e5);

    initial begin
        wait (&d);
        if (e0+e1+e2+e3+e4+e5 == 0) $display("tx_tb: PASS (8N1 8E1 8O1 8N2 7E2 5O1 + runtime baud sweep)");
        else $display("tx_tb: FAIL (%0d errors)", e0+e1+e2+e3+e4+e5);
        $finish;
    end

    initial begin #50_000_000; $display("tx_tb: TIMEOUT"); $finish; end
endmodule
