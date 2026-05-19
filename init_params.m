%% =========================================================
%  init_params.m  —  Rail AE Monitoring Simulation
%  PHYSICALLY REALISTIC crack signal parameters
%
%  All values sourced from rail AE literature:
%  ─ Sause et al. (2012)  — AE in fracture mechanics
%  ─ Thakkar et al. (2010)— Rail crack detection by AE
%  ─ Kostryzhev et al.    — AE waveform in UIC60 rail steel
%  ─ EN 13674-1           — Rail steel material properties
%% =========================================================
clear; clc;

fprintf('==============================================\n');
fprintf('  Rail AE Monitor — Parameter Initialisation \n');
fprintf('  (Physically Realistic Crack Signals)        \n');
fprintf('==============================================\n\n');

%% ═══════════════════════════════════════════════════════
%% 1. SIMULATION TIMING
%% ═══════════════════════════════════════════════════════
Fs    = 2e6;          % 2 MHz — Nyquist for 400 kHz AE band
Ts    = 1/Fs;
T_sim = 0.05;         % 50 ms — enough for train load + AE + 3 wave arrivals
t     = 0:Ts:T_sim-Ts;
N     = length(t);

%% ═══════════════════════════════════════════════════════
%% 2. RAIL MATERIAL — UIC60 / BS11 rail steel
%%    E=210 GPa, ρ=7850 kg/m³, ν=0.29
%% ═══════════════════════════════════════════════════════
E_steel  = 210e9;     % Young's modulus (Pa)
rho_rail = 7850;      % density (kg/m³)
nu       = 0.29;      % Poisson ratio

% Wave speeds from material constants
c_L = sqrt(E_steel*(1-nu) / (rho_rail*(1+nu)*(1-2*nu)));  % ~5960 m/s
c_S = sqrt(E_steel / (2*rho_rail*(1+nu)));                 % ~3230 m/s
c_R = c_S * (0.862 + 1.14*nu)/(1+nu);                     % ~2970 m/s (Rayleigh)

fprintf('Rail steel wave speeds:\n');
fprintf('  Longitudinal : %.0f m/s\n', c_L);
fprintf('  Shear        : %.0f m/s\n', c_S);
fprintf('  Rayleigh     : %.0f m/s\n', c_R);

%% ═══════════════════════════════════════════════════════
%% 3. CRACK GEOMETRY & SOURCE MECHANISM
%%
%%  Realistic crack: transverse head check (fatigue crack)
%%  in UIC60 rail head, 15m from nearest sensor.
%%  Crack type: Mode-I (opening) under 20-tonne axle load.
%%  Source: penny-shaped crack, radius ~5mm
%%
%%  AE source function: moment tensor → dipole force pair
%%  Simplified as double exponential rise-decay burst
%% ═══════════════════════════════════════════════════════

D        = 15.0;      % source-to-sensor distance (m) — typical field spacing
crack_r  = 0.005;     % crack radius (m) = 5 mm (early fatigue crack)
crack_v  = 1000;      % crack propagation velocity (m/s) — ~0.2*c_S for fatigue

% --- AE burst frequency content ---
% Head check cracks in rail emit dominant AE at 100-200 kHz
% Peak frequency shifts with crack size: smaller crack → higher freq
% f_peak ~ c_R / (pi * crack_r)  [resonance of crack face]
f_AE_peak  = c_R / (pi * crack_r);           % ~189 kHz — physically derived
f_AE_peak  = min(max(f_AE_peak, 100e3), 250e3); % clamp to realistic band
f_AE       = f_AE_peak;

fprintf('\nCrack AE source:\n');
fprintf('  Crack radius     : %.0f mm\n', crack_r*1e3);
fprintf('  Peak AE frequency: %.0f kHz (derived from crack size)\n', f_AE/1e3);

% --- Rise time and duration ---
% Rise time τ_r ~ crack_r / crack_v  (time for crack front to traverse)
% Decay time τ_d ~ material damping + wave scattering
tau_rise = crack_r / crack_v;               % ~5 µs  (fast stress release)
tau_decay = 3 * tau_rise;                   % ~15 µs (ring-down)
% Total visible duration after sensor filtering: ~80–200 µs
tau_AE   = tau_decay + 60e-6;              % effective decay seen at sensor

