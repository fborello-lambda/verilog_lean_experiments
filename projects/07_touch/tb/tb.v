`timescale 1ns/1ns
`default_nettype none
// The LED levels against the Lean model, then the whole chip with a modelled pad.
module tb;
    reg clk = 0;
    always #5 clk = ~clk;

    reg [19:0] baseline, count;
    reg [3:0]  sens;
    wire [2:0] lit;
    level dut (.baseline(baseline), .count(count), .sens(sens), .lit(lit));

    localparam DIV = 8;
    reg rx = 1, trst_n = 1;
    wire tx, pad;
    wire [5:0] led_n;
    top #(.DIV(DIV), .WINDOW(20000)) chip (
        .clk(clk), .btn_rst_n(trst_n), .uart_rx(rx), .uart_tx(tx), .pad(pad), .led_n(led_n));

    // Pull-up with a charge time that grows with the finger's capacitance.
    integer charge = 100;
    reg up = 0;
    assign (weak1, weak0) pad = up;
    always @(chip.u_cap.drive) begin
        up = 0;
        if (!chip.u_cap.drive) begin
            #(charge);
            if (!chip.u_cap.drive) up = 1;
        end
    end

    reg [47:0] vec [0:1999];
    integer i, k;
    task windows(input integer n);
        begin repeat (n) @(posedge chip.done); repeat (5) @(posedge clk); end
    endtask
    task send(input [7:0] c);
        begin
            rx = 0; repeat (DIV) @(posedge clk);
            for (k = 0; k < 8; k = k + 1) begin rx = c[k]; repeat (DIV) @(posedge clk); end
            rx = 1; repeat (2 * DIV) @(posedge clk);
        end
    endtask
    task expect_leds(input [5:0] want, input [8*16-1:0] what);
        begin
            if (~led_n !== want || ^chip.count === 1'bx) begin
                $display("FAIL %0s: leds %b, count %0d baseline %0d", what, ~led_n,
                         chip.count, chip.baseline);
                $fatal(1);
            end
        end
    endtask

    initial begin
        if ($test$plusargs("vcd")) begin $dumpfile("tb.vcd"); $dumpvars(0, tb); end
        $readmemh("expected.hex", vec);
        for (i = 0; i < 2000; i = i + 1) begin
            baseline = vec[i][47:28]; count = vec[i][27:8]; sens = vec[i][7:4];
            #1;
            if (lit !== vec[i][2:0]) begin
                $display("FAIL vector %0d: %0d, model %0d", i, lit, vec[i][3:0]); $fatal(1);
            end
        end
        windows(6);
        expect_leds(6'b000000, "no finger");
        charge = 1000; windows(2);
        expect_leds(6'b111111, "touch");
        charge = 100; windows(2);
        expect_leds(6'b000000, "lifted");
        send("t");
        charge = 1000; windows(2); charge = 100; windows(2);
        expect_leds(6'b111111, "toggled on");
        charge = 1000; windows(2); charge = 100; windows(2);
        expect_leds(6'b000000, "toggled off");
        $display("PASS: 2000 levels match the Lean model; touch and toggle work");
        $finish;
    end
    initial begin #20_000_000; $display("FAIL: timeout"); $fatal(1); end
endmodule
