module oled_display (
    input  wire       clk,               // Reloj 50 MHz (PIN_23)
    input  wire       reset_n,           // Reset activo en bajo (PIN_88)
    input  wire [2:0] cupos_libres,      // Cantidad de cupos libres: 0 a 4
    input  wire [3:0] espacios_ocupados, // Estado de cada celda: 1 = Ocupado, 0 = Libre
    input  wire [6:0] total_ingresos,    // Carros ingresados en el día: 0 a 99
    output reg        scl,               // Reloj I2C (PIN_42)
    inout  wire       sda                // Datos I2C bidireccional (PIN_43)
);

    // Control tri-estado para SDA (open-drain I2C)
    reg sda_out;
    assign sda = sda_out ? 1'bz : 1'b0;

    // Divisor de reloj para I2C (~200 kHz -> tick cada 62 ciclos a 50 MHz)
    localparam DIV_I2C = 8'd62;
    reg [7:0] clk_cnt;
    reg       tick_i2c;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            clk_cnt  <= 8'd0;
            tick_i2c <= 1'b0;
        end else if (clk_cnt == DIV_I2C - 1) begin
            clk_cnt  <= 8'd0;
            tick_i2c <= 1'b1;
        end else begin
            clk_cnt  <= clk_cnt + 8'd1;
            tick_i2c <= 1'b0;
        end
    end

    // Filtro antirrebote de ~40 ms para todas las entradas de estado
    wire [13:0] estado_actual = {cupos_libres, espacios_ocupados, total_ingresos};
    reg  [20:0] deb_cnt;
    reg  [13:0] estado_sync;
    reg  [13:0] estado_estable;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            deb_cnt        <= 21'd0;
            estado_sync    <= 14'd0;
            estado_estable <= {3'd4, 4'b0000, 7'd0};
        end else begin
            estado_sync <= estado_actual;
            if (estado_sync != estado_estable) begin
                if (deb_cnt == 21'd2_000_000) begin
                    estado_estable <= estado_sync;
                    deb_cnt        <= 21'd0;
                end else begin
                    deb_cnt <= deb_cnt + 21'd1;
                end
            end else begin
                deb_cnt <= 21'd0;
            end
        end
    end

    // Comandos de inicialización puros para SH1106 1.3" (23 bytes)
    function [7:0] init_rom;
        input [4:0] idx;
        begin
            case (idx)
                5'd0:  init_rom = 8'hAE; // Display OFF
                5'd1:  init_rom = 8'hD5; // Set Display Clock Divide
                5'd2:  init_rom = 8'h80;
                5'd3:  init_rom = 8'hA8; // Set Multiplex Ratio
                5'd4:  init_rom = 8'h3F; // 64 MUX
                5'd5:  init_rom = 8'hD3; // Set Display Offset
                5'd6:  init_rom = 8'h00;
                5'd7:  init_rom = 8'h40; // Set Start Line 0
                5'd8:  init_rom = 8'hAD; // DC-DC Control Mode (SH1106)
                5'd9:  init_rom = 8'h8B; // DC-DC ON
                5'd10: init_rom = 8'hA1; // Segment Re-map
                5'd11: init_rom = 8'hC8; // COM Output Scan Direction
                5'd12: init_rom = 8'hDA; // Set COM Pins
                5'd13: init_rom = 8'h12;
                5'd14: init_rom = 8'h81; // Contrast Control
                5'd15: init_rom = 8'hCF;
                5'd16: init_rom = 8'hD9; // Pre-charge Period
                5'd17: init_rom = 8'hF1;
                5'd18: init_rom = 8'hDB; // VCOMH Deselect Level
                5'd19: init_rom = 8'h40;
                5'd20: init_rom = 8'hA4; // Entire Display ON (RAM)
                5'd21: init_rom = 8'hA6; // Normal Display
                5'd22: init_rom = 8'hAF; // Display ON
                default: init_rom = 8'hAF;
            endcase
        end
    endfunction

    // Fuente compacta 5x7 (cada columna devuelve 7 bits útiles en [6:0])
    // Códigos: 0..9 = dígitos, 10=A, 11=B, 12=C, 13=D, 14=E, 15=G, 16=I,
    //          17=L, 18=N, 19=O, 20=P, 21=Q, 22=R, 23=S, 24=U, 25=espacio
    function [6:0] glyph_5x7;
        input [4:0] ch;
        input [2:0] c;
        begin
            case (ch)
                5'd0: case(c) 0:glyph_5x7=7'h3E; 1:glyph_5x7=7'h51; 2:glyph_5x7=7'h49; 3:glyph_5x7=7'h45; 4:glyph_5x7=7'h3E; default:glyph_5x7=0; endcase
                5'd1: case(c) 0:glyph_5x7=7'h00; 1:glyph_5x7=7'h42; 2:glyph_5x7=7'h7F; 3:glyph_5x7=7'h40; 4:glyph_5x7=7'h00; default:glyph_5x7=0; endcase
                5'd2: case(c) 0:glyph_5x7=7'h42; 1:glyph_5x7=7'h61; 2:glyph_5x7=7'h51; 3:glyph_5x7=7'h49; 4:glyph_5x7=7'h46; default:glyph_5x7=0; endcase
                5'd3: case(c) 0:glyph_5x7=7'h21; 1:glyph_5x7=7'h41; 2:glyph_5x7=7'h45; 3:glyph_5x7=7'h4B; 4:glyph_5x7=7'h31; default:glyph_5x7=0; endcase
                5'd4: case(c) 0:glyph_5x7=7'h18; 1:glyph_5x7=7'h14; 2:glyph_5x7=7'h12; 3:glyph_5x7=7'h7F; 4:glyph_5x7=7'h10; default:glyph_5x7=0; endcase
                5'd5: case(c) 0:glyph_5x7=7'h27; 1:glyph_5x7=7'h45; 2:glyph_5x7=7'h45; 3:glyph_5x7=7'h45; 4:glyph_5x7=7'h39; default:glyph_5x7=0; endcase
                5'd6: case(c) 0:glyph_5x7=7'h3C; 1:glyph_5x7=7'h4A; 2:glyph_5x7=7'h49; 3:glyph_5x7=7'h49; 4:glyph_5x7=7'h30; default:glyph_5x7=0; endcase
                5'd7: case(c) 0:glyph_5x7=7'h01; 1:glyph_5x7=7'h71; 2:glyph_5x7=7'h09; 3:glyph_5x7=7'h05; 4:glyph_5x7=7'h03; default:glyph_5x7=0; endcase
                5'd8: case(c) 0:glyph_5x7=7'h36; 1:glyph_5x7=7'h49; 2:glyph_5x7=7'h49; 3:glyph_5x7=7'h49; 4:glyph_5x7=7'h36; default:glyph_5x7=0; endcase
                5'd9: case(c) 0:glyph_5x7=7'h06; 1:glyph_5x7=7'h49; 2:glyph_5x7=7'h49; 3:glyph_5x7=7'h29; 4:glyph_5x7=7'h1E; default:glyph_5x7=0; endcase
                5'd10: case(c) 0:glyph_5x7=7'h7E; 1:glyph_5x7=7'h11; 2:glyph_5x7=7'h11; 3:glyph_5x7=7'h11; 4:glyph_5x7=7'h7E; default:glyph_5x7=0; endcase // A
                5'd11: case(c) 0:glyph_5x7=7'h7F; 1:glyph_5x7=7'h49; 2:glyph_5x7=7'h49; 3:glyph_5x7=7'h49; 4:glyph_5x7=7'h36; default:glyph_5x7=0; endcase // B
                5'd12: case(c) 0:glyph_5x7=7'h3E; 1:glyph_5x7=7'h41; 2:glyph_5x7=7'h41; 3:glyph_5x7=7'h41; 4:glyph_5x7=7'h22; default:glyph_5x7=0; endcase // C
                5'd13: case(c) 0:glyph_5x7=7'h7F; 1:glyph_5x7=7'h41; 2:glyph_5x7=7'h41; 3:glyph_5x7=7'h22; 4:glyph_5x7=7'h1C; default:glyph_5x7=0; endcase // D
                5'd14: case(c) 0:glyph_5x7=7'h7F; 1:glyph_5x7=7'h49; 2:glyph_5x7=7'h49; 3:glyph_5x7=7'h49; 4:glyph_5x7=7'h41; default:glyph_5x7=0; endcase // E
                5'd15: case(c) 0:glyph_5x7=7'h3E; 1:glyph_5x7=7'h41; 2:glyph_5x7=7'h49; 3:glyph_5x7=7'h49; 4:glyph_5x7=7'h7A; default:glyph_5x7=0; endcase // G
                5'd16: case(c) 0:glyph_5x7=7'h00; 1:glyph_5x7=7'h41; 2:glyph_5x7=7'h7F; 3:glyph_5x7=7'h41; 4:glyph_5x7=7'h00; default:glyph_5x7=0; endcase // I
                5'd17: case(c) 0:glyph_5x7=7'h7F; 1:glyph_5x7=7'h40; 2:glyph_5x7=7'h40; 3:glyph_5x7=7'h40; 4:glyph_5x7=7'h40; default:glyph_5x7=0; endcase // L
                5'd18: case(c) 0:glyph_5x7=7'h7F; 1:glyph_5x7=7'h04; 2:glyph_5x7=7'h08; 3:glyph_5x7=7'h10; 4:glyph_5x7=7'h7F; default:glyph_5x7=0; endcase // N
                5'd19: case(c) 0:glyph_5x7=7'h3E; 1:glyph_5x7=7'h41; 2:glyph_5x7=7'h41; 3:glyph_5x7=7'h41; 4:glyph_5x7=7'h3E; default:glyph_5x7=0; endcase // O
                5'd20: case(c) 0:glyph_5x7=7'h7F; 1:glyph_5x7=7'h09; 2:glyph_5x7=7'h09; 3:glyph_5x7=7'h09; 4:glyph_5x7=7'h06; default:glyph_5x7=0; endcase // P
                5'd21: case(c) 0:glyph_5x7=7'h3E; 1:glyph_5x7=7'h41; 2:glyph_5x7=7'h51; 3:glyph_5x7=7'h21; 4:glyph_5x7=7'h5E; default:glyph_5x7=0; endcase // Q
                5'd22: case(c) 0:glyph_5x7=7'h7F; 1:glyph_5x7=7'h09; 2:glyph_5x7=7'h19; 3:glyph_5x7=7'h29; 4:glyph_5x7=7'h46; default:glyph_5x7=0; endcase // R
                5'd23: case(c) 0:glyph_5x7=7'h46; 1:glyph_5x7=7'h49; 2:glyph_5x7=7'h49; 3:glyph_5x7=7'h49; 4:glyph_5x7=7'h31; default:glyph_5x7=0; endcase // S
                5'd24: case(c) 0:glyph_5x7=7'h3F; 1:glyph_5x7=7'h40; 2:glyph_5x7=7'h40; 3:glyph_5x7=7'h40; 4:glyph_5x7=7'h3F; default:glyph_5x7=0; endcase // U
                default: glyph_5x7 = 7'h00; // Espacio
            endcase
        end
    endfunction

    // Dobla verticalmente 4 bits a 8 píxeles para texto grande (2 páginas de alto)
    function [7:0] stretch_2x;
        input [7:0] raw;
        input       bottom_half;
        reg   [3:0] half;
        begin
            half = bottom_half ? raw[7:4] : raw[3:0];
            stretch_2x = {{2{half[3]}}, {2{half[2]}}, {2{half[1]}}, {2{half[0]}}};
        end
    endfunction

    // Estados y registros de la máquina maestra I2C
    localparam ST_IDLE      = 4'd0;
    localparam ST_START     = 4'd1;
    localparam ST_SEND_BYTE = 4'd2;
    localparam ST_ACK       = 4'd3;
    localparam ST_STOP      = 4'd4;
    localparam ST_NEXT_STEP = 4'd5;
    localparam ST_WAIT      = 4'd6;
    localparam ST_BOOT_WAIT = 4'd7;

    reg [3:0]  state;
    reg [1:0]  sub_step;
    reg [2:0]  bit_idx;
    reg [7:0]  tx_byte;
    reg [16:0] boot_cnt;

    reg [1:0]  mode;
    reg [4:0]  init_idx;
    reg [2:0]  page_idx;
    reg [6:0]  col_idx;
    reg [2:0]  cmd_seq;
    reg [13:0] estado_latched;

    wire [2:0] lat_cupos    = estado_latched[13:11];
    wire [3:0] lat_ocupados = estado_latched[10:7];
    wire [6:0] lat_ingresos = estado_latched[6:0];

    // Conversión BCD para el contador diario de ingresos (00 a 99)
    wire [3:0] ing_dec = (lat_ingresos >= 7'd90) ? 4'd9 :
                         (lat_ingresos >= 7'd80) ? 4'd8 :
                         (lat_ingresos >= 7'd70) ? 4'd7 :
                         (lat_ingresos >= 7'd60) ? 4'd6 :
                         (lat_ingresos >= 7'd50) ? 4'd5 :
                         (lat_ingresos >= 7'd40) ? 4'd4 :
                         (lat_ingresos >= 7'd30) ? 4'd3 :
                         (lat_ingresos >= 7'd20) ? 4'd2 :
                         (lat_ingresos >= 7'd10) ? 4'd1 : 4'd0;
    wire [3:0] ing_uni = lat_ingresos - (ing_dec * 7'd10);

    // Generador gráfico del framebuffer (128x64)
    reg [7:0] pixel_byte;
    reg [4:0] ch_sel;
    reg [2:0] ch_col;
    reg [6:0] off;
    reg [1:0] card_id;
    reg [4:0] card_x;
    reg       card_occ;
    reg [7:0] raw_g;

    always @(*) begin
        pixel_byte = 8'h00;
        ch_sel     = 5'd25;
        ch_col     = 3'd0;
        off        = 7'd0;
        card_id    = 2'd0;
        card_x     = 5'd0;
        card_occ   = 1'b0;
        raw_g      = 8'h00;

        case (page_idx)
            // PÁGINA 0: Barra superior invertida "PARQUEADERO" con margen superior e inferior simétrico
            3'd0: begin
                if (col_idx >= 7'd31 && col_idx < 7'd97) begin
                    off    = col_idx - 7'd31;
                    ch_col = off % 7'd6;
                    case (off / 7'd6)
                        7'd0:  ch_sel = 5'd20; // P
                        7'd1:  ch_sel = 5'd10; // A
                        7'd2:  ch_sel = 5'd22; // R
                        7'd3:  ch_sel = 5'd21; // Q
                        7'd4:  ch_sel = 5'd24; // U
                        7'd5:  ch_sel = 5'd14; // E
                        7'd6:  ch_sel = 5'd10; // A
                        7'd7:  ch_sel = 5'd13; // D
                        7'd8:  ch_sel = 5'd14; // E
                        7'd9:  ch_sel = 5'd22; // R
                        7'd10: ch_sel = 5'd19; // O
                        default: ch_sel = 5'd25;
                    endcase
                    // Desplaza 1 píxel hacia abajo ({glyph, 1'b0}) para dejar 1 px blanco arriba (bit 0)
                    raw_g = (ch_col < 3'd5) ? {glyph_5x7(ch_sel, ch_col), 1'b0} : 8'h00;
                end
                pixel_byte = ~raw_g; // Franja blanca con 1 px arriba y 1 px abajo en Página 0
            end

            // PÁGINAS 1, 2, 3, 4:
            // - Bit 0 de Página 1 añade 1 px blanco extra a la barra PARQUEADERO (total 2 px arriba y 2 px abajo)
            // - Las 4 tarjetas [1..4] suben 4 píxeles (ocupan filas 12..35) quedando centradas entre título y CUPOS LIBRES
            3'd1, 3'd2, 3'd3, 3'd4: begin
                // Borde inferior extra de 1 píxel para la barra superior PARQUEADERO en toda la fila 8 (bit 0 de pág 1)
                if (page_idx == 3'd1) begin
                    pixel_byte[0] = 1'b1;
                end

                if (col_idx >= 7'd1 && col_idx < 7'd126 && (col_idx - 7'd1) % 7'd32 < 7'd29) begin
                    card_id  = (col_idx - 7'd1) / 7'd32;
                    card_x   = (col_idx - 7'd1) % 7'd32;
                    card_occ = lat_ocupados[card_id];

                    if (page_idx == 3'd1) begin
                        // Filas 12..15 (bits [7:4]): borde superior de tarjeta + mitad superior de números 1..4
                        if (card_x >= 5'd9 && card_x < 5'd19) begin
                            raw_g = stretch_2x({1'b0, glyph_5x7({3'd0, card_id} + 5'd1, (card_x - 5'd9) >> 1)}, 1'b0);
                        end
                        if (card_x == 5'd0 || card_x == 5'd28) raw_g = 8'hFF;
                        else raw_g[0] = 1'b1;

                        // Desplaza los 8 píxeles superiores de la tarjeta 4 filas hacia abajo (bits [7:4] de Página 1)
                        pixel_byte[7:4] = card_occ ? ~raw_g[3:0] : raw_g[3:0];
                    end else if (page_idx == 3'd2) begin
                        // Bits [3:0]: parte baja de la mitad superior del número
                        // Bits [7:4]: parte alta de la mitad inferior del número
                        reg [7:0] top_half, bot_half;
                        top_half = 8'h00;
                        bot_half = 8'h00;
                        if (card_x >= 5'd9 && card_x < 5'd19) begin
                            top_half = stretch_2x({1'b0, glyph_5x7({3'd0, card_id} + 5'd1, (card_x - 5'd9) >> 1)}, 1'b0);
                            bot_half = stretch_2x({1'b0, glyph_5x7({3'd0, card_id} + 5'd1, (card_x - 5'd9) >> 1)}, 1'b1);
                        end
                        if (card_x == 5'd0 || card_x == 5'd28) begin
                            top_half = 8'hFF;
                            bot_half = 8'hFF;
                        end
                        raw_g = {bot_half[3:0], top_half[7:4]};
                        pixel_byte = card_occ ? ~raw_g : raw_g;
                    end else if (page_idx == 3'd3) begin
                        // Bits [3:0]: parte baja de la mitad inferior del número
                        // Bits [7:4]: mitad superior de la palabra "LIBRE" / "OCUP"
                        reg [7:0] bot_half, lbl_byte;
                        bot_half = 8'h00;
                        lbl_byte = 8'h00;
                        if (card_x >= 5'd9 && card_x < 5'd19) begin
                            bot_half = stretch_2x({1'b0, glyph_5x7({3'd0, card_id} + 5'd1, (card_x - 5'd9) >> 1)}, 1'b1);
                        end
                        if (card_occ) begin
                            if (card_x >= 5'd3 && card_x < 5'd26) begin
                                off    = card_x - 5'd3;
                                ch_col = off % 7'd6;
                                case (off / 7'd6)
                                    7'd0: ch_sel = 5'd19; // O
                                    7'd1: ch_sel = 5'd12; // C
                                    7'd2: ch_sel = 5'd24; // U
                                    7'd3: ch_sel = 5'd20; // P
                                    default: ch_sel = 5'd25;
                                endcase
                                if (ch_col < 3'd5) lbl_byte = {1'b0, glyph_5x7(ch_sel, ch_col)};
                            end
                        end else begin
                            if (card_x >= 5'd2 && card_x < 5'd27) begin
                                off    = card_x - 5'd2;
                                ch_col = off % 7'd5;
                                case (off / 7'd5)
                                    7'd0: ch_sel = 5'd17; // L
                                    7'd1: ch_sel = 5'd16; // I
                                    7'd2: ch_sel = 5'd11; // B
                                    7'd3: ch_sel = 5'd22; // R
                                    7'd4: ch_sel = 5'd14; // E
                                    default: ch_sel = 5'd25;
                                endcase
                                lbl_byte = {1'b0, glyph_5x7(ch_sel, ch_col)};
                            end
                        end
                        if (card_x == 5'd0 || card_x == 5'd28) begin
                            bot_half = 8'hFF;
                            lbl_byte = 8'hFF;
                        end
                        raw_g = {lbl_byte[3:0], bot_half[7:4]};
                        pixel_byte = card_occ ? ~raw_g : raw_g;
                    end else begin
                        // Página 4, Bits [3:0]: mitad inferior de "LIBRE" / "OCUP" + borde inferior de tarjeta (filas 32..35)
                        // Bits [7:4] quedan en 0 dejando 4 píxeles limpios antes de "CUPOS LIBRES" (fila 40)
                        if (card_occ) begin
                            if (card_x >= 5'd3 && card_x < 5'd26) begin
                                off    = card_x - 5'd3;
                                ch_col = off % 7'd6;
                                case (off / 7'd6)
                                    7'd0: ch_sel = 5'd19; // O
                                    7'd1: ch_sel = 5'd12; // C
                                    7'd2: ch_sel = 5'd24; // U
                                    7'd3: ch_sel = 5'd20; // P
                                    default: ch_sel = 5'd25;
                                endcase
                                if (ch_col < 3'd5) raw_g = {1'b0, glyph_5x7(ch_sel, ch_col)};
                            end
                        end else begin
                            if (card_x >= 5'd2 && card_x < 5'd27) begin
                                off    = card_x - 5'd2;
                                ch_col = off % 7'd5;
                                case (off / 7'd5)
                                    7'd0: ch_sel = 5'd17; // L
                                    7'd1: ch_sel = 5'd16; // I
                                    7'd2: ch_sel = 5'd11; // B
                                    7'd3: ch_sel = 5'd22; // R
                                    7'd4: ch_sel = 5'd14; // E
                                    default: ch_sel = 5'd25;
                                endcase
                                raw_g = {1'b0, glyph_5x7(ch_sel, ch_col)};
                            end
                        end
                        if (card_x == 5'd0 || card_x == 5'd28) raw_g = 8'hFF;
                        else raw_g[7] = 1'b1;

                        pixel_byte[3:0] = card_occ ? ~raw_g[7:4] : raw_g[7:4];
                    end
                end
            end

            // PÁGINA 5: Izquierda "CUPOS LIBRES" (col 6..77) | Derecha caja contador diario "ING" (col 92..125)
            3'd5: begin
                if (col_idx >= 7'd6 && col_idx < 7'd78) begin
                    off    = col_idx - 7'd6;
                    ch_col = off % 7'd6;
                    case (off / 7'd6)
                        7'd0:  ch_sel = 5'd12; // C
                        7'd1:  ch_sel = 5'd24; // U
                        7'd2:  ch_sel = 5'd20; // P
                        7'd3:  ch_sel = 5'd19; // O
                        7'd4:  ch_sel = 5'd23; // S
                        7'd5:  ch_sel = 5'd25; // espacio
                        7'd6:  ch_sel = 5'd17; // L
                        7'd7:  ch_sel = 5'd16; // I
                        7'd8:  ch_sel = 5'd11; // B
                        7'd9:  ch_sel = 5'd22; // R
                        7'd10: ch_sel = 5'd14; // E
                        7'd11: ch_sel = 5'd23; // S
                        default: ch_sel = 5'd25;
                    endcase
                    if (ch_col < 3'd5) pixel_byte = {glyph_5x7(ch_sel, ch_col), 1'b0};
                end else if (col_idx >= 7'd92 && col_idx < 7'd126) begin
                    // Encabezado invertido "ING" del contador diario
                    off = col_idx - 7'd92;
                    if (off >= 7'd8 && off < 7'd26) begin
                        ch_col = (off - 7'd8) % 7'd6;
                        case ((off - 7'd8) / 7'd6)
                            7'd0: ch_sel = 5'd16; // I
                            7'd1: ch_sel = 5'd18; // N
                            7'd2: ch_sel = 5'd15; // G
                            default: ch_sel = 5'd25;
                        endcase
                        if (ch_col < 3'd5) raw_g = {1'b0, glyph_5x7(ch_sel, ch_col)};
                    end
                    pixel_byte = ~raw_g;
                end
            end

            // PÁGINAS 6 y 7: Izquierda número grande (4..1) o "LLENO" | Derecha número grande ingresos hoy (00..99)
            3'd6, 3'd7: begin
                // Zona izquierda (col 12..71): "LLENO" si lat_cupos == 0, o número grande centrado si > 0
                if (col_idx >= 7'd36 && col_idx < 7'd46) begin
                    off = col_idx - 7'd36;
                    pixel_byte = stretch_2x({1'b0, glyph_5x7({2'd0, lat_cupos}, off[3:1])}, page_idx[0]);
                end

                // Barra de estado inferior izquierda (como en las imágenes de referencia)
                if (page_idx == 3'd7 && col_idx >= 7'd2 && col_idx < 7'd84) begin
                    pixel_byte[7] = 1'b1;
                end

                // Zona derecha (col 92..125): Recuadro con los 2 dígitos de ingresos del día (00..99)
                if (col_idx >= 7'd92 && col_idx < 7'd126) begin
                    off = col_idx - 7'd92;
                    if (off >= 7'd5 && off < 7'd15) begin
                        raw_g = stretch_2x({1'b0, glyph_5x7({1'b0, ing_dec}, (off - 7'd5) >> 1)}, page_idx[0]);
                    end else if (off >= 7'd19 && off < 7'd29) begin
                        raw_g = stretch_2x({1'b0, glyph_5x7({1'b0, ing_uni}, (off - 7'd19) >> 1)}, page_idx[0]);
                    end
                    if (off == 7'd0 || off == 7'd33) raw_g = 8'hFF;
                    if (page_idx == 3'd7) raw_g[7] = 1'b1;
                    pixel_byte = raw_g;
                end
            end

            default: pixel_byte = 8'h00;
        endcase
    end

    // Máquina de estados maestra I2C (sin cambios respecto a tu driver probado)
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state          <= ST_BOOT_WAIT;
            boot_cnt       <= 17'd0;
            sub_step       <= 2'd0;
            bit_idx        <= 3'd7;
            scl            <= 1'b1;
            sda_out        <= 1'b1;
            mode           <= 2'd0;
            init_idx       <= 5'd0;
            page_idx       <= 3'd0;
            col_idx        <= 7'd0;
            cmd_seq        <= 3'd0;
            tx_byte        <= 8'h78;
            estado_latched <= {3'd4, 4'b0000, 7'd0};
        end else if (tick_i2c) begin
            case (state)
                ST_BOOT_WAIT: begin
                    scl     <= 1'b1;
                    sda_out <= 1'b1;
                    if (boot_cnt == 17'd80_645) begin
                        boot_cnt <= 17'd0;
                        state    <= ST_IDLE;
                    end else begin
                        boot_cnt <= boot_cnt + 17'd1;
                    end
                end

                ST_IDLE: begin
                    scl      <= 1'b1;
                    sda_out  <= 1'b1;
                    sub_step <= 2'd0;
                    tx_byte  <= 8'h78;
                    bit_idx  <= 3'd7;
                    state    <= ST_START;
                end

                ST_START: begin
                    case (sub_step)
                        2'd0: begin sda_out <= 1'b0; scl <= 1'b1; sub_step <= 2'd1; end
                        2'd1: begin scl <= 1'b0; sub_step <= 2'd0; state <= ST_SEND_BYTE; end
                        default: sub_step <= 2'd0;
                    endcase
                end

                ST_SEND_BYTE: begin
                    case (sub_step)
                        2'd0: begin sda_out <= tx_byte[bit_idx]; sub_step <= 2'd1; end
                        2'd1: begin scl <= 1'b1; sub_step <= 2'd2; end
                        2'd2: begin
                            scl      <= 1'b0;
                            sub_step <= 2'd0;
                            if (bit_idx == 3'd0) state <= ST_ACK;
                            else bit_idx <= bit_idx - 3'd1;
                        end
                        default: sub_step <= 2'd0;
                    endcase
                end

                ST_ACK: begin
                    case (sub_step)
                        2'd0: begin sda_out <= 1'b1; sub_step <= 2'd1; end
                        2'd1: begin scl <= 1'b1; sub_step <= 2'd2; end
                        2'd2: begin scl <= 1'b0; sub_step <= 2'd0; state <= ST_NEXT_STEP; end
                        default: sub_step <= 2'd0;
                    endcase
                end

                ST_NEXT_STEP: begin
                    bit_idx <= 3'd7;
                    if (mode == 2'd0) begin
                        if (cmd_seq == 3'd0) begin
                            tx_byte <= 8'h00;
                            cmd_seq <= 3'd1;
                            state   <= ST_SEND_BYTE;
                        end else if (cmd_seq == 3'd1) begin
                            tx_byte <= init_rom(init_idx);
                            cmd_seq <= 3'd2;
                            state   <= ST_SEND_BYTE;
                        end else begin
                            cmd_seq <= 3'd0;
                            if (init_idx == 5'd22) begin
                                mode           <= 2'd1;
                                page_idx       <= 3'd0;
                                estado_latched <= estado_estable;
                            end else begin
                                init_idx <= init_idx + 5'd1;
                            end
                            state <= ST_STOP;
                        end
                    end else if (mode == 2'd1) begin
                        case (cmd_seq)
                            3'd0: begin tx_byte <= 8'h00; cmd_seq <= 3'd1; state <= ST_SEND_BYTE; end
                            3'd1: begin tx_byte <= {5'b10110, page_idx}; cmd_seq <= 3'd2; state <= ST_SEND_BYTE; end
                            3'd2: begin tx_byte <= 8'h02; cmd_seq <= 3'd3; state <= ST_SEND_BYTE; end
                            3'd3: begin tx_byte <= 8'h10; cmd_seq <= 3'd4; state <= ST_SEND_BYTE; end
                            3'd4: begin
                                cmd_seq <= 3'd0;
                                mode    <= 2'd2;
                                col_idx <= 7'd0;
                                state   <= ST_STOP;
                            end
                            default: cmd_seq <= 3'd0;
                        endcase
                    end else begin
                        if (cmd_seq == 3'd0) begin
                            tx_byte <= 8'h40;
                            cmd_seq <= 3'd1;
                            state   <= ST_SEND_BYTE;
                        end else begin
                            tx_byte <= pixel_byte;

                            if (col_idx == 7'd127) begin
                                cmd_seq <= 3'd0;
                                state   <= ST_STOP;
                            end else begin
                                col_idx <= col_idx + 7'd1;
                                state   <= ST_SEND_BYTE;
                            end
                        end
                    end
                end

                ST_STOP: begin
                    case (sub_step)
                        2'd0: begin sda_out <= 1'b0; scl <= 1'b0; sub_step <= 2'd1; end
                        2'd1: begin scl <= 1'b1; sub_step <= 2'd2; end
                        2'd2: begin
                            sda_out  <= 1'b1;
                            sub_step <= 2'd0;
                            if (mode == 2'd2 && col_idx == 7'd127) begin
                                if (page_idx == 3'd7) begin
                                    page_idx <= 3'd0;
                                    mode     <= 2'd1;
                                    state    <= ST_WAIT;
                                end else begin
                                    page_idx <= page_idx + 3'd1;
                                    mode     <= 2'd1;
                                    state    <= ST_IDLE;
                                end
                            end else begin
                                state <= ST_IDLE;
                            end
                        end
                        default: sub_step <= 2'd0;
                    endcase
                end

                ST_WAIT: begin
                    scl     <= 1'b1;
                    sda_out <= 1'b1;
                    if (estado_estable != estado_latched) begin
                        estado_latched <= estado_estable;
                        page_idx       <= 3'd0;
                        mode           <= 2'd1;
                        state          <= ST_IDLE;
                    end
                end

                default: state <= ST_IDLE;
            endcase
        end
    end

endmodule