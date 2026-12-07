module oled_ctrl #(
    parameter ESPERA_INICIAL = 5_000_000, //100ms
    parameter SH1106         = 1 //1 = SH1106, O = SSD1306
)(
    input wire clk,rst_n,

    output reg iniciar,
    output wire [7:0] dato,
    output wire       mas,

    input  wire       listo,
    input  wire       sig_byte
);
    localparam T_CONFIG = 2'd0, T_CURSOR = 2'd1, T_DATOS = 2'd2, T_ENCENDER = 2'd3;
    reg [1:0] tipo;
    reg [2:0] pagina;
    reg [7:0] idx;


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
          else             byte_tx = 8'h00;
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

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          estado <= ARRANQUE;
          cnt     <= 23'd0;
          idx     <= 8'd0;
          iniciar <= 1'b0;
          tipo    <= T_CONFIG;
          pagina  <= 3'd0;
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
                        end
                        T_CURSOR: begin
                          tipo  <= T_DATOS;
                          estado <= PEDIR;
                        end
                        T_DATOS: if(pagina == 3'd7) begin
                           tipo <= T_ENCENDER;
                           estado <= PEDIR;
                        end else begin
                           pagina <= pagina + 3'd1;
                           tipo   <= T_CURSOR;
                           estado <= PEDIR;
                        end
                        T_ENCENDER: estado <= HECHO;
                        endcase
           end
           HECHO:;
            default: estado <= ARRANQUE;
          endcase

        end
    end
endmodule