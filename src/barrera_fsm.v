module barrera_fsm #(
	parameter ARREPENTIDO = 150_000_000, // 3 s SEGUIDOS sin nadie en los sensores -> cierra
	parameter CIERRE      = 25_000_000,  // 0.5 s abierta despues de que el ultimo carro pasa
	parameter FILTRO      = 10_000_000   // 0.2 s libre el sensor = paso un carro (ignora parpadeos)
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
	reg[28:0] tiempo;   // 29 bits: alcanza hasta ~10.7 s
	
	always @(posedge clk, negedge rst_n)begin
	
		if (!rst_n) begin
			estado <= CERRADA;
			tiempo <= 29'd0;
			entro  <= 1'b0;
			salio  <= 1'b0;
		
		end else begin
			entro <= 1'b0;
			salio <= 1'b0;
			
		case(estado)
		CERRADA: begin
			tiempo<= 29'd0;
			if(sens_b) estado <= SALIENDO_1;
			else if (hay_cupo && sens_a) estado <= ENTRANDO_1;
		end
		// esperando que el carro llegue a B. Mientras alguien tape A, el
		// tiempo vuelve a 0; si nadie tapa nada durante ARREPENTIDO, cierra
		ENTRANDO_1: begin
			if (sens_b)
				estado <= ENTRANDO_2;
			else if (sens_a)
				tiempo <= 29'd0;
			else if (tiempo == ARREPENTIDO - 1)
				estado <= CERRADA;
			else
				tiempo <= tiempo + 29'd1;
		end
		
		// el carro esta en B: mientras lo tape, el tiempo vuelve a 0;
		// cuando lo suelta, espera CIERRE ciclos antes de cerrar
		// cada vez que B queda libre FILTRO ciclos, paso un carro (cuenta);
		// si otro carro tapa B antes del cierre, el tiempo vuelve a 0 y se
		// contara de nuevo cuando lo suelte
		ENTRANDO_2: begin
			if (sens_b)
				tiempo <= 29'd0;
			else begin
				tiempo <= tiempo + 29'd1;
				if (tiempo == FILTRO - 1)
					entro  <= 1'b1;
				if (tiempo == CIERRE - 1)
					estado <= CERRADA;
			end
		end
		
		SALIENDO_1: begin
			if (sens_a)
				estado <= SALIENDO_2;
			else if (sens_b)
				tiempo <= 29'd0;
			else if (tiempo == ARREPENTIDO - 1)
				estado <= CERRADA;
			else
				tiempo <= tiempo + 29'd1;
		end
		
		SALIENDO_2: begin
			if (sens_a)
				tiempo <= 29'd0;
			else begin
				tiempo <= tiempo + 29'd1;
				if (tiempo == FILTRO - 1)
					salio  <= 1'b1;
				if (tiempo == CIERRE - 1)
					estado <= CERRADA;
			end
		end
		
		default: estado <= CERRADA;
		
		endcase
	 end
	end
	
	assign abrir = (estado != CERRADA);
				  
endmodule