module top_parqueadero (
	input wire clk,
	input wire rst_n,
	output wire [2:0] led_espacios,
	output wire led_com_error,
	output wire servo_motor,
	inout wire sda,
	inout wire scl
);

wire iniciar;
wire [7:0] dato;
wire mas;
wire listo;
wire [7:0] dato_leido;
wire ack_ok;

wire [3:0] sensores;
wire [1:0] sensores2 ;
wire hay_cupo;
wire abrir;



assign hay_cupo = (led_espacios != 3'd0); 

servo_pwm u_servo(
	.clk	(clk),
	.reset_n (rst_n),
	.abrir_barrera(abrir),
	.pwm_out (servo_motor)
);

i2c_master u_i2c (
	.clk (clk),
	.rst_n (rst_n),
	.iniciar(iniciar),
	.mas (mas),
	.dato (dato),
	.dato_leido (dato_leido),
	.listo (listo),
	.sig_byte (),
	.ack_ok (ack_ok),
	.sda (sda),
	.scl (scl)
);

lector_sensores u_lector_sensores (
	.clk (clk),
	.rst_n (rst_n),
	.iniciar(iniciar),
	.dato (dato),
	.mas (mas),
	.listo(listo),
	.dato_leido (dato_leido),
	.ack_ok (ack_ok),
	.sensores (sensores),
	.sensores2 (sensores2),
	.valido (),
	.error (led_com_error)
);

control_parqueadero u_control (
	.clk (clk),
	.reset_n (rst_n),
	.espacios_ocupados (sensores),
	.sensor_entrada (1'b0),
	.cupos_libres (led_espacios),
	.abrir_barrera ()
);

barrera_fsm u_barrera (
	.clk (clk),
	.rst_n (rst_n),
	.hay_cupo (hay_cupo),
	.sens_a (sensores2[0]),
	.sens_b (sensores2[1]),
	.abrir (abrir)
);



endmodule