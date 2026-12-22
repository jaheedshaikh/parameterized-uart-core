`timescale 1ns / 1ps
// ============================================================
// baud_tb : self-checking test for the programmable baud_generator
//   1. Fixed divisors: 54 (115200), 651 (9600), 7 (921600), 27 (230400)
//   2. Runtime changes between divisors while running (up and down)
//   3. baud_divisor_lut gives the expected divisor for all 8 selections
//   4. tick is one clock wide; enable = 0 stops ticks
// ============================================================
module baud_tb;
    reg         clk = 0, rst = 1, enable = 1;
    reg  [15:0] div_val = 16'd54;
    wire        tick;
    reg  [2:0]  baud_sel = 3'd0;
    wire [15:0] lut_div;
    integer     errors = 0;

    always #5 clk = ~clk;

    baud_generator dut (.clk(clk), .rst(rst), .enable(enable), .div_val(div_val), .tick(tick));
    baud_divisor_lut #(.CLK_FREQ(100_000_000)) lut (.baud_sel(baud_sel), .div_val(lut_div));

    // measure n consecutive tick intervals for divisor d (set at runtime)
    task measure(input [15:0] d, input integer n);
        integer c, k, w;
        begin
            @(negedge clk); div_val = d;
            // the first tick with the new divisor must arrive within d+2 clocks
            w = 0;
            while (!tick && w < 70000) begin @(posedge clk); w = w + 1; end
            if (w > d + 2) begin
                errors = errors + 1;
                $display("FAIL div=%0d : new divisor took %0d clocks to apply", d, w);
            end
            @(posedge tick); @(posedge tick);   // let the new divisor settle
            @(posedge clk);                     // edge where 2nd pulse is sampled
            c = 0; k = 0;
            while (k < n) begin
                @(posedge clk); c = c + 1;
                if (tick) begin
                    if (c !== d) begin
                        errors = errors + 1;
                        $display("FAIL div=%0d : tick spacing %0d", d, c);
                    end
                    c = 0; k = k + 1;
                end
            end
            @(posedge clk);
            if (tick) begin errors = errors + 1; $display("FAIL div=%0d : tick wider than 1 clock", d); end
            $display("  div_val=%0d checked over %0d ticks", d, n);
        end
    endtask

    reg [15:0] exp_lut [0:7];
    integer i, t;
    initial begin
        exp_lut[0]=651; exp_lut[1]=326; exp_lut[2]=163; exp_lut[3]=109;
        exp_lut[4]=54;  exp_lut[5]=27;  exp_lut[6]=14;  exp_lut[7]=7;

        repeat (4) @(posedge clk);
        rst = 0;

        // 1 + 2: fixed values and runtime switching (large->small and small->large)
        measure(16'd54,  100);   // 115200 @100 MHz
        measure(16'd651, 20);    // 9600
        measure(16'd7,   100);   // 921600 (large -> small)
        measure(16'd27,  100);   // 230400
        measure(16'd109, 50);    // 57600
        measure(16'd54,  100);   // back to 115200
        measure(16'd2,   50);    // minimum legal divisor
        measure(16'd68,  100);   // 125 MHz / 115200 divisor

        // 3: lookup table
        for (i = 0; i < 8; i = i + 1) begin
            baud_sel = i[2:0]; #1;
            if (lut_div !== exp_lut[i]) begin
                errors = errors + 1;
                $display("FAIL lut sel=%0d got %0d expected %0d", i, lut_div, exp_lut[i]);
            end
        end

        // 4: enable = 0 stops the ticks
        @(negedge clk); div_val = 16'd10; enable = 0;
        t = 0;
        repeat (100) begin @(posedge clk); if (tick) t = t + 1; end
        if (t !== 0) begin errors = errors + 1; $display("FAIL ticks while enable=0"); end

        if (errors == 0) $display("baud_tb: PASS (programmable div_val, runtime switching, LUT)");
        else             $display("baud_tb: FAIL (%0d errors)", errors);
        $finish;
    end

    initial begin #100_000_000; $display("baud_tb: TIMEOUT"); $finish; end
endmodule
