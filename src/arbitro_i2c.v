module arbitro_i2c (
    input wire  clk,rst_n,

    input wire       lec_iniciar,
    input wire [7:0] lec_dato,
    input wire       lec_mas,
    output wire      lec_listo,
    output wire      lec_sig_byte,

    input wire       oled_iniciar,
    input wire [7:0] oled_dato,
    input wire       oled_mas,
    output wire      oled_listo,
    output wire      oled_sig_byte,

    output reg       m_iniciar,
    output wire [7:0] m_dato,
    output wire      m_mas,
    input wire       m_listo,
    input wire       m_sig_byte  

);

    localparam LIBRE = 2'd0, OCUP_LEC = 2'd1, OCUP_OLED = 2'd2;
    reg [1:0] estado;
    reg pend_lec, pend_oled;

    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
          estado <= LIBRE;
          pend_lec <= 1'b0;
          pend_oled <= 1'b0;
          m_iniciar <= 1'b0;
        end else begin
          m_iniciar <= 1'b0;
          if (lec_iniciar) pend_lec <= 1'b1;
          if (oled_iniciar) pend_oled <= 1'b1;

          case (estado)
            LIBRE: if (pend_lec) begin
              estado    <= OCUP_LEC;
              pend_lec  <= 1'b0;
              m_iniciar <= 1'b1;
            end else if (pend_oled) begin
              estado    <= OCUP_OLED;
              pend_oled <= 1'b0;
              m_iniciar  <= 1'b1;
            end
            OCUP_LEC:  if (m_listo) estado <= LIBRE;
            OCUP_OLED: if (m_listo) estado <= LIBRE;
            default: estado <= LIBRE;
          endcase
        end    
    end

    //multiplexor

    assign m_dato = ((estado) == OCUP_OLED) ? oled_dato : lec_dato;
    assign m_mas  = ( estado  == OCUP_OLED) ? oled_mas  : lec_mas ;

    assign lec_listo     = (estado == OCUP_LEC) ? m_listo  : 1'b0;
    assign oled_listo    = (estado == OCUP_OLED) ? m_listo : 1'b0;
    assign lec_sig_byte  = (estado == OCUP_LEC) ? m_sig_byte : 1'b0;
    assign oled_sig_byte = (estado == OCUP_OLED) ? m_sig_byte : 1'b0;


endmodule