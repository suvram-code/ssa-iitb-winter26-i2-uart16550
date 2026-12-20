`timescale 1ns/1ps
// Plays the receiver: sends a byte, then reads txd in the middle of
// each bit and checks that the same byte came out.
module tb_uart_tx;

    reg        clk = 0;
    reg        rst;
    reg        start = 0;
    reg  [7:0] data = 0;
    wire       tick, txd, busy;

    reg  [7:0] got;            // the byte we rebuild from txd
    integer    i, errors = 0;
    reg par_en = 0, par_even = 0;
    reg p;

    uart_baud baud (.clk(clk), .rst(rst), .divisor(16'd4), .tick(tick));
    uart_tx   dut  (.clk(clk), .rst(rst), .tick(tick), .start(start),
                    .data(data), .txd(txd), .busy(busy) , .par_en(par_en), .par_even(par_even));

    always #5 clk = ~clk;

    // Wait for n ticks to go by (done for you)
    task wait_ticks(input integer n);
        repeat (n) begin
            @(negedge clk);
            while (!tick) @(negedge clk);
        end
    endtask

    // Make start = 1 for one clock, with byte b on data (done for you)
    task pulse_start(input [7:0] b);
        begin
            data  = b;
            start = 1;
            @(negedge clk);
            start = 0;
        end
    endtask

    // Send b and check the frame.
    // If poke = 1, also pulse start mid-frame. It must be ignored.
    task send_and_check(input [7:0] b, input poke);
        begin
            pulse_start(b);

            // TODO 1: wait 8 ticks to reach the middle of the start bit.
            //         Check txd is 0 and busy is 1.
            wait_ticks(8);
            if (!(txd===0 && busy===1)) begin
                $display("FAIL:txd=%0d busy=%0d tick=%0d", txd,busy, tick);
                errors = errors + 1;
            end
            for (i = 0; i < 8; i = i + 1) begin
                // TODO 2: wait one full bit, then store txd in got[i]
                wait_ticks(16);
                got[i]=txd;
                if (poke && i === 3) pulse_start(~b);
            end
            if(par_en) begin 
                wait_ticks(16);
                p=(par_even)? ^b : ~^b; 
                if(!(txd===p)) begin
                     $display("FAIL:txd=%0d parity=%0d tick=%0d ", txd,p, tick);
                errors = errors + 1;
                end
            end
            // TODO 3: wait one full bit. Check txd is 1 (the stop bit).
            wait_ticks(16);
            if (!(txd===1)) begin
                $display("FAIL:txd=%0d busy=%0d tick=%0d", txd,busy, tick);
                errors = errors + 1;
            end

            // TODO 4: check that got equals b. Print both in hex (%h)
            //         if they differ.
            if(b!==got) begin
                $display("FAIL: sent %h, got %h", b, got);
                errors = errors + 1;
            end

            // TODO 5: wait 10 ticks so the frame is over.
            //         Check txd is 1 and busy is 0.
            wait_ticks(10);
            if (!(txd===1 && busy===0)) begin
                $display("FAIL:txd=%0d busy=%0d tick=%0d", txd,busy, tick);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        rst = 1;
        repeat (2) @(negedge clk);
        rst = 0;

        // TODO 6: check txd is 1 and busy is 0 before sending anything
        if (!(txd===1 && busy===0)) begin
                $display("FAIL:txd=%0d busy=%0d tick=%0d", txd,busy, tick);
                errors = errors + 1;
        end

        send_and_check(8'h41, 0);
        send_and_check(8'h00, 0);
        send_and_check(8'hFF, 0);
        send_and_check(8'hA5, 1);   // start again mid-frame

        par_en=1;
        par_even=1;
        send_and_check(8'h41, 0);
        send_and_check(8'h07, 0);
        par_even=0;
        send_and_check(8'h41, 0);
        send_and_check(8'h07, 0);


        if (errors == 0) $display("PASS");
        else             $display("FAILED: %0d errors", errors);
        $finish;
    end
endmodule