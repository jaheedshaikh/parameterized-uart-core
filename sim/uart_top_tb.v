`timescale 1ns / 1ps
// ============================================================
// uart_top_tb : loopback tests (txd -> rxd) of the integrated core
//   top_case  : six frame formats with a custom divisor (div_override = 6,
//               1 Mbaud) plus 8N1 with baud_sel = 4 (115200): 24 back-to-back
//               bytes, scoreboard, zero parity/framing/overrun errors
//   top_sweep : runtime baud programming. The SAME core is switched through
//               all 8 baud_sel rates (9600 .. 921600) and then a custom
//               override divisor, while idle; every byte must loop back intact
//               and the real bit time on txd is measured against 16*div clocks.
// ============================================================
module top_case #(
    parameter DATA_BITS   = 8,
    parameter PARITY_MODE = 0,
    parameter STOP_BITS   = 1,
    parameter USE_SEL     = 0,     // 0: div_override = 6 ; 1: baud_sel = 4 (115200)
    parameter NBYTES      = 24,
    parameter NAME        = "case"
)(
    output reg        done,
    output reg [31:0] errors
);
    localparam DIVV     = USE_SEL ? 54 : 6;
    localparam BIT_CLKS = DIVV * 16;
    localparam [7:0] MASK = (8'd1 << DATA_BITS) - 8'd1;

    reg clk = 0, rst = 1;
    always #5 clk = ~clk;
    reg        tx_start = 0;
    reg  [7:0] tx_data  = 0;
    wire       tx_busy, tx_done, txd, rx_valid, parity_err, frame_err, overrun_err;
    wire [7:0] rx_data;

    uart_top #(.CLK_FREQ(100_000_000), .DATA_BITS(DATA_BITS),
               .PARITY_MODE(PARITY_MODE), .STOP_BITS(STOP_BITS)) dut (
        .clk(clk), .rst(rst),
        .baud_sel(3'd4), .div_override_en(!USE_SEL), .div_override(16'd6),
        .tx_start(tx_start), .tx_data(tx_data), .tx_busy(tx_busy), .tx_done(tx_done), .txd(txd),
        .rxd(txd), .rx_read(rx_valid), .rx_data(rx_data), .rx_valid(rx_valid),
        .parity_err(parity_err), .frame_err(frame_err), .overrun_err(overrun_err));

    reg [7:0] exp_mem [0:255];
    integer wr = 0, rd = 0, perr = 0, ferr = 0, oerr = 0, dones = 0;

    always @(posedge clk) begin
        if (rx_valid) begin
            if (rd >= wr) begin errors = errors + 1; $display("[%0s] FAIL unexpected byte %02h", NAME, rx_data); end
            else if (rx_data !== exp_mem[rd]) begin
                errors = errors + 1;
                $display("[%0s] FAIL byte %0d: got %02h expected %02h", NAME, rd, rx_data, exp_mem[rd]);
            end
            rd = rd + 1;
            if (parity_err) perr = perr + 1;
            if (frame_err)  ferr = ferr + 1;
        end
        if (overrun_err) oerr = oerr + 1;
        if (tx_done)     dones = dones + 1;
    end

    integer i;
    reg [7:0] v;
    initial begin
        done = 0; errors = 0;
        repeat (5) @(posedge clk); rst = 0; repeat (20) @(posedge clk);
        for (i = 0; i < NBYTES; i = i + 1) begin
            v = (i * 37 + 11) ^ (i << 3);
            wait (!tx_busy);
            @(posedge clk);
            tx_data <= v; exp_mem[wr] = v & MASK; wr = wr + 1;
            tx_start <= 1'b1; @(posedge clk); tx_start <= 1'b0;
            repeat (2) @(posedge clk);
        end
        wait (!tx_busy);
        repeat (BIT_CLKS * 2) @(posedge clk);
        if (rd !== NBYTES)    begin errors = errors + 1; $display("[%0s] FAIL received %0d of %0d bytes", NAME, rd, NBYTES); end
        if (dones !== NBYTES) begin errors = errors + 1; $display("[%0s] FAIL tx_done count %0d", NAME, dones); end
        if (perr || ferr || oerr) begin errors = errors + 1; $display("[%0s] FAIL parity=%0d frame=%0d overrun=%0d", NAME, perr, ferr, oerr); end
        done = 1;
    end
endmodule

// ------------------------------------------------------------
module top_sweep (
    output reg        done,
    output reg [31:0] errors
);
    reg clk = 0, rst = 1;
    always #5 clk = ~clk;
    reg        tx_start = 0, ov_en = 0;
    reg  [2:0] baud_sel = 3'd4;
    reg [15:0] ov = 16'd0;
    reg  [7:0] tx_data = 0;
    wire       tx_busy, tx_done, txd, rx_valid, parity_err, frame_err, overrun_err;
    wire [7:0] rx_data;

    uart_top #(.CLK_FREQ(100_000_000), .DATA_BITS(8), .PARITY_MODE(0), .STOP_BITS(1)) dut (
        .clk(clk), .rst(rst),
        .baud_sel(baud_sel), .div_override_en(ov_en), .div_override(ov),
        .tx_start(tx_start), .tx_data(tx_data), .tx_busy(tx_busy), .tx_done(tx_done), .txd(txd),
        .rxd(txd), .rx_read(rx_valid), .rx_data(rx_data), .rx_valid(rx_valid),
        .parity_err(parity_err), .frame_err(frame_err), .overrun_err(overrun_err));

    // scoreboard
    reg [7:0] exp_mem [0:255];
    integer wr = 0, rd = 0, bad = 0;
    always @(posedge clk) begin
        if (rx_valid) begin
            if (rd >= wr || rx_data !== exp_mem[rd]) begin errors = errors + 1; $display("[sweep] FAIL byte %0d got %02h", rd, rx_data); end
            rd = rd + 1;
            if (parity_err || frame_err) bad = bad + 1;
        end
        if (overrun_err) bad = bad + 1;
    end

    integer meas_bit;

    task send(input [7:0] val);
        begin
            wait (!tx_busy); @(posedge clk);
            tx_data <= val; exp_mem[wr] = val; wr = wr + 1;
            tx_start <= 1'b1; @(posedge clk); tx_start <= 1'b0;
            repeat (2) @(posedge clk);
        end
    endtask

    // measure the width of the start bit by sending 0xFF (start = only low bit)
    task measure(input integer expect_div);
        integer c0, c1;
        begin
            wait (!tx_busy); @(posedge clk);
            tx_data <= 8'hFF; exp_mem[wr] = 8'hFF; wr = wr + 1;
            tx_start <= 1'b1; @(posedge clk); tx_start <= 1'b0;
            @(negedge txd); c0 = $time / 10;
            @(posedge txd); c1 = $time / 10;
            meas_bit = c1 - c0;
            if (meas_bit !== expect_div * 16) begin
                errors = errors + 1;
                $display("[sweep] FAIL bit time %0d clocks, expected %0d", meas_bit, expect_div * 16);
            end
        end
    endtask

    integer s, j, e_div;
    reg [15:0] div_tab [0:7];
    initial begin
        done = 0; errors = 0;
        div_tab[0]=651; div_tab[1]=326; div_tab[2]=163; div_tab[3]=109;
        div_tab[4]=54;  div_tab[5]=27;  div_tab[6]=14;  div_tab[7]=7;
        repeat (5) @(posedge clk); rst = 0; repeat (20) @(posedge clk);

        // run through every standard rate, highest to lowest, changing only while idle
        for (s = 7; s >= 0; s = s - 1) begin
            wait (!tx_busy);
            repeat (div_tab[s] * 16 * 2) @(posedge clk);       // let the receiver go idle
            @(negedge clk); baud_sel = s[2:0];
            repeat (div_tab[s] * 16) @(posedge clk);
            for (j = 0; j < 3; j = j + 1) send((s * 31 + j * 77 + 5) & 8'hFF);
            measure(div_tab[s]);
            $display("  baud_sel=%0d  div=%0d  bit time measured = %0d clocks", s, div_tab[s], meas_bit);
        end

        // custom divisor via div_override (divisor 100 -> 62500 baud)
        wait (!tx_busy); repeat (651 * 16 * 2) @(posedge clk);
        @(negedge clk); ov = 16'd100; ov_en = 1'b1;
        repeat (100 * 16) @(posedge clk);
        for (j = 0; j < 3; j = j + 1) send(8'hA0 + j);
        measure(100);
        $display("  div_override=100  bit time measured = %0d clocks", meas_bit);

        wait (!tx_busy);
        repeat (100 * 16 * 3) @(posedge clk);
        if (rd !== wr)  begin errors = errors + 1; $display("[sweep] FAIL received %0d of %0d bytes", rd, wr); end
        if (bad != 0)   begin errors = errors + 1; $display("[sweep] FAIL error flags seen: %0d", bad); end
        done = 1;
    end
endmodule

module uart_top_tb;
    wire [7:0] d; wire [31:0] e0, e1, e2, e3, e4, e5, e6, e7;

    top_case #(8, 0, 1, 0, 24, "8N1")        c0 (d[0], e0);
    top_case #(8, 1, 1, 0, 24, "8E1")        c1 (d[1], e1);
    top_case #(8, 2, 1, 0, 24, "8O1")        c2 (d[2], e2);
    top_case #(8, 0, 2, 0, 24, "8N2")        c3 (d[3], e3);
    top_case #(7, 1, 2, 0, 24, "7E2")        c4 (d[4], e4);
    top_case #(5, 2, 1, 0, 24, "5O1")        c5 (d[5], e5);
    top_case #(8, 0, 1, 1,  6, "8N1 sel=4")  c6 (d[6], e6);
    top_sweep                                 sw (d[7], e7);

    initial begin
        wait (&d);
        if (e0+e1+e2+e3+e4+e5+e6+e7 == 0)
            $display("uart_top_tb: PASS (loopback 6 formats + baud_sel 0..7 + div_override, bit times measured)");
        else $display("uart_top_tb: FAIL (%0d errors)", e0+e1+e2+e3+e4+e5+e6+e7);
        $finish;
    end
    initial begin #400_000_000; $display("uart_top_tb: TIMEOUT"); $finish; end
endmodule
