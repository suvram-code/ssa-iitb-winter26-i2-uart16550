// uart_rx: watches one wire and rebuilds the bytes sent on it.
//
// Frame: start (0), 8 data bits, [parity], stop (1)
//
// Rules:
//  - Wait for the wire to drop to 0 (start bit).
//  - Wait 8 ticks to reach its middle. If the wire is back at 1,
//    it was a glitch: go back to IDLE.
//  - Then read the wire every 16 ticks: 8 data bits, the parity bit
//    if par_en = 1, then the stop bit.
//  - At the stop bit, valid = 1 for one clock, with:
//      pe = parity bit was wrong (only if par_en)
//      fe = stop bit was 0
//      bi = stop bit was 0 AND data is all 0 (a "break")
//  - After a bad stop bit, wait for the wire to go back to 1.

module uart_rx (
    input            clk,
    input            rst,
    input            tick,
    input            rxd,
    input            par_en,
    input            par_even,
    output reg [7:0] data,
    output reg       valid,
    output reg       pe,
    output reg       fe,
    output reg       bi
);
    localparam IDLE = 3'd0, START = 3'd1, DATA = 3'd2,
               PAR  = 3'd3, STOP  = 3'd4, WAIT1 = 3'd5;

    reg [2:0] state;
    reg [3:0] tick_cnt;
    reg [2:0] count;       // which data bit, 0..7
    reg       pbit;        // the parity bit we read

    // rxd comes from outside and can change at any moment, so pass it
    // through two flip-flops first (done for you). Use rx, not rxd.
    reg [1:0] sync;
    wire      rx = sync[1];
    always @(posedge clk)
        if (rst) sync <= 2'b11;
        else     sync <= {sync[0], rxd};



    always @(posedge clk) begin
        if(rst) begin
            state<=IDLE;
            tick_cnt<=4'd0;
            count<=3'd0;
            pbit<=1'd0; data <= 8'd0;  valid <= 1'b0;  pe <= 1'b0;  fe <= 1'b0;  bi <= 1'b0;
        end
        else begin
            valid <= 1'b0;     // default: 0 on every clock
            case(state)
                IDLE: begin
                    if(tick && rx==0) begin
                        tick_cnt<=4'd0;
                        state<=START;
                    end

                end

                START: begin
                    if(tick) begin
                        if(tick_cnt==4'd7) begin
                            if(rx==1) begin
                                state<=IDLE;
                                count<=3'd0;
                            end else state<=DATA;
                            tick_cnt<=4'd0;
                        end
                        else tick_cnt<=tick_cnt+1;
                    end 
                end
                DATA: begin
                    if(tick)begin
                        if(tick_cnt==4'd15) begin
                            tick_cnt<=4'd0;
                            data[count]<=rx;
                            if(count==3'd7) begin
                                count<=3'd0;
                                if(par_en) state<=PAR;
                                else state<=STOP;
                                pbit<=1'b0;
                            end else count<=count+1;

                        end else tick_cnt<=tick_cnt+1;
                    end
                end

                PAR: begin
                    if(tick) begin
                        
                        if(tick_cnt==4'd15) begin 
                            tick_cnt<=4'd0;
                            if((par_even && rx!==^data) || (par_even==0 && rx!==~^data) ) begin
                                pbit<=1'd1;
                            end else pbit<=1'd0;

                            state<=STOP;
                        end else tick_cnt<=tick_cnt+1;
                    end

                end

                STOP : begin
                    if(tick) begin
                        if(tick_cnt==4'd15) begin
                            tick_cnt<=4'd0;
                            valid<=1'b1;
                            pe<=pbit;
                            if(rx===1'b1) begin
                                
                                
                                fe<=1'd0;
                                bi<=1'd0;
                                state<=IDLE;
                            end else begin
                                state<=WAIT1;
                                fe<=1'd1;
                                bi <= (data == 8'd0);

                            end
                        end else tick_cnt<=tick_cnt+1;
                    end

                end

                WAIT1: if (rx == 1'b1) state <= IDLE;

            endcase
        end
    end

    /*always @(posedge clk) begin
        if (rst) begin
            // TODO 1: reset everything
        end else begin
            valid <= 0;    // stays 0 unless STOP sets it below

            if (tick) case (state)
                IDLE: begin
                    // TODO 2: if rx is 0, go to START with tick_cnt = 0
                end

                START: begin
                    // TODO 3: when tick_cnt is 7 (the middle):
                    //   rx still 0 -> DATA, tick_cnt = 0, count = 0
                    //   rx is 1    -> IDLE
                    // otherwise tick_cnt + 1
                end

                DATA: begin
                    // TODO 4: when tick_cnt is 15:
                    //   data[count] = rx, tick_cnt = 0
                    //   count 7 -> PAR if par_en, else STOP
                    //   otherwise count + 1
                end

                PAR: begin
                    // TODO 5: when tick_cnt is 15:
                    //   pbit = rx, tick_cnt = 0, go to STOP
                end

                STOP: begin
                    // TODO 6: when tick_cnt is 15:
                    //   valid = 1
                    //   pe = par_en and pbit is not the right parity for data
                    //   fe = stop bit was 0
                    //   bi = fe and data == 0
                    //   rx is 1 -> IDLE, rx is 0 -> WAIT1
                end

                WAIT1: begin
                    // TODO 7: when rx is 1, go to IDLE
                end

                default: state <= IDLE;
            endcase
        end
    end*/

endmodule