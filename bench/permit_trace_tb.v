`timescale 1ns/1ps
module permit_trace_tb;
    reg clk=0,reset=1,ready=0,valid=0,reply_valid=0;
    reg [31:0] data=0, reply_word=0;
    wire frame_valid,word_ready;
    wire [31:0] digest;
    wire [2:0] index;
    reg [31:0] cmds[0:55], replies[0:47], rx[0:7];
    integer mode,t=0,idx=0,refused=0,header=-1,tail=-1,ack=-1,issued=-1,terminal=-1,confirm=-1,lost=0;
    integer i,request_end=0;
    bridge_probe port(clk,reset,valid,word_ready,data,frame_valid,digest,index);
    always #7.8 clk=~clk;
    always @(posedge clk) begin
        t=t+1;
        if(frame_valid) request_end=request_end+1;
        if(reply_valid && !ready) lost=lost+1;
        if(reply_valid && ready) begin
            rx[idx]=reply_word;
            idx=idx+1;
            if(idx==8) begin
                if(rx[1]!==7 || rx[3]!==32'h00050069 || rx[0][11:8]!==3)
                    $finish_and_return(4);
                case(rx[0][7:0])
                  8'h41: header=t;
                  8'h42: if(rx[4]==23 && header>=0) tail=t;
                  8'h43: if(tail>=0 && rx[2]==192 && rx[5]==191) ack=t;
                  8'h44: if(ack>=0 && rx[2]==193) issued=t;
                  8'h45: if(issued>=0 && rx[2]==193) terminal=t;
                  8'h46: if(terminal>=0 && rx[5]==193) confirm=t;
                  default: $finish_and_return(5);
                endcase
                idx=0;
            end
        end
    end
    task send;
        input integer n;
        integer x;
        begin
            for(x=0;x<8;x=x+1) begin
                @(negedge clk); valid=1;
                data=cmds[8*n+x];
            end
            @(negedge clk); valid=0;
        end
    endtask
    task answer;
        input integer n;
        integer x;
        begin
            for(x=0;x<8;x=x+1) begin
                @(negedge clk); reply_valid=1;
                reply_word=replies[8*n+x];
            end
            @(negedge clk); reply_valid=0;
        end
    endtask
    initial begin
        if(!$value$plusargs("permit=%d",mode)) $finish_and_return(1);
        $readmemh("build/permit-cmd.mem",cmds);
        $readmemh("data/permit-reply.mem",replies);
        for(i=0;i<8;i=i+1)
            if(cmds[8+i]!==cmds[16+i]) $finish_and_return(2);
        repeat(3) @(negedge clk); reset=0; ready=1;
        send(0); answer(0);
        send(1);
        if(mode==2) ready=0;
        answer(1);
        if(mode==2) begin
            if(tail>=0 || lost!=8) $finish_and_return(3);
            repeat(12) @(negedge clk); ready=1;
            send(2); answer(1);
        end
        send(3); answer(2);
        send(4); answer(3);
        send(5); answer(4);
        send(6); answer(5);
        if(!(header<tail && tail<ack && ack<issued && issued<terminal && terminal<confirm) ||
           (mode==2 ? request_end!=7 : request_end!=6)) $finish_and_return(6);
        $display("permit case=%0d prior_header=%0d lost_tail_words=%0d visible_tail=%0d host_tail_ack=%0d issue_ack=%0d terminal_requery=%0d host_final=%0d",
            mode,header,lost,tail,ack,issued,terminal,confirm);
        $finish;
    end
endmodule
