// uart_fifo: 16-entry first-in first-out queue.
//
// Rules:
//  - push = 1: store din at the back (if not full).
//  - pop  = 1: remove the front entry (if not empty).
//  - push and pop on the same clock: both happen, count stays the same.
//  - dout always shows the FRONT entry (the oldest), no pop needed to see it.
//  - push while full: the byte is dropped, and overrun = 1 for that clock.
//  - clr = 1: empty the queue (the bytes don't need erasing, just the pointers).

module uart_fifo #(parameter W = 8) (     // W = width of one entry
    input              clk,
    input              rst,
    input              clr,
    input              push,
    input      [W-1:0] din,
    input              pop,
    output     [W-1:0] dout,
    output             empty,
    output             full,
    output reg         overrun,
    output reg [4:0]   count               // 0..16
);
    reg [W-1:0] mem [0:15];   // the 16 slots
    reg [3:0]   wptr;         // where the next push goes
    reg [3:0]   rptr;         // where the front entry is

    // TODO 1: dout, empty, full (three assign lines)

    assign empty=(count==0)? 1: 0;
    assign full=(count==5'd16)? 1: 0;
    assign dout=mem[rptr];

    // TODO 2: two helper wires
      // do_push = a push that will really happen
    //   do_pop  = a pop that will really happen
    wire do_push;
    wire do_pop;
    //assign do_push= push & !full;
    assign do_pop= pop && !empty;
    assign do_push = push && (!full || do_pop);
    always @(posedge clk) begin
        
        if (rst || clr) begin
            // TODO 3: reset wptr, rptr, count, overrun
            wptr<=4'd0;
            rptr<=4'd0;
            count<=5'd0;
            overrun<=1'd0;

        end else begin

            if(push && !do_push) overrun<=1'd1;
            else overrun<=1'd0;

            if(do_push) begin
                mem[wptr]<=din;
                wptr<=wptr+1;
            end

            if(do_pop) begin
                rptr<=rptr+1;

            end

            if (do_push && !do_pop)      count <= count + 1;
            else if (do_pop && !do_push) count <= count - 1;

            // overrun<=1'd0;
            // // TODO 4: overrun = 1 only if push happens while full
            // if(push && pop)begin
            //     if(rptr==4'd0) rptr<=4'd15;
            //     else rptr<=rptr-1;

            //     mem[wptr]<=din;
            //     if(wptr==4'd15) wptr<=4'd0;
            //     else wptr<=wptr+1; 
            // end else if(push && full) overrun<=1'd1;
            
            // else if(push && !full) begin
            //     mem[wptr]<=din;
            //     if(wptr==4'd15) wptr<=4'd0;
            //     else wptr<=wptr+1; 
            //     count<=count+1;
            // end  else if(pop && !empty) begin
            //     if(rptr==4'd0) rptr<=4'd15;
            //     else rptr<=rptr-1;
            //     count<=count-1;
            // end
            // // TODO 5: on do_push, write din into mem at wptr, move wptr on
            // // TODO 6: on do_pop, move rptr on
            // // TODO 7: count: +1, -1, or unchanged (think: both at once?)
        end
    end
endmodule