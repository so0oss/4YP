% Ultra-Simple Signature Finder
% Very lenient thresholds - will find signatures in any data
% Good for initial exploration

clear; close all; clc;

fprintf('═══════════════════════════════════════════════════════════\n');
fprintf('ULTRA-SIMPLE SIGNATURE FINDER\n');
fprintf('(Very lenient - finds peaks in any data)\n');
fprintf('═══════════════════════════════════════════════════════════\n\n');

%% LOAD DATA
fft_dir = 'fft_analysis';
results_file = fullfile(fft_dir, 'fft_results_full.mat');

if ~exist(results_file, 'file')
    error('fft_results_full.mat not found! Run fft_analysis_enhanced.m first.');
end

load(results_file, 'all_results');

% Get appliances
appliances = {};
for i = 1:length(all_results)
    if ~isempty(all_results{i}) && isfield(all_results{i}, 'files')
        if isfield(all_results{i}.files, 'full_spectrum')
            appliances{end+1} = all_results{i};
        end
    end
end

fprintf('Found %d appliances\n\n', length(appliances));

%% SETTINGS
num_peaks = 10;  % Get top 10 frequencies
freq_min = 20;
freq_max = 5000;

%% ANALYZE EACH APPLIANCE
results = struct();

for a = 1:length(appliances)
    app = appliances{a};
    name = app.name;
    
    fprintf('─────────────────────────────────────────\n');
    fprintf('%s\n', upper(strrep(name, '_', ' ')));
    fprintf('─────────────────────────────────────────\n');
    
    % Get average spectrum
    if isfield(app, 'avg_spectrum')
        spec = app.avg_spectrum;
        freq = app.frequencies;
    else
        fprintf('No average spectrum found, skipping...\n\n');
        continue;
    end
    
    % Filter frequency range
    idx = freq >= freq_min & freq <= freq_max;
    freq = freq(idx);
    spec = spec(idx);
    
    % Convert to dB
    spec_db = 20 * log10(spec);
    
    % VERY SIMPLE: Just find the N highest values
    [sorted_vals, sorted_idx] = sort(spec_db, 'descend');
    
    % Get top N peaks
    top_freqs = freq(sorted_idx(1:num_peaks));
    top_vals = sorted_vals(1:num_peaks);
    
    % Store
    store_name = matlab.lang.makeValidName(name);
    results.(store_name).frequencies = top_freqs;
    results.(store_name).magnitudes_db = top_vals;
    results.(store_name).original_name = name;
    
    % Check harmonics
    results.(store_name).is_harmonic = false(num_peaks, 1);
    results.(store_name).fundamental = zeros(num_peaks, 1);
    
    for i = 1:num_peaks
        f = top_freqs(i);
        % Check 50 Hz
        if abs(f - round(f/50)*50) < 5
            results.(store_name).is_harmonic(i) = true;
            results.(store_name).fundamental(i) = 50;
        % Check 60 Hz
        elseif abs(f - round(f/60)*60) < 5
            results.(store_name).is_harmonic(i) = true;
            results.(store_name).fundamental(i) = 60;
        end
    end
    
    % Display top 5
    fprintf('\nTop 5 Frequencies:\n');
    for i = 1:5
        fprintf('%d. %.1f Hz  (%.1f dB)', i, top_freqs(i), top_vals(i));
        if results.(store_name).is_harmonic(i)
            harm_n = round(top_freqs(i) / results.(store_name).fundamental(i));
            fprintf('  [%dth of %.0f Hz]', harm_n, results.(store_name).fundamental(i));
        end
        fprintf('\n');
    end
    fprintf('\n');
end

%% SAVE RESULTS
save(fullfile(fft_dir, 'ultra_simple_signatures.mat'), 'results');

% Text report
fid = fopen(fullfile(fft_dir, 'ULTRA_SIMPLE_SIGNATURES.txt'), 'w');
fprintf(fid, '═══════════════════════════════════════════════════════\n');
fprintf(fid, 'ULTRA-SIMPLE SIGNATURE ANALYSIS\n');
fprintf(fid, '═══════════════════════════════════════════════════════\n\n');

