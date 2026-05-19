%% =========================================================
%  run_and_plot.m  —  v3  (R2024b clean, no fixed-point)
%  Run AFTER: init_params.m  then  build_model.m
%% =========================================================
% Clear any cached old version of this file
clear functions; %#ok

mdl = 'RailAE_Monitor';

if ~bdIsLoaded(mdl)
    error('Model not loaded — run build_model.m first');
end
if ~exist('Fs','var')
    error('Workspace empty — run init_params.m first');
end

%% ── 1. Save conv kernel ──────────────────────────────────
save('conv_kernel.mat','conv_kernel');
fprintf('[1] conv_kernel.mat saved\n');

%% ── 2. Patch all blocks to double BEFORE sim ─────────────
fprintf('[2] Patching signal types to double...\n');

% All block paths that could carry non-double types
blk_list = {
    [mdl '/Preprocessing/DC_Remove']
    [mdl '/Preprocessing/AAF']
    [mdl '/Preprocessing/BPF']
    [mdl '/Preprocessing/Notch']
    [mdl '/Event_Detection/IIR_Env']
    [mdl '/Event_Detection/IIR_RMS']
    [mdl '/Feature_Extraction/Cnt_Int']
    [mdl '/Feature_Extraction/Dur_Int']
    [mdl '/Feature_Extraction/RMS_Int']
};

for i = 1:numel(blk_list)
    try
        set_param(blk_list{i},'OutDataTypeStr','double');
    catch
        % block may not have OutDataTypeStr — skip silently
    end
end

% Model-level default
try
    set_param(mdl,'DefaultUnderspecifiedDataType','double');
catch
end

% If old Quantizer block still exists, nuke its fixed-point output
qblk = [mdl '/Signal_Acquisition/ADC'];
if ~isempty(find_system(mdl,'Name','ADC','BlockType','Quantizer'))
    try
        set_param(qblk,'OutDataTypeStr','double');
        fprintf('    Quantizer output forced to double\n');
    catch e
        fprintf('    Quantizer patch: %s\n',e.message);
    end
end

save_system(mdl);
fprintf('[2] Patches applied\n');

%% ── 3. Run simulation ────────────────────────────────────
fprintf('[3] Running simulation (%.0f ms at %.1f MHz)...\n', ...
    T_sim*1e3, Fs/1e6);
tic;
try
    simOut = sim(mdl,'ReturnWorkspaceOutputs','on');
catch simErr
    fprintf('\n❌  Simulation failed:\n%s\n',simErr.message);
    fprintf('\n──────────────────────────────────────────\n');
    fprintf('MANUAL FIX (takes 30 seconds):\n');
    fprintf('  1. In Simulink open: Signal_Acquisition subsystem\n');
    fprintf('  2. Delete the Quantizer block (if present)\n');
    fprintf('  3. Connect Sum_In → UnitDly directly\n');
    fprintf('  4. Ctrl+S to save\n');
    fprintf('  5. Re-run:  run_and_plot\n');
    fprintf('──────────────────────────────────────────\n');
    return
end
fprintf('[3] Done in %.2f s\n\n', toc);

%% ── 4. Extract signals ───────────────────────────────────
crack = []; t_log = []; sev = []; t_sev = [];

% Try named logged signals first
try
    logs  = simOut.logsout;
    t_log = logs.getElement('crack_flag').Values.Time;
    crack = double(logs.getElement('crack_flag').Values.Data);
    try
        sev   = double(logs.getElement('severity').Values.Data);
        t_sev = logs.getElement('severity').Values.Time;
    catch; end
catch
    % Fall back to yout port outputs
    try
        crack = double(simOut.yout{1}.Values.Data);
        t_log = simOut.yout{1}.Values.Time;
        try
            sev   = double(simOut.yout{2}.Values.Data);
            t_sev = simOut.yout{2}.Values.Time;
        catch; end
    catch
        fprintf('⚠  No output data found.\n');
        fprintf('   Right-click the wire out of Decision_Layer\n');
        fprintf('   → Log Signal, then re-run.\n');
        return
    end
end

if isempty(crack)
    fprintf('⚠  crack_flag is empty — enable signal logging.\n');
    return
end

%% ── 5. Plot ──────────────────────────────────────────────
figure('Name','Rail AE Monitor — Results', ...
    'Color','k','Position',[80 60 1100 730]);

%% Panel 1 — Crack Flag
ax1 = subplot(3,1,1);
stairs(t_log*1e3, double(crack>0), ...
    'Color',[1 0.35 0.1],'LineWidth',2.5);
hold on;
mask   = double(crack>0);
in_evt = false; fx=[]; fy=[];
for k = 1:numel(t_log)
    if mask(k) && ~in_evt
        ev_s = t_log(k)*1e3; in_evt=true;
    elseif ~mask(k) && in_evt
        fx=[fx, ev_s,ev_s,t_log(k)*1e3,t_log(k)*1e3,NaN]; %#ok
        fy=[fy, 0,1.1,1.1,0,NaN];                          %#ok
        in_evt=false;
    end
