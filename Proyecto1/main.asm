/*
* Proyecto1.asm
*
* Creado: 21/2/2026
* Autor : Heber Poz
* Descripcion: Reloj con Display 3642AS, Calendario y Alarma.
*/
/****************************************/
// Encabezado (Definición de Registros, Variables y Constantes)
.include "M328PDEF.inc"     // Include definitions specific to ATMega328P
/*  MAPA DE REGISTROS:    
   REGISTROS BAJOS 
	R6: Bandera para alarma(0=espera, 1=sonando, 2=apagado)
    R7: Bandera A0
	R8: Bandera A1
	R9: Bandera A2
	R10: Modo Actual (0=Hora, 1=Fecha, 2=Alarma)
	R11: Estado Config (0=Lectura, 1=Edit Izq, 2=Edit Der)
	R12: Alarma Minutos Unidades
	R13: Alarma Minutos Decenas
    R14: Alarma Horas Unidades
	R15: Alarma Horas Decenas

	REGISTROS ALTOS
	R16 : Uso general
	R17 : Ticks de 2.5ms 
	R18 : Ticks de 10ms 
	R19 : Segundos 0 a 59
	R20 : Minutos Unidades 0-9
    R21 : Minutos Decenas  0-5
    R22 : Horas Unidades   0-9
    R23 : Horas Decenas    0-2
	R24 : Para el MUX y display
	R25 : Turno del Multiplexor 0 al 3
    R26 : Días Unidades 0-9
    R27 : Días Decenas  0-3
    R28 : Mes Unidades  0-9
    R29 : Mes Decenas   0-1
	*/

.cseg
.org 0x0000
    RJMP SETUP

.org 0x0020
    RJMP ISR_TIMER0
 /****************************************/
// Configuración de la pila
LDI     R16, LOW(RAMEND)
OUT     SPL, R16
LDI     R16, HIGH(RAMEND)
OUT     SPH, R16
/**************/
// Configuracion MCU
SETUP:
    // OUTPUTS EN PORT B (PB0-PB3: Transistores, PB4: Buzzer D12, PB5: LED Alarma D13)
    LDI R16, 0x3F       
    OUT DDRB, R16  

    // OUTPUTS EN PORT D (Display Segmentos)
    LDI R16, 0xFF
    OUT DDRD, R16

    // CONFIGURACIÓN PORT C (Mitad Entradas, Mitad Salidas)
    // Salidas: PC3, PC4, PC5 
    // Entradas: PC0, PC1, PC2 
    LDI R16, 0x38       
    OUT DDRC, R16

    // Deshabilitar Resistencias Pull-Up internas para los botones
    LDI R16, 0x07       ; 0x07 
    OUT PORTC, R16

    // CONFIGURACIÓN DEL TIMER0 (Para 2.5ms exactos)
    LDI R16, 0x00
    OUT TCCR0A, R16         
    LDI R16, 0x04           ; Prescaler 256
    OUT TCCR0B, R16
    LDI R16, 100            ; Valor inicial para 2.5ms
    OUT TCNT0, R16

    LDI R16, (1<<TOIE0)     ; Interrupción por Overflow
    STS TIMSK0, R16

    // Limpieza de variables
    CLR R6
	CLR R7      
    CLR R8      
    CLR R9      
    CLR R10     
    CLR R11     
    CLR R17     
    CLR R18     
    CLR R19     
    CLR R20     
    CLR R21     
    CLR R22     
    CLR R23     
    CLR R25     ; Bandera MUX

    // Inicializar Fecha en 01/01
    LDI R26, 1   ; Dia Unidades
	LDI R27, 1   ; Dia Decenas 
    LDI R28, 3   ; Mes Unidades 
    LDI R29, 0   ; Mes Decenas

    // Inicializar Alarma en 00:00, 
    LDI R16, 1		; 00:0"0"
	MOV R12, R16
	LDI R16, 0		; 00:"0"0 
	MOV R13, R16
	LDI R16, 0		; 0"0":00
	MOV R14, R16
	LDI R16, 0		; "0"0:00 
	MOV R15, R16

    SEI         ; Habilitar Interrupciones
