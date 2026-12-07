module oled_ctrl #(
    parameter ESPERA_INICIAL = 5_000_000, //100ms
    parameter SH1106         = 1 //1 = SH1106, O = SSD1306
)(
    input wire clk,rst_n,

    output reg iniciar,
    output wire [7:0] dato,
    output wire       mas,

    input  wire       listo,
    input  wire       sig_byte,
    input  wire [3:0] ocupado,
    input  wire [2:0] libres,
    input  wire [2:0] en_via
);
    localparam T_CONFIG = 2'd0, T_CURSOR = 2'd1, T_DATOS = 2'd2, T_ENCENDER = 2'd3;
    reg [1:0] tipo;
    reg [2:0] pagina;
    reg [3:0]  f_ocupado;
    reg [2:0]  f_libres,f_en_via;
    reg [7:0] idx;

    reg [7:0] rom_fondo [0:1023];
    reg [7:0] rom_carros[0:107];
    reg [7:0] rom_dpeq  [0:24];
    reg [7:0] rom_dgr   [0:624];
    reg [7:0] rom_carril[0:27];

    initial begin
      $readmemh("src/rom/fondo.hex",rom_fondo);
      $readmemh("src/rom/carros.hex", rom_carros);
      $readmemh("src/rom/digitos_peq.hex", rom_dpeq);
      $readmemh("src/rom/digitos_gr.hex", rom_dgr);
      $readmemh("src/rom/carril.hex", rom_carril);
    end

    wire [6:0] col = idx - 7'd2;

    wire [7:0] b_fondo = rom_fondo[{pagina,col}];

    wire       en_dgr  = (pagina <= 3'd4) && (col >= 7'd5) && (col <7'd30);
    wire [9:0] dir_dgr = f_libres*10'd125 + pagina*10'd25 + (col - 7'd5);
    wire [7:0] b_dgr   = en_dgr ? rom_dgr[dir_dgr] : 8'h00;


    // ===== Ronda 2: capas repetidas =====
    reg [7:0] b_rep;
    reg [1:0] modelo;
    integer i;

    always @(*) begin
        b_rep  = 8'h00;
        modelo = 2'd0;
        for (i = 0; i < 4; i = i + 1) begin
            modelo = (i == 1) ? 2'd1 : (i == 2) ? 2'd2 : 2'd0;

            // carro del cupo i
            if (f_ocupado[i] && pagina >= 1 && pagina <= 3 &&
                col >= 44 + 22*i && col < 44 + 22*i + 12)
                b_rep = b_rep | rom_carros[modelo*36 + (pagina - 1)*12 + (col - (44 + 22*i))];

            // número del cupo i
            if (!f_ocupado[i] && pagina == 2 &&
                col >= 48 + 22*i && col < 48 + 22*i + 5)
                b_rep = b_rep | rom_dpeq[(i + 1)*5 + (col - (48 + 22*i))];

            // carrito de carril i
            if (i < f_en_via && (pagina == 5 || pagina == 6) &&
                col >= 44 + 16*i && col < 44 + 16*i + 14)
                b_rep = b_rep | rom_carril[(pagina - 5)*14 + (col - (44 + 16*i))];
        end
    end
      
    


  
    reg [7:0]  rom;
    always @(*) begin
        case (idx)
            5'd0:  rom = 8'h78;             // dirección 0x3C + escribir
            5'd1:  rom = 8'h00;             // control: vienen comandos
            5'd2:  rom = 8'hAE;             // apagar
            5'd3:  rom = 8'hD5;  
            5'd4:  rom = 8'h80;   // reloj
            5'd5:  rom = 8'hA8;  5'd6:  rom = 8'h3F;   // 64 filas
            5'd7:  rom = 8'hD3;  5'd8:  rom = 8'h00;   // sin desplazamiento
            5'd9:  rom = 8'h40;             // línea de inicio 0
            5'd10: rom = 8'hA1;             // voltear horizontal
            5'd11: rom = 8'hC8;             // voltear vertical
            5'd12: rom = 8'hDA;  5'd13: rom = 8'h12;   // cableado de filas
            5'd14: rom = 8'h81;  5'd15: rom = 8'hCF;   // contraste
            5'd16: rom = SH1106 ? 8'hAD : 8'h8D;       // voltaje interno (el que cambia)
            5'd17: rom = SH1106 ? 8'h8B : 8'h14;
            5'd18: rom = 8'hD9;  5'd19: rom = 8'h22;   // tiempos de carga
            5'd20: rom = 8'hDB;  5'd21: rom = 8'h40;   // voltaje de apagado
            5'd22: rom = 8'hA4;             // mostrar la memoria
            5'd23: rom = 8'hA6;             // normal, no invertido
                         
            default: rom = 8'h00;
        endcase  
    end

    reg[7:0] byte_tx;
    reg[7:0] largo; //numero de bytes de la transaccion actual

    always @(*) begin
        case (tipo)
        T_CONFIG    : begin
          byte_tx = rom;
          largo = 8'd24; // 78, 00 y 22 comandos
        end
        T_CURSOR: begin
          largo = 8'd5;  // 78, 00, pagina, col baja, col alta
          case (idx)
            8'd0: byte_tx = 8'h78;
            8'd1: byte_tx = 8'h00;
            8'd2: byte_tx = 8'hB0 + pagina;
            8'd3: byte_tx = SH1106 ? 8'h02 : 8'h00;
            8'd4: byte_tx = 8'h10; 
            default: byte_tx = 8'h00;
          endcase
        end
        T_DATOS: begin
          largo = 8'd130;
          if (idx == 8'd0) byte_tx = 8'h78;
          else if (idx == 8'd1) byte_tx = 8'h40;
          else             byte_tx = b_fondo | b_dgr | b_rep;
        end
        T_ENCENDER: begin
          largo = 8'd3;
          if(idx == 8'd0) byte_tx = 8'h78;
          else if (idx == 8'd1) byte_tx = 8'h00;
          else                  byte_tx = 8'hAF;

        end
             
    endcase
        
    end


    assign dato = byte_tx;
    assign mas  = (idx < largo);

    //FSM
    localparam ARRANQUE  = 2'd0, PEDIR = 2'd1, ENVIANDO = 2'd2, HECHO = 2'd3;
    reg [1:0]  estado;
    reg [22:0] cnt;
    reg        encendida;
    wire cambio = (ocupado != f_ocupado) || (libres != f_libres) || (en_via != f_en_via);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          estado <= ARRANQUE;
          cnt     <= 23'd0;
          idx     <= 8'd0;
          iniciar <= 1'b0;
          tipo    <= T_CONFIG;
          pagina  <= 3'd0;
          f_ocupado <= 4'd0;
          f_libres  <= 3'd0;
          f_en_via  <= 3'd0;
          encendida <= 1'b0;
        end else begin
          iniciar <= 1'b0;
          if (sig_byte) idx <= idx + 8'd1;

          case (estado)
           ARRANQUE : if (cnt == ESPERA_INICIAL -1) estado <= PEDIR;
                      else cnt <= cnt + 23'd1;
           PEDIR    : begin
                         idx <= 8'd0;
                         iniciar <= 1'b1;
                         estado  <= ENVIANDO;
                      end
           ENVIANDO: if (listo) begin
                        case (tipo)
                        T_CONFIG: begin
                          tipo <= T_CURSOR;
                          pagina <= 3'd0;
                          estado <= PEDIR;
                          f_ocupado <= ocupado;
                          f_libres <= libres;
                          f_en_via <= en_via;

                        end
                        T_CURSOR: begin
                          tipo  <= T_DATOS;
                          estado <= PEDIR;
                        end
                        T_DATOS: if(pagina == 3'd7) begin
                          if (encendida) estado <= HECHO;
                          else begin
                            tipo <= T_ENCENDER;
                            estado <= PEDIR;
                          end
                        end else begin
                           pagina <= pagina + 3'd1;
                           tipo   <= T_CURSOR;
                           estado <= PEDIR;
                        end
                        T_ENCENDER: begin
                          encendida <= 1'b1;
                          estado    <= HECHO;
                        end
                        endcase
           end
           HECHO:if (cambio) begin
             f_ocupado <= ocupado;
             f_libres  <= libres;
             f_en_via  <= en_via;
             tipo <= T_CURSOR;
             pagina <= 3'd0;
             estado <= PEDIR;
           end
            default: estado <= ARRANQUE;
          endcase

        end
    end
endmodule