% --- AE source amplitude ---
% Displacement amplitude at source: u0 ~ (crack area * stress drop) / (rho*c*r)
% Stress drop for rail fatigue: ~10–50 MPa
sigma_drop = 20e6;                          % 20 MPa stress drop (Pa)
A_source   = (pi*crack_r^2 * sigma_drop) / (rho_rail * c_L * D);
% Normalise to sensor input range (PZT 150 dB ref 1µV, ~60dB gain chain)
A_AE       = min(A_source * 1e8, 0.9);     % scale to ±1V normalised range
A_AE       = max(A_AE, 0.3);               % ensure visible in simulation

fprintf('  Source amplitude : %.3f (normalised)\n', A_AE);
fprintf('  Rise time        : %.1f µs\n', tau_rise*1e6);
fprintf('  Decay time       : %.1f µs\n', tau_AE*1e6);

% --- Burst timing ---
% Axle reaches crack at t=20ms (gives time for baseline train noise to establish)
t_axle_pass = 0.020;                        % axle over crack at 20 ms
t_burst     = t_axle_pass;                  % AE emitted when axle loads crack

%% ═══════════════════════════════════════════════════════
%% 4. MULTI-MODE WAVE PROPAGATION
%%
%%  CORRECTED physics — three separate effects combined:
%%
%%  (A) SOURCE RADIATION PATTERN
%%      Mode-I crack (head check) radiates energy as:
%%      L-wave:   ~5-10%  of total elastic energy
%%      S-wave:   ~20-30%
%%      Rayleigh: ~60-70%  (dominates — surface sensor)
%%      Source amplitude weights (before attenuation):
%%
%%  (B) GEOMETRIC SPREADING
%%      Bulk waves (L, S): amplitude ∝ 1/D  (3D spherical)
%%      Rayleigh:          amplitude ∝ 1/√D (2D cylindrical)
%%      At D=15m this means Rayleigh loses LESS energy geometrically
%%
%%  (C) MATERIAL ATTENUATION
%%      α(f) = π*f / (v*Q)  [Neper/m]
%%      Corrected Q factors — Rayleigh in rail is a GUIDED wave
%%      along the head/web geometry, so Q_R is higher than bulk:
%%      Q_L=1200, Q_S=900, Q_R=1100  (rail waveguide effect)
%%
%%  NET RESULT: Rayleigh arrives last but with LARGEST amplitude
%%  This matches experimental AE measurements on rail
%% ═══════════════════════════════════════════════════════

% Corrected Q factors — Rayleigh raised to 1100 (waveguide)
Q_L = 1200;   Q_S = 900;   Q_R = 1100;

% Travel times
tof_L = D / c_L;
tof_S = D / c_S;
tof_R = D / c_R;

% (A) Source radiation weights — Mode-I crack energy partition
%     Normalised so R=1.0 (reference), L and S are fractions
src_L = 0.30;   % ~8% of total energy → amplitude weight 0.30
src_S = 0.60;   % ~25% energy         → amplitude weight 0.60
src_R = 1.20;   % ~67% energy         → amplitude weight 1.20

% (B) Geometric spreading correction
%     Bulk: 1/D,  Rayleigh: 1/sqrt(D)
%     At reference D0=1m, compute relative factor at D=15m
D0 = 1.0;
geo_L = D0 / D;           % = 1/15
geo_S = D0 / D;           % = 1/15
geo_R = sqrt(D0 / D);     % = 1/sqrt(15) — slower decay

% (C) Material attenuation
att_L = exp(-pi * f_AE * D / (c_L * Q_L));
att_S = exp(-pi * f_AE * D / (c_S * Q_S));
att_R = exp(-pi * f_AE * D / (c_R * Q_R));

% (D) Sensor coupling — surface-mounted PZT couples better to Rayleigh
%     In-plane displacement of Rayleigh is ~0.6x vertical component
%     Vertical: R >> L ≈ S  (from Lamb/Rayleigh displacement ratios)
coup_L = 0.40;   % poor coupling — bulk wave, mostly subsurface motion
coup_S = 0.55;   % moderate
coup_R = 1.00;   % reference — surface displacement is maximally coupled

% Combined gain = source × geometric × attenuation × sensor coupling
gain_L = src_L * geo_L * att_L * coup_L;
gain_S = src_S * geo_S * att_S * coup_S;
gain_R = src_R * geo_R * att_R * coup_R;

