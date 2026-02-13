% Quick FFT Comparison - Load WAV Files Directly
% Use this for quick visualization without running full FFT analysis first

clear; close all; clc;

%% ========== USER CONFIGURATION ==========
% Define your appliance folders and which files to compare
% Format: {Display_Name, folder_path, file_pattern}

appliance_configs = {
    'Kettle_ON',    './Kettle_ON',    '*.wav';
    'Kettle_OFF',   './Kettle_OFF',   '*.wav';
    'Microwave_ON', './Microwave_ON', '*.wav';
    'Microwave_OFF','./Microwave_OFF','*.wav';
    % Add more as needed
};

% Analysis settings
freq_max = 5000;        % Maximum frequency to display (Hz)
num_clips_to_avg = 5;   % Number of clips to average per appliance (use 'all' for all)

%% ========== LOAD AND PROCESS DATA ==========
fprintf('Loading and processing audio files...\n\n');

all_data = struct();

for i = 1:size(appliance_configs, 1)
    app_name = appliance_configs{i, 1};
    folder = appliance_configs{i, 2};
    pattern = appliance_configs{i, 3};
    
    if ~exist(folder, 'dir')
        fprintf('⚠ Folder not found: %s (skipping)\n', folder);
        continue;
    end
    
    % Get WAV files
    wav_files = dir(fullfile(folder, pattern));
    if isempty(wav_files)
        wav_files = dir(fullfile(folder, upper(pattern)));
    end
    
    if isempty(wav_files)
        fprintf('⚠ No WAV files found in: %s (skipping)\n', folder);
        continue;
    end
    
    fprintf('Processing: %s (%d files)\n', app_name, length(wav_files));
    
    % Determine how many to process
    if ischar(num_clips_to_avg) && strcmpi(num_clips_to_avg, 'all')
        num_to_process = length(wav_files);
    else
        num_to_process = min(num_clips_to_avg, length(wav_files));
    end
    
    % Storage for spectra
    spectra_collection = [];
    common_fs = 0;
    
    % Process files
    for j = 1:num_to_process
        wav_file = fullfile(folder, wav_files(j).name);
        
        try
            % Read audio
            [y, Fs] = audioread(wav_file);
            
            % Convert to mono
            if size(y, 2) > 1
                y = mean(y, 2);
            end
            
            % Check sampling rate consistency
            if common_fs == 0
                common_fs = Fs;
            elseif Fs ~= common_fs
                fprintf('  ⚠ Skipping %s (different sampling rate)\n', wav_files(j).name);
                continue;
            end
            
            % Perform FFT
            N = length(y);
            Y = fft(y);
            
            % Get single-sided spectrum
            P2 = abs(Y/N);
            P1 = P2(1:N/2+1);
            P1(2:end-1) = 2*P1(2:end-1);
            f = Fs*(0:(N/2))/N;
            
            % Accumulate
            if isempty(spectra_collection)
                spectra_collection = P1;
            else
                if length(P1) == size(spectra_collection, 1)
                    spectra_collection = [spectra_collection, P1];
                end
            end
            
            fprintf('  ✓ %s\n', wav_files(j).name);
            
        catch ME
            fprintf('  ✗ Error: %s - %s\n', wav_files(j).name, ME.message);
        end
    end
    
    % Calculate average and store
    if ~isempty(spectra_collection)
        all_data.(app_name).frequencies = f;
        all_data.(app_name).avg_spectrum = mean(spectra_collection, 2);
        all_data.(app_name).std_spectrum = std(spectra_collection, 0, 2);
        all_data.(app_name).num_clips = size(spectra_collection, 2);
        all_data.(app_name).sampling_rate = common_fs;
        
        fprintf('  → Averaged %d clips\n\n', size(spectra_collection, 2));
    else
        fprintf('  ⚠ No valid data collected\n\n');
    end
end

%% ========== VISUALIZATION 1: OVERLAY ALL ==========
fprintf('Creating visualizations...\n');

app_names = fieldnames(all_data);
if isempty(app_names)
    error('No data loaded! Check your folder paths and file patterns.');
end

figure('Position', [50, 50, 1800, 1000], 'Name', 'Quick FFT Comparison');

% Subplot 1: Full range (0-5kHz)
subplot(2, 3, 1);
hold on; grid on;
colors = lines(length(app_names));

for i = 1:length(app_names)
    freq = all_data.(app_names{i}).frequencies;
    mag = all_data.(app_names{i}).avg_spectrum;
    
    idx = freq <= freq_max;
    plot(freq(idx), 20*log10(mag(idx)), 'LineWidth', 2.5, ...
         'Color', colors(i,:), 'DisplayName', strrep(app_names{i}, '_', ' '));
end

xlabel('Frequency (Hz)', 'FontWeight', 'bold');
ylabel('Magnitude (dB)', 'FontWeight', 'bold');
title('Full Spectrum (0-5 kHz)', 'FontWeight', 'bold', 'FontSize', 13);
legend('Location', 'best', 'FontSize', 9);
xlim([0 freq_max]);

% Subplot 2: Low freq (0-500 Hz)
subplot(2, 3, 2);
hold on; grid on;

for i = 1:length(app_names)
    freq = all_data.(app_names{i}).frequencies;
    mag = all_data.(app_names{i}).avg_spectrum;
    
    idx = freq <= 500;
    plot(freq(idx), 20*log10(mag(idx)), 'LineWidth', 2.5, ...
         'Color', colors(i,:), 'DisplayName', strrep(app_names{i}, '_', ' '));
end

