`timescale 1ns/1ps
module tb_uart_baud;

    // 1. Signals: reg for what I drive, wire for what I watch
    reg        clk = 0;
    reg        reset;
    reg [15:0] divisor;
    wire  tick;
    
    integer    i, errors = 0;

    // 2. Place the circuit being tested ("dut" = device under test)
    uart_baud dut (.clk(clk), .rst(reset), .divisor(divisor), .tick(tick));

    // 3. Fake clock: flip every 5 ns = 10 ns period = 100 MHz
    always #5 clk = ~clk;

    // 4. The test, run once from top to bottom
    task check_divisor(input [15:0] div); 
            begin
                divisor=div;
                reset = 1;
                repeat (2) @(negedge clk);
                reset = 0;
                
                for (i = 1; i <= 8*div; i = i + 1) begin
                    @(negedge clk);
                    if ((i%divisor==0 && tick !== 1) || (i%divisor !=0 && tick==1)) begin
                        $display("FAIL: i=%0d tick=%0d", i, tick);
                        errors = errors + 1;
                    end
                end
            end
    endtask 

    
    initial begin
        
        check_divisor(4);
        check_divisor(27);
        check_divisor(54);
        divisor=16'd0;
        reset = 1;
        repeat (2) @(negedge clk);
        reset = 0;
        
        for(i=1;i<=20;i=i+1) begin
            @(negedge clk);
            if(tick !==0) begin
                        $display("FAIL: i=%0d tick=%0d", i, tick);
                        errors = errors + 1;
            end
        end
        
        if (errors == 0) $display("PASS");
        else             $display("FAILED: %0d errors", errors);
        $finish;
    end
endmodule