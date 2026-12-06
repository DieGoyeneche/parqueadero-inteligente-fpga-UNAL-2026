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

    localparam N = 25;
    reg [4:0]  idx;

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
            5'd24: rom = 8'hAF;             // ¡encender!
            default: rom = 8'h00;
        endcase  
    end

    assign dato = rom;
    assign mas  = (idx < N);

    //FSM
    localparam ARRANQUE  = 2'd0, PEDIR = 2'd1, ENVIANDO = 2'd2, HECHO = 2'd3;
    reg [1:0]  estado;
    reg [22:0] cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          estado <= ARRANQUE;
          cnt     <= 23'd0;
          idx     <= 5'd0;
          iniciar <= 1'b0;
        end else begin
          iniciar <= 1'b0;
          if (sig_byte) idx <= idx + 5'd1;

          case (estado)
           ARRANQUE : if (cnt == ESPERA_INICIAL -1) estado <= PEDIR;
                      else cnt <= cnt + 23'd1;
           PEDIR    : begin
                         idx <= 5'd0;
                         iniciar <= 1'b1;
                         estado  <= ENVIANDO;
                      end
           ENVIANDO: if (listo) estado <= HECHO;
           HECHO:;
            default: estado <= ARRANQUE;
          endcase

        end
    end
endmodule