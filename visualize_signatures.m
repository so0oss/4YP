% Visualize FFT Signatures Across Appliances
% Loads fft_results_full.mat and creates comparison plots to identify signatures

clear; close all; clc;

%% ========== CONFIGURATION ==========
fft_dir = 'fft_analysis';
results_file = fullfile(fft_dir, 'fft_results_full.mat');

% Frequency range for detailed analysis
freq_min = 0;
freq_max = 5000;  % Focus on 0-5 kHz (adjust as needed)

% ON/OFF detection (assumes naming convention in folder names)
% e.g., 'Kettle_ON', 'Kettle_OFF' or '...on...', '...off...'
detect_on_off = true;

%% ========== LOAD DATA ==========
if ~exist(results_file, 'file')
    error('fft_results_full.mat not found! Run the enhanced FFT analysis first.');
end

fprintf('Loading FFT results...\n');
load(results_file, 'all_results');

% Extract appliance data
appliances = {};
for i = 1:length(all_results)
    if ~isempty(all_results{i})
        appliances{end+1} = all_results{i};
    end
end

fprintf('Loaded %d appliances\n', length(appliances));
for i = 1:length(appliances)
    fprintf('  %s (%d files)\n', appliances{i}.name, length(appliances{i}.files));
end
fprintf('\n');

%% ========== FIGURE 1: OVERLAY ALL APPLIANCES - AVERAGE SPECTRA ==========
fprintf('Creating overlay plot...\n');

figure('Position', [100, 100, 1600, 900], 'Name', 'FFT Overlay Comparison');

% Subplot 1: Full frequency range
subplot(2, 2, 1);
hold on; grid on;
colors = lines(length(appliances));

for i = 1:length(appliances)
    if isfield(appliances{i}, 'avg_spectrum')
        freq = appliances{i}.frequencies;
        mag = appliances{i}.avg_spectrum;
        
        plot(freq, 20*log10(mag), 'LineWidth', 2.5, 'Color', colors(i,:), ...
             'DisplayName', strrep(appliances{i}.name, '_', ' '));
    end
end

xlabel('Frequency (Hz)', 'FontSize', 12, 'FontWeight', 'bold');
ylabel('Magnitude (dB)', 'FontSize', 12, 'FontWeight', 'bold');
title('All Appliances - Average FFT Spectra', 'FontSize', 14, 'FontWeight', 'bold');
legend('Location', 'best', 'FontSize', 9);
xlim([freq_min freq_max]);
set(gca, 'FontSize', 10);

% Subplot 2: Zoomed to 0-1 kHz
subplot(2, 2, 2);
hold on; grid on;

for i = 1:length(appliances)
    if isfield(appliances{i}, 'avg_spectrum')
        freq = appliances{i}.frequencies;
        mag = appliances{i}.avg_spectrum;
        idx = freq <= 1000;
        
        plot(freq(idx), 20*log10(mag(idx)), 'LineWidth', 2.5, 'Color', colors(i,:), ...
             'DisplayName', strrep(appliances{i}.name, '_', ' '));
    end
end

xlabel('Frequency (Hz)', 'FontSize', 12, 'FontWeight', 'bold');
ylabel('Magnitude (dB)', 'FontSize', 12, 'FontWeight', 'bold');
title('Low Frequency Detail (0-1 kHz)', 'FontSize', 14, 'FontWeight', 'bold');
legend('Location', 'best', 'FontSize', 9);
xlim([0 1000]);
set(gca, 'FontSize', 10);

% Subplot 3: Zoomed to 1-3 kHz
subplot(2, 2, 3);
hold on; grid on;

for i = 1:length(appliances)
    if isfield(appliances{i}, 'avg_spectrum')
        freq = appliances{i}.frequencies;
        mag = appliances{i}.avg_spectrum;
        idx = freq >= 1000 & freq <= 3000;
        
        plot(freq(idx), 20*log10(mag(idx)), 'LineWidth', 2.5, 'Color', colors(i,:), ...
             'DisplayName', strrep(appliances{i}.name, '_', ' '));
    end
end

xlabel('Frequency (Hz)', 'FontSize', 12, 'FontWeight', 'bold');
ylabel('Magnitude (dB)', 'FontSize', 12, 'FontWeight', 'bold');
title('Mid Frequency Detail (1-3 kHz)', 'FontSize', 14, 'FontWeight', 'bold');
legend('Location', 'best', 'FontSize', 9);
xlim([1000 3000]);
set(gca, 'FontSize', 10);

% Subplot 4: Linear scale overlay
subplot(2, 2, 4);
hold on; grid on;