xlabel('Frequency (Hz)', 'FontWeight', 'bold');
ylabel('Magnitude (dB)', 'FontWeight', 'bold');
title('Low Frequency (0-500 Hz)', 'FontWeight', 'bold', 'FontSize', 13);
legend('Location', 'best', 'FontSize', 9);
xlim([0 500]);

% Subplot 3: Mid freq (500-2000 Hz)
subplot(2, 3, 3);
hold on; grid on;

for i = 1:length(app_names)
    freq = all_data.(app_names{i}).frequencies;
    mag = all_data.(app_names{i}).avg_spectrum;
    
    idx = freq >= 500 & freq <= 2000;
    plot(freq(idx), 20*log10(mag(idx)), 'LineWidth', 2.5, ...
         'Color', colors(i,:), 'DisplayName', strrep(app_names{i}, '_', ' '));
end

xlabel('Frequency (Hz)', 'FontWeight', 'bold');
ylabel('Magnitude (dB)', 'FontWeight', 'bold');
title('Mid Frequency (500-2000 Hz)', 'FontWeight', 'bold', 'FontSize', 13);
legend('Location', 'best', 'FontSize', 9);
xlim([500 2000]);

%% ========== ON/OFF COMPARISON (if applicable) ==========
% Try to find ON/OFF pairs
on_off_pairs = {};
for i = 1:length(app_names)
    name = app_names{i};
    if contains(lower(name), {'on', '_on'})
        base = strrep(strrep(lower(name), '_on', ''), 'on', '');
        off_name = '';
        
        % Look for matching OFF
        for j = 1:length(app_names)
            if contains(lower(app_names{j}), {'off', '_off'})
                base_off = strrep(strrep(lower(app_names{j}), '_off', ''), 'off', '');
                if strcmp(base, base_off) || ...
                   strcmp(strrep(base, '_', ''), strrep(base_off, '_', ''))
                    off_name = app_names{j};
                    break;
                end
            end
        end
        
        if ~isempty(off_name)
            on_off_pairs{end+1} = {name, off_name};
        end
    end
end

if ~isempty(on_off_pairs)
    % Subplot 4-6: ON vs OFF and Differences
    for p = 1:min(3, length(on_off_pairs))
        on_name = on_off_pairs{p}{1};
        off_name = on_off_pairs{p}{2};
        
        subplot(2, 3, 3 + p);
        hold on; grid on;
        
        freq = all_data.(on_name).frequencies;
        mag_on = all_data.(on_name).avg_spectrum;
        mag_off = all_data.(off_name).avg_spectrum;
        
        idx = freq <= freq_max;
        
        % Plot ON and OFF
        plot(freq(idx), 20*log10(mag_on(idx)), 'b-', 'LineWidth', 3, ...
             'DisplayName', 'ON');
        plot(freq(idx), 20*log10(mag_off(idx)), 'r--', 'LineWidth', 2.5, ...
             'DisplayName', 'OFF');
        
        % Plot difference (scaled)
        diff = mag_on - mag_off;
        yyaxis right
        plot(freq(idx), diff(idx), 'g:', 'LineWidth', 1.5, ...
             'DisplayName', 'Difference');
        ylabel('Difference (Linear)', 'Color', 'g', 'FontWeight', 'bold');
        
        yyaxis left
        xlabel('Frequency (Hz)', 'FontWeight', 'bold');
        ylabel('Magnitude (dB)', 'FontWeight', 'bold');
        
        device_name = strrep(strrep(on_name, '_ON', ''), '_on', '');
        title(sprintf('%s - ON vs OFF', strrep(device_name, '_', ' ')), ...
              'FontWeight', 'bold', 'FontSize', 13);
        legend('Location', 'best', 'FontSize', 9);
        xlim([0 freq_max]);
    end
end

sgtitle('Quick FFT Comparison', 'FontSize', 16, 'FontWeight', 'bold');

%% ========== PEAK ANALYSIS ==========
fprintf('\n========== SIGNATURE FREQUENCIES ==========\n\n');

for p = 1:length(on_off_pairs)
    on_name = on_off_pairs{p}{1};
    off_name = on_off_pairs{p}{2};
    
    freq = all_data.(on_name).frequencies;
    diff = all_data.(on_name).avg_spectrum - all_data.(off_name).avg_spectrum;
    
    idx = freq <= freq_max;
    
    % Find peaks in difference
    [pks, locs] = findpeaks(diff(idx), 'MinPeakProminence', std(diff(idx))*0.5, ...
                            'NPeaks', 5, 'SortStr', 'descend');
    
    device_name = strrep(strrep(on_name, '_ON', ''), '_on', '');
    fprintf('%s:\n', upper(device_name));
    
    if ~isempty(pks)
        for i = 1:min(5, length(pks))
            freq_val = freq(find(freq <= freq_max, 1) + locs(i) - 1);
            fprintf('  %d. %.1f Hz (prominence: %.4f)\n', i, freq_val, pks(i));
        end
    else
        fprintf('  No significant peaks found\n');
    end
    fprintf('\n');
end

fprintf('==========================================\n');

%% ========== SAVE RESULTS ==========
fprintf('\nSaving results...\n');
save('quick_fft_comparison.mat', 'all_data', 'on_off_pairs');
saveas(gcf, 'quick_fft_comparison.png');
saveas(gcf, 'quick_fft_comparison.fig');

fprintf('Complete! Files saved:\n');
fprintf('  - quick_fft_comparison.mat\n');
fprintf('  - quick_fft_comparison.png\n');
fprintf('  - quick_fft_comparison.fig\n');
