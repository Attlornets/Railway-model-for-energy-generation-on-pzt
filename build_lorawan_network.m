clc
clear
close all

model = "lorawan_phy_network";

if bdIsLoaded(model)
close_system(model,0)
end

new_system(model)
open_system(model)

%% PARAMETERS

BW = 125e3;
SF = 9;
Fs = 1e6;

numNodes = 4;

M = 2^SF;

Ts = M/BW;

samples = round(Ts*Fs);

%% CHIRP GENERATION USING EQUATION

t = (0:samples-1)'/Fs;

f0 = -BW/2;

chirp_base = exp(1j*2*pi*(f0*t + (BW/(2*Ts))*t.^2));

assignin('base','chirp_base',chirp_base)

%% CREATE LORA SYMBOL MOD FUNCTION

symbol = randi([0 M-1]);

shift = round(symbol*samples/M);

chirp_symbol = circshift(chirp_base,shift);

assignin('base','chirp_symbol',chirp_symbol)

%% TIMESERIES FOR SIMULINK

chirp_ts = timeseries(chirp_symbol,t);

assignin('base','chirp_ts',chirp_ts)

%% BUILD NODES

for n=1:numNodes

node = model + "/Node" + n;

add_block('simulink/Ports & Subsystems/Subsystem',node,...
'Position',[100 120*n 250 120*n+80])

open_system(node)

add_block('simulink/Sources/From Workspace',...
node+"/Chirp",...
'VariableName','chirp_ts',...
'Position',[60 30 150 60])

add_block('simulink/Math Operations/Gain',...
node+"/TXPower",...
'Gain','1',...
'Position',[200 30 260 60])

add_block('simulink/Ports & Subsystems/Out1',...
node+"/Tx",...
'Position',[320 40 350 60])

add_line(node,'Chirp/1','TXPower/1')
add_line(node,'TXPower/1','Tx/1')

end

%% CHANNEL SUMMATION

add_block('simulink/Math Operations/Add',...
model+"/Channel",...
'Inputs',num2str(numNodes),...
'Position',[450 250 500 300])

%% NOISE

add_block('simulink/Sources/Band-Limited White Noise',...
model+"/Noise",...
'Position',[450 330 520 360])

%% CHANNEL ADD

add_block('simulink/Math Operations/Add',...
model+"/AddNoise",...
'Inputs','2',...
'Position',[560 260 600 310])

%% GATEWAY

add_block('simulink/Sinks/Scope',...
model+"/GatewayScope",...
'Position',[700 260 750 310])

%% CONNECTIONS

for n=1:numNodes
add_line(model,"Node"+n+"/1","Channel/"+n)
end

add_line(model,'Channel/1','AddNoise/1')
add_line(model,'Noise/1','AddNoise/2')
add_line(model,'AddNoise/1','GatewayScope/1')

save_system(model)

disp("LoRaWAN PHY Network Model Created")