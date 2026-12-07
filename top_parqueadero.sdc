# Restricciones de tiempo del parqueadero
# Reloj de la placa: 50 MHz (periodo de 20 ns) en el pin clk
create_clock -name clk -period 20.000 [get_ports clk]

# Calcula automáticamente la incertidumbre del reloj
derive_clock_uncertainty

# Señales lentas: no se analizan en tiempo
#   rst_n: botón;  sda/scl: I2C a 100 kHz;  LEDs y servo: cambian despacio
set_false_path -from [get_ports {rst_n sda scl}]
set_false_path -to   [get_ports {led_espacios[*] led_com_error servo_motor sda scl}]