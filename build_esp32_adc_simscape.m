%% build_esp32_adc_simscape_fixed.m
% Robust Simscape builder: tries multiple Solver Configuration paths,
% falls back gracefully if none are available (in that case add Solver
% Configuration manually: Simscape > Utilities > Solver Configuration).

clc; clear; close all

model = 'esp32_adc_simscape_fixed';
if bdIsLoaded(model)
    close_system(model,0);
end
new_system(model);
open_system(model);

%% PARAMETERS
R1 = 100e3;
R2 = 100e3;
R3 = 1e3;
R4 = 10e3;
C1 = 1e-6;
Vin_amp = 1;    % 2 Vpp => amplitude = 1
freq = 870;     % Hz
Vcc = 3.3;

%% Try to add a Solver Configuration block (multiple possible library paths)
solverAdded = false;
solverCandidates = { ...
    'simscape/Utilities/Solver Configuration', ...
    'simscape/Solver Configuration', ...
    'simscape/Foundation Library/Utilities/Solver Configuration', ...
    'simscape/Foundation Library/Solver Configuration' ...
    };

for k = 1:numel(solverCandidates)
    libPath = solverCandidates{k};
    try
        add_block(libPath, [model '/SolverConfig'], 'Position', [30 200 80 240]);
        solverAdded = true;
        fprintf('Added Solver Configuration from: %s\n', libPath);
        break;
    catch
        % try next candidate
    end
end

if ~solverAdded
    warning([ ...
        'No Solver Configuration block found automatically.\n' ...
        'Proceeding without it so script can finish. ' ...
        'For correct Simscape simulation, add a Solver Configuration block manually:\n' ...
        'Open Library Browser -> Simscape -> Utilities -> Solver Configuration\n' ...
        'OR search for "Solver Configuration" in the Library Browser, then drag it into the model.\n' ...
        ]);
end

%% Add Electrical Reference (Ground)
try
    add_block('simscape/Foundation Library/Electrical/Electrical Elements/Electrical Reference', ...
        [model '/Ground'], 'Position', [30 300 80 340]);
catch ME
    error('Could not add Electrical Reference block. Make sure Simscape (Foundation) is installed. \nOriginal error: %s', ME.message);
end

%% AC Voltage Source (Signal generator)
add_block('simscape/Foundation Library/Electrical/Electrical Sources/AC Voltage Source', ...
    [model '/SignalSource'], 'Position', [80 80 160 140]);
set_param([model '/SignalSource'], 'amplitude', 'Vin_amp', 'frequency', 'freq');

%% Capacitor C1
add_block('simscape/Foundation Library/Electrical/Electrical Elements/Capacitor', ...
    [model '/C1'], 'Position', [200 80 240 120]);
set_param([model '/C1'], 'capacitance', 'C1');

%% Vcc DC source (3.3V)
add_block('simscape/Foundation Library/Electrical/Electrical Sources/DC Voltage Source', ...
    [model '/Vcc'], 'Position', [220 20 260 60]);
set_param([model '/Vcc'], 'voltage', 'Vcc');

%% Resistors R1, R2, R3, R4
add_block('simscape/Foundation Library/Electrical/Electrical Elements/Resistor', ...
    [model '/R1'], 'Position', [320 20 360 60]);
set_param([model '/R1'], 'resistance', 'R1');

add_block('simscape/Foundation Library/Electrical/Electrical Elements/Resistor', ...
    [model '/R2'], 'Position', [320 140 360 180]);
set_param([model '/R2'], 'resistance', 'R2');

add_block('simscape/Foundation Library/Electrical/Electrical Elements/Resistor', ...
    [model '/R3'], 'Position', [430 80 470 120]);
set_param([model '/R3'], 'resistance', 'R3');

add_block('simscape/Foundation Library/Electrical/Electrical Elements/Resistor', ...
    [model '/R4'], 'Position', [540 140 580 180]);
set_param([model '/R4'], 'resistance', 'R4');

%% Voltage Sensor and converter to Simulink
add_block('simscape/Foundation Library/Electrical/Sensors/Voltage Sensor', ...
    [model '/ADC_Sensor'], 'Position', [520 60 580 100]);

add_block('simscape/Utilities/PS-Simulink Converter', ...
    [model '/PS2Sim'], 'Position', [620 70 660 110]);

%% Scope
add_block('simulink/Sinks/Scope', [model '/Scope'], 'Position', [720 70 780 110]);

%% Connect the blocks (electrical conserving ports names used by Simscape blocks)
% Note: port names used here are the conventional ones for Simscape electrical blocks (RConn1, LConn1, RConn1, etc.).
try
    add_line(model, 'SignalSource/RConn1', 'C1/LConn1');
    add_line(model, 'C1/RConn1', 'R3/LConn1');
    add_line(model, 'R3/RConn1', 'ADC_Sensor/LConn1');
    add_line(model, 'ADC_Sensor/RConn1', 'R4/LConn1');
    add_line(model, 'R4/RConn1', 'Ground/LConn1');

    add_line(model, 'Vcc/RConn1', 'R1/LConn1');
    add_line(model, 'R1/RConn1', 'R3/LConn1');      % R1 to node feeding R3
    add_line(model, 'R1/RConn1', 'R2/LConn1');      % R1 to top of R2 (bias divider)
    add_line(model, 'R2/RConn1', 'Ground/LConn1');  % bottom of R2 to ground

    add_line(model, 'ADC_Sensor/1', 'PS2Sim/1');
    add_line(model, 'PS2Sim/1', 'Scope/1');
