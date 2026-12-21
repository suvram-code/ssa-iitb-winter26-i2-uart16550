// uart16550_top: the whole UART. Holds the 8 registers the CPU talks to
// and wires baud, TX, RX and the two FIFOs together.
//
// CPU bus (from your spec):
//   write: addr + wdata + wr_en high for one clock
//   read : addr + rd_en high for one clock; rdata is valid the clock after
//   if wr_en and rd_en are both high, the write wins
//
// 

module uart16550_top (
    input            clk,
    input            rst,
    input      [2:0] addr,
    input      [7:0] wdata,
    input            wr_en,
    input            rd_en,
    output reg [7:0] rdata,
    output           irq,
    input            rxd,
    output           txd
);
    // ---- registers ----
    reg [7:0] dll, dlm, ier, lcr, mcr, scr;
    reg       fifo_en;
    reg       oe;

    wire dlab = lcr[7];
    wire wr   = wr_en;
    wire rd   = rd_en && !wr_en;      // the write wins

    // TODO 1: three wires for par_en, par_even (from lcr)
    //         and the 16-bit divisor (from dlm and dll)

    wire [15:0] divisor;
    assign divisor={dlm, dll};
    wire par_en, par_even;
    assign par_en=lcr[3];
    assign par_even=lcr[4];

    // ---- the parts ----
    wire tick;
    uart_baud u_baud (.clk(clk), .rst(rst), .divisor(divisor), .tick(tick));

    // TX FIFO -> TX
    wire       txf_empty, tx_busy;
    wire [7:0] txf_dout;
    wire       tx_go;      // TODO 2: 1 when TX is free and the TX FIFO has a byte
    assign tx_go=!tx_busy && !txf_empty;
    wire       wr_thr;     
    assign wr_thr= !dlab && wr && addr==0;
    // TODO 3: 1 when the CPU writes slot 0 with DLAB off
    wire       clr_tx;     // TODO 4: 1 when the CPU writes FCR with bit 2 set
    assign clr_tx= (addr==2) && wr && wdata[2];

    uart_fifo #(.W(8)) u_txf (
        .clk(clk), .rst(rst), .clr(clr_tx),
        .push(wr_thr), .din(wdata), .pop(tx_go), .dout(txf_dout),
        .empty(txf_empty), .full(), .overrun(), .count());

    uart_tx u_tx (.clk(clk), .rst(rst), .tick(tick), .start(tx_go),
                  .data(txf_dout), .par_en(par_en), .par_even(par_even),
                  .txd(txd), .busy(tx_busy));

    // RX -> RX FIFO (each entry = {bi, fe, pe, byte}, 11 bits)
    wire        rx_valid, rx_pe, rx_fe, rx_bi;
    wire [7:0]  rx_data;
    wire [10:0] rxf_dout;
    wire        rxf_empty, rxf_overrun;
    wire        rd_rbr;  
    assign rd_rbr= rd && !dlab && addr==0;  // TODO 5: 1 when the CPU reads slot 0 with DLAB off
    wire        clr_rx;    // TODO 6: 1 when the CPU writes FCR with bit 1 set
    assign clr_rx=(addr==2) && wr && wdata[1];
    uart_rx u_rx (.clk(clk), .rst(rst), .tick(tick), .rxd(rxd),
                  .par_en(par_en), .par_even(par_even),
                  .data(rx_data), .valid(rx_valid),
                  .pe(rx_pe), .fe(rx_fe), .bi(rx_bi));

    uart_fifo #(.W(11)) u_rxf (
        .clk(clk), .rst(rst), .clr(clr_rx),
        .push(rx_valid), .din({rx_bi, rx_fe, rx_pe, rx_data}),
        .pop(rd_rbr), .dout(rxf_dout), .empty(rxf_empty),
        .full(), .overrun(rxf_overrun), .count());

    // ---- LSR ----
    wire [7:0] lsr;
    // TODO 7: build lsr from the table at the top
    //   PE/FE/BI: the front entry's flags, but only if the RX FIFO isn't empty

    assign lsr[0]=!rxf_empty;
    assign lsr[1]= oe;
    assign lsr[2]=rxf_dout[8] && !rxf_empty;
    assign lsr[3]=rxf_dout[9] && !rxf_empty ;
    assign lsr[4]=rxf_dout[10] && !rxf_empty ;
    assign lsr[5]=txf_empty ;
    assign lsr[6]=txf_empty && !tx_busy ;
    assign lsr[7]=0 ;
    // LSR bits: 0 DR  = RX FIFO not empty
//           1 OE  = an RX byte was lost; stays 1 until LSR is read
//           2 PE, 3 FE, 4 BI = flags of the byte at the front of the RX FIFO
//           5 THRE = TX FIFO empty
//           6 TEMT = TX FIFO empty AND TX not busy
//           7 0 for now (Week 3)






    // ---- writes ----
    always @(posedge clk) begin
        if (rst) begin
            // TODO 8: reset values from your spec
            //dear claude fil this up for me yourself pls
            //   dll = 0x36, dlm = 0, ier = 0, lcr = 0, mcr = 0, scr = 0,
            //   fifo_en = 0, oe = 0
            dll     <= 8'h36;
            dlm     <= 8'h00;
            ier     <= 8'h00;
            lcr     <= 8'h00;
            mcr     <= 8'h00;
            scr     <= 8'h00;
            fifo_en <= 1'b0;
            oe      <= 1'b0;
        end else begin
            // TODO 9: oe: set to 1 when rxf_overrun,
            //         back to 0 when the CPU reads LSR (slot 5)

            if(rxf_overrun) oe<=1;
            if(rd && addr==5) oe<=0;

            if (wr) case (addr)
                3'd0: if (dlab) dll <= wdata;           // DLAB=0: the TX FIFO takes it
                3'd1: if (dlab) dlm <= wdata;
                    else      ier <= {4'b0000, wdata[3:0]};
                3'd2: fifo_en <= wdata[0];              // clears are the wires above
                3'd3: lcr <= wdata;
                3'd4: mcr <= {3'b000, wdata[4:0]};
                3'd7: scr <= wdata;
                default: ;                              // 5 and 6: read only
            endcase
        end
    end
 //   Slots (DLAB = lcr[7]):
//   0  DLAB=0: write THR (push TX FIFO), read RBR (pop RX FIFO)
//      DLAB=1: DLL, divisor low byte
//   1  DLAB=0: IER (stored, used in Week 3)
//      DLAB=1: DLM, divisor high byte
//   2  write FCR: bit0 FIFO enable, bit1 clear RX FIFO, bit2 clear TX FIFO
//      read  IIR: {fifo_en, fifo_en, 6'b000001}  (no interrupts yet)
//   3  LCR   4  MCR (bits 4:0 stored)   5  LSR (read only)
//   6  MSR (reads 0)   7  SCR
//

    // ---- reads ----
    always @(posedge clk) begin
        if (rst) rdata <= 8'd0;
        else if (rd) case (addr)
            // TODO 11: one line per slot, from the table at the top
            //   slot 0 with DLAB=0: rxf_dout[7:0]
            //dear claude pls fo this yorurself for me too boring
            3'd0: rdata <= dlab ? dll : rxf_dout[7:0];
            3'd1: rdata <= dlab ? dlm : ier;
            3'd2: rdata <= {fifo_en, fifo_en, 6'b000001};
            3'd3: rdata <= lcr;
            3'd4: rdata <= mcr;
            3'd5: rdata <= lsr;
            3'd6: rdata <= 8'h00;
            3'd7: rdata <= scr;
        endcase
    end

    assign irq = 1'b0;    // Week 3

endmodule