/****************************************/
// Loop Infinito: (Máquina de Estados de los Botones)
MAIN_LOOP:    
    ; LECTURA DE BOTON A0: FECHA
	SBIS PINC, 0
	RJMP PRESIONADO_A0
	CLR R7
	RJMP LECTURA_A1

PRESIONADO_A0: 
	MOV R16, R7
	CPI R16, 1
	BREQ LECTURA_A1
	LDI R16, 1
	MOV R7, R16
	RJMP CLICK_A0

	; LECTURA DE BOTON A1: HORA
LECTURA_A1:
	SBIS PINC, 1
	RJMP PRESIONADO_A1
	CLR R8
	RJMP LECTURA_A2

PRESIONADO_A1:
	MOV R16, R8
	CPI R16, 1
	BREQ LECTURA_A2
	LDI R16, 1
	MOV R8, R16
	RJMP CLICK_A1

	;LECTURA DE BOTÓN A2: ALARMA
LECTURA_A2:
	SBIS PINC, 2
	RJMP PRESIONADO_A2
	CLR R9
	RJMP ACTUALIZAR_LEDS

PRESIONADO_A2:
	MOV R16, R9
	CPI R16, 1
	BREQ LEEEDS
	LDI R16, 1
	MOV R9, R16
	RJMP CLICK_A2

LEEEDS:
	RJMP ACTUALIZAR_LEDS

	// CONFIGURACIONES DE LOS MODOS
	// ACCIONES A0
CLICK_A0:
	MOV R16, R6
	CPI R16, 1
	BREQ APAGAR_ALARMA 
	MOV R16, R10
	CPI R16, 1
	BREQ AVANZAR_CONFIG
	MOV R16, R11
	CPI R16, 0
	BRNE MATES_A0
	LDI R16, 1
	MOV R10, R16
	CLR R11
	RJMP ACTUALIZAR_LEDS

// ACCIONES A1
CLICK_A1:
	MOV R16, R6
	CPI R16, 1
	BREQ APAGAR_ALARMA 
	MOV R16, R10
	CPI R16, 0
	BREQ AVANZAR_CONFIG
	MOV R16, R11
	CPI R16, 0
	BRNE SALTO_A1
	CLR R10
	CLR R11
	RJMP ACTUALIZAR_LEDS

SALTO_A1:
	RJMP MATES_A1

// ACCIONES A2
CLICK_A2:
	MOV R16, R6
	CPI R16, 1
	BREQ APAGAR_ALARMA 
	MOV R16, R10
	CPI R16, 2
	BREQ AVANZAR_CONFIG
	MOV R16, R11
	CPI R16, 0
	BRNE SALTO_A2
	LDI R16, 2
	MOV R10, R16
	CLR R11
	RJMP ACTUALIZAR_LEDS

SALTO_A2:
	RJMP MATES_A2

//Para apagar la alarma
APAGAR_ALARMA:
	LDI R16, 2
	MOV R6, R16
	RJMP ACTUALIZAR_LEDS

// Aqui se cargan los registos a R11 que funciona como variable de configuracion
AVANZAR_CONFIG:
	INC R11
	MOV R16, R11
	CPI R16, 3
	BRNE SALTO_CONFIG
	CLR R11
	RJMP ACTUALIZAR_LEDS

SALTO_CONFIG:
	RJMP ACTUALIZAR_LEDS

// Matematicas para el boton A0
MATES_A0:
	MOV R16, R10
	CPI R16, 0
	BREQ A0_HORA
	CPI R16, 2
	BREQ SALTO_TO_A0
	RJMP ACTUALIZAR_LEDS

SALTO_TO_A0:
	RJMP A0_ALARMA
// SUMA DE HORA 
A0_HORA:
	MOV R16, R11
	CPI R16, 1
	BREQ SUMAR_HORAS
	CPI R16, 2
	BREQ SUMAR_MINUTOS
	RJMP ACTUALIZAR_LEDS

// SUMA DE HORA EN ALARMA
SUMAR_MINUTOS:
	INC R20
	CPI R20, 10
	BRNE FIN_A0
	CLR R20
	INC R21
	CPI R21, 6
	BRNE FIN_A0
	CLR R21
	RJMP ACTUALIZAR_LEDS

