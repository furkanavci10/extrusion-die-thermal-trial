module thermal_socket(input clk, reference_clk,reset,
    input [29:0] thermo_word,input thermo_valid,pressure,
    input [23:0] reference_word,input reference_valid,
    input [31:0] ctl_word,input ctl_valid,output ctl_ready,
    output reg [31:0] reply_word,output reg reply_valid,input reply_ready);
    reg [35:0] current[0:511], past[0:511];
    reg [35:0] cur_out,past_out;
    reg [8:0] addr;
    reg [23:0] ref_a,ref_b;
    reg [1:0] ref_pending;
    reg captured_pressure,wr1;
    reg [29:0] capture;
    assign ctl_ready=reply_ready || !reply_valid;
    always @(posedge reference_clk) begin
        ref_pending<={ref_pending[0],reference_valid};
        if(reference_valid) ref_a<=reference_word;
        if(ref_pending[0]) ref_b<=ref_a;
    end
    always @(posedge clk) begin
        if(reset) begin
            addr<=0; captured_pressure<=0; wr1<=0; capture<=0;
            reply_word<=0; reply_valid<=0;
        end else begin
            if(thermo_valid) capture<=thermo_word;
            captured_pressure<=pressure;
            wr1<=thermo_valid;
            if(ctl_valid && ctl_ready) begin
                addr<=ctl_word[8:0];
                reply_valid<=1;
                reply_word<=ctl_word ^ cur_out[31:0] ^ past_out[31:0] ^ {8'h0,ref_b};
            end else if(reply_ready) reply_valid<=0;
        end
        if(wr1) begin
            current[addr]<={captured_pressure,5'b0,capture};
            past[addr]<={capture,5'b10101,captured_pressure};
        end else begin
            cur_out<=current[addr]; past_out<=past[addr];
        end
    end
endmodule