for i = 1:length(appliances)
    if isfield(appliances{i}, 'avg_spectrum')
        freq = appliances{i}.frequencies;
        mag = appliances{i}.avg_spectrum;
        
        plot(freq, mag, 'LineWidth', 2.5, 'Color', colors(i,:), ...
             'DisplayName', strrep(appliances{i}.name, '_', ' '));
    end
end

xlabel('Frequency (Hz)', 'FontSize', 12, 'FontWeight', 'bold');
ylabel('Magnitude (Linear)', 'FontSize', 12, 'FontWeight', 'bold');
title('Linear Scale Comparison', 'FontSize', 14, 'FontWeight', 'bold');
legend('Location', 'best', 'FontSize', 9);
xlim([freq_min freq_max]);
set(gca, 'FontSize', 10);

sgtitle('Appliance FFT Signature Comparison', 'FontSize', 16, 'FontWeight', 'bold');

% Save figure
saveas(gcf, fullfile(fft_dir, 'comparison_overlay.png'));
saveas(gcf, fullfile(fft_dir, 'comparison_overlay.fig'));

%% ========== FIGURE 2: ON vs OFF COMPARISON ==========
if detect_on_off
    fprintf('Creating ON vs OFF comparison...\n');
    
    % Find ON/OFF pairs
    devices = struct();
    for i = 1:length(appliances)
        name = appliances{i}.name;
        
        % Detect ON/OFF in name
        if contains(lower(name), {'on', '_on'})
            device = strrep(strrep(lower(name), '_on', ''), 'on', '');
            device = strrep(device, '__', '_');
            if ~isfield(devices, device)
                devices.(device) = struct();
            end
            devices.(device).on = appliances{i};
            devices.(device).on_idx = i;
        elseif contains(lower(name), {'off', '_off'})
            device = strrep(strrep(lower(name), '_off', ''), 'off', '');
            device = strrep(device, '__', '_');
            if ~isfield(devices, device)
                devices.(device) = struct();
            end
            devices.(device).off = appliances{i};
            devices.(device).off_idx = i;
        end
    end
    
    device_names = fieldnames(devices);
    valid_devices = {};
    
    % Filter to only complete pairs
    for i = 1:length(device_names)
        if isfield(devices.(device_names{i}), 'on') && ...
           isfield(devices.(device_names{i}), 'off')
            valid_devices{end+1} = device_names{i};
        end
    end
    
    if ~isempty(valid_devices)
        figure('Position', [100, 100, 1600, 900], 'Name', 'ON vs OFF Comparison');
        
        num_devices = length(valid_devices);
        rows = ceil(num_devices / 2);
        cols = min(2, num_devices);
        
        for i = 1:length(valid_devices)
            device = valid_devices{i};
            
            subplot(rows, cols, i);
            hold on; grid on;
            
            % Get ON and OFF data
            on_data = devices.(device).on;
            off_data = devices.(device).off;
            
            if isfield(on_data, 'avg_spectrum') && isfield(off_data, 'avg_spectrum')
                freq = on_data.frequencies;
                mag_on = on_data.avg_spectrum;
                mag_off = off_data.avg_spectrum;
                
                idx = freq >= freq_min & freq <= freq_max;
                
                plot(freq(idx), 20*log10(mag_on(idx)), 'b-', 'LineWidth', 3, ...
                     'DisplayName', 'ON State');
                plot(freq(idx), 20*log10(mag_off(idx)), 'r--', 'LineWidth', 2.5, ...
                     'DisplayName', 'OFF State');
                
                xlabel('Frequency (Hz)', 'FontSize', 11);
                ylabel('Magnitude (dB)', 'FontSize', 11);
                title(strrep(device, '_', ' '), 'FontSize', 13, 'FontWeight', 'bold');
                legend('Location', 'best', 'FontSize', 10);
            end
        end
        
        sgtitle('ON vs OFF State Comparison', 'FontSize', 16, 'FontWeight', 'bold');
        
        saveas(gcf, fullfile(fft_dir, 'comparison_on_off.png'));
        saveas(gcf, fullfile(fft_dir, 'comparison_on_off.fig'));
    end
end