SUMAR_HORAS: 
	INC R22 
	CPI R23, 2
	BRNE HORA_AA0
	CPI R22, 4
	BRNE FIN_A0
	CLR R22
	CLR R23
	RJMP FIN_A0

HORA_AA0:
	CPI R22, 10
	BRNE FIN_A0
	CLR R22
	INC R23

// Suma de hora en alarma
A0_ALARMA:
	MOV R16, R11
	CPI R16, 1
	BREQ SUMAR_HORAS_ALARMA
	CPI R16, 2
	BREQ SUMAR_MINUTOS_ALARMA 
	RJMP ACTUALIZAR_LEDS

SUMAR_HORAS_ALARMA:
	INC R14                 
	MOV R16, R15
	CPI R16, 2
	BRNE HORA_AA0_AL
	MOV R16, R14
	CPI R16, 4
	BRNE FIN_A0
	CLR R14
	CLR R15
	RJMP FIN_A0

SUMAR_MINUTOS_ALARMA:
	INC R12
	MOV R16, R12
	CPI R16, 10
	BRNE FIN_A0
	CLR R12
	INC R13
	MOV R16, R13
	CPI R16, 6
	BRNE FIN_A0
	CLR R13
	RJMP FIN_A0

HORA_AA0_AL:
	MOV R16, R14
	CPI R16, 10
	BRNE FIN_A0
	CLR R14
	INC R15
	RJMP FIN_A0

FIN_A0:
	RJMP ACTUALIZAR_LEDS
	
// Matematicas del boton A1
MATES_A1:
	MOV R16, R10
	CPI R16, 1
	BREQ FECHA_A1
	CPI R16, 2
	BREQ ALARMA_A1
	RJMP ACTUALIZAR_LEDS

// SUMA DE FECHA
FECHA_A1:
	MOV R16, R11
	CPI R16, 1
	BREQ SUMAR_DIA
	CPI R16, 2
	BREQ SUMAR_MES
    RJMP ACTUALIZAR_LEDS

SUMAR_DIA:
	RCALL SUMAR_DIAS
	RJMP ACTUALIZAR_LEDS

SUMAR_MES:
	INC R28
	CPI R28, 10
	BRNE REVISAR_MES_12
	CLR R28
	INC R29

REVISAR_MES_12:
	CPI R29, 1
	BRNE FIN_A1
	CPI R28, 3
	BRNE FIN_A1
	CLR R29
	LDI R28, 1
	RJMP FIN_A1

// RESTA DE ALARMA
ALARMA_A1:
	MOV R16, R11
	CPI R16, 1
	BREQ REST_HALARMA
	CPI R16, 2
	BREQ RESTAR_MALARMA
	RJMP ACTUALIZAR_LEDS

REST_HALARMA:
	MOV R16, R14
	CPI R16, 0
	BREQ RESTAR_HDECIMALES_ALARMA
	DEC R16
	MOV R14, R16
	RJMP FIN_A1

RESTAR_HDECIMALES_ALARMA:
	MOV R16, R15
	CPI R16, 0
	BREQ HORA_ALARMA
	MOV R15, R16
	LDI R16, 9
	MOV R14, R16
	DEC R15
	RJMP FIN_A1

HORA_ALARMA:
	LDI R16, 2
	MOV R15, R16
	LDI R16, 3
	MOV R14, R16
	RJMP FIN_A1

RESTAR_MALARMA:	
	MOV R16, R12
	CPI R16, 0
	BREQ RESTAR_MDECIMALES_ALARMA
	DEC R16
	MOV R12, R16
	RJMP FIN_A1

RESTAR_MDECIMALES_ALARMA:
	LDI R16, 9
	MOV R12, R16
	MOV R16, R13
	CPI R16, 0
	BREQ MINUTOS_ALARMA
	DEC R16
	MOV R13, R16
	RJMP FIN_A1

MINUTOS_ALARMA:
	LDI R16, 5
	MOV R13, R16
	RJMP FIN_A1

FIN_A1:
	RJMP ACTUALIZAR_LEDS

//Matematicas para el boton A2
MATES_A2:
	MOV R16, R10
	CPI R16, 0
	BREQ A2_HORA
	CPI R16, 1
	BREQ A2_FECHA
    RJMP ACTUALIZAR_LEDS
