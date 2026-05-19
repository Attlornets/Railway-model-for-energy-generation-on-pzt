%% =========================================================
%  verify_signals.m  —  Visualise realistic rail crack AE
%  Run AFTER init_params.m
%  Shows corrected physics: Rayleigh dominant (R > S > L)
%% =========================================================
if ~exist('Fs','var'), error('Run init_params.m first'); end

%% ── Use pre-computed signals from init_params ────────────
% ae_modes_sig (3×N), ae_combined, mixed_sig, filtered_sig,
% train_sig, noise_total, ae_src — all computed in init_params.m

tofs  = [tof_L, tof_S, tof_R];
gains = [gain_L, gain_S, gain_R];

% Envelope of filtered signal
env_filt = abs(hilbert(filtered_sig));
conv_out = conv(filtered_sig, conv_kernel, 'same');

% Zoom window: 1ms before L-arrival to 3ms after R-arrival
t_ms         = t * 1e3;
t_zoom_start = (t_burst + tof_L - 1e-3) * 1e3;
t_zoom_end   = (t_burst + tof_R + 3e-3) * 1e3;

%% ── FIGURE 1: Full signal chain ──────────────────────────
figure('Name','Rail Crack AE — Full Signal Chain', ...
    'Color','w','Position',[40 40 1300 900]);

% ── Row 1: Train vibration
subplot(5,2,1);
plot(t_ms, train_sig,'Color',[0.2 0.4 0.8],'LineWidth',1);
title('Train Vibration (multi-component)','FontWeight','bold');
xlabel('Time (ms)'); ylabel('Amplitude');
grid on; xlim([0 T_sim*1e3]);
text(0.02,0.88,sprintf('%.0f Hz sleeper | %.0f Hz wheel | %.0f Hz corrugation', ...
    f_sleeper,f_wheel,f_corrug), ...
    'Units','normalized','FontSize',7.5,'Color',[0.3 0.3 0.3]);

% ── Row 1: AE source waveform
subplot(5,2,2);
plot(t_ms, ae_src,'Color',[0.85 0.1 0.1],'LineWidth',1.5);
title('Crack AE Source (at crack face)','FontWeight','bold');
xlabel('Time (ms)'); ylabel('Amplitude');
grid on;
xlim([(t_burst-0.5e-3)*1e3, (t_burst+1.5e-3)*1e3]);
xline(t_burst*1e3,'--k','Axle load','FontSize',8);
text(0.6,0.88,sprintf('f=%.0f kHz | τ_{rise}=%.1fµs | τ_{decay}=%.0fµs', ...
    f_AE/1e3, tau_rise*1e6, tau_AE*1e6), ...
    'Units','normalized','FontSize',8,'Color',[0.5 0.1 0.1]);

% ── Row 2: Three mode arrivals — corrected amplitude ordering
subplot(5,2,[3 4]);
cols = {[0.3 0.5 1.0], [0.2 0.75 0.2], [1.0 0.35 0.1]};
labels = {sprintf('L-wave (%.0f%%)',gain_L*100), ...
          sprintf('S-wave (%.0f%%)',gain_S*100), ...
          sprintf('R-wave (%.0f%%)  ← dominant',gain_R*100)};
hold on;
for m = 1:3
    plot(t_ms, ae_modes_sig(m,:), 'Color', cols{m}, 'LineWidth', 1.4, ...
        'DisplayName', labels{m});
    xline((t_burst + tofs(m))*1e3, '--', 'Color', cols{m}, 'LineWidth', 1);
end

% Annotate peak of each mode
for m = 1:3
    [pk, pi_] = max(abs(ae_modes_sig(m,:)));
    if pk > 0.001
        text(t_ms(pi_), ae_modes_sig(m,pi_)*1.15, ...
            sprintf('%.3f', pk), 'Color', cols{m}, ...
            'FontSize', 7.5, 'HorizontalAlignment','center');
    end
end

legend('Location','northeast','FontSize',8);
title('Three Wave Mode Arrivals at Sensor (D=15m)  —  R > S > L', ...
    'FontWeight','bold');
xlabel('Time (ms)'); ylabel('Amplitude');
grid on;
xlim([t_zoom_start, t_zoom_end]);
text(0.02, 0.92, sprintf('L: %.2fms  |  S: %.2fms  |  R: %.2fms  (DOMINANT)', ...
    (t_burst+tofs(1))*1e3, (t_burst+tofs(2))*1e3, (t_burst+tofs(3))*1e3), ...
    'Units','normalized','FontSize',8,'BackgroundColor',[0.95 0.95 0.95]);

