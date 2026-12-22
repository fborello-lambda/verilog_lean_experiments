`timescale 1ns/1ns
// 1. The core against points computed by the Lean model.
// 2. The whole design over a fast serial line: a command, bad commands, the rows.
module tb;
    localparam DIV = 4, WIDTH = 8, HEIGHT = 6, N = 769;
    reg clk = 0;
    always #5 clk = !clk;

    // core
    reg [71:0] vec [0:N-1];
    reg start = 0;
    reg signed [27:0] cx, cy;
    reg [7:0] maxit;
    wire done;
    wire [7:0] count;
    mandel core (.clk(clk), .start(start), .cx(cx), .cy(cy), .maxit(maxit),
                 .done(done), .count(count));

    task point(input [27:0] x, input [27:0] y, input [7:0] m);
        begin
            @(negedge clk) cx = x; cy = y; maxit = m; start = 1;
            @(negedge clk) start = 0;
            while (!done) @(negedge clk);
        end
    endtask

    // whole design
    reg rx = 1;
    wire tx;
    wire [5:0] led_n;
    top #(.DIV(DIV), .WIDTH(WIDTH), .HEIGHT(HEIGHT)) chip (
        .clk(clk), .btn_rst_n(1'b1), .uart_rx(rx), .uart_tx(tx), .led_n(led_n));

    reg [7:0] got [0:4095];
    integer n_got = 0, k;
    reg [7:0] byte_in;
    initial forever begin
        @(negedge tx);
        repeat (DIV / 2) @(posedge clk);
        for (k = 0; k < 8; k = k + 1) begin
            repeat (DIV) @(posedge clk);
            byte_in[k] = tx;
        end
        repeat (DIV) @(posedge clk);
        got[n_got] = byte_in; n_got = n_got + 1;
    end

    task send_byte(input [7:0] b);
        integer j;
        reg [9:0] frame;
        begin
            frame = {1'b1, b, 1'b0};
            for (j = 0; j < 10; j = j + 1) begin
                rx = frame[j];
                repeat (DIV) @(posedge clk);
            end
        end
    endtask

    task send_view(input signed [31:0] x, input signed [31:0] y, input [23:0] d,
                   input [7:0] m, input [7:0] id, input [7:0] damage);
        reg [111:0] msg;
        reg [7:0] sum;
        integer j;
        begin
            msg = {"V", x, y, d, m, id};
            sum = 0;
            for (j = 13; j >= 0; j = j - 1) begin
                sum = sum + msg[8*j +: 8];
                send_byte(msg[8*j +: 8]);
            end
            send_byte(sum ^ damage);
        end
    endtask

    task fail(input [8*40-1:0] why);
        begin $display("FAIL: %0s", why); $fatal; end
    endtask

    localparam signed [31:0] X0 = -32'sd20000000, Y0 = -32'sd9000000;
    localparam [23:0] D = 24'd400000;
    localparam ROW_BYTES = WIDTH + 5;

    // Wait until the line has been quiet for long enough that the picture is finished.
    task settle;
        integer seen;
        begin
            seen = -1;
            while (seen != n_got) begin seen = n_got; repeat (20000) @(posedge clk); end
        end
    endtask

    // Check the last picture received against the core, which was checked above.
    task check_frame(input signed [31:0] x, input signed [31:0] y, input [23:0] d,
                     input [7:0] m, input [7:0] id);
        integer row, col, base;
        reg [7:0] sum;
        begin
            if (n_got < HEIGHT * ROW_BYTES) fail("picture too short");
            for (row = 0; row < HEIGHT; row = row + 1) begin
                base = n_got - (HEIGHT - row) * ROW_BYTES;
                if (got[base] !== 8'hA5 || got[base+1] !== 8'h5A) fail("row header");
                if (got[base+2] !== id || got[base+3] !== row[7:0]) fail("id or row number");
                sum = id + row;
                for (col = 0; col < WIDTH; col = col + 1) begin
                    point(x + col * $signed({1'b0, d}), y + row * $signed({1'b0, d}), m);
                    if (got[base+4+col] !== count) fail("pixel");
                    sum = sum + got[base+4+col];
                end
                if (got[base+4+WIDTH] !== sum) fail("row sum");
            end
        end
    endtask

    integer i, seen;
    initial begin
        if ($test$plusargs("vcd")) begin $dumpfile("tb.vcd"); $dumpvars(1, tb, chip); end
        $readmemh("expected.hex", vec);
        for (i = 0; i < N; i = i + 1) begin
            if (^vec[i] === 1'bx) fail("missing vector");
            point(vec[i][71:44], vec[i][43:16], vec[i][15:8]);
            if (count !== vec[i][7:0]) begin
                $display("point %0d: got %0d, Lean says %0d", i, count, vec[i][7:0]);
                fail("core differs from Lean");
            end
        end

        settle;  // the picture drawn at power up
        check_frame(-32'sd37748736, -32'sd21289370, 24'd357914, 8'd64, 8'd0);

        n_got = 0; send_view(X0, Y0, D, 8'd50, 8'd7, 0); settle;
        if (n_got != HEIGHT * ROW_BYTES) fail("wrong length for one view");
        check_frame(X0, Y0, D, 8'd50, 8'd7);

        seen = n_got;
        send_view(X0, Y0, D, 8'd50, 8'd8, 8'h01);              // bad sum
        send_view(32'sh2800001, Y0, D, 8'd50, 8'd8, 0);        // x out of range
        send_view(X0, -32'sh2800001, D, 8'd50, 8'd8, 0);       // y out of range
        send_view(X0, Y0, 24'd0, 8'd50, 8'd8, 0);              // no step
        send_view(X0, Y0, 24'h080001, 8'd50, 8'd8, 0);         // step too large
        for (i = 0; i < 20; i = i + 1) send_byte(i);           // noise
        repeat (60000) @(posedge clk);
        if (n_got != seen) fail("a bad command drew something");

        // The limits themselves are accepted, and a second view cuts the first one short.
        n_got = 0;
        send_view(32'sh2800000, -32'sh2800000, 24'h080000, 8'd255, 8'd9, 0);
        send_view(X0, Y0, D, 8'd200, 8'd10, 0); settle;
        check_frame(X0, Y0, D, 8'd200, 8'd10);

        $display("PASS: %0d points match the Lean model; serial pictures and bad commands", N);
        $finish;
    end
endmodule
