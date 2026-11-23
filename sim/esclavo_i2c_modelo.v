`timescale 1ns/1ps
// esclavo_i2c_modelo.v
// Modelo de un esclavo I2C SOLO PARA SIMULACION (no se sintetiza).
// Escucha el bus como un chip real: detecta START y STOP, compara la direccion,
// contesta ACK, guarda los bytes que el maestro le escribe y, si le piden leer,
// manda DATO_LECTURA bit a bit (primero el MSB).
module esclavo_i2c_modelo #(
    parameter [6:0] DIR          = 7'h27,        // direccion del esclavo (7 bits)
    parameter [7:0] DATO_LECTURA = 8'b1101_0000  // byte que entrega cuando lo leen
)(
    inout wire sda,
    input wire scl
);
    // Drenaje abierto, igual que el maestro. El #300 imita el pequeno retardo
    // de un chip real: suelta o baja SDA 300 ns despues de que baja SCL.
    reg baja = 1'b0;
    assign #300 sda = baja ? 1'b0 : 1'bz;

    localparam REPOSO = 0, DIRECCION = 1, ACK_DIR = 2,
               ESCRIBEN = 3, ACK_DATO = 4, LEEN = 5, ACK_MAESTRO = 6;

    integer   st = REPOSO;
    integer   nbits = 0;
    reg [7:0] sh = 8'd0;
    reg       rw = 1'b0;
    integer   rbit = 7;
    reg       nack_maestro = 1'b0;

    // Para que el testbench revise lo que llego
    reg [7:0] recibido [0:15];
    integer   n_recibidos = 0;
    integer   n_starts = 0;

    // START: SDA baja con SCL en alto
    always @(negedge sda) if (scl === 1'b1) begin
        st = DIRECCION; nbits = 0; baja = 1'b0; n_starts = n_starts + 1;
    end

    // STOP: SDA sube con SCL en alto
    always @(posedge sda) if (scl === 1'b1) begin
        st = REPOSO; baja = 1'b0;
    end

    // Flanco de subida de SCL: momento de LEER el bus
    always @(posedge scl) begin
        case (st)
            DIRECCION, ESCRIBEN: begin sh = {sh[6:0], sda}; nbits = nbits + 1; end
            ACK_MAESTRO:         nack_maestro = sda;     // 1 = NACK
        endcase
    end

    // Flanco de bajada de SCL: momento de CAMBIAR lo que el esclavo pone en SDA
    always @(negedge scl) begin
        case (st)
            DIRECCION: if (nbits == 8) begin
                           if (sh[7:1] == DIR) begin rw = sh[0]; baja = 1'b1; st = ACK_DIR; end
                           else                begin baja = 1'b0; st = REPOSO; end   // no es para mi: NACK
                       end
            ACK_DIR:   begin
                           if (rw) begin st = LEEN; rbit = 7; baja = ~DATO_LECTURA[7]; end
                           else    begin st = ESCRIBEN; nbits = 0; baja = 1'b0; end
                       end
            ESCRIBEN:  if (nbits == 8) begin
                           if (n_recibidos < 16) recibido[n_recibidos] = sh;
                           n_recibidos = n_recibidos + 1;
                           baja = 1'b1; st = ACK_DATO;
                       end
            ACK_DATO:  begin baja = 1'b0; st = ESCRIBEN; nbits = 0; end
            LEEN:      if (rbit == 0) begin baja = 1'b0; st = ACK_MAESTRO; end
                       else begin rbit = rbit - 1; baja = ~DATO_LECTURA[rbit]; end
            ACK_MAESTRO: begin
                           if (nack_maestro) st = REPOSO;
                           else begin st = LEEN; rbit = 7; baja = ~DATO_LECTURA[7]; end
                       end
        endcase
    end
endmodule
