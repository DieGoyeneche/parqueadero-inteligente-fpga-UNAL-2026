module control_parqueadero (
    input wire        clk,
    input wire        reset_n,			// Reset negado -> Se activa con 0. De modo que es reset_n = 1.
    input wire  [3:0] espacios_ocupados, // Espacios del parqueadero (4 cupos). 1 = Ocupado, 0 = Libre
    input wire        sensor_entrada,    // Entrada que detecta un carro en el ingreso del parqueadero. 1 = Carro esperando en la barrera (opcional/switch)
    input wire        sensor_salida,     // Sensor interior que detecta cuando un carro va a salir
    output reg  [2:0] cupos_libres,     // Cantidad de espacios disponibles (0 a 4)
    output reg        abrir_barrera,     // Señal de control para el módulo servo_pwm
    output reg  [6:0] total_ingresos     // Contador de carros ingresados en el día
);

    // Retardo de 3 segundos al despejar ambos sensores de entrada del parqueadero
    localparam TIEMPO_DE_CIERRE =  28'd150_000_000;
    reg [27:0] contador_cierre;         //Cuenta cuantos carros ingresan.

    // Filtro antirrebote de 20 ms (1,000,000 ciclos a 50 MHz) para el sensor de entrada
    localparam TIEMPO_REBOTE = 20'd1_000_000;
    reg [19:0] deb_entrada_cnt;
    reg        entrada_estable;
    reg        entrada_anterior;

    // Filtro antirrebote de 20 ms para el sensor de salida
    reg [19:0] deb_salida_cnt;
    reg        salida_estable;

    // Estados del flujo de la talanquera y bloqueo de conteo múltiple
    localparam ST_CERRADA   = 2'd0;
    localparam ST_ENTRANDO  = 2'd1;
    localparam ST_SALIENDO  = 2'd2;
    localparam ST_ESPERA_3S = 2'd3;

    reg [1:0] estado_barrera;
    reg       ingreso_contado;
    reg       ciclo_entrada;

    // Cálculo combinacional de espacios libres (inverso de ocupados)
    wire [3:0] espacios_libres = ~espacios_ocupados;		//Invierte bit a bit los 4 sensores

    always @(posedge clk or negedge reset_n) begin			//Se activa cuando el reloj suba de 0 a 1, o cuando el botón reset baje de 1 a 0
        
		//Cuando reset_n == 0, entra en un estado inicial seguro
		if (!reset_n) begin				  								
            cupos_libres  <= 3'd4;		  //Todos los cupos están disponibles
            abrir_barrera <= 1'b0;		  //La barrera se baja
            contador_cierre <= 28'd0;
            deb_entrada_cnt  <= 20'd0;
            entrada_estable  <= 1'b0;
            entrada_anterior <= 1'b0;
            total_ingresos   <= 7'd0;
            deb_salida_cnt   <= 20'd0;
            salida_estable   <= 1'b0;
            estado_barrera   <= ST_CERRADA;
            ingreso_contado  <= 1'b0;
            ciclo_entrada    <= 1'b0;
        end
		  
		//Funcionamiento normal (cuando reset_n no está presionado)
		else begin
            // Suma de puestos libres (0 a 4)
            cupos_libres <= {2'b00, espacios_libres[0]} +
                            {2'b00, espacios_libres[1]} +
                            {2'b00, espacios_libres[2]} +
                            {2'b00, espacios_libres[3]};

            // Antirrebote para la señal de entrada
            if (sensor_entrada != entrada_estable) begin
                if (deb_entrada_cnt >= TIEMPO_REBOTE - 1'b1) begin
                    entrada_estable <= sensor_entrada;
                    deb_entrada_cnt <= 20'd0;
                end 
                else begin
                    deb_entrada_cnt <= deb_entrada_cnt + 20'd1;
                end
            end 
            else begin
                deb_entrada_cnt <= 20'd0;
            end

            // Incrementa contador diario en cada ingreso válido (flanco de subida con cupos disponibles)
            // Antirrebote para la señal de salida
            if (sensor_salida != salida_estable) begin
                if (deb_salida_cnt >= TIEMPO_REBOTE - 1'b1) begin
                    salida_estable <= sensor_salida;
                    deb_salida_cnt <= 20'd0;
                end 
                else begin
                    deb_salida_cnt <= deb_salida_cnt + 20'd1;
                end
            end 
            else begin
                deb_salida_cnt <= 20'd0;
            end

            // Máquina de estados de la talanquera y conteo seguro con espacio entre sensores
            case (estado_barrera)
                ST_CERRADA: begin
                    abrir_barrera   <= 1'b0;
                    contador_cierre <= 28'd0;
                    ciclo_entrada   <= 1'b0;
                    ingreso_contado <= 1'b0;

                    if (entrada_estable && (cupos_libres > 3'd0)) begin
                        abrir_barrera  <= 1'b1;
                        ciclo_entrada  <= 1'b1;
                        estado_barrera <= ST_ENTRANDO;
                    end 
                    else if (salida_estable) begin
                        abrir_barrera  <= 1'b1;
                        ciclo_entrada  <= 1'b0;
                        estado_barrera <= ST_SALIENDO;
                    end
                end

                ST_ENTRANDO: begin
                    abrir_barrera <= 1'b1;

                    // Incrementa una sola vez cuando alcanza el sensor interior
                    if (salida_estable && !ingreso_contado) begin
                        ingreso_contado <= 1'b1;
                        if (total_ingresos < 7'd99) begin
                            total_ingresos <= total_ingresos + 7'd1;
                        end
                    end

                    // Pasa a espera de 3 s cuando el carro despeja ambos sensores
                    if (!entrada_estable && !salida_estable) begin
                        contador_cierre <= 28'd0;
                        estado_barrera  <= ST_ESPERA_3S;
                    end
                end

                ST_SALIENDO: begin
                    abrir_barrera <= 1'b1;

                    // En salida nunca incrementa total_ingresos
                    if (!entrada_estable && !salida_estable) begin
                        contador_cierre <= 28'd0;
                        estado_barrera  <= ST_ESPERA_3S;
                    end
                end

                ST_ESPERA_3S: begin
                    abrir_barrera <= 1'b1;

                    // Si venía entrando y cruza el sensor interior dentro de los 3 s, cuenta +1
                    if (ciclo_entrada && salida_estable && !ingreso_contado) begin
                        ingreso_contado <= 1'b1;
                        if (total_ingresos < 7'd99) begin
                            total_ingresos <= total_ingresos + 7'd1;
                        end
                    end

                    // Mantiene la barrera abierta mientras cualquiera de los sensores detecte paso
                    if (entrada_estable || salida_estable) begin
                        contador_cierre <= 28'd0;
                    end 
                    else if (contador_cierre >= TIEMPO_DE_CIERRE - 1'b1) begin
                        abrir_barrera   <= 1'b0;
                        contador_cierre <= 28'd0;
                        ciclo_entrada   <= 1'b0;
                        estado_barrera  <= ST_CERRADA;
                    end 
                    else begin
                        contador_cierre <= contador_cierre + 1'b1;
                    end
                end

                default: estado_barrera <= ST_CERRADA;
            endcase
        end
    end
endmodule
