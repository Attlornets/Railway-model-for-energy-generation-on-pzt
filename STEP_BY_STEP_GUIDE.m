%% =========================================================
%  STEP_BY_STEP_GUIDE.m  —  READ THIS FIRST
%  Complete annotated walkthrough for R2024b
%% =========================================================

%{
╔══════════════════════════════════════════════════════════════╗
║       RAIL AE MONITOR — COMPLETE BUILD SEQUENCE             ║
║       MATLAB R2024b + Simscape Electrical                    ║
╚══════════════════════════════════════════════════════════════╝

ARCHITECTURE (matches your uploaded diagram):
─────────────────────────────────────────────
  Signal Acquisition
    └─ ADC Input → Buffering Module
  
  Preprocessing  
    └─ DC Offset Removal → Anti-Aliasing Filter
       → Bandpass Filter (50–400 kHz) → Noise Reduction
  
  ┌─ FFT + Convolution #1  (post-preprocessing, always active)
  │
  Event Detection
    └─ Envelope Detection → Adaptive Threshold Detector
       → Hit Detection Logic
  
  ├─ Spectral Analysis (triggered on Hit)
  │   └─ FFT Analyzer → PSD → Dominant Frequency Estimator
  │      + Convolution #2 (post-hit confirmation)
  │
  ├─ Feature Extraction
  │   └─ Counts Above Threshold | Signal Duration
  │      | RMS Energy | Peak Amplitude
  │
  └─ Decision Layer  ← ALL features feed here
      └─ Feature Fusion → Damage Classification
         → Event Logging → CRACK FLAG (0/1)

════════════════════════════════════════════════════════════════
STEP 1: PARAMETER INITIALISATION
════════════════════════════════════════════════════════════════

  >> init_params.m          ← RUN THIS FIRST, every session

  What it sets up:
  • Fs = 2 MHz, T_sim = 10 ms
  • AE burst: 150 kHz, τ=100µs, starts at t=5ms
  • Wave modes: L(5900m/s), S(3200m/s), R(2900m/s), D=15m
  • Filter coefficients: b_aa/a_aa, b_bp/a_bp, b_nr/a_nr
  • Convolution kernel: matched to 150 kHz burst
  • All decision thresholds

════════════════════════════════════════════════════════════════
STEP 2: VERIFY SIGNALS (optional but recommended)
════════════════════════════════════════════════════════════════

  >> verify_signals.m

  You should see 6 plots:
  [1] Train vibration (slow 6.4 Hz wave)
  [2] AE burst at source (150 kHz burst starting at 5ms)
  [3] Mixed signal (noisy, train + AE)
  [4] After BPF (50–400 kHz) — only AE burst survives
  [5] FFT spectrum — peak at 150 kHz
  [6] Convolution output — spike at burst location

  ✅ Check: Conv peak > threshold (printed in Command Window)
  ⚠  If not: increase A_AE or reduce thresh_energy_AE

════════════════════════════════════════════════════════════════
STEP 3: SAVE CONVOLUTION KERNEL
════════════════════════════════════════════════════════════════

  >> save('conv_kernel.mat', 'conv_kernel')

  This file is needed by the MATLAB Function blocks inside
  FFT_Conv_1 and Spectral_Analysis subsystems.

════════════════════════════════════════════════════════════════
STEP 4: BUILD THE SIMULINK MODEL
════════════════════════════════════════════════════════════════

  >> build_model.m

  This creates RailAE_Monitor.slx with 9 subsystems.
  If any block fails to add (library path issue), see
  TROUBLESHOOTING section below.

════════════════════════════════════════════════════════════════
STEP 5: MANUAL TWEAKS IN SIMULINK (after build)
════════════════════════════════════════════════════════════════

After build_model.m runs, open the model and do these manually:

  A) SET SOLVER (Model Settings → Ctrl+E)
     • Solver type: Fixed-step
     • Solver:      ode4 (Runge-Kutta)
     • Fixed step:  Ts   (reads from workspace)
     • Stop time:   T_sim

  B) ENABLE SIGNAL LOGGING on these wires:
     (Right-click wire → Log Signal → use these names)
     • Preprocessing output         → 'filtered_signal'
     • Event_Detection output 1     → 'hit_flag'
     • Event_Detection output 2     → 'envelope'
     • Decision_Layer output 1      → 'crack_flag'
     • Decision_Layer output 2      → 'severity'

  C) CHECK MATLAB FUNCTION BLOCKS
     • Double-click FFT_Conv_1/Conv_MF_1
     • Double-click Spectral_Analysis/Conv_MF_2
     • Double-click Decision_Layer/Damage_Classifier
     • If code is empty, paste from build_model.m comments

  D) SCOPE SETTINGS (double-click Output_Scope)
     • Channel 1: crack_flag (0/1)
     • Channel 2: severity (0–3)
     • Time span: 0.01 s
     • Y-axis: -0.5 to 3.5