//Resta de fecha: dias y meses
A2_FECHA:
	MOV R16, R11
	CPI R16, 1
	BREQ RESTAR_DIA
	CPI R16, 2
	BREQ RESTAR_MES
	RJMP ACTUALIZAR_LEDS

RESTAR_MES:
	CPI R29, 0
	BRNE RES_MES30
	CPI R28, 1
	BREQ MES_12

RES_MES30:
	CPI R28, 0
	BREQ MES_DECENA
	DEC R28
	RJMP FIN_A2

MES_DECENA:
	LDI R28, 9
	DEC R29
	RJMP FIN_A2

MES_12:
	LDI R29, 1
	LDI R28, 2
	RJMP FIN_A2

RESTAR_DIA:
	CPI R27, 0
	BRNE RES_DIA
	CPI R26, 1
	BREQ DIA_MAX

RES_DIA:
	CPI R26, 0
	BREQ RES_DIA_DECENA
	DEC R26
	RJMP FIN_A2

RES_DIA_DECENA:
	LDI R26, 9
	DEC R27
	RJMP FIN_A2

DIA_MAX:
	CPI R29, 1
	BREQ REVISAR_11MES
	CPI R28, 2
	BREQ D29
	CPI R28, 4
	BREQ D30

REVISAR_11MES:
	CPI R28, 1
	BREQ D30
	RJMP D31

D29:
	LDI R27, 2
	LDI R26, 9
	RJMP FIN_A2

D30:
	LDI R27, 3
	LDI R26, 0
	RJMP FIN_A2

D31:
	LDI R27, 3
	LDI R26, 1
	RJMP FIN_A2

//Resta de horas y minutos
A2_HORA:
	MOV R16, R11
	CPI R16, 1
	BREQ RESTAR_HORAS
	CPI R16, 2
	BREQ RESTAR_MINUTOS
	RJMP ACTUALIZAR_LEDS

RESTAR_MINUTOS:
	CPI R20, 0
	BREQ RESTAR_MDECIMALES
	DEC R20
	RJMP FIN_A2

RESTAR_MDECIMALES:
	LDI R20, 9
	CPI R21, 0
	BREQ MINUTOS
	DEC R21
	RJMP FIN_A2

MINUTOS:
	LDI R21, 5
	RJMP FIN_A2
	
RESTAR_HORAS:
	CPI R22, 0
	BREQ RESTAR_HDECIMALES
	DEC R22
	RJMP FIN_A2

RESTAR_HDECIMALES:
	CPI R23, 0
	BREQ HORA
	LDI R22, 9
	DEC R23
	RJMP FIN_A2

HORA:
	LDI R23, 2
	LDI R22, 3
	RJMP FIN_A2

FIN_A2:
	RJMP ACTUALIZAR_LEDS

ACTUALIZAR_LEDS:
	CBI PORTC, 3
	CBI PORTC, 4
	CBI PORTC, 5
	CBI PORTB, 5
	MOV R16, R10
	CPI R16, 0
	BREQ LED_HORA
	MOV R16, R10
	CPI R16, 1
	BREQ LED_FECHA
	SBI PORTB, 5
	RJMP LED_CONFIG

LED_HORA:
	SBI PORTC, 4
	RJMP LED_CONFIG

LED_FECHA:
	SBI PORTC, 3

LED_CONFIG:
	MOV R16, R11
	CPI R16,0
	BREQ FIN_LOOP
	SBI PORTC, 5

FIN_LOOP:
    RJMP MAIN_LOOP   

