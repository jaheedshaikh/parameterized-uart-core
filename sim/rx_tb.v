`timescale 1ns / 1ps
// ============================================================
// rx_tb : self-checking receiver tests
//   rx_case : one frame format; bit-banged driver feeds rxd
//     1. 8 good patterns       2. parity error injection
//     3. framing error + break condition + recovery   4. start-bit glitch rejection
//     5. overrun (second byte dropped, first kept)
//   rx_tol  : baud-mismatch sweep; finds how much transmitter
//             speed error the receiver tolerates (8N1)
//   Fast baud (1 Mbaud @ 100 MHz, 96 clocks/bit) keeps runs short.
// ============================================================
module rx_case #(
    parameter DATA_BITS   = 8,
    parameter PARITY_MODE = 0,
    parameter STOP_BITS   = 1,
    parameter NAME        = "case"
)(
    output reg        done,
    output reg [31:0] errors
);
    localparam BIT_CLKS = 96;
    localparam [7:0] MASK = (8'd1 << DATA_BITS) - 8'd1;

    reg clk = 0, rst = 1, rxd = 1, rx_read = 0;
    always #5 clk = ~clk;

    wire       tick, rx_valid, parity_err, frame_err, overrun_err;
    wire [7:0] rx_data;

    baud_generator u_baud (
        .clk(clk), .rst(rst), .enable(1'b1), .div_val(16'd6), .tick(tick));
    uart_rx #(.DATA_BITS(DATA_BITS), .PARITY_MODE(PARITY_MODE), .STOP_BITS(STOP_BITS)) dut (
        .clk(clk), .rst(rst), .tick_16x(tick), .rxd(rxd), .rx_read(rx_read),
        .rx_data(rx_data), .rx_valid(rx_valid), .parity_err(parity_err),
        .frame_err(frame_err), .overrun_err(overrun_err));

    // ---- monitor ----
    reg [7:0] m_data; reg m_pe, m_fe;
    integer n_valid = 0, n_over = 0;
    always @(posedge clk) begin
        if (rx_valid) begin m_data <= rx_data; m_pe <= parity_err; m_fe <= frame_err; n_valid <= n_valid + 1; end
        if (overrun_err) n_over <= n_over + 1;
    end

    task fail(input [255:0] msg);
        begin errors = errors + 1; $display("[%0s] FAIL @%0t : %0s", NAME, $time, msg); end
    endtask

    task drive_frame(input [7:0] value, input bad_par, input bad_stop, input integer bc);
        integer k; reg p;
        begin
            p = ^(value & MASK);
            if (PARITY_MODE == 2) p = ~p;
            if (bad_par) p = ~p;
            rxd <= 1'b0; repeat (bc) @(posedge clk);
            for (k = 0; k < DATA_BITS; k = k + 1) begin rxd <= value[k]; repeat (bc) @(posedge clk); end
            if (PARITY_MODE != 0) begin rxd <= p; repeat (bc) @(posedge clk); end
            rxd <= bad_stop ? 1'b0 : 1'b1; repeat (bc) @(posedge clk);
            if (STOP_BITS == 2) begin rxd <= 1'b1; repeat (bc) @(posedge clk); end
            rxd <= 1'b1;
        end
    endtask

    task ack; begin rx_read <= 1'b1; @(posedge clk); rx_read <= 1'b0; @(posedge clk); end endtask

    // send a frame and check the reported result
    task expect_frame(input [7:0] v, input bad_par, input bad_stop, input exp_pe, input exp_fe);
        integer n0;
        begin
            n0 = n_valid;
            drive_frame(v, bad_par, bad_stop, BIT_CLKS);
            repeat (10) @(posedge clk);
            if (n_valid !== n0 + 1)               fail("rx_valid not seen exactly once");
            else begin
                if (m_data !== (v & MASK))        fail("received data wrong");
                if (m_pe !== exp_pe)              fail("parity_err flag wrong");
                if (m_fe !== exp_fe)              fail("frame_err flag wrong");
            end
            ack;
        end
    endtask

    integer i, n0, o0;
    reg [7:0] vec [0:7];
    initial begin
        done = 0; errors = 0;
        vec[0]=8'h55; vec[1]=8'hAA; vec[2]=8'h00; vec[3]=8'hFF;
        vec[4]=8'h01; vec[5]=8'h80; vec[6]=8'hA5; vec[7]=8'h3C;
        repeat (5) @(posedge clk); rst = 0; repeat (20) @(posedge clk);

        // 1. good frames
        for (i = 0; i < 8; i = i + 1) expect_frame(vec[i], 0, 0, 0, 0);

        // 2. parity error (only meaningful with parity enabled)
        if (PARITY_MODE != 0) expect_frame(8'h5A, 1, 0, 1, 0);

        // 3. framing error, then a good frame to prove recovery
        expect_frame(8'h96, 0, 1, 0, 1);
        expect_frame(8'h69, 0, 0, 0, 0);

        // 3b. break condition: line held low for 25 bit times.
        //     Exactly one frame (data 0, frame_err) must be reported; the receiver
        //     must wait for the line to return high instead of re-triggering.
        n0 = n_valid; o0 = n_over;
        rxd <= 1'b0; repeat (BIT_CLKS * 25) @(posedge clk); rxd <= 1'b1;
        repeat (BIT_CLKS * 3) @(posedge clk);
        if (n_valid !== n0 + 1)  fail("break: expected exactly one frame");
        if (m_fe !== 1'b1)       fail("break: frame_err not set");
        if (n_over !== o0)       fail("break: receiver re-triggered on a low line");
        ack;
        expect_frame(8'h5A, 0, 0, 0, 0);

        // 4. start-bit glitch (20 clocks low) must be ignored
        n0 = n_valid;
        rxd <= 1'b0; repeat (20) @(posedge clk); rxd <= 1'b1;
        repeat (BIT_CLKS * 12) @(posedge clk);
        if (n_valid !== n0) fail("glitch accepted as a frame");
        expect_frame(8'hC3, 0, 0, 0, 0);

        // 5. overrun: second byte arrives before first is read
        n0 = n_valid; o0 = n_over;
        drive_frame(8'h3C, 0, 0, BIT_CLKS);
        drive_frame(8'hC3, 0, 0, BIT_CLKS);
        repeat (10) @(posedge clk);
        if (n_valid !== n0 + 1)  fail("overrun: second byte should have been dropped");
        if (n_over  !== o0 + 1)  fail("overrun_err not raised exactly once");
        if (m_data !== (8'h3C & MASK)) fail("overrun: first byte was overwritten");
        ack;
        expect_frame(8'hA5, 0, 0, 0, 0);   // receiver works again after ack

        done = 1;
    end
endmodule

// ------------------------------------------------------------
// rx_tol : how much baud mismatch does the receiver tolerate?
//   Transmitter bit time = bc clocks (nominal 96). bc > 96 means a
//   slower transmitter. Frames are 8N1.
// ------------------------------------------------------------
module rx_tol (
    output reg        done,
    output reg [31:0] errors
);
    real slow_limit_pct, fast_limit_pct;
    localparam NOM = 96;
    reg clk = 0, rst = 1, rxd = 1, rx_read = 0;
    always #5 clk = ~clk;
    wire tick, rx_valid, pe, fe, ov; wire [7:0] rx_data;

    baud_generator u_baud (
        .clk(clk), .rst(rst), .enable(1'b1), .div_val(16'd6), .tick(tick));
    uart_rx #(.DATA_BITS(8), .PARITY_MODE(0), .STOP_BITS(1)) dut (
        .clk(clk), .rst(rst), .tick_16x(tick), .rxd(rxd), .rx_read(rx_read),
        .rx_data(rx_data), .rx_valid(rx_valid), .parity_err(pe), .frame_err(fe), .overrun_err(ov));

    integer n_valid = 0; reg [7:0] m_data; reg m_pe, m_fe;
    always @(posedge clk) if (rx_valid) begin m_data <= rx_data; m_pe <= pe; m_fe <= fe; n_valid <= n_valid + 1; end

    reg [7:0] vec [0:5];
    task send(input [7:0] value, input integer bc);
        integer k;
        begin
            rxd <= 1'b0; repeat (bc) @(posedge clk);
            for (k = 0; k < 8; k = k + 1) begin rxd <= value[k]; repeat (bc) @(posedge clk); end
            rxd <= 1'b1; repeat (bc) @(posedge clk);
        end
    endtask

    // returns 1 when all six frames were received correctly at bit time bc
    task trial(input integer bc, output reg ok);
        integer i, n0;
        begin
            ok = 1;
            rst = 1; repeat (3) @(posedge clk); rst = 0; repeat (20) @(posedge clk);
            for (i = 0; i < 6; i = i + 1) begin
                n0 = n_valid;
                send(vec[i], bc);
                repeat (10) @(posedge clk);
                if (n_valid !== n0 + 1 || m_data !== vec[i] || m_fe || m_pe) ok = 0;
                rx_read <= 1'b1; @(posedge clk); rx_read <= 1'b0; @(posedge clk);
            end
        end
    endtask

    integer bc; reg ok; integer hi, lo;
    initial begin
        done = 0; errors = 0;
        vec[0]=8'h55; vec[1]=8'hAA; vec[2]=8'h00; vec[3]=8'hFF; vec[4]=8'h01; vec[5]=8'h80;
        repeat (5) @(posedge clk); rst = 0;
        // slower transmitter: widen the bit time until reception fails
        bc = NOM; ok = 1;
        while (ok && bc < NOM + 40) begin trial(bc + 1, ok); if (ok) bc = bc + 1; end
        hi = bc;
        // faster transmitter
        bc = NOM; ok = 1;
        while (ok && bc > NOM - 40) begin trial(bc - 1, ok); if (ok) bc = bc - 1; end
        lo = bc;
        slow_limit_pct = (hi - NOM) * 100.0 / NOM;   // transmitter slower by this much still received
        fast_limit_pct = (NOM - lo) * 100.0 / NOM;   // transmitter faster by this much still received
        $display("rx_tol: receiver accepts transmitter %0.2f %% slower and %0.2f %% faster (bit time %0d..%0d clocks, nominal %0d)",
                 slow_limit_pct, fast_limit_pct, lo, hi, NOM);
        // a UART must tolerate at least +-2 %
        if (slow_limit_pct < 2.0 || fast_limit_pct < 2.0) begin
            errors = errors + 1; $display("rx_tol: FAIL tolerance below 2 %%");
        end
        done = 1;
    end
endmodule

module rx_tb;
    wire [5:0] d;  wire [31:0] e0, e1, e2, e3, e4, e5;
    wire dt; wire [31:0] et;

    //                 DATA PAR STOP
    rx_case #(8, 0, 1, "8N1") c0 (d[0], e0);
    rx_case #(8, 1, 1, "8E1") c1 (d[1], e1);
    rx_case #(8, 2, 1, "8O1") c2 (d[2], e2);
    rx_case #(8, 0, 2, "8N2") c3 (d[3], e3);
    rx_case #(7, 1, 2, "7E2") c4 (d[4], e4);
    rx_case #(5, 2, 1, "5O1") c5 (d[5], e5);
    rx_tol  tol (dt, et);

    initial begin
        wait ((&d) && dt);
        if (e0+e1+e2+e3+e4+e5+et == 0)
            $display("rx_tb: PASS (good frames, parity error, framing error, glitch, overrun, baud tolerance)");
        else $display("rx_tb: FAIL (%0d errors)", e0+e1+e2+e3+e4+e5+et);
        $finish;
    end
    initial begin #400_000_000; $display("rx_tb: TIMEOUT"); $finish; end
endmodule