end
if ~isempty(fx)
    fill(fx,fy,[1 0.2 0],'FaceAlpha',0.2,'EdgeColor','none');
end
set(ax1,'Color',[0.07 0.07 0.07],'XColor','w','YColor','w', ...
    'GridColor',[0.25 0.25 0.25],'FontSize',10);
grid on; ylim([-0.15 1.4]); xlim([0 T_sim*1e3]);
yticks([0 1]); yticklabels({'0  Healthy','1  CRACK'});
ylabel('Flag','Color','w','FontWeight','bold');
title('CRACK DETECTED FLAG  (0 = Healthy | 1 = Crack)', ...
    'Color',[1 0.65 0.1],'FontSize',12,'FontWeight','bold');

%% Panel 2 — Severity
ax2 = subplot(3,1,2);
if ~isempty(sev)
    cmap = [0.25 0.85 0.25; 1 0.9 0.1; 1 0.5 0; 0.95 0.1 0.1];
    for lv = 0:3
        idx = double(sev)==lv;
        if any(idx)
            scatter(t_sev(idx)*1e3, double(sev(idx)), ...
                25, cmap(lv+1,:),'filled'); hold on;
        end
    end
    legend({'None','Minor','Moderate','Severe'}, ...
        'TextColor','w','Color',[0.12 0.12 0.12], ...
        'Location','northwest','FontSize',8);
else
    text(0.5,0.5,'Log severity signal in Simulink to see this panel', ...
        'HorizontalAlignment','center','Color',[0.5 0.5 0.5], ...
        'Units','normalized','FontSize',10);
end
set(ax2,'Color',[0.07 0.07 0.07],'XColor','w','YColor','w', ...
    'GridColor',[0.25 0.25 0.25],'FontSize',10);
grid on; xlim([0 T_sim*1e3]); ylim([-0.6 3.6]);
yticks(0:3); yticklabels({'None','Minor','Moderate','Severe'});
ylabel('Severity','Color','w','FontWeight','bold');
title('Damage Severity','Color',[0.55 0.9 1],'FontSize',11);

%% Panel 3 — Timeline
ax3 = subplot(3,1,3);
expected_ms = (t_burst + tof_L)*1e3;
detected_ms = NaN;
trans = find(diff(double(crack>0))>0);
if ~isempty(trans), detected_ms = t_log(trans(1))*1e3; end

xline(t_burst*1e3,'--','Crack Origin', ...
    'Color',[0.5 0.5 1],'LineWidth',1.5,'LabelColor',[0.6 0.6 1],'FontSize',9);
hold on;
xline(expected_ms,'--','Expected (L-mode)', ...
    'Color',[1 1 0.3],'LineWidth',1.5,'LabelColor',[1 1 0.4],'FontSize',9);
if ~isnan(detected_ms)
    xline(detected_ms,'-',sprintf('Detected @ %.2f ms',detected_ms), ...
        'Color',[1 0.35 0.1],'LineWidth',2, ...
        'LabelColor',[1 0.45 0.15],'FontSize',9);
    text(min(detected_ms+0.15, T_sim*1e3*0.9), 0.55, ...
        sprintf('Latency: %.3f ms', detected_ms-expected_ms), ...
        'Color','w','FontSize',9,'BackgroundColor',[0.18 0.18 0.18]);
end
set(ax3,'Color',[0.07 0.07 0.07],'XColor','w','YColor','w', ...
    'GridColor',[0.25 0.25 0.25],'YTick',[],'FontSize',10);
grid on; xlim([0 T_sim*1e3]); ylim([0 1]);
xlabel('Time (ms)','Color','w','FontWeight','bold');
title('Detection Timeline','Color',[0.55 0.9 1],'FontSize',11);

linkaxes([ax1 ax2 ax3],'x');
sgtitle('Rail Acoustic Emission Monitor', ...
    'Color','w','FontSize',14,'FontWeight','bold');

%% ── 6. Summary ───────────────────────────────────────────
fprintf('════════════════════════════════════\n');
fprintf('         DETECTION SUMMARY          \n');
fprintf('════════════════════════════════════\n');
fprintf('  Events detected  : %d\n', sum(diff(double(crack>0))>0));
fprintf('  Expected arrival : %.3f ms\n', expected_ms);
if ~isnan(detected_ms)
    fprintf('  First detection  : %.3f ms\n', detected_ms);
    fprintf('  Latency          : %.3f ms\n', detected_ms-expected_ms);
else
    fprintf('  ⚠  NOT DETECTED\n');
    fprintf('  Try: lower thresh_adaptive in init_params.m\n');
end
fprintf('════════════════════════════════════\n');