/****************************************/
// Interrupt routines
//CADA 2.5 ms
ISR_TIMER0:
    PUSH R16                
    PUSH R24                
    PUSH ZH
    PUSH ZL
    IN R16, SREG
    PUSH R16
    LDI R16, 100            ; Recargar Timer0
    OUT TCNT0, R16

    //SUMAS DE TIEMPO 
    INC R17                 ; Sumar 2.5ms
    CPI R17, 4              
    BRNE MUX_INICIO         
    CLR R17                 
    INC R18                 ; Sumar 10ms
    CPI R18, 100            ; 1 segundo VALOR ORIGINAL: 100
    BRNE MUX_INICIO
    CLR R18                 
    INC R19                 ; Paso un segundo
    CPI R19, 60             ; Compara un minuto, VALOR ORIGINAL: 60
    BRNE MUX_INICIO         
    CLR R19                 ; Reiniciar Segundos

    //LOGICA DE MINUTOS Y HORAS
    INC R20                 ; Minutos Unidades
    CPI R20, 10
    BRNE MUX_INICIO
    CLR R20
    INC R21                 ; Minutos Decenas
    CPI R21, 6              
    BRNE MUX_INICIO
    CLR R21                 
    INC R22                 ; Horas Unidades
    CPI R23, 2              ; Revisar si estamos en los veintialgo
    BRNE REVISAR_HORA_NORMAL
    CPI R22, 4              ; Si es 24:00
    BRNE REVISAR_HORA_NORMAL         
    CLR R22					;MEDIANOCHE: Resetear a 00:00
    CLR R23
    RCALL SUMAR_DIAS
    RJMP MUX_INICIO

REVISAR_HORA_NORMAL:
    CPI R22, 10             
    BRNE MUX_INICIO
    CLR R22
    INC R23                 ; Sumar Horas Decenas

    //MULTIPLEXACION 
MUX_INICIO:
	//Iniciamos con la comparacion para la alarma
	MOV R16, R6
	CPI R16, 1
	BREQ ALARMA_BUZZER
	CP R20, R12 
	BRNE RESET_ALARM
    CP R21, R13
	BRNE RESET_ALARM
    CP R22, R14
	BRNE RESET_ALARM
	CP R23, R15
	BRNE RESET_ALARM
	MOV R16, R6
	CPI R16, 2
	BREQ SHO_BUZZER
	LDI R16, 1
	MOV R6, R16
	
// TICKS PARA BUZZER
ALARMA_BUZZER:
	CPI R18, 50
	BRLO SHO_BUZZER
	SBI PINB, 4
	RJMP START_MUX

RESET_ALARM:
	CLR R6

SHO_BUZZER:
	CBI PORTB, 4

START_MUX:
    CBI PORTB, 0	; Apagar los 4 transistores
    CBI PORTB, 1
    CBI PORTB, 2
    CBI PORTB, 3
    CPI R25, 0
    BREQ TURNO_DIG4
    CPI R25, 1
    BREQ TURNO_DIG3
    CPI R25, 2
    BREQ TURNO_DIG2
    RJMP TURNO_DIG1         

TURNO_DIG4:
    MOV R16, R10            
    CPI R16, 0
    BREQ HORA_D4
    CPI R16, 1
    BREQ FECHA_D4
    MOV R24, R12            ; Alarma: Minutos Unidades
    RJMP IMPRIMIR_D4

HORA_D4:
    MOV R24, R20            ; Hora: Minutos Unidades
    RJMP IMPRIMIR_D4

FECHA_D4:
    MOV R24, R28            ; Fecha: Días Unidades

IMPRIMIR_D4:
    RCALL GET_7SEG
    OUT PORTD, R24
    SBI PORTB, 0            
    LDI R25, 1              
    RJMP FIN_ISR

TURNO_DIG3:
    MOV R16, R10            
    CPI R16, 0
    BREQ HORA_D3
    CPI R16, 1
    BREQ FECHA_D3
    MOV R24, R13            ; Alarma: Minutos Decenas
    RJMP IMPRIMIR_D3

HORA_D3:
    MOV R24, R21            ; Hora: Minutos Decenas
    RJMP IMPRIMIR_D3

FECHA_D3:
    MOV R24, R29            ; Fecha: Días Decenas

IMPRIMIR_D3:
    RCALL GET_7SEG
    OUT PORTD, R24
    SBI PORTB, 1            
    LDI R25, 2              
    RJMP FIN_ISR

TURNO_DIG2:
    MOV R16, R10           
    CPI R16, 0
    BREQ HORA_D2
    CPI R16, 1
    BREQ FECHA_D2
    MOV R24, R14            ; Alarma: Horas Unidades
    RJMP IMPRIMIR_D2