%% ========== FIGURE 3: DIFFERENCE SPECTRA (SIGNATURE IDENTIFICATION) ==========
if detect_on_off && ~isempty(valid_devices)
    fprintf('Creating difference spectra...\n');
    
    figure('Position', [100, 100, 1600, 900], 'Name', 'Signature Frequencies');
    
    % Subplot 1: All differences overlaid
    subplot(2, 2, [1 2]);
    hold on; grid on;
    
    signature_data = struct();
    
    for i = 1:length(valid_devices)
        device = valid_devices{i};
        on_data = devices.(device).on;
        off_data = devices.(device).off;
        
        if isfield(on_data, 'avg_spectrum') && isfield(off_data, 'avg_spectrum')
            freq = on_data.frequencies;
            diff = on_data.avg_spectrum - off_data.avg_spectrum;
            
            idx = freq >= freq_min & freq <= freq_max;
            
            plot(freq(idx), diff(idx), 'LineWidth', 2.5, ...
                 'DisplayName', strrep(device, '_', ' '));
            
            % Store for peak analysis
            signature_data.(device).freq = freq(idx);
            signature_data.(device).diff = diff(idx);
        end
    end
    
    xlabel('Frequency (Hz)', 'FontSize', 12, 'FontWeight', 'bold');
    ylabel('Magnitude Difference (ON - OFF)', 'FontSize', 12, 'FontWeight', 'bold');
    title('Signature Frequencies (ON - OFF Difference)', 'FontSize', 14, 'FontWeight', 'bold');
    legend('Location', 'best', 'FontSize', 10);
    yline(0, 'k--', 'LineWidth', 1);
    
    % Individual difference plots
    for i = 1:min(4, length(valid_devices))
        device = valid_devices{i};
        
        subplot(2, 4, 4 + i);
        hold on; grid on;
        
        if isfield(signature_data, device)
            freq = signature_data.(device).freq;
            diff = signature_data.(device).diff;
            
            plot(freq, diff, 'b-', 'LineWidth', 2);
            
            % Find and mark peaks
            [pks, locs] = findpeaks(diff, 'MinPeakProminence', std(diff)*0.5, ...
                                    'NPeaks', 5, 'SortStr', 'descend');
            
            if ~isempty(pks)
                plot(freq(locs), pks, 'ro', 'MarkerSize', 8, ...
                     'MarkerFaceColor', 'r', 'LineWidth', 2);
                
                % Label top 3 peaks
                for j = 1:min(3, length(pks))
                    text(freq(locs(j)), pks(j), sprintf('  %.0f Hz', freq(locs(j))), ...
                         'FontSize', 9, 'Color', 'r', 'FontWeight', 'bold');
                end
            end
            
            xlabel('Frequency (Hz)', 'FontSize', 10);
            ylabel('Difference', 'FontSize', 10);
            title(strrep(device, '_', ' '), 'FontSize', 12, 'FontWeight', 'bold');
            yline(0, 'k--', 'LineWidth', 0.5);
        end
    end
    
    sgtitle('Signature Frequency Identification', 'FontSize', 16, 'FontWeight', 'bold');
    
    saveas(gcf, fullfile(fft_dir, 'signature_frequencies.png'));
    saveas(gcf, fullfile(fft_dir, 'signature_frequencies.fig'));
end

%% ========== PEAK ANALYSIS AND SUMMARY ==========
fprintf('\n========== SIGNATURE FREQUENCY SUMMARY ==========\n\n');

if detect_on_off && ~isempty(valid_devices)
    % Open summary file
    fid = fopen(fullfile(fft_dir, 'signature_summary.txt'), 'w');
    fprintf(fid, 'SIGNATURE FREQUENCY ANALYSIS\n');
    fprintf(fid, '============================\n\n');
    
    for i = 1:length(valid_devices)
        device = valid_devices{i};
        
        if isfield(signature_data, device)
            freq = signature_data.(device).freq;
            diff = signature_data.(device).diff;
            
            % Find peaks
            [pks, locs] = findpeaks(diff, 'MinPeakProminence', std(diff)*0.5, ...
                                    'NPeaks', 10, 'SortStr', 'descend');
            
            % Display to console
            fprintf('%s:\n', upper(device));
            fprintf('Top Signature Frequencies:\n');
            
            % Write to file
            fprintf(fid, '%s:\n', upper(device));
            fprintf(fid, 'Top Signature Frequencies:\n');
            
            for j = 1:min(5, length(pks))
                line = sprintf('  %d. %.1f Hz (prominence: %.4f)\n', ...
                              j, freq(locs(j)), pks(j));
                fprintf('%s', line);
                fprintf(fid, '%s', line);
            end
            
            fprintf('\n');
            fprintf(fid, '\n');
        end
    end
    
    fclose(fid);
    fprintf('=================================================\n\n');
end

%% ========== EXPORT RESULTS ==========
fprintf('Saving comparison data...\n');

% Save processed comparison data
save(fullfile(fft_dir, 'signature_analysis.mat'), 'signature_data', 'devices', 'valid_devices');

fprintf('================================\n');
fprintf('Visualization Complete!\n');
fprintf('Generated files in %s:\n', fft_dir);
fprintf('  - comparison_overlay.png/fig\n');
if detect_on_off && ~isempty(valid_devices)
    fprintf('  - comparison_on_off.png/fig\n');
    fprintf('  - signature_frequencies.png/fig\n');
    fprintf('  - signature_summary.txt\n');
    fprintf('  - signature_analysis.mat\n');
end
fprintf('================================\n');