════════════════════════════════════════════════════════════════
STEP 6: SIMULATE
════════════════════════════════════════════════════════════════

  Option A — From MATLAB:
    >> run_and_plot.m    (runs sim + generates plots automatically)

  Option B — From Simulink:
    Press Ctrl+T  (or click green Run button)
    Then run: >> run_and_plot.m  (for analysis plots)

════════════════════════════════════════════════════════════════
STEP 7: INTERPRETING RESULTS
════════════════════════════════════════════════════════════════

  HEALTHY TRACK (no AE burst):
    crack_flag = 0 throughout
    severity   = 0 throughout
    Conv output stays below threshold

  CRACKED TRACK (AE burst at t=5ms):
    crack_flag rises to 1 at approximately t=7.5ms
    (5ms burst + 2.5ms L-wave travel + ~0ms detection latency)
    severity = 1,2, or 3 depending on conv score

  DETECTION TIMING:
    Burst origin:    5.000 ms
    L-wave arrival:  7.542 ms  (15m / 5900 m/s + 5ms)
    S-wave arrival:  9.688 ms
    R-wave arrival: 10.172 ms

════════════════════════════════════════════════════════════════
TROUBLESHOOTING
════════════════════════════════════════════════════════════════

  Q: "Cannot find block 'dsplib/...'"
  A: DSP System Toolbox library path changed in R2024b.
     Use Simulink Library Browser to find exact path:
     DSP System Toolbox → Signal Management → Buffers
     Then update the add_block() call in build_model.m

  Q: Simulation too slow
  A: Reduce Fs to 1e6 in init_params.m (re-run after)
     Or reduce T_sim to 0.005

  Q: MATLAB Function block code is empty after build
  A: The sfroot() approach needs Stateflow license.
     Workaround: double-click the block, manually paste
     the function code from the comments in build_model.m

  Q: Filter instability (output explodes)
  A: Run: fvtool(b_bp, a_bp) and check for poles outside
     unit circle. If unstable, switch to second-order sections:
     [sos,g] = tf2sos(b_bp, a_bp);
     Use 'Biquad Filter' block instead of Discrete Filter.

  Q: Buffer block output dimension mismatch
  A: Set all downstream blocks to accept [NFFT x 1] vectors.
     FFT block input size must match buffer output (NFFT).

════════════════════════════════════════════════════════════════
FILE INVENTORY
════════════════════════════════════════════════════════════════

  init_params.m        ← Run first | all parameters
  verify_signals.m     ← Pre-build signal check
  build_model.m        ← Creates RailAE_Monitor.slx
  run_and_plot.m       ← Simulate + plot crack flag
  STEP_BY_STEP_GUIDE.m ← This file

  Generated by build_model.m:
    RailAE_Monitor.slx  ← The Simulink model
    conv_kernel.mat     ← Matched filter kernel (save manually)

%}

fprintf('Read the comments in this file for the full build guide.\n');
fprintf('Start with:  >> init_params\n');