HORA_D2:
    MOV R24, R22            ; Hora: Horas Unidades
    RJMP IMPRIMIR_D2

FECHA_D2:
    MOV R24, R26            ; Fecha: Dias Unidades

IMPRIMIR_D2:
    RCALL GET_7SEG       
	MOV R16, R10
	CPI R16, 1
	BREQ PUNTO
	CPI R18, 50
	BRLO NO_PUNTO

PUNTO:
	ORI R24, 0x80
	    
NO_PUNTO:
    OUT PORTD, R24
    SBI PORTB, 2            
    LDI R25, 3              
    RJMP FIN_ISR

TURNO_DIG1:
    MOV R16, R10            
    CPI R16, 0
    BREQ HORA_D1
    CPI R16, 1
    BREQ FECHA_D1
    MOV R24, R15            ; Alarma: Horas Decenas
    RJMP IMPRIMIR_D1

HORA_D1:
    MOV R24, R23            ; Hora: Horas Decenas
    RJMP IMPRIMIR_D1

FECHA_D1:
    MOV R24, R27            ; Fecha: Meses Decenas

IMPRIMIR_D1:
    RCALL GET_7SEG
    OUT PORTD, R24
    SBI PORTB, 3            
    CLR R25                 
    RJMP FIN_ISR

FIN_ISR:
    POP R16                 
    OUT SREG, R16
    POP ZL
    POP ZH
    POP R24
    POP R16
    RETI

// SUBRUTINA DE SUMA DE DIAS PARA EL CALENDARIO
SUMAR_DIAS:
	INC R26	;1 dia
	CPI R26, 10
	BRNE LIMITES
	CLR R26
	INC R27

LIMITES:
	CPI R27, 3	;Llega a 32
	BRNE CHECK_31
	CPI R26, 2
	BREQ CAMBIO_MES

CHECK_31:
	CPI R27, 3	;Analizar si llego a 31 en caso de dias de 30
	BRNE CHECK_29
	CPI R26,1
	BRNE FIN_SUMAR_DIAS
	CPI R29, 0 ; es dia 31 en ABRIL 4, JUNIO 6, SEPTIEMBRE 9 
	BRNE MES_11

	CPI R28, 4
	BREQ CAMBIO_MES
	CPI R28, 6
	BREQ CAMBIO_MES
	CPI R28, 9
	BREQ CAMBIO_MES
	RJMP FIN_SUMAR_DIAS

MES_11:
	CPI R28, 1
	BREQ CAMBIO_MES
	RJMP FIN_SUMAR_DIAS

CHECK_29:
	;29 Dias para febrero
	CPI R27, 2
	BRNE FIN_SUMAR_DIAS
	CPI R26, 9
	BRNE FIN_SUMAR_DIAS
	CPI R29, 0
	BRNE FIN_SUMAR_DIAS
	CPI R28, 2
	BREQ CAMBIO_MES
	RJMP FIN_SUMAR_DIAS
	
CAMBIO_MES:
	;Regresar el dia a 1 y actualizar mes
	CLR R27
	LDI R26, 1
	INC R28			;Sumar uno al mes
	CPI R28, 10
	BRNE CHECK_ANO	;ANO porque no puedo poner la Ñ y no quiero hacerlo en ingles :b
	CLR R28
	INC R29

CHECK_ANO:
	CPI R29, 1		; Ver si va a iniciar el mes "13"
	BRNE FIN_SUMAR_DIAS
	CPI R28, 3
	BRNE FIN_SUMAR_DIAS	
	CLR R29			; AÑO NUEVO
	LDI R28, 1

FIN_SUMAR_DIAS:
	RET
/****************************************/
// NON-Interrupt subroutines
// Subrutina de display 7 Segmentos
GET_7SEG:
    PUSH ZH
    PUSH ZL
    PUSH R16
    
    LDI ZH, HIGH(Table7seg << 1)                                                                        
    LDI ZL, LOW(Table7seg << 1)     

    ADD ZL, R24             
    LDI R16, 0
    ADC ZH, R16             
    
    LPM R24, Z              
    
    POP R16
    POP ZL
    POP ZH
    RET

/****************************************/
Table7seg:
    .db 0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7D, 0x07, 0x7F, 0x6F