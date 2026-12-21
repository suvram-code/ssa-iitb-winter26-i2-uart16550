`timescale 1ns/1ps
// Loopback: TX sends a byte, RX must get the same byte back.
// For bad parity / bad stop bit, the testbench drives the wire itself.
module tb_uart_rx;

    reg        clk = 0, rst;
    reg        start = 0, par_en = 0, par_even = 0;
    reg  [7:0] tx_data = 0;
    reg        manual = 0;       // 1 = testbench drives the wire
    reg        wire_val = 1;     // what the testbench puts on it
    wire       tick, txd, busy;
    wire [7:0] rx_data;
    wire       valid, pe, fe, bi;
    wire       line = manual ? wire_val : txd;   // RX listens to this

    integer    errors = 0, n, k;

    uart_baud baud (.clk(clk), .rst(rst), .divisor(16'd4), .tick(tick));
    uart_tx   tx   (.clk(clk), .rst(rst), .tick(tick), .start(start),
                    .data(tx_data), .par_en(par_en), .par_even(par_even),
                    .txd(txd), .busy(busy));
    uart_rx   dut  (.clk(clk), .rst(rst), .tick(tick), .rxd(line),
                    .par_en(par_en), .par_even(par_even),
                    .data(rx_data), .valid(valid), .pe(pe), .fe(fe), .bi(bi));

    always #5 clk = ~clk;

    task wait_ticks(input integer t);           // done for you
        repeat (t) begin
            @(negedge clk);
            while (!tick) @(negedge clk);
        end
    endtask

    // TODO 1: send byte b through your TX.
    //   First wait (clock by clock) until busy is 0,
    //   then pulse start for one clock, like pulse_start in tb_uart_tx.
    task send(input [7:0] b);
        @(negedge clk);
        while(busy) @(negedge clk);
        start=1;
        @(negedge clk);
        start=0;
    endtask

    // TODO 2: wait for valid, then check rx_data, pe, fe, bi.
    //   - Wait clock by clock while valid is 0, but give up after
    //     5000 clocks (count with n) so a broken RX can't hang forever.
    //   - No valid: print FAIL.
    //   - Otherwise compare all four with b, e_pe, e_fe, e_bi.
    //   - Then step one more clock: valid must be back to 0.
    task expect_byte(input [7:0] b, input e_pe, input e_fe, input e_bi);
        n=0;
        while(!valid) begin
            if(n>5000) break;
            @(negedge clk);
            n=n+1;
        end
        if(!valid) begin
            errors=errors+1;
            $display("FAIL");
        end else begin
            if (pe !== e_pe || fe!== e_fe || bi!== e_bi || b !== rx_data) begin
                errors=errors+1;
                $display("FAIL");
            end 
        end
        @(negedge clk)


    endtask

    // TODO 3: put value v on the wire for one full bit (16 ticks).
    task put_bit(input v);
        wire_val=v;
        wait_ticks(16);
        //wire_val=1;

    endtask

    // TODO 4: build a frame by hand.
    //   manual = 1, then: start bit 0, 8 data bits (lowest first),
    //   parity bit p if par_en, then put the stop bit on the wire
    //   and RETURN straight away (don't wait 16 ticks for it).
    //   Why: RX reads the stop bit halfway through it. If you wait
    //   the full bit here, valid has come and gone before expect_byte runs.
    task send_manual(input [7:0] b, input p, input stopbit);
        manual=1;
        put_bit(0);
        for(int i=0;i<8;i=i+1) begin
            put_bit(b[i]);
        end
        if(par_en) put_bit(p);
        wire_val=1;

    endtask

    // Give the wire back to TX after a hand-made frame (done for you)
    task release_wire;
        begin
            wire_val = 1; wait_ticks(20); manual = 0;
        end
    endtask

    initial begin
        rst = 1; repeat (2) @(negedge clk); rst = 0;
        wait_ticks(20);

        // TODO 5 (T06): send and check 41, 00, FF, A5, no parity

        // TODO 6 (T07): par_en = 1
        //   even: send 41 and 07, both good
        //         then send_manual 41 with the WRONG parity bit -> pe = 1
        //   odd:  the same with 41 and 07, then a wrong one
        //   release_wire after each send_manual. par_en = 0 at the end.

        // TODO 7 (T08) framing error: send_manual 55, stop bit 0 -> fe = 1

        // TODO 8 (T08) break: manual = 1, wire_val = 0 and leave it there.
        //   expect_byte(00, 0, 1, 1).
        //   Then for 5 more bits, check every clock that valid stays 0.
        //   release_wire.

        // TODO 9: send 3C normally, RX must be fine again

        if (errors == 0) $display("PASS");
        else             $display("FAILED: %0d errors", errors);
        $finish;
    end
endmodule