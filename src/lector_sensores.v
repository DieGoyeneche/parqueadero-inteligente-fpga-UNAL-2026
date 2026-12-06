module lector_sensores #(parameter PERIODO = 500_000)(
		input wire clk,rst_n,
		output reg iniciar,
		output wire [7:0] dato,
		output wire       mas,
		
		input wire        listo,
		input wire  [7:0] dato_leido,
		input wire        ack_ok,
		
		output reg  [3:0] sensores,  //1 = cupo ocupado
		output reg  [1:0] sensores2,
		output reg        valido,
		output reg        error
);

		assign dato = {7'h27,1'b1};  //valor de la direccion del modulo y el R/W = 1 
		assign mas  = 1'b0;
		
		reg[1:0] estado;
		reg[18:0] cnt;
		
		localparam ESPERAR = 2'b00, PEDIR = 2'b01, ESPERAR_LISTO = 2'b10;
		
		always @(posedge clk or negedge rst_n) begin
		
			if (!rst_n) begin
				estado <= ESPERAR;
				cnt    <= 19'd0;
				iniciar<= 1'b0;
				sensores <= 4'b0;
				sensores2 <= 2'b0;
				valido <= 1'b0;
				error  <= 1'b0;
			end else begin
				iniciar <= 1'b0;
				valido  <= 1'b0;
				case(estado)
					ESPERAR:if (cnt == PERIODO -1) begin
												cnt <= 19'd0;
												estado <= PEDIR;
											end
											else cnt <= cnt + 19'd1;
											
					PEDIR:	begin
									iniciar <= 1'b1;
									estado  <= ESPERAR_LISTO;
								end
								
					ESPERAR_LISTO:	if(listo) begin
											if (ack_ok) begin
												sensores <= ~ dato_leido [7:4];
												sensores2 <= ~ dato_leido [1:0];
												valido   <= 1'b1;
												error    <= 1'b0;
											end else
												error    <= 1'b1;
											estado <= ESPERAR;
										end
					default: estado <= ESPERAR;
				endcase
			end
		end	
endmodule