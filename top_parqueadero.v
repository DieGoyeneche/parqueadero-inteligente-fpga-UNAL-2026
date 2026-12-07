module top_parqueadero (
    input wire        clk,                  // Reloj 50 MHz (Pin físico de la FPGA)
    input wire        rst_n,                // Botón de Reset (Pin físico)
    input wire        sensor_externo,       // Sensor IR exterior del parqueadero
    input wire        sensor_interno,       // Sensor IR interior del parqueadero
    input wire  [3:0] sensores_espacios,    // Espacios disponibles por cada plaza de parqueo
    output wire [2:0] leds_cupos_libres,    // LEDs físicos para ver los cupos disponibles
    output wire       pin_servo_pwm,        // Pin físico hacia el servomotor
    output wire       scl,                  // Reloj I2C para la pantalla OLED
    inout wire        sda                   // Datos I2C bidireccional para la pantalla OLED
);

    // 1. Inversión dek lógica de los sensores IR
    wire       externo_detectado = ~sensor_externo;
    wire       interno_detectado = ~sensor_interno;
    wire [3:0] celdas_ocupadas = ~sensores_espacios;
    
    // 2. Cable interno que une los módulos
    wire       senal_abrir_barrera;
    wire [2:0] cable_cupos_libres;
    wire [6:0] cable_ingresos_dia;

    assign leds_cupos_libres = ~cable_cupos_libres; // Negado porque los LEDs de la placa A-C4E6E10 encienden con 0

    // 3. Instancia del módulo de control y conteo
	 // u_control es nombre de instancia. Etiquetas para identificar cada bloque en el diagrama esquemático de Quartus. 
	 // formato: .puerto_del_modulo (cable_del_top)
    control_parqueadero u_control (
        .clk               (clk),
        .reset_n           (rst_n),
        .espacios_ocupados (celdas_ocupadas),
        .sensor_entrada    (externo_detectado),
        .sensor_salida     (interno_detectado),
        .cupos_libres      (cable_cupos_libres),
        .abrir_barrera     (senal_abrir_barrera),
        .total_ingresos    (cable_ingresos_dia)
    );

    // 4. Instancia del módulo PWM del servomotor
	 // u_control es nombre de instancia. Etiquetas para identificar cada bloque en el diagrama esquemático de Quartus. 
    servo_pwm u_servo (
        .clk     		 (clk),
        .reset_n   		 (rst_n),
        .abrir_barrera   (senal_abrir_barrera),
        .pwm_out 		 (pin_servo_pwm)
    );

    // 5. Instancia de la pantalla OLED 
    oled_display u_oled (
        .clk               (clk),
        .reset_n           (rst_n),
        .cupos_libres      (cable_cupos_libres),
        .espacios_ocupados (celdas_ocupadas),
        .total_ingresos    (cable_ingresos_dia),
        .scl               (scl),
        .sda               (sda)
    );

endmodule
