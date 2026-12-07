module barrera_fsm #(
	parameter ESPERA = 250_000_000
)(
	input wire clk,rst_n,
	input wire hay_cupo,
	input wire sens_a,
	input wire sens_b,
	output wire abrir,
	output reg entro,
	output reg salio
);
	localparam CERRADA = 3'd0,
				  ENTRANDO_1 = 3'd1, ENTRANDO_2 = 3'd2,
				  SALIENDO_1 = 3'd3, SALIENDO_2 = 3'd4;
	
	reg[2:0] estado;
	reg[27:0] tiempo;
	
	always @(posedge clk, negedge rst_n)begin
	
		if (!rst_n) begin
			estado <= CERRADA;
			tiempo <= 28'd0;
			entro  <= 1'b0;
			salio  <= 1'b0;
		
		end else begin
			entro <= 1'b0;
			salio <= 1'b0;
			
		case(estado)
		CERRADA: begin
			tiempo<= 28'd0;
			if(sens_b) estado <= SALIENDO_1;
			else if (hay_cupo && sens_a) estado <= ENTRANDO_1;
		end
		ENTRANDO_1: begin
			tiempo <= tiempo + 28'd1;
			if(sens_b) estado <= ENTRANDO_2;
			else if (!sens_a && !sens_b && tiempo == ESPERA/2) estado <=CERRADA;
			else if (tiempo == ESPERA - 1) estado <= CERRADA;
		end
		
		ENTRANDO_2: if(!sens_b) begin
		  estado <= CERRADA;
		  entro  <= 1'b1;
		end
		
		SALIENDO_1: begin
			tiempo <= tiempo + 28'd1;
			if (sens_a) estado <= SALIENDO_2;
			else if (!sens_b && !sens_a && tiempo == ESPERA/2) estado <= CERRADA;
			else if (tiempo == ESPERA -1) estado <= CERRADA;
		end
		
		SALIENDO_2: if(!sens_a) begin
		  estado <= CERRADA;
		  salio  <= 1'b1;
		end
		
		default: estado <= CERRADA;
		
		endcase
	 end
	end
	
	assign abrir = (estado != CERRADA);
				  
endmodule