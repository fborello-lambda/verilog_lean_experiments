`default_nettype none
// Relaxation oscillator on one pin: pull it low, let the internal pull-up charge it, and
// repeat as soon as it reads high. More capacitance, fewer cycles in the window.
module capsense #(parameter WINDOW = 2_700_000) (  // 100 ms: whole periods of 50 and 60 Hz
    input  wire        clk,
    input  wire        rst,
    inout  wire        pad,
    output reg         done = 1'b0,
    output reg  [19:0] count = 0
);
    reg        drive = 1'b1;
    reg [11:0] timer = 0;
    reg [21:0] window = 0;
    reg [19:0] cycles = 0;
    assign pad = drive ? 1'b0 : 1'bz;

    wire high;
    sync2 u_pad (.clk(clk), .d(pad), .q(high));

    // 16 cycles low, then wait at least 4 for the synchronizer to show the release.
    wire discharged = drive && timer == 15;
    wire charged = !drive && ((timer >= 4 && high) || timer == 12'hFFF);
    wire last = window == WINDOW - 1;

    always @(posedge clk) begin
        done <= 1'b0;
        if (rst) begin
            drive <= 1'b1; timer <= 0; window <= 0; cycles <= 0;
        end else begin
            if (discharged || charged) begin
                drive <= !drive;
                timer <= 0;
            end else begin
                timer <= timer + 1'b1;
            end
            window <= last ? 22'd0 : window + 1'b1;
            if (last) begin
                count <= cycles; done <= 1'b1; cycles <= charged;
            end else if (charged) begin
                cycles <= cycles + 1'b1;
            end
        end
    end
endmodule
