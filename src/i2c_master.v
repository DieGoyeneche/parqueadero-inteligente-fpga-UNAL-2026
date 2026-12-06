module i2c_master(
	input wire       clk,rst_n,
	input wire       iniciar,
	input wire       mas,
	input wire [7:0] dato,
	output reg [7:0] dato_leido,
	output reg 		  listo,
	output reg       sig_byte,
	output reg       ack_ok,
	inout wire       sda,
	inout wire       scl
);

	reg sda_bajo;
	reg scl_bajo;
	
	assign  sda = sda_bajo ? 1'b0 : 1'bz;
	assign  scl = scl_bajo ? 1'b0 : 1'bz;
	
	wire sda_in = sda;
	
	reg ocupado;
	wire tick;
	
	tick_gen #(.DIV(125)) u_tick(
		.clk (clk),
		.rst_n (rst_n),
		.en (ocupado),
		.tick (tick)
	);
	
	localparam REPOSO = 4'd0,
				  START1 = 4'd1, START2 = 4'd2,
				  STOP1  = 4'd3, STOP2  = 4'd4,
				  ENVIAR = 4'd5, ACK    = 4'd6,
				  STOP0  = 4'd7, LEER   = 4'd8,
				  NACK   = 4'd9;
	
	reg [3:0] estado;
	reg [7:0] dato_tx;
	reg [7:0] dato_rx;
	reg [2:0] bit_cnt;
	reg [1:0] fase;
	reg leer_rw;
	
	always @(posedge clk or negedge rst_n) begin
		if(!rst_n) begin
			estado <= REPOSO;
			ocupado <= 1'b0;
			sda_bajo <= 1'b0;
			scl_bajo <= 1'b0;
			listo    <= 1'b0;
			dato_leido <= 8'd0;
			sig_byte <= 1'b0;
			ack_ok   <= 1'b0;
		end else begin
			listo    <= 1'b0;
			sig_byte <= 1'b0;
			case (estado)
				REPOSO: if(iniciar) begin
					ocupado <=1'b1;
					estado <= START1;
						  end
				START1: if(tick) begin
								sda_bajo <= 1'b1;
								scl_bajo <= 1'b0;
								estado   <= START2;
						  end
				START2: if(tick) begin
								sda_bajo <= 1'b1;
								scl_bajo <= 1'b1;
								dato_tx  <= dato;
								leer_rw  <= dato[0];
								bit_cnt  <= 3'd0;
								fase		<= 2'd0;
								estado   <= ENVIAR;
						  end
				ENVIAR: if(tick) begin
							  case(fase)
									2'd0:begin
										  sda_bajo <= ~dato_tx[7];
										  scl_bajo <= 1'b1;
										  end
									2'd1:scl_bajo <= 1'b0;
									2'd2:scl_bajo <= scl_bajo;
									2'd3:begin
										  scl_bajo <= 1'b1;
										  dato_tx  <= {dato_tx[6:0],1'b0};
										  bit_cnt  <= bit_cnt + 3'd1;
										  if(bit_cnt == 3'd7)
												estado <=ACK;
										  end
										  
							  endcase
							  fase <= fase + 2'd1;
						  end
				ACK:	 if(tick) begin
							case(fase)
								2'd0: begin
											sda_bajo <= 1'b0;
											scl_bajo <= 1'b1;
										end
								2'd1: begin 
											scl_bajo <= 1'b0;
											sig_byte <= 1'b1;
										end
								2'd2: ack_ok <= ~sda_in;
								2'd3: begin
											scl_bajo <= 1'b1;
											if(ack_ok && leer_rw) 
												estado <= LEER;
											else if(ack_ok && !leer_rw && mas) begin
														dato_tx <= dato;
														estado  <= ENVIAR;
											end
											else estado <= STOP0;
										end
											
									   
							endcase
							fase <= fase + 2'd1;
							
						 end
				LEER : if(tick) begin
							case (fase)
								2'd0: begin
											sda_bajo <= 1'b0;
											scl_bajo <= 1'b1;
										end
								2'd1:scl_bajo <= 1'b0;
								2'd2: dato_rx <= {dato_rx[6:0], sda_in};  
								2'd3: begin
										scl_bajo <= 1'b1;
										bit_cnt  <= bit_cnt + 3'd1;
										if (bit_cnt == 3'd7) estado <= NACK;
										end
							endcase
							fase <= fase + 2'd1;
						 end
				NACK : if(tick) begin
							case(fase)
								2'd0: begin
											sda_bajo <= 1'b0;
											scl_bajo <= 1'b1;
										end
								2'd1:scl_bajo <= 1'b0;
								2'd2: ;  
								2'd3: begin
										scl_bajo <= 1'b1;
										estado   <= STOP0;
										end
							endcase
							fase <= fase + 2'd1;
						 end
				STOP0: if(tick) begin
								scl_bajo <= 1'b1;
								sda_bajo <= 1'b1;
								estado   <= STOP1;
						 end
				STOP1: if(tick) begin
								sda_bajo <= 1'b1;
								scl_bajo <= 1'b0;
								estado   <= STOP2;
						 end
				STOP2: if(tick) begin
								sda_bajo <= 1'b0;
								scl_bajo <= 1'b0;
								ocupado  <= 1'b0;
								estado   <= REPOSO;
								listo    <= 1'b1;
								dato_leido <= dato_rx;
						 end
				default: estado <= REPOSO;
			endcase
		end
	end
endmodule