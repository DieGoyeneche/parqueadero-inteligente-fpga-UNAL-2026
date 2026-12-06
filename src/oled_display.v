module oled_display (
    input  wire       clk,          // Reloj 50 MHz (PIN_23)
    input  wire       reset_n,      // Reset activo en bajo (PIN_88)
    input  wire [2:0] cupos_libres, // Cantidad de cupos libres: 0 a 4
    output reg        scl,          // Reloj I2C (PIN_42)
    inout  wire       sda           // Datos I2C bidireccional (PIN_43)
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

    // Filtro antirrebote de ~40 ms para interruptores / sensores
    reg [20:0] deb_cnt;
    reg [2:0]  cupos_sync;
    reg [2:0]  cupos_estables;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            deb_cnt        <= 21'd0;
            cupos_sync     <= 3'd0;
            cupos_estables <= 3'd0;
        end else begin
            cupos_sync <= cupos_libres;
            if (cupos_sync != cupos_estables) begin
                if (deb_cnt == 21'd2_000_000) begin
                    cupos_estables <= cupos_sync;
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

    // Mapa de bits de 8 columnas x 8 filas base para cada dígito (0 a 4)
    function [7:0] font_digit;
        input [2:0] num;
        input [2:0] col;
        begin
            case (num)
                3'd0: case (col)
                    3'd1, 3'd6: font_digit = 8'h7E;
                    3'd2, 3'd3, 3'd4, 3'd5: font_digit = 8'h42;
                    default: font_digit = 8'h00;
                endcase
                3'd1: case (col)
                    3'd2: font_digit = 8'h44;
                    3'd3: font_digit = 8'h42;
                    3'd4: font_digit = 8'h7E;
                    3'd5: font_digit = 8'h40;
                    default: font_digit = 8'h00;
                endcase
                3'd2: case (col)
                    3'd1: font_digit = 8'h62;
                    3'd2: font_digit = 8'h51;
                    3'd3, 3'd4, 3'd5: font_digit = 8'h49;
                    3'd6: font_digit = 8'h46;
                    default: font_digit = 8'h00;
                endcase
                3'd3: case (col)
                    3'd1: font_digit = 8'h22;
                    3'd2, 3'd3, 3'd4, 3'd5: font_digit = 8'h49;
                    3'd6: font_digit = 8'h36;
                    default: font_digit = 8'h00;
                endcase
                3'd4: case (col)
                    3'd1: font_digit = 8'h18;
                    3'd2: font_digit = 8'h14;
                    3'd3: font_digit = 8'h12;
                    3'd4: font_digit = 8'h7F;
                    3'd5: font_digit = 8'h10;
                    default: font_digit = 8'h00;
                endcase
                default: font_digit = 8'h7E;
            endcase
        end
    endfunction

    // Estira verticalmente 2 bits del carácter base a 8 píxeles
    function [7:0] stretch_page;
        input [7:0] raw_col;
        input [1:0] sub_page;
        reg [1:0] two_bits;
        begin
            case (sub_page)
                2'd0: two_bits = raw_col[1:0];
                2'd1: two_bits = raw_col[3:2];
                2'd2: two_bits = raw_col[5:4];
                2'd3: two_bits = raw_col[7:6];
                default: two_bits = 2'b00;
            endcase
            stretch_page = { {4{two_bits[1]}}, {4{two_bits[0]}} };
        end
    endfunction

    // Estados de la máquina maestra I2C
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
    reg [2:0]  cupos_latched;

    wire [6:0] rel_col   = col_idx - 7'd48;
    wire [2:0] rel_page  = page_idx - 3'd2;
    wire [7:0] glyph_col = font_digit(cupos_latched, rel_col[4:2]);

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            state         <= ST_BOOT_WAIT;
            boot_cnt      <= 17'd0;
            sub_step      <= 2'd0;
            bit_idx       <= 3'd7;
            scl           <= 1'b1;
            sda_out       <= 1'b1;
            mode          <= 2'd0;
            init_idx      <= 5'd0;
            page_idx      <= 3'd0;
            col_idx       <= 7'd0;
            cmd_seq       <= 3'd0;
            tx_byte       <= 8'h78;
            cupos_latched <= 3'd0;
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
                        // Inicialización: envía 1 comando por transacción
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
                                mode          <= 2'd1;
                                page_idx      <= 3'd0;
                                cupos_latched <= cupos_estables;
                            end else begin
                                init_idx <= init_idx + 5'd1;
                            end
                            state <= ST_STOP;
                        end
                    end else if (mode == 2'd1) begin
                        // Fija página y columna 0x02 EN UNA SOLA TRAMA (0x00, 0xB0+p, 0x02, 0x10)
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
                        // Envía los 128 bytes de píxeles de la página actual
                        if (cmd_seq == 3'd0) begin
                            tx_byte <= 8'h40;
                            cmd_seq <= 3'd1;
                            state   <= ST_SEND_BYTE;
                        end else begin
                            if ((page_idx >= 3'd2 && page_idx <= 3'd5) && (col_idx >= 7'd48 && col_idx < 7'd80))
                                tx_byte <= stretch_page(glyph_col, rel_page[1:0]);
                            else
                                tx_byte <= 8'h00;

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
                    if (cupos_estables != cupos_latched) begin
                        cupos_latched <= cupos_estables;
                        page_idx      <= 3'd0;
                        mode          <= 2'd1;
                        state         <= ST_IDLE;
                    end
                end

                default: state <= ST_IDLE;
            endcase
        end
    end

endmodule