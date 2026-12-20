// uart_tx: sends one byte on a single wire.
//
// Frame, in the order it goes out:
//   start bit (0), data[0], data[1], ... data[7], stop bit (1)
//
// Rules:
//  - Each bit stays on txd for 16 ticks.
//  - When idle, txd = 1 and busy = 0.
//  - When start = 1 and busy = 0: grab data and begin sending.
//  - busy = 1 until the stop bit has finished.
//  - If start = 1 while busy = 1, ignore it.

module uart_tx (
    input        clk,
    input        rst,      // synchronous, active high
    input        tick,     // 1 for one clock, 16 times per bit
    input        start,
    input  [7:0] data,
    output       txd,
    output reg   busy
);

    reg [9:0] sh;          // whole frame, sh[0] is on the wire
    reg [3:0] tick_cnt;    // 0..15: ticks spent on this bit
    reg [3:0] count;       // 0..9: which bit we are on

    // TODO 1: connect txd to the right bit of sh
    assign txd=sh[0];
    always @(posedge clk) begin
        if(rst) begin
            sh<=10'd1;
            busy<=1'd0;
            tick_cnt<=1'd0;
            count<=1'd0;
        end 
        else if (start) begin

            sh[0]<=1'd0;
            sh[8:1]<=data;
            sh[9]<=1'd1;
            busy<=1'd1;

        end else if (busy && tick) begin
            if(tick_cnt==4'd15) begin
                tick_cnt<=4'd0;
                if(count==4'd9) begin
                    //no need to shift
                    count<=4'd0;
                    busy<=1'd0;
                end else begin
                    count<=count+1;
                    sh<=sh>>1;
                end
            end else begin
                tick_cnt<=tick_cnt+1;
            end
        end
    end

    // always @(posedge clk) begin
    //     if (rst) begin
    //         // TODO 2: reset all four registers
    //         //         (txd must be 1 when idle, so what goes in sh?)

    //     end else if (start && !busy) begin
    //         // TODO 3: load the frame into sh using { , , }
    //         //         and set tick_cnt, count and busy

    //     end else if (busy && tick) begin
    //         if (tick_cnt == 15) begin
    //             // TODO 4: this bit is finished
    //             //   - tick_cnt goes back to ?
    //             //   - shift sh right by one, filling the left with 1
    //             //   - if this was the last bit (count == 9): stop
    //             //     otherwise: go to the next bit

    //         end else begin
    //             // TODO 5: still on the same bit

    //         end
    //     end
    // end

endmodule