device_names = fieldnames(results);
for d = 1:length(device_names)
    device = device_names{d};
    
    fprintf(fid, '─────────────────────────────────────────\n');
    fprintf(fid, '%s\n', upper(strrep(results.(device).original_name, '_', ' ')));
    fprintf(fid, '─────────────────────────────────────────\n\n');
    
    for i = 1:min(10, length(results.(device).frequencies))
        fprintf(fid, '%2d. %7.1f Hz  (%6.1f dB)', ...
                i, results.(device).frequencies(i), ...
                results.(device).magnitudes_db(i));
        
        if results.(device).is_harmonic(i)
            harm_n = round(results.(device).frequencies(i) / ...
                          results.(device).fundamental(i));
            fprintf(fid, '  [%dth harmonic of %.0f Hz]', ...
                    harm_n, results.(device).fundamental(i));
        end
        fprintf(fid, '\n');
    end
    fprintf(fid, '\n');
end

fclose(fid);

fprintf('═══════════════════════════════════════════════════════════\n');
fprintf('Results saved:\n');
fprintf('  • ultra_simple_signatures.mat\n');
fprintf('  • ULTRA_SIMPLE_SIGNATURES.txt\n');
fprintf('═══════════════════════════════════════════════════════════\n\n');

%% VISUALIZATION
fprintf('Creating visualization...\n');

num_apps = length(device_names);
rows = ceil(num_apps / 2);
cols = min(2, num_apps);

figure('Position', [100, 100, 1400, 800], 'Name', 'Ultra-Simple Signatures');

for d = 1:num_apps
    device = device_names{d};
    
    % Find original appliance data
    app_data = [];
    for i = 1:length(appliances)
        if strcmp(appliances{i}.name, results.(device).original_name)
            app_data = appliances{i};
            break;
        end
    end
    
    if isempty(app_data)
        continue;
    end
    
    subplot(rows, cols, d);
    hold on; grid on;
    
    % Plot spectrum
    freq = app_data.frequencies;
    spec = app_data.avg_spectrum;
    idx = freq >= freq_min & freq <= freq_max;
    
    plot(freq(idx), 20*log10(spec(idx)), 'b-', 'LineWidth', 1.5);
    
    % Mark top 5 peaks
    for i = 1:5
        sig_freq = results.(device).frequencies(i);
        sig_mag = results.(device).magnitudes_db(i);
        
        plot(sig_freq, sig_mag, 'ro', 'MarkerSize', 10, ...
             'MarkerFaceColor', 'r', 'LineWidth', 2);
        
        % Label
        text(sig_freq, sig_mag + 3, sprintf('%.0f', sig_freq), ...
             'FontSize', 8, 'Color', 'r', 'FontWeight', 'bold', ...
             'HorizontalAlignment', 'center');
    end
    
    xlabel('Frequency (Hz)', 'FontWeight', 'bold', 'FontSize', 10);
    ylabel('Magnitude (dB)', 'FontWeight', 'bold', 'FontSize', 10);
    title(strrep(results.(device).original_name, '_', ' '), ...
          'FontSize', 11, 'FontWeight', 'bold');
    xlim([freq_min freq_max]);
end

sgtitle('Top Frequencies for Each Appliance', 'FontSize', 14, 'FontWeight', 'bold');

saveas(gcf, fullfile(fft_dir, 'ultra_simple_signatures.png'));
saveas(gcf, fullfile(fft_dir, 'ultra_simple_signatures.fig'));

fprintf('  • ultra_simple_signatures.png\n');
fprintf('  • ultra_simple_signatures.fig\n\n');

fprintf('═══════════════════════════════════════════════════════════\n');
fprintf('COMPLETE!\n');
fprintf('═══════════════════════════════════════════════════════════\n');
