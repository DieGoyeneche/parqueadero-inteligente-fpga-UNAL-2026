`timescale 1ns/1ps
// tb_i2c_lectura.v
// Prueba de LECTURA: el maestro lee un byte del PCF8574 (0x27).
// Archivos: tb_i2c_lectura.v, esclavo_i2c_modelo.v, i2c_master.v, tick_gen.v
module tb_i2c_lectura;
    reg  clk = 1'b0, rst_n = 1'b0, iniciar = 1'b0;
    reg  [7:0] dato = 8'h00;
    wire [7:0] dato_leido;
    wire listo, sig_byte;
    wire sda, scl;

    // Las resistencias de pull-up del bus (en la placa las trae el modulo)
    pullup(sda);
    pullup(scl);

    i2c_master dut (
        .clk(clk), .rst_n(rst_n), .iniciar(iniciar), .mas(1'b0),
        .dato(dato), .dato_leido(dato_leido), .listo(listo), .sig_byte(sig_byte),
        .sda(sda), .scl(scl)
    );

    // PCF8574 simulado: los sensores dan 1101_xxxx (el de D5 detecta un carro)
    esclavo_i2c_modelo #(.DIR(7'h27), .DATO_LECTURA(8'b1101_0000)) pcf (.sda(sda), .scl(scl));

    always #10 clk = ~clk;          // 50 MHz

    // Vigilante: SDA y SCL nunca deben cambiar en el mismo instante
    reg sda_ant = 1'b1, scl_ant = 1'b1;
    integer avisos = 0;
    always @(posedge clk) begin
        if (sda !== sda_ant && scl !== scl_ant) begin
            $display("  AVISO t=%0.2f us: SDA y SCL cambiaron a la vez", $time/1000.0);
            avisos = avisos + 1;
        end
        sda_ant = sda; scl_ant = scl;
    end

    integer errores = 0;

    // Lanza una transaccion y espera el pulso "listo"
    task transaccion(input [7:0] byte_dir);
        begin
            dato = byte_dir;
            @(posedge clk) iniciar = 1'b1;
            @(posedge clk) iniciar = 1'b0;
            @(posedge listo);
            @(posedge clk);
        end
    endtask

    initial begin
        #100 rst_n = 1'b1;
        #1000;

        // Prueba 1: leer el PCF8574 -> direccion 0x27 con R/W = 1 = byte 0x4F
        transaccion({7'h27, 1'b1});
        if (dut.ack_ok !== 1'b1 || dato_leido !== 8'b1101_0000) begin
            $display("ERROR  prueba 1: ack_ok=%b dato_leido=%b (esperado 1 y 11010000)", dut.ack_ok, dato_leido);
            errores = errores + 1;
        end else
            $display("OK     prueba 1: lei el PCF8574 -> dato_leido=%b", dato_leido);

        // Prueba 2: direccion que no existe (0x50) -> nadie contesta, ack_ok = 0
        transaccion({7'h50, 1'b1});
        if (dut.ack_ok !== 1'b0) begin
            $display("ERROR  prueba 2: ack_ok=%b con una direccion que no existe", dut.ack_ok);
            errores = errores + 1;
        end else
            $display("OK     prueba 2: direccion 0x50 sin respuesta -> ack_ok=0");

        // Al final el bus debe quedar libre
        #20000;
        if (sda !== 1'b1 || scl !== 1'b1) begin
            $display("ERROR  el bus no quedo en reposo (SDA=%b SCL=%b)", sda, scl);
            errores = errores + 1;
        end else
            $display("OK     bus en reposo al final");

        if (errores == 0 && avisos == 0) $display("\n== TODAS LAS PRUEBAS PASARON ==");
        else $display("\n== %0d ERRORES, %0d AVISOS ==", errores, avisos);
        $finish;
    end

    // Por si algo se cuelga
    initial begin #5_000_000; $display("ERROR  tiempo agotado: el maestro nunca termino"); $finish; end
endmodule
