module top_parqueadero (
	input wire clk,
	input wire rst_n,
	output wire [2:0] led_espacios,
	output wire led_com_error,
	output wire servo_motor,
	inout wire sda,
	inout wire scl
);

wire [7:0] dato_leido;
wire ack_ok;

wire lec_iniciar;
wire [7:0] lec_dato;
wire lec_mas;
wire lec_listo;

wire oled_iniciar;
wire [7:0] oled_dato;
wire oled_mas;
wire oled_listo;
wire oled_sig_byte;

wire m_iniciar;
wire [7:0] m_dato;
wire m_mas;
wire m_listo;
wire m_sig_byte;

wire [3:0] sensores;
wire [1:0] sensores2 ;
wire hay_cupo;
wire abrir;

// los LED de la placa encienden con 0: se invierten aqui
wire [2:0] cupos_libres;
wire error_i2c;
assign led_espacios  = ~cupos_libres;
assign led_com_error = ~error_i2c;

wire entro, salio;
wire [2:0] adentro, libres, en_via;




assign hay_cupo = (adentro < 3'd4); 

servo_pwm u_servo(
	.clk	(clk),
	.reset_n (rst_n),
	.abrir_barrera(abrir),
	.pwm_out (servo_motor)
);

i2c_master u_i2c (
	.clk (clk),
	.rst_n (rst_n),
	.iniciar(m_iniciar),
	.mas (m_mas),
	.dato (m_dato),
	.dato_leido (dato_leido),
	.listo (m_listo),
	.sig_byte (m_sig_byte),
	.ack_ok (ack_ok),
	.sda (sda),
	.scl (scl)
);

lector_sensores u_lector_sensores (
	.clk (clk),
	.rst_n (rst_n),
	.iniciar(lec_iniciar),
	.dato (lec_dato),
	.mas (lec_mas),
	.listo(lec_listo),
	.dato_leido (dato_leido),
	.ack_ok (ack_ok),
	.sensores (sensores),
	.sensores2 (sensores2),
	.valido (),
	.error (error_i2c)
);

control_parqueadero u_control (
	.clk (clk),
	.reset_n (rst_n),
	.espacios_ocupados (sensores),
	.sensor_entrada (1'b0),
	.cupos_libres (cupos_libres),
	.abrir_barrera ()
);

barrera_fsm u_barrera (
	.clk (clk),
	.rst_n (rst_n),
	.hay_cupo (hay_cupo),
	.sens_a (sensores2[0]),
	.sens_b (sensores2[1]),
	.abrir (abrir),
	.entro (entro),
	.salio (salio)
);

arbitro_i2c u_arbitro(
	.clk (clk),
	.rst_n (rst_n),
	.lec_iniciar(lec_iniciar),
	.lec_dato (lec_dato),
	.lec_mas (lec_mas),
	.lec_listo (lec_listo),
	.lec_sig_byte(), //vacio porque nunca leemos mas de un byte

	.oled_iniciar(oled_iniciar),
	.oled_dato(oled_dato),
	.oled_mas(oled_mas),
	.oled_listo(oled_listo),
	.oled_sig_byte(oled_sig_byte),

	.m_iniciar(m_iniciar),
	.m_dato(m_dato),
	.m_mas(m_mas),
	.m_listo(m_listo),
	.m_sig_byte(m_sig_byte)
);

contador_carros u_contador (
	.clk (clk),
	.rst_n(rst_n),
	.entro(entro),
	.salio(salio),
	.ocupado(sensores),
	.adentro(adentro),
	.libres(libres),
	.en_via(en_via)
);

oled_ctrl u_oled(
	.clk(clk),
	.rst_n(rst_n),

	.iniciar(oled_iniciar),
	.dato(oled_dato),
	.mas(oled_mas),
	.listo(oled_listo),
	.sig_byte(oled_sig_byte),
	.ocupado (sensores),
	.libres (libres),
	.en_via (en_via)
);







endmodule