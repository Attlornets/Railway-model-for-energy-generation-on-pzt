%% ESP32 ADC Signal Conditioning Simulink Model Builder
% Creates a complete Simulink model for the circuit described

clc
clear
close all

model = 'esp32_adc_signal_conditioning';
new_system(model)
open_system(model)

%% PARAMETERS FROM CIRCUIT

Fs = 50000;             % simulation sample rate
Ts = 1/Fs;

freq = 870;             % 0.87 kHz input
Vin_pp = 2;             % 2V peak to peak
Vin_amp = Vin_pp/2;

bias_voltage = 1.65;

R1 = 100e3;
R2 = 100e3;
R3 = 1e3;
R4 = 10e3;

C1 = 1e-6;

ADC_bits = 12;
ADC_vref = 3.3;

%% INPUT SIGNAL

add_block('simulink/Sources/Sine Wave',[model '/Signal Generator'],...
'Position',[30 100 80 140],...
'Amplitude','Vin_amp',...
'Frequency','2*pi*freq')

%% AC COUPLING CAPACITOR (High pass)

add_block('simulink/Continuous/Transfer Fcn',[model '/AC Coupling'],...
'Position',[120 95 220 145])

num = [R1*C1 0];
den = [R1*C1 1];

set_param([model '/AC Coupling'],'Numerator','num','Denominator','den')

%% BIAS ADDITION

add_block('simulink/Sources/Constant',[model '/Bias 1.65V'],...
'Value','bias_voltage',...
'Position',[120 170 170 200])

add_block('simulink/Math Operations/Sum',[model '/Add Bias'],...
'Inputs','++',...
'Position',[260 100 290 140])

%% PROTECTION RESISTOR EFFECT (simple gain)

gain_val = R4/(R3+R4);

add_block('simulink/Math Operations/Gain',[model '/R3-R4 Divider'],...
'Gain','gain_val',...
'Position',[350 100 400 140])

%% ADC QUANTIZER

add_block('simulink/Discontinuities/Quantizer',[model '/ADC Quantizer'],...
'Position',[450 100 500 140],...
'QuantizationInterval','ADC_vref/(2^ADC_bits)')

%% SCOPE

add_block('simulink/Sinks/Scope',[model '/Analog Scope'],...
'Position',[550 90 600 140])

%% DIGITAL DISPLAY

add_block('simulink/Sinks/Display',[model '/ADC Value'],...
'Position',[550 170 600 210])

%% CONNECTIONS

add_line(model,'Signal Generator/1','AC Coupling/1')
add_line(model,'AC Coupling/1','Add Bias/1')
add_line(model,'Bias 1.65V/1','Add Bias/2')
add_line(model,'Add Bias/1','R3-R4 Divider/1')
add_line(model,'R3-R4 Divider/1','ADC Quantizer/1')
add_line(model,'ADC Quantizer/1','Analog Scope/1')
add_line(model,'ADC Quantizer/1','ADC Value/1')

%% SIMULATION SETTINGS

set_param(model,'StopTime','0.02')
set_param(model,'Solver','ode45')

disp('Simulink model created successfully!')