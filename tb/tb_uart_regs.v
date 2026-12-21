`timescale 1ns/1ps
// T01-T04: plays the CPU on the register bus. txd loops back into rxd.
module tb_uart_regs;

    reg        clk = 0, rst = 1;
    reg  [2:0] addr = 0;
    reg  [7:0] wdata = 0;
    reg        wr_en = 0, rd_en = 0;
    wire [7:0] rdata;
    wire       irq, txd;

    reg  [7:0] val;              // last value read_reg got
    integer    errors = 0, n;

    uart16550_top dut (.clk(clk), .rst(rst), .addr(addr), .wdata(wdata),
                       .wr_en(wr_en), .rd_en(rd_en), .rdata(rdata),
                       .irq(irq), .rxd(txd), .txd(txd));   // loopback

    always #5 clk = ~clk;

    // TODO 1: one bus write. Set addr and wdata, wr_en = 1 for one clock.
    task write_reg(input [2:0] a, input [7:0] v);
    begin
        addr=a;
        wdata=v;
        wr_en=1;
        @(negedge clk);
        //addr=0;
        //wdata=0;
        wr_en=0;
    end
    endtask

    // TODO 2: one bus read. rd_en = 1 for one clock, then val = rdata.
    task read_reg(input [2:0] a);
    begin
        addr=a;
        rd_en=1;
        @(negedge clk);
        rd_en=0;
        val=rdata;
    end
    endtask

    // TODO 3: read slot a. If val isn't want, print
    //         "FAIL <name>: got xx want yy" (use %s for name, %h for bytes)
    //         and count an error.
    task check(input [2:0] a, input [7:0] want, input [8*12-1:0] name);
    begin
        read_reg(a);
        if (val!==want) begin
            //dear claude, do the prnt state urself pls
            $display("FAIL %0s: got %h want %h", name, val, want);
            errors=errors+1;
        end
    end
    endtask

    initial begin
        repeat (2) @(negedge clk);
        rst = 0;
        @(negedge clk);

        // TODO 4 (T01): reset values. Check IER, IIR, LCR, MCR, LSR, MSR, SCR.
        //   Then write LCR = 0x80 (DLAB on), check DLL and DLM,
        //   then LCR = 0x00 again.
        //rst=1;
        // T01: rst values
        check(3'd1, 8'h00, "IER reset");
        check(3'd2, 8'h01, "IIR reset");
        check(3'd3, 8'h00, "LCR reset");
        check(3'd4, 8'h00, "MCR reset");
        check(3'd5, 8'h60, "LSR reset");
        check(3'd6, 8'h00, "MSR reset");
        check(3'd7, 8'h00, "SCR reset");

        write_reg(3'd3, 8'h80);           // DLAB on
        check(3'd0, 8'h36, "DLL reset");
        check(3'd1, 8'h00, "DLM reset");
        write_reg(3'd3, 8'h00);           // DLAB off
        //@(negedge clk);
        //rst=0;

        // TODO 5 (T02): write then check SCR, LCR, MCR, IER
        //   (values from the table; watch the MCR and IER answers)
        // T02: write, then read back
        write_reg(3'd7, 8'hA5);  check(3'd7, 8'hA5, "SCR r/w");
        write_reg(3'd3, 8'h1B);  check(3'd3, 8'h1B, "LCR r/w");
        write_reg(3'd4, 8'hFF);  check(3'd4, 8'h1F, "MCR r/w");   // only bits 4:0 kept
        write_reg(3'd1, 8'hFF);  check(3'd1, 8'h0F, "IER r/w");   // only bits 3:0 kept
        write_reg(3'd3, 8'h00);                                   // LCR back to normal

        // TODO 6 (T03): DLAB banking, as in the table.
        //   Put LCR back to 0x00 at the end.
        // T03: DLAB banking
        write_reg(3'd3, 8'h80);              // DLAB on
        write_reg(3'd0, 8'h12);              // -> DLL
        write_reg(3'd1, 8'h34);              // -> DLM
        write_reg(3'd3, 8'h00);              // DLAB off
        write_reg(3'd1, 8'h05);              // -> IER

        check(3'd1, 8'h05, "IER dlab0");     // slot 1, DLAB off: IER
        write_reg(3'd3, 8'h80);              // DLAB on
        check(3'd0, 8'h12, "DLL dlab1");     // slot 0, DLAB on: DLL
        check(3'd1, 8'h34, "DLM dlab1");     // slot 1, DLAB on: DLM
        write_reg(3'd3, 8'h00);              // DLAB off again

        // TODO 7 (T04): the init sequence a driver uses:
        //   LCR = 0x80, DLL = 4, DLM = 0, LCR = 0x03, FCR = 0x07, IER = 0
        //   (divisor 4 instead of 54, so the simulation is quick)
        //   then write 0x41 to slot 0.
        //   Read LSR again and again (count with n, give up at 5000)
        //   until bit 0 is 1. Then check slot 0 is 41, and LSR bit 0 is 0 again.

        // T04: driver init sequence, send 'A', receive it back
        write_reg(3'd3, 8'h80);   // DLAB on
        write_reg(3'd0, 8'd4);    // DLL = 4
        write_reg(3'd1, 8'h00);   // DLM = 0
        write_reg(3'd3, 8'h03);   // DLAB off, 8 bits, no parity
        write_reg(3'd2, 8'h07);   // FIFOs on, clear both
        write_reg(3'd1, 8'h00);   // IER = 0
        write_reg(3'd0, 8'h41);   // send 'A'

        n = 0;
        read_reg(3'd5);
        while (val[0] !== 1'b1 && n < 5000) begin
            n = n + 1;
            read_reg(3'd5);
        end

        if (val[0] !== 1'b1) begin
            errors = errors + 1;
            $display("FAIL T04: no byte arrived (LSR=%h)", val);
        end else begin
            check(3'd0, 8'h41, "RBR loopback");
            read_reg(3'd5);
            if (val[0] !== 1'b0) begin
                errors = errors + 1;
                $display("FAIL T04: DR still set after reading (LSR=%h)", val);
            end
        end

        if (errors == 0) $display("PASS");
        else             $display("FAILED: %0d errors", errors);
        $finish;
    end
endmodule