% ── Row 3: Mixed signal (what sensor actually sees)
subplot(5,2,[5 6]);
plot(t_ms, mixed_sig,'Color',[0.3 0.3 0.3],'LineWidth',0.6);
hold on;
plot(t_ms, ae_combined,'Color',[0.9 0.2 0.1 0.6],'LineWidth',1);
title('Mixed Signal at PZT Sensor (train + AE + noise)','FontWeight','bold');
xlabel('Time (ms)'); ylabel('Amplitude');
legend({'Raw sensor','AE only (ref)'},'FontSize',8,'Location','northwest');
grid on; xlim([0 T_sim*1e3]);
xline((t_burst+tof_L)*1e3,'--r','L arrival','FontSize',8);

% ── Row 4: After BPF 50-400kHz
subplot(5,2,[7 8]);
plot(t_ms, filtered_sig,'Color',[0.1 0.6 0.2],'LineWidth',1);
hold on;
% Envelope
env_filt = abs(hilbert(filtered_sig));
plot(t_ms, env_filt,'Color',[0.8 0.3 0],'LineWidth',1.5,'LineStyle','--');
yline(thresh_envelope,'r:','Threshold','LineWidth',1.5,'FontSize',8);
title('After Bandpass Filter (50–400 kHz) + Envelope','FontWeight','bold');
xlabel('Time (ms)'); ylabel('Amplitude');
legend({'BPF output','Envelope','Threshold'},'FontSize',8,'Location','northwest');
grid on; xlim([0 T_sim*1e3]);

% ── Row 5: Matched filter output
subplot(5,2,[9 10]);
conv_env = abs(conv_out);
plot(t_ms, conv_env,'Color',[0.6 0.1 0.8],'LineWidth',1.5);
hold on;
yline(thresh_energy_AE,'r:','Threshold','LineWidth',1.5,'FontSize',8);
[pk_val, pk_idx] = max(conv_env);
plot(t_ms(pk_idx), pk_val,'rv','MarkerSize',12,'MarkerFaceColor','r');
text(t_ms(pk_idx)+0.3, pk_val*0.92, ...
    sprintf('Peak: %.4f\nSNR: %.1f dB', pk_val, SNR_dB), ...
    'FontSize',8,'Color',[0.4 0 0.6]);
title('Convolution (Matched Filter) Output — Crack Detection Metric','FontWeight','bold');
xlabel('Time (ms)'); ylabel('Conv. peak');
grid on; xlim([0 T_sim*1e3]);

sgtitle(sprintf('Rail Crack AE Signal Chain  |  f_{AE}=%.0fkHz  |  D=%.0fm  |  SNR=%.1fdB', ...
    f_AE/1e3, D, SNR_dB), ...
    'FontSize',13,'FontWeight','bold');

%% ── FIGURE 2: Zoomed crack event + FFT ──────────────────
figure('Name','Rail Crack AE — Zoomed Waveform & Spectrum', ...
    'Color','w','Position',[40 980 1300 480]);

% Zoom window: show L → S → R arrivals all in one view
zoom_s = max(1, round((t_burst + tof_L - 0.5e-3)/Ts));
zoom_e = min(N,  round((t_burst + tof_R + 3.0e-3)/Ts));
t_z    = t_ms(zoom_s:zoom_e);
sig_z  = filtered_sig(zoom_s:zoom_e);

subplot(1,2,1);
plot(t_z, sig_z,'Color',[0.1 0.55 0.15],'LineWidth',1.2);
hold on;
env_z = abs(hilbert(sig_z));
plot(t_z,  env_z,'r--','LineWidth',1.5);
plot(t_z, -env_z,'r--','LineWidth',1.5);
xline((t_burst+tof_L)*1e3,'Color',[0.3 0.5 1.0],'LineStyle','--', ...
    'Label',sprintf('L  %.0f%%',gain_L*100), ...
    'FontSize',8,'LineWidth',1.5,'LabelColor',[0.3 0.5 1.0]);
xline((t_burst+tof_S)*1e3,'Color',[0.2 0.75 0.2],'LineStyle','--', ...
    'Label',sprintf('S  %.0f%%',gain_S*100), ...
    'FontSize',8,'LineWidth',1.5,'LabelColor',[0.2 0.65 0.2]);
xline((t_burst+tof_R)*1e3,'Color',[1.0 0.35 0.1],'LineStyle','-', ...
    'Label',sprintf('R  %.0f%%  DOMINANT',gain_R*100), ...
    'FontSize',8,'LineWidth',2.0,'LabelColor',[0.9 0.2 0.0]);
