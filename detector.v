
module moving_avg4 (
    input  wire               clk,
    input  wire               rst,
    input  wire               in_valid,
    input  wire signed [15:0] x,
    output reg                out_valid,
    output reg  signed [15:0] y
);
    reg  signed [15:0] d1, d2, d3;
    /* verilator lint_off UNUSEDSIGNAL */
    wire signed [17:0] sum = {{2{x[15]}},  x}  + {{2{d1[15]}}, d1} +
                             {{2{d2[15]}}, d2} + {{2{d3[15]}}, d3};
    /* verilator lint_on UNUSEDSIGNAL */

    always @(posedge clk) begin
        if (rst) begin
            d1 <= 0; d2 <= 0; d3 <= 0; y <= 0;
            out_valid <= 0;
        end else begin
            out_valid <= in_valid;
            if (in_valid) begin
                d1 <= x;
                d2 <= d1;
                d3 <= d2;
                y  <= sum[17:2];               // divide by 4, keeps the sign
            end
        end
    end
endmodule

module energy_trigger (
    input  wire               clk,
    input  wire               rst,
    input  wire               in_valid,
    input  wire signed [15:0] x,
    input  wire        [15:0] threshold,  // lowest alarm level ever allowed
    output wire        [15:0] level,      // average shaking strength
    output reg                trigger
);
    localparam LEARN = 4096;   // samples used to learn the background noise
    localparam HOLD  = 60000;   // quiet samples needed to clear the alarm

    wire [15:0] mag = x[15] ? -x : x;

    // short average (about 256 samples): how strong the shaking is now
    reg [23:0] acc;
    assign level = acc[23:8];         // acc / 256

    always @(posedge clk) begin
        if (rst)
            acc <= 0;
        else if (in_valid)
            acc <= acc - (acc >> 8) + {8'd0, mag};
    end

    // long average (about 8192 samples): the normal background noise
    reg [28:0] bg;                     // holds 8192 x noise
    reg [12:0] seen;                   // samples counted while learning
    reg        ready;                  // high once learning is finished
    wire [15:0] noise = bg[28:13];    // bg / 8192

    // alarm level = 4 x noise, but never below 'threshold'
    wire [17:0] four_noise = {noise, 2'b00};
    wire [17:0] min_level  = {2'd0, threshold};
    wire [17:0] level_wide = {2'd0, level};
    wire [17:0] on_level   = (four_noise > min_level) ? four_noise : min_level;
    wire [17:0] off_level  = on_level >> 1;

    always @(posedge clk) begin
        if (rst) begin
            bg <= 0; seen <= 0; ready <= 0;
        end else if (in_valid) begin
            if (!ready) begin
                bg <= bg + {12'd0, mag, 1'b0};          // sum of 4096 samples, x2
                seen <= seen + 1;
                if (seen == LEARN - 1) ready <= 1;
            end else if (!trigger && level_wide < on_level)
                bg <= bg - (bg >> 13) + {13'd0, level};  // never learn from an event
        end
    end

    reg [15:0] quiet;

    always @(posedge clk) begin
        if (rst) begin
            trigger <= 0;
            quiet <= 0;
        end else if (in_valid && ready) begin
            if (level_wide > on_level) begin
                trigger <= 1;
                quiet <= 0;
            end else if (level_wide >= off_level)
                quiet <= 0;
            else if (trigger) begin
                if (quiet == HOLD - 1)
                    trigger <= 0;
                else
                    quiet <= quiet + 1;
            end
        end
    end
endmodule

module detector_top (
    input  wire               clk,
    input  wire               rst,
    input  wire               in_valid,
    input  wire signed [15:0] x,
    input  wire        [15:0] threshold,
    output wire        [15:0] level,
    output wire               trigger
);
    wire signed [15:0] filtered;
    wire               filtered_valid;

    moving_avg4 u_filter (
        .clk(clk), .rst(rst), .in_valid(in_valid), .x(x),
        .out_valid(filtered_valid), .y(filtered));

    energy_trigger u_trigger (
        .clk(clk), .rst(rst), .in_valid(filtered_valid), .x(filtered),
        .threshold(threshold), .level(level), .trigger(trigger));
endmodule
