`timescale 1ns/1ps
module tb_long;
    reg clk = 0, rst = 1, in_valid = 0;
    reg signed [15:0] x = 0;
    reg [15:0] threshold = 100;
    wire [15:0] level;
    wire trigger;
    integer fd, n, peak, events, first, unknown;
    reg signed [15:0] sample;
    reg was_high;
    reg [8*128-1:0] name;

    detector_top dut (.clk(clk), .rst(rst), .in_valid(in_valid), .x(x),
                      .threshold(threshold), .level(level), .trigger(trigger));

    always #20 clk = ~clk;

    initial begin
        if (!$value$plusargs("file=%s", name)) name = "data.hex";
        fd = $fopen(name, "r");
        if (fd == 0) begin $display("ERROR: cannot open %0s", name); $finish; end
        n = 0; peak = 0; events = 0; first = -1; was_high = 0; unknown = 0;
        repeat (5) @(negedge clk);
        rst = 0;
        while ($fscanf(fd, "%h", sample) == 1) begin
            in_valid = 1;
            x = sample;
            @(negedge clk);
            if (^{level, trigger} === 1'bx) unknown = unknown + 1;
            if (level > peak) peak = level;
            if (trigger === 1'b1 && !was_high) begin
                events = events + 1;
                if (first < 0) first = n;
                $display("ALARM ON  at %0d ms", n);
            end
            if (trigger === 1'b0 && was_high)
                $display("ALARM OFF at %0d ms", n);
            was_high = (trigger === 1'b1);
            n = n + 1;
            if (n % 10000 == 0) begin
                $display("up to %3d s : highest level = %0d", n / 1000, peak);
                peak = 0;
            end
        end
        $display("samples = %0d, unknown outputs = %0d", n, unknown);
        $display("first trigger at : %0d ms, switched on %0d times", first, events);
        $finish;
    end
endmodule
