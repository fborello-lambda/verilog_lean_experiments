`default_nettype none
// Heater safety: whatever is requested, heat is never on for more than LIMIT cycles in a row.
// After the limit, both requests are dropped and the button has to be released.
module heater_ctl #(parameter LIMIT = 1_620_000_000) (  // 60 s at 27 MHz
    input  wire       clk,
    input  wire       rst,
    input  wire       on_a,
    input  wire       on_b,
    input  wire       off,
    input  wire       button,
    output wire [1:0] heat
);
    reg [1:0] req = 0;
    reg       expired = 1'b0;
    reg [$clog2(LIMIT+1)-1:0] used = 0;

    assign heat = (expired || rst) ? 2'b00 : (req | {2{button}});

    always @(posedge clk) begin
        if (rst || off) req <= 0;
        else begin
            if (on_a) req[0] <= 1'b1;
            if (on_b) req[1] <= 1'b1;
        end

        if (heat != 0) begin
            used <= used + 1'b1;
            if (used == LIMIT - 1) begin expired <= 1'b1; req <= 0; end
        end else begin
            used <= 0;
            if (!button) expired <= 1'b0;
        end
    end

`ifdef FORMAL
    integer run = 0;                    // consecutive cycles with heat on
    always @(posedge clk) run <= (heat != 0) ? run + 1 : 0;
    always @* begin
        assert (run <= LIMIT);
        assert (heat == 0 || run == used);
        assert (expired || used < LIMIT);
        if (heat != 0) assert (run < LIMIT);
    end
`endif
endmodule
