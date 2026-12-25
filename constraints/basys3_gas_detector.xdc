## =============================================================================
## EE2003 Group S2.G12 - Gas Leak Detector - Basys3 (xc7a35tcpg236-1)
## Pin map from Project Proposal Section 9.
## =============================================================================

## ---- 100 MHz system clock ---------------------------------------------------
set_property -dict { PACKAGE_PIN W5  IOSTANDARD LVCMOS33 } [get_ports clk]
create_clock -add -name sys_clk_pin -period 10.00 -waveform {0 5} [get_ports clk]

## ---- Buttons / switch (Basys3 on-board) ------------------------------------
set_property -dict { PACKAGE_PIN T18 IOSTANDARD LVCMOS33 } [get_ports btnu]   ;# Reset -> WARM-UP
set_property -dict { PACKAGE_PIN U18 IOSTANDARD LVCMOS33 } [get_ports btnc]   ;# Mute (Ext. 2)
set_property -dict { PACKAGE_PIN V17 IOSTANDARD LVCMOS33 } [get_ports sw0]    ;# Countdown mode (Ext. 1)

## ---- MQ-2 analog input: JXADC1 = XA1_P (J3), JXADC7 = XA1_N (K3) -> VAUX6 ---
set_property -dict { PACKAGE_PIN J3  IOSTANDARD LVCMOS33 } [get_ports vauxp6]
set_property -dict { PACKAGE_PIN K3  IOSTANDARD LVCMOS33 } [get_ports vauxn6]

## ---- Training board LEDs on Pmod JC ----------------------------------------
set_property -dict { PACKAGE_PIN K17 IOSTANDARD LVCMOS33 } [get_ports led_green]   ;# JC1
set_property -dict { PACKAGE_PIN M18 IOSTANDARD LVCMOS33 } [get_ports led_yellow]  ;# JC2
set_property -dict { PACKAGE_PIN N17 IOSTANDARD LVCMOS33 } [get_ports led_red]     ;# JC3

## ---- Same three signals on the Basys3 on-board LEDs -------------------------
set_property -dict { PACKAGE_PIN U16 IOSTANDARD LVCMOS33 } [get_ports {led_board[0]}]  ;# LD0 green
set_property -dict { PACKAGE_PIN E19 IOSTANDARD LVCMOS33 } [get_ports {led_board[1]}]  ;# LD1 yellow
set_property -dict { PACKAGE_PIN U19 IOSTANDARD LVCMOS33 } [get_ports {led_board[2]}]  ;# LD2 red

## ---- Motor driver (EN = PWM, IN1 = 1, IN2 = 0) and buzzer on Pmod JA ---------
set_property -dict { PACKAGE_PIN J1  IOSTANDARD LVCMOS33 } [get_ports motor_en]    ;# JA1
set_property -dict { PACKAGE_PIN L2  IOSTANDARD LVCMOS33 } [get_ports motor_in1]   ;# JA2
set_property -dict { PACKAGE_PIN J2  IOSTANDARD LVCMOS33 } [get_ports motor_in2]   ;# JA3
set_property -dict { PACKAGE_PIN G2  IOSTANDARD LVCMOS33 } [get_ports buzzer]      ;# JA4

## ---- 16x2 LCD (4-bit mode, R/W tied to GND on the board) on Pmod JB --------
set_property -dict { PACKAGE_PIN A14 IOSTANDARD LVCMOS33 } [get_ports lcd_rs]      ;# JB1
set_property -dict { PACKAGE_PIN A16 IOSTANDARD LVCMOS33 } [get_ports lcd_e]       ;# JB2
set_property -dict { PACKAGE_PIN B15 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[0]}]  ;# JB3 -> D4
set_property -dict { PACKAGE_PIN B16 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[1]}]  ;# JB4 -> D5
set_property -dict { PACKAGE_PIN A15 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[2]}]  ;# JB7 -> D6
set_property -dict { PACKAGE_PIN A17 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[3]}]  ;# JB8 -> D7

## ---- Basys3 7-segment display (active-low segments and anodes) -------------
set_property -dict { PACKAGE_PIN W7  IOSTANDARD LVCMOS33 } [get_ports {seg[0]}]    ;# CA
set_property -dict { PACKAGE_PIN W6  IOSTANDARD LVCMOS33 } [get_ports {seg[1]}]    ;# CB
set_property -dict { PACKAGE_PIN U8  IOSTANDARD LVCMOS33 } [get_ports {seg[2]}]    ;# CC
set_property -dict { PACKAGE_PIN V8  IOSTANDARD LVCMOS33 } [get_ports {seg[3]}]    ;# CD
set_property -dict { PACKAGE_PIN U5  IOSTANDARD LVCMOS33 } [get_ports {seg[4]}]    ;# CE
set_property -dict { PACKAGE_PIN V5  IOSTANDARD LVCMOS33 } [get_ports {seg[5]}]    ;# CF
set_property -dict { PACKAGE_PIN U7  IOSTANDARD LVCMOS33 } [get_ports {seg[6]}]    ;# CG
set_property -dict { PACKAGE_PIN V7  IOSTANDARD LVCMOS33 } [get_ports dp]
set_property -dict { PACKAGE_PIN U2  IOSTANDARD LVCMOS33 } [get_ports {an[0]}]     ;# rightmost digit
set_property -dict { PACKAGE_PIN U4  IOSTANDARD LVCMOS33 } [get_ports {an[1]}]
set_property -dict { PACKAGE_PIN V4  IOSTANDARD LVCMOS33 } [get_ports {an[2]}]
set_property -dict { PACKAGE_PIN W4  IOSTANDARD LVCMOS33 } [get_ports {an[3]}]

## ---- Configuration ----------------------------------------------------------
set_property CFGBVS VCCO        [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
