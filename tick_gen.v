module tick_gen #(parameter DIV = 5)(
	input wire clk,rst_n,en,
	output reg tick
);
	reg[7:0] cnt;
	
	always @(posedge clk or negedge rst_n)	begin
		
		if (!rst_n) begin
			cnt <= 8'd0;
			tick <= 1'b0;
		end
		else if (!en) begin
			cnt <= 8'd0;
			tick <= 1'b0;
		end
		else if (cnt == DIV - 1) begin
			cnt <= 8'd0;
			tick <= 1'b1;
		end
		else begin
			cnt<= cnt + 8'd1;
			tick <= 1'b0;
		end
	end
endmodule