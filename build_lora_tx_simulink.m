% build_lora_tx_simulink.m
% Plug-and-play script: generate LoRa baseband waveform and create a simple Simulink model.

%% --- USER SELECTABLE PRESET (choose 'high','balanced','longrange') ---
preset = 'balanced';

switch lower(preset)
    case 'high'        % high throughput, less range
        SF = 7; BW = 250e3; CR = '4/5';
    case 'balanced'    % balance throughput and range
        SF = 9; BW = 125e3; CR = '4/5';
    case 'longrange'   % best sensitivity (longest range)
        SF = 12; BW = 125e3; CR = '4/5';
    otherwise
        SF = 9; BW = 125e3; CR = '4/5';
end

% Other defaults (change if you know what you're doing)
preambleLen = 8;            % symbols
syncWord = hex2dec('34');   % network syncword (standard private net)
centerFreq = 865.2e6;       % India IN865 example; change per region
fs_factor = 8;              % oversampling factor relative to BW (make integer >=4)

%% --- Derived params ---
Fs = BW * fs_factor;        % sample rate (Hz)
Ts = (2^SF) / BW;           % symbol duration (s)
samplesPerSymbol = round(Ts * Fs);
M = 2^SF;                   % symbol alphabet size

fprintf('Preset: %s | SF=%d BW=%.0fkHz CR=%s Fs=%.0fkHz samples/symbol=%d\n',...
    preset, SF, BW/1e3, CR, Fs/1e3, samplesPerSymbol);

%% --- Generate base up-chirp (one symbol long) ---
t = (0:samplesPerSymbol-1)'/Fs;  % column vector time vector for one symbol
% LoRa up-chirp: linear FM sweep from -BW/2 to +BW/2 across Ts
% s_up(t) = exp( j*2*pi*( -BW/2 * t + (BW/(2*Ts)) * t.^2 ) )
upchirp = exp(1j*2*pi*( - (BW/2).*t + (BW/(2*Ts)).*(t.^2) ));

%% --- Helper: produce a symbol waveform by circularly shifting upchirp ---
circshift_symbol = @(k) circshift(upchirp, round(k * samplesPerSymbol / M) );

%% --- Build packet: preamble, syncword, payload (example payload random) ---
% Preamble: sequence of (upchirp) repeated
preamble_wave = repmat(upchirp, preambleLen, 1);

% Sync symbol(s) (we use one symbol with syncWord value)
sync_symbol_wave = circshift_symbol(mod(syncWord, M));

% Payload: create a simple random payload of Nbytes -> Nsymbols; for demo use rand
payload_bytes = uint8(randi([0 255], 1, 8));  % 8 bytes example
% naive mapping: each byte -> floor(byte * M / 256) (simple symbolization)
payload_symbols = floor(double(payload_bytes) * (M/256));
% expand to symbols vector and build symbol waves
payload_wave = [];
for idx = 1:length(payload_symbols)
    payload_wave = [payload_wave; circshift_symbol(payload_symbols(idx))]; %#ok<AGROW>
end

% Optional: add a short silence (ramp) at end
silence = zeros(round(0.001*Fs),1);  % 1 ms silence

% Full TX waveform (complex baseband)
txSignal = [preamble_wave; sync_symbol_wave; payload_wave; silence];

% Normalize amplitude to <1 for SDR sinks
txSignal = txSignal / max(abs(txSignal)) * 0.95;

% Create a timeseries suitable for Simulink "From Workspace"
tx_ts = timeseries(txSignal, (0:length(txSignal)-1)'/Fs);

% Put variables into base workspace (From Workspace will read tx_ts)
assignin('base','tx_ts', tx_ts);
assignin('base','Fs', Fs);
assignin('base','centerFreq', centerFreq);

%% --- Programmatically build a small Simulink model to play the signal ---
modelName = 'lora_tx_model';
if bdIsLoaded(modelName)
    close_system(modelName,0);
end
new_system(modelName);
open_system(modelName);

% Block positions (x1 y1 x2 y2)
posFrom = [30 40 130 80];
posAbs  = [180 40 260 80];
posScope= [340 20 420 100];
posToWS = [340 120 460 180];

% Add blocks
add_block('simulink/Sources/From Workspace',[modelName '/From Workspace'],...
    'Position',posFrom,'VariableName','tx_ts','SampleTime',num2str(1/Fs));
add_block('simulink/Math Operations/Abs',[modelName '/Abs'],'Position',posAbs);
add_block('simulink/Sinks/Scope',[modelName '/Scope'],'Position',posScope);
add_block('simulink/Sinks/To Workspace',[modelName '/To Workspace'],...
    'Position',posToWS,'VariableName','sim_out','SaveFormat','Array');

% Connect blocks
add_line(modelName,'From Workspace/1','Abs/1','autorouting','on');
add_line(modelName,'Abs/1','Scope/1','autorouting','on');
add_line(modelName,'Abs/1','To Workspace/1','autorouting','on');

% Set simulation stop time so we see the whole waveform once
simStop = num2str((length(txSignal)/Fs) + 0.1);
set_param(modelName,'StopTime',simStop);

% Save model
save_system(modelName);

%% --- Run simulation (view results in Scope) ---
fprintf('Running Simulink model (model saved as %s.slx). Simulation will run ~%.3f s\n',...
    modelName, str2double(simStop));
simOut = sim(modelName);

% sim_out contains the absolute magnitude of the complex waveform
if isfield(simOut,'sim_out')
    disp('Sim finished. sim_out variable available in workspace (time vs magnitude).');
else
    disp('Sim finished. Check Simulink scope for waveform.');
end

%% --- Notes for SDR transmit ---
% - To send to an SDR (HackRF/USRP/RTL-SDR transmit capable), use the appropriate SDR
%   Sink block in Simulink (Communications Toolbox Support Package for the hardware).
% - The SDR typically needs:
%       * Fs that the hardware supports (you may need to resample txSignal)
%       * Real (I/Q) complex baseband (we supply complex)
%       * Proper scaling and center frequency (centerFreq variable above)
% - Example: replace "To Workspace" or "Scope" with 'SDR Transmitter' block and set
%   its sample rate to Fs and center frequency to centerFreq.
%
% --- End of script ---
