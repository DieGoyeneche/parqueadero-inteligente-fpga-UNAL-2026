`timescale 1ns/1ps
// tb_i2c_escritura.v
// Prueba de ESCRITURA de varios bytes: el maestro le manda a la OLED (0x3C)
// el byte de control 0x00 y dos comandos: 0xAE (apagar) y 0xAF (encender).
// Archivos: tb_i2c_escritura.v, esclavo_i2c_modelo.v, i2c_master.v, tick_gen.v
module tb_i2c_escritura;
    reg  clk = 1'b0, rst_n = 1'b0, iniciar = 1'b0;
    wire [7:0] dato_leido;
    wire listo, sig_byte;
    wire sda, scl;

    pullup(sda);
    pullup(scl);

    // Lo que se va a mandar: direccion + 3 bytes de datos
    reg [7:0] bytes [0:3];
    initial begin
        bytes[0] = {7'h3C, 1'b0};   // 0x78: direccion de la OLED, escribir
        bytes[1] = 8'h00;           // byte de control: vienen comandos
        bytes[2] = 8'hAE;           // comando: pantalla apagada
        bytes[3] = 8'hAF;           // comando: pantalla encendida
    end

    // "Modulo de arriba" simulado: cada vez que el maestro pide (sig_byte),
    // avanza al siguiente byte. mas = 1 mientras quede alguno.
    integer k = 0;
    wire [7:0] dato = bytes[k];
    wire       mas  = (k <= 3);
    always @(posedge clk) if (sig_byte) k <= k + 1;

    i2c_master dut (
        .clk(clk), .rst_n(rst_n), .iniciar(iniciar), .mas(mas),
        .dato(dato), .dato_leido(dato_leido), .listo(listo), .sig_byte(sig_byte),
        .sda(sda), .scl(scl)
    );

    esclavo_i2c_modelo #(.DIR(7'h3C)) oled (.sda(sda), .scl(scl));

    always #10 clk = ~clk;

    reg sda_ant = 1'b1, scl_ant = 1'b1;
    integer avisos = 0;
    always @(posedge clk) begin
        if (sda !== sda_ant && scl !== scl_ant) begin
            $display("  AVISO t=%0.2f us: SDA y SCL cambiaron a la vez", $time/1000.0);
            avisos = avisos + 1;
        end
        sda_ant = sda; scl_ant = scl;
    end

    integer errores = 0, i;

    initial begin
        #100 rst_n = 1'b1;
        #1000;
        @(posedge clk) iniciar = 1'b1;
        @(posedge clk) iniciar = 1'b0;
        @(posedge listo);
        #20000;

        if (oled.n_recibidos !== 3) begin
            $display("ERROR  la OLED recibio %0d bytes (esperados 3)", oled.n_recibidos);
            errores = errores + 1;
        end
        for (i = 0; i < 3; i = i + 1)
            if (oled.recibido[i] !== bytes[i+1]) begin
                $display("ERROR  byte %0d: llego 0x%h, se esperaba 0x%h", i+1, oled.recibido[i], bytes[i+1]);
                errores = errores + 1;
            end else
                $display("OK     byte %0d recibido por la OLED: 0x%h", i+1, oled.recibido[i]);

        if (sda !== 1'b1 || scl !== 1'b1) begin
            $display("ERROR  el bus no quedo en reposo (SDA=%b SCL=%b)", sda, scl);
            errores = errores + 1;
        end else
            $display("OK     bus en reposo al final");

        if (errores == 0 && avisos == 0) $display("\n== TODAS LAS PRUEBAS PASARON ==");
        else $display("\n== %0d ERRORES, %0d AVISOS ==", errores, avisos);
        $finish;
    end

    initial begin #5_000_000; $display("ERROR  tiempo agotado: el maestro nunca termino"); $finish; end
endmodule
