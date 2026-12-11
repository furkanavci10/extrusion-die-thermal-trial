`timescale 1ns/1ps
module thermal_window_tb;
    reg clk=0,pressure=0, sample_valid=0, end_window=0, correction=0, host_end=0;
    reg old_valid=0, old_ready=1, query=0, link=1;
    reg ref_clk=0, ref_running=1, ref_valid=0;
    reg [23:0] ref_data=0;
    reg [23:0] ref_first=0, ref_second=0;
    integer ref_count=0, stop_count=0, next_ref=-1, last_release=-1;
    reg [6:0] sample_period=0, revision_start=0, revision_stop=0;
    reg [1:0] probe=0;
    reg [9:0] adc=0;
    reg [31:0] report_key=0, revision_key=0, expected_old=32'h00050069, old_word=32'h00050069;
    integer mode,t=0,cycle,count=0,held=0,at_close=-1,at_correction=-1,replay=-1,end_play=-1;
    integer complete=0, correct_active=0;
    reg [2:0] seen[0:95];
    always #7.8125 clk=~clk;
    initial begin #2.5; forever #15.625 if(ref_running) ref_clk=~ref_clk; end
    always @(posedge ref_clk) if(ref_valid) begin
        ref_count=ref_count+1;
        if (ref_count==1) ref_first=ref_data;
        if (ref_count==2) begin ref_second=ref_data; at_correction=t; end
        if (ref_count==4) begin
            if(ref_data!==24'h1a0412) $finish_and_return(9);
            next_ref=t;
        end
    end
    always @(posedge clk) begin
        t=t+1;
        if(!ref_running) stop_count=stop_count+1;
        if(t==770) last_release=t;
        if(sample_valid) begin
            if(seen[sample_period][probe] || adc<498 || adc>520) $finish_and_return(2);
            seen[sample_period][probe]=1;
            count=count+1;
            if(&seen[sample_period]) complete=complete+1;
        end
        if(old_valid && !old_ready) begin
            if(old_word!==expected_old) $finish_and_return(3);
            held=held+1;
        end
        if(correction) begin
            if(revision_start!=5 || revision_stop!=8 || !(&seen[5]) || !(&seen[8]))
                $finish_and_return(4);
            correct_active=revision_key==32'h00060070;
        end
        if(end_window) at_close=t;
        if(query && link) begin
            if(report_key!==expected_old) $finish_and_return(5);
            replay=t;
        end
        if(host_end && link) begin
            if(replay<0 || report_key!==expected_old) $finish_and_return(6);
            end_play=t;
        end
    end
    task ref_send;
        input [23:0] word;
        begin
            @(negedge ref_clk);
            ref_valid=1; ref_data=word;
            @(posedge ref_clk); #1;
            ref_valid=0;
        end
    endtask
    initial begin
        if(!$value$plusargs("thermal=%d",mode)) $finish_and_return(1);
        for(cycle=0;cycle<96;cycle=cycle+1) seen[cycle]=0;
        fork
        begin
            repeat(772) @(negedge clk);
            ref_send(mode==2?24'h050069:24'h060070);
            ref_send(24'h170405);
            if (mode==1) begin
                ref_running=0;
                repeat(10) @(negedge clk);
                ref_running=1;
            end
            repeat(10) @(negedge clk);
            ref_send(24'h070071);
            ref_send(24'h1a0412);
        end
        begin
        for(cycle=0;cycle<812;cycle=cycle+1) begin
            @(negedge clk);
            pressure=cycle>0 && cycle<768;
            sample_valid=cycle<768 && cycle%8>=3 && cycle%8<=5;
            sample_period=cycle/8;
            probe=cycle%8==3 ? 1 : (cycle%8==4 ? 2 : 0);
            adc=500+(sample_period%12)+probe;
            correction=cycle==777;
            revision_start=5; revision_stop=8;
            revision_key=mode==2?32'h00050069:32'h00060070;
            end_window=cycle==780;
            old_valid=cycle>=760 && cycle<=786;
            old_ready=cycle<760 || cycle>=780;
            link=mode==1 || cycle<768 || cycle>781;
            query=cycle==783;
            host_end=cycle==787;
            report_key=expected_old;
        end
        end
        join
        if(count!=288 || complete!=96 || at_close<=at_correction || held!=20 ||
            correct_active!=(mode==1) || replay<=at_close || end_play<=replay ||
            at_correction-last_release>8 || at_correction<last_release ||
            ref_first!==(mode==2?24'h050069:24'h060070) ||
            ref_second!==24'h170405 || next_ref<=at_close ||
            (mode==1 ? (stop_count<9 || stop_count>11) : stop_count!=0))
            $finish_and_return(7);
        $display("thermal case=%0d sampled=%0d complete_periods=%0d late_revision=%0d active_key=%0d watermark=%0d held_prior=%0d old_requery=%0d last_host_ack=%0d stopped=%0d next_reference=%0d",
            mode,count,complete,at_correction,correct_active,at_close,held,replay,end_play,stop_count,next_ref);
        $finish;
    end
endmodule