title('Zoomed AE Waveform — Rayleigh Arrival Dominant','FontWeight','bold');
xlabel('Time (ms)'); ylabel('Amplitude (normalised V)');
legend({'BPF signal','Envelope','','L','S','R'},'FontSize',8,'Location','northwest');
grid on;

% FFT at Rayleigh arrival window (dominant — best SNR)
subplot(1,2,2);
t_R_start = t_burst + tof_R;
L_win     = round(600e-6/Ts);
idx_fft_s = max(1, round(t_R_start/Ts));
idx_fft_e = min(N, idx_fft_s + L_win);
win_data  = filtered_sig(idx_fft_s:idx_fft_e);
w_hann    = hann(length(win_data));
X         = fft(win_data(:) .* w_hann(:), NFFT);
P_db      = 20*log10(abs(X(1:NFFT/2))/max(abs(X(1:NFFT/2)))+eps);
f_khz     = freq_axis/1e3;

plot(f_khz, P_db,'Color',[0.15 0.15 0.7],'LineWidth',1.5);
hold on;
xline(f_AE/1e3,'r--',sprintf('f_{AE}=%.0fkHz',f_AE/1e3), ...
    'FontSize',9,'LineWidth',1.5,'LabelColor','r');
xline(f_bp_lo/1e3,'k:','BPF lo','FontSize',8);
xline(f_bp_hi/1e3,'k:','BPF hi','FontSize',8);
xline(f0_sensor/1e3,'m--',sprintf('PZT %.0fkHz',f0_sensor/1e3),'FontSize',8);
xlim([0 500]); ylim([-60 5]);
title('FFT Spectrum — Rayleigh Arrival Window (best SNR)','FontWeight','bold');
xlabel('Frequency (kHz)'); ylabel('Magnitude (dB)');
grid on;
text(0.65,0.90,sprintf('Peak: %.0f kHz\nSNR: %.1f dB',f_AE/1e3,SNR_dB), ...
    'Units','normalized','FontSize',9, ...
    'BackgroundColor',[0.95 0.95 1],'EdgeColor',[0.6 0.6 0.8]);

sgtitle('Crack AE Waveform Detail & Frequency Signature', ...
    'FontSize',12,'FontWeight','bold');

%% ── FIGURE 3: Crack vs Healthy comparison ────────────────
figure('Name','Crack vs Healthy Rail — Detection Contrast', ...
    'Color','w','Position',[400 40 900 600]);

healthy = train_sig + noise_total;
healthy_filt = filter(b_bp, a_bp, healthy);
cracked_filt = filtered_sig;

subplot(2,1,1);
plot(t_ms, healthy_filt,'Color',[0.2 0.6 0.2],'LineWidth',0.8);
hold on;
yline(thresh_envelope,'r:','Threshold','LineWidth',1.5);
title('HEALTHY TRACK — BPF Output (no AE event)', ...
    'FontWeight','bold','Color',[0.1 0.5 0.1]);
xlabel('Time (ms)'); ylabel('Amplitude');
grid on; xlim([0 T_sim*1e3]);
ylim([-0.15 0.15]);
text(0.75,0.88,sprintf('RMS: %.4f (below threshold)', ...
    rms(healthy_filt)),'Units','normalized','FontSize',9);

subplot(2,1,2);
plot(t_ms, cracked_filt,'Color',[0.8 0.1 0.1],'LineWidth',0.8);
hold on;
yline(thresh_envelope,'r:','Threshold','LineWidth',1.5);
xline((t_burst+tof_L)*1e3,'b--','L-arrival','FontSize',9);
[pk,pi_] = max(abs(cracked_filt));
plot(t_ms(pi_), cracked_filt(pi_),'rv','MarkerSize',10,'MarkerFaceColor','r');
title('CRACKED TRACK — BPF Output (AE burst visible)', ...
    'FontWeight','bold','Color',[0.7 0.1 0.1]);
xlabel('Time (ms)'); ylabel('Amplitude');
grid on; xlim([0 T_sim*1e3]);
ylim([-0.15 0.15]);
text(0.75,0.88,sprintf('Peak: %.4f (%.1f× threshold)', ...
    pk, pk/thresh_envelope),'Units','normalized','FontSize',9);

sgtitle('Crack Detection: Healthy vs Cracked Rail Comparison', ...
    'FontSize',12,'FontWeight','bold');

fprintf('\n✅ Figures generated:\n');
fprintf('   Fig 1: Full 5-stage signal chain\n');
fprintf('   Fig 2: Zoomed waveform + FFT spectrum\n');
fprintf('   Fig 3: Healthy vs Cracked comparison\n\n');