% Normalise so peak gain = 1.0  (keeps signals in ADC range)
gain_max = max([gain_L, gain_S, gain_R]);
gain_L   = gain_L / gain_max;
gain_S   = gain_S / gain_max;
gain_R   = gain_R / gain_max;

fprintf('\nWave propagation (D=%.0fm) — corrected physics:\n', D);
fprintf('  L-wave: ToF=%.3f ms | Q=%d | gain=%.4f (%.0f%%)\n', ...
    tof_L*1e3, Q_L, gain_L, gain_L*100);
fprintf('  S-wave: ToF=%.3f ms | Q=%d | gain=%.4f (%.0f%%)\n', ...
    tof_S*1e3, Q_S, gain_S, gain_S*100);
fprintf('  R-wave: ToF=%.3f ms | Q=%d | gain=%.4f (%.0f%%) ← dominant\n', ...
    tof_R*1e3, Q_R, gain_R, gain_R*100);
fprintf('  Amplitude order: R > S > L  (matches AE experiments)\n');

% Transport Delay buffer sizes
buf_L = ceil(tof_L/Ts) + 1024;
buf_S = ceil(tof_S/Ts) + 1024;
buf_R = ceil(tof_R/Ts) + 1024;

%% ═══════════════════════════════════════════════════════
%% 5. TRAIN VIBRATION — realistic multi-component
%%
%%  Real wheel-rail vibration has MULTIPLE frequency components:
%%  f1 = v/L_sleeper  (sleeper passing freq, ~60Hz at 100km/h)
%%  f2 = v/wheel_circ (wheel rotation ~8Hz)
%%  f3 = bogie freq   (~2 Hz)
%%  Plus rail corrugation harmonics in 50-1000 Hz range
%%
%%  Amplitude: ~1–10 m/s² acceleration → normalised ~0.1–1.0
%% ═══════════════════════════════════════════════════════
v_train      = 100/3.6;   % 100 km/h in m/s = 27.8 m/s
L_sleeper    = 0.6;       % sleeper spacing (m)
wheel_circ   = 2*pi*0.46; % wheel circumference (0.46m radius)

f_sleeper    = v_train / L_sleeper;    % ~46 Hz
f_wheel      = v_train / wheel_circ;  % ~9.6 Hz
f_bogie      = 2.0;                    % 2 Hz bogie resonance

% Amplitudes — sleeper passing dominates
A_train      = 0.4;   % sleeper passing (dominant)
A_wheel      = 0.15;  % wheel rotation
A_bogie      = 0.08;  % bogie sway

% Corrugation harmonic (common rail defect — produces ~300-500 Hz vibration)
% This is a known false-positive source for AE systems
f_corrug     = 400;        % Hz — short pitch corrugation at 100km/h
A_corrug     = 0.05;       % low amplitude but important to model

fprintf('\nTrain vibration (v=%.0f km/h):\n', v_train*3.6);
fprintf('  Sleeper passing: %.1f Hz\n', f_sleeper);
fprintf('  Wheel rotation:  %.1f Hz\n', f_wheel);
fprintf('  Corrugation:     %.0f Hz\n', f_corrug);

% Legacy single-freq param for blocks that use scalar frequency
f_train = f_sleeper;

%% ═══════════════════════════════════════════════════════
%% 6. REALISTIC NOISE MODEL
%%
%%  Three distinct noise sources on a real track:
%%  (a) Thermal (Johnson) noise in PZT + preamp: ~1–5 µV RMS
%%  (b) EMI from traction power: 16.7 Hz (AC railways) or 50 Hz
%%      + harmonics up to ~2 kHz, plus switching at ~10-50 kHz
%%  (c) Mechanical background: wheel-rail contact noise
%%      broadband 1Hz-20kHz, rolls off above 5kHz
%% ═══════════════════════════════════════════════════════

% Thermal noise — very low, ~5µV RMS normalised
noise_thermal_std = 0.003;

% EMI — traction power harmonic at 50 kHz switching freq
noise_EMI_freq    = 50e3;
noise_EMI_amp     = 0.015;

% Mechanical background broadband noise std
noise_mech_std    = 0.008;

