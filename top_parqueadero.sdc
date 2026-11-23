# Restricciones de tiempo del parqueadero
# Reloj de la placa: 50 MHz (periodo de 20 ns) en el pin clk
create_clock -name clk -period 20.000 [get_ports clk]

# Calcula automáticamente la incertidumbre del reloj
derive_clock_uncertainty

# Entradas y salidas lentas (switches, botón, LEDs, servo): no se analizan en tiempo
set_false_path -from [get_ports {rst_n switches_prueba[*]}]
set_false_path -to   [get_ports {leds_cupos_libres[*] pin_servo_pwm}]