catch ME
    % If connection fails, give a meaningful message
    error('Error while connecting Simscape blocks. This usually happens if port names differ between versions.\nTry opening the created model and connecting the physical ports manually.\nOriginal error: %s', ME.message);
end

%% Simulation config
set_param(model, 'StopTime', '0.02');
% Choose a stiff solver often used with Simscape:
set_param(model, 'Solver', 'ode23t');

fprintf('\nModel "%s" created. StopTime=0.02s\n', model);
%% ESP32 ADC Signal Conditioning Circuit (Simscape Electrical)

clc
clear
close all

model = 'esp32_adc_simscape';
new_system(model);
open_system(model);

%% PARAMETERS

R1 = 100e3;
R2 = 100e3;
R3 = 1e3;
R4 = 10e3;

C1 = 1e-6;

Vin_amp = 1;   % 2Vpp
freq = 870;    % Hz
Vcc = 3.3;

%% Load Simscape libraries
load_system('simscape');
load_system('simscape_electrical');

%% Add solver configuration

add_block('simscape/Solver Configuration', ...
    [model '/Solver'], 'Position', [30 200 80 240]);

%% Electrical reference (ground)

add_block('simscape/Foundation/Electrical/Electrical Elements/Electrical Reference', ...
    [model '/Ground'], 'Position', [30 300 80 340]);

%% Signal generator

add_block('simscape/Foundation/Electrical/Electrical Sources/AC Voltage Source', ...
    [model '/Signal'], 'Position', [100 80 160 140]);

set_param([model '/Signal'],'amplitude','Vin_amp')
set_param([model '/Signal'],'frequency','freq')

%% Capacitor C1

add_block('simscape/Foundation/Electrical/Electrical Elements/Capacitor', ...
    [model '/C1'], 'Position', [220 80 260 120]);

set_param([model '/C1'],'capacitance','C1')

%% Bias voltage source

add_block('simscape/Foundation/Electrical/Electrical Sources/DC Voltage Source', ...
    [model '/Vcc'], 'Position', [220 20 260 60]);

set_param([model '/Vcc'],'voltage','Vcc')

%% Resistors

add_block('simscape/Foundation/Electrical/Electrical Elements/Resistor', ...
    [model '/R1'], 'Position', [320 20 360 60]);
set_param([model '/R1'],'resistance','R1')

add_block('simscape/Foundation/Electrical/Electrical Elements/Resistor', ...
    [model '/R2'], 'Position', [320 140 360 180]);
set_param([model '/R2'],'resistance','R2')

add_block('simscape/Foundation/Electrical/Electrical Elements/Resistor', ...
    [model '/R3'], 'Position', [440 80 480 120]);
set_param([model '/R3'],'resistance','R3')

add_block('simscape/Foundation/Electrical/Electrical Elements/Resistor', ...
    [model '/R4'], 'Position', [560 140 600 180]);
set_param([model '/R4'],'resistance','R4')

%% Voltage sensor

add_block('simscape/Foundation/Electrical/Sensors/Voltage Sensor', ...
    [model '/ADC_Sensor'], 'Position', [540 60 600 100]);

%% Converter to Simulink

add_block('simscape/Utilities/PS-Simulink Converter', ...
    [model '/PS2Sim'], 'Position', [660 70 700 110]);

%% Scope

add_block('simulink/Sinks/Scope', ...
    [model '/Scope'], 'Position', [740 70 800 110]);

%% Connections

add_line(model,'Signal/RConn1','C1/LConn1')

add_line(model,'C1/RConn1','R3/LConn1')

add_line(model,'R3/RConn1','ADC_Sensor/LConn1')

add_line(model,'ADC_Sensor/RConn1','R4/LConn1')

add_line(model,'R4/RConn1','Ground/LConn1')

add_line(model,'Vcc/RConn1','R1/LConn1')

add_line(model,'R1/RConn1','R3/LConn1')

add_line(model,'R1/RConn1','R2/LConn1')

add_line(model,'R2/RConn1','Ground/LConn1')

add_line(model,'ADC_Sensor/1','PS2Sim/1')

add_line(model,'PS2Sim/1','Scope/1')

%% Simulation settings

set_param(model,'StopTime','0.02')

disp('ESP32 ADC Simscape model created successfully')
if ~solverAdded
    fprintf(['\nNOTE: A Solver Configuration block was NOT added automatically.\n' ...
        'Open the model, then in Library Browser: Simscape -> Utilities -> Solver Configuration\n' ...
        'Drag it into the model and connect its physical conserving port to the model (it has a single physical port).\n' ...
        'After adding the Solver Configuration, run the simulation again to get correct Simscape results.\n']);
end

open_system(model);