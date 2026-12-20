module uart_baud (
    input             clk,
    input             rst,
    input      [15:0] divisor,
    output reg        tick
);
    // 1. declare your counter here

    reg [15:0] counter;

    // 2. one always @(posedge clk) block here:
    //      - on rst: what should the counter and tick become?
    //      - if divisor is 0: what should they become?
    //      - if the counter is at its last value: what happens?
    //      - otherwise: what happens?

    always @(posedge clk) begin
        
       if (rst || divisor == 0) begin 
            counter<=15'b0;
            tick<=1'b0;
       end
       else begin
            if(counter+1>=divisor) begin
                counter<=15'b0;
                tick<=1'b1;
            end else begin
                counter<=counter+1;
                tick<=1'b0;
            end
       end

    end

endmodule