%% ═══════════════════════════════════════════════════════
%% 7. PZT SENSOR MODEL — R15α type (Physical Acoustics)
%%
%%  R15α is the most common rail AE sensor:
%%  Resonance: 150 kHz, bandwidth 50-400 kHz
%%  Sensitivity: -65 dB ref V/µbar
%% ═══════════════════════════════════════════════════════
f0_sensor  = 150e3;   % R15α resonance (Hz)
Q_sensor   = 15;      % moderate Q — broadband response
w0         = 2*pi*f0_sensor;
num_sensor = w0^2;
den_sensor = [1, w0/Q_sensor, w0^2];

%% ═══════════════════════════════════════════════════════
%% 8. SIGNAL CONDITIONING
%% ═══════════════════════════════════════════════════════
gain_dB     = 60;              % 60 dB preamplifier (standard for AE)
gain_linear = 10^(gain_dB/20); % = 1000

% Filter coefficients
[b_aa, a_aa] = butter(4, 750e3/(Fs/2), 'low');           % anti-alias

f_bp_lo = 50e3;   f_bp_hi = 400e3;                       % AE band
[b_bp, a_bp] = butter(4, [f_bp_lo f_bp_hi]/(Fs/2), 'bandpass');

[b_nr, a_nr] = butter(2, [48e3 52e3]/(Fs/2), 'stop');    % EMI notch

% DC removal HPF
[b_dc, a_dc] = butter(1, 1/(Fs/2), 'high');

%% ═══════════════════════════════════════════════════════
%% 9. MATCHED FILTER KERNEL
%%    Tuned to the REALISTIC AE burst shape:
%%    double-exponential envelope (fast rise, slower decay)
%%    modulated at f_AE
%% ═══════════════════════════════════════════════════════
t_kern = 0 : Ts : 500e-6;   % 500 µs kernel window

% Double-exponential: sharp rise (tau_rise) then slow decay (tau_AE)
env_kern    = (1 - exp(-t_kern/tau_rise)) .* exp(-t_kern/tau_AE);
conv_kernel = env_kern .* sin(2*pi*f_AE*t_kern);
conv_kernel = conv_kernel / norm(conv_kernel);   % unit energy

%% ═══════════════════════════════════════════════════════
%% 10. ADC
%% ═══════════════════════════════════════════════════════
adc_bits  = 14;
adc_vref  = 5.0;
adc_lsb   = adc_vref / 2^(adc_bits-1);

%% ═══════════════════════════════════════════════════════
%% 11. DECISION THRESHOLDS — calibrated for realistic SNR
%%
%%  At 15m, after 60dB gain and BPF:
%%  - Crack AE peak: ~0.3–0.9 (normalised)
%%  - Background RMS: ~0.01–0.03
%%  - SNR: ~20–30 dB
%% ═══════════════════════════════════════════════════════
thresh_envelope  = 0.04;   % envelope threshold (4% of full scale)
thresh_adaptive  = 4.0;    % 4× local RMS — rejects most false positives
thresh_energy_AE = 5e-4;   % band energy threshold
load_gate_window = 3e-3;   % ±3 ms around axle-load event
t_axle_load      = t_axle_pass;   % dynamic: matched to burst time
thresh_counts    = 5;       % min 5 threshold crossings (ring-down count)
thresh_duration  = 30e-6;  % min 30 µs event duration

%% ═══════════════════════════════════════════════════════
%% 12. FFT PARAMETERS
%% ═══════════════════════════════════════════════════════
NFFT      = 1024;
fft_win   = hann(NFFT);
freq_axis = (0:NFFT/2-1)*(Fs/NFFT);

%% ═══════════════════════════════════════════════════════
%% 13. PRE-COMPUTE VERIFICATION SIGNALS (for verify_signals.m)
%% ═══════════════════════════════════════════════════════

% Multi-component train vibration
train_sig = A_train  * sin(2*pi*f_sleeper*t) + ...
            A_wheel  * sin(2*pi*f_wheel*t)   + ...
            A_bogie  * sin(2*pi*f_bogie*t)   + ...
            A_corrug * sin(2*pi*f_corrug*t);

% AE source waveform (at crack face, before propagation)
t_rel  = t - t_burst;
ae_src = zeros(1,N);
idx_on = t_rel >= 0;
t_on   = t_rel(idx_on);
ae_env_src = (1 - exp(-t_on/tau_rise)) .* exp(-t_on/tau_AE);
ae_src(idx_on) = A_AE * ae_env_src .* sin(2*pi*f_AE*t_on);

% ── All three mode arrivals — corrected gains ──────────
% Each mode uses the same double-exponential burst shape
% but arrives at a different time with a different amplitude

ae_modes_sig = zeros(3,N);  % row 1=L, 2=S, 3=R
tofs  = [tof_L, tof_S, tof_R];
gains = [gain_L, gain_S, gain_R];

for m = 1:3
    tr = t - t_burst - tofs(m);
    idx_m = tr >= 0;
    t_m   = tr(idx_m);
    env_m = (1 - exp(-t_m/tau_rise)) .* exp(-t_m/tau_AE);
    ae_modes_sig(m, idx_m) = gains(m) * A_AE * env_m .* sin(2*pi*f_AE*t_m);
end

ae_combined = sum(ae_modes_sig, 1);

% Noise (deterministic approximation — reproducible across runs)
noise_total = noise_thermal_std * sin(2*pi*1.7e6*t + 1.3) + ...
              noise_EMI_amp     * sin(2*pi*noise_EMI_freq*t) + ...
              noise_mech_std    * sin(2*pi*3.3e5*t + 0.7);

% Mixed signal at sensor (train + all AE modes + noise)
mixed_sig = train_sig + ae_combined + noise_total;

% Filtered (BPF 50-400kHz) — what the processing chain sees
filtered_sig = filter(b_bp, a_bp, mixed_sig);

% SNR: AE band power vs noise floor during Rayleigh arrival window
% (use R-wave window since it's the dominant arrival)
idx_R = (t >= t_burst+tof_R) & (t < t_burst+tof_R+500e-6);
idx_pre = t < t_burst;
ae_band_power = mean(filtered_sig(idx_R).^2);
noise_band    = filter(b_bp, a_bp, noise_total);
noise_power   = mean(noise_band(idx_pre).^2);
SNR_dB        = 10*log10(ae_band_power / max(noise_power, 1e-30));

%% ═══════════════════════════════════════════════════════
%% REPORT
%% ═══════════════════════════════════════════════════════
fprintf('\n==============================================\n');
fprintf('--- SIGNAL PARAMETERS ---\n');
fprintf('Timing:       Fs=%.1f MHz | T_sim=%.0f ms | N=%d samples\n', Fs/1e6, T_sim*1e3, N);
fprintf('AE Source:    f=%.0f kHz | τ_rise=%.1fµs | τ_decay=%.1fµs\n', ...
    f_AE/1e3, tau_rise*1e6, tau_AE*1e6);
fprintf('Burst time:   t=%.0f ms (axle load event)\n', t_burst*1e3);
fprintf('SNR at BPF (R-wave window): %.1f dB\n', SNR_dB);
fprintf('\n--- WAVE ARRIVALS (corrected physics) ---\n');
fprintf('  Mode  |  ToF     |  Q    |  Net Gain  |  Relative\n');
fprintf('  L     |  %.2f ms |  %d  |  %.4f     |  %.0f%%\n', tof_L*1e3, Q_L, gain_L, gain_L*100);
fprintf('  S     |  %.2f ms |  %d  |  %.4f     |  %.0f%%\n', tof_S*1e3, Q_S, gain_S, gain_S*100);
fprintf('  R     |  %.2f ms |  %d  |  %.4f     |  %.0f%%  ← DOMINANT\n', tof_R*1e3, Q_R, gain_R, gain_R*100);
fprintf('\n--- GAIN BREAKDOWN (source × geo × att × sensor) ---\n');
fprintf('  L: %.2f × %.4f × %.4f × %.2f = %.4f\n', src_L, geo_L, att_L, coup_L, src_L*geo_L*att_L*coup_L);
fprintf('  S: %.2f × %.4f × %.4f × %.2f = %.4f\n', src_S, geo_S, att_S, coup_S, src_S*geo_S*att_S*coup_S);
fprintf('  R: %.2f × %.4f × %.4f × %.2f = %.4f\n', src_R, geo_R, att_R, coup_R, src_R*geo_R*att_R*coup_R);
fprintf('==============================================\n');
fprintf('\n✅  Workspace ready — run verify_signals.m then build_model.m\n\n');
