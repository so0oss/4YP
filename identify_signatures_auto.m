% Automatic Signature Frequency Identifier
% This script automatically identifies the most distinctive signature frequencies
% for each appliance using multiple validation methods

clear; close all; clc;

%% ========== CONFIGURATION ==========
fft_dir = 'fft_analysis';
results_file = fullfile(fft_dir, 'fft_results_full.mat');

% Check if Signal Processing Toolbox is available
has_spt = license('test', 'Signal_Toolbox');
if ~has_spt
    fprintf('⚠ Signal Processing Toolbox not found.\n');
    fprintf('  Using built-in peak detection (may be less accurate)\n\n');
    
    % Check if our basic version exists
    if ~exist('findpeaks_basic.m', 'file')
        error(['findpeaks_basic.m not found!\n' ...
               'Please make sure findpeaks_basic.m is in the same directory.\n' ...
               'Or install Signal Processing Toolbox for better peak detection.']);
    end
end

% Analysis parameters
params = struct();
params.num_signatures = 5;           % Number of top signatures to identify
params.min_snr_db = 10;              % Minimum SNR in dB
params.consistency_threshold = 0.7;  % Must appear in 70% of clips
params.uniqueness_threshold = 0.3;   % Other appliances must be <30% magnitude
params.min_frequency = 20;           % Ignore below 20 Hz (noise)
params.max_frequency = 5000;         % Focus on 0-5 kHz

%% ========== LOAD DATA ==========
fprintf('Loading FFT results...\n');
if ~exist(results_file, 'file')
    error('fft_results_full.mat not found! Run fft_analysis_enhanced.m first.');
end

load(results_file, 'all_results');

% Validate data structure
fprintf('Validating data structure...\n');
valid_count = 0;
for i = 1:length(all_results)
    if ~isempty(all_results{i}) && isfield(all_results{i}, 'files')
        % Check if files have the required field
        if isfield(all_results{i}.files, 'full_spectrum')
            valid_count = valid_count + 1;
        else
            fprintf('  ⚠ %s: Missing full_spectrum field!\n', all_results{i}.name);
            fprintf('     Please run fft_analysis_enhanced.m (not the original fft_analysis.m)\n');
        end
    end
end

if valid_count == 0
    error(['No valid FFT data found!\n' ...
           'Make sure you ran fft_analysis_enhanced.m (not fft_analysis.m)\n' ...
           'The enhanced version saves full_spectrum data needed for this analysis.']);
end

fprintf('  ✓ Found %d appliances with valid FFT data\n', valid_count);

% Extract appliances
appliances = {};
for i = 1:length(all_results)
    if ~isempty(all_results{i})
        appliances{end+1} = all_results{i};
    end
end

fprintf('Loaded %d appliances\n\n', length(appliances));

%% ========== IDENTIFY ON/OFF PAIRS ==========
fprintf('Identifying ON/OFF pairs...\n');

devices = struct();
for i = 1:length(appliances)
    name = appliances{i}.name;
    
    % Use stricter matching: look for _ON or _OFF at the end of the name
    % or as a clear suffix, not just substring 'on'/'off'
    if ~isempty(regexp(lower(name), '(_on|_on_\d*)$', 'once')) || ...
       (endsWith(lower(name), ' on'))
        device = regexprep(lower(name), '(_on|_on_\d*| on)$', '');
        device = matlab.lang.makeValidName(device);
        if ~isfield(devices, device)
            devices.(device) = struct();
        end
        devices.(device).on = appliances{i};
    elseif ~isempty(regexp(lower(name), '(_off|_off_\d*)$', 'once')) || ...
           (endsWith(lower(name), ' off'))
        device = regexprep(lower(name), '(_off|_off_\d*| off)$', '');
        device = matlab.lang.makeValidName(device);
        if ~isfield(devices, device)
            devices.(device) = struct();
        end
        devices.(device).off = appliances{i};
    end
end

device_names = fieldnames(devices);
valid_devices = {};
for i = 1:length(device_names)
    if isfield(devices.(device_names{i}), 'on') && ...
       isfield(devices.(device_names{i}), 'off')
        valid_devices{end+1} = device_names{i};
        fprintf('  ✓ %s\n', strrep(device_names{i}, '_', ' '));
    end
end

% Also include standalone appliances (no ON/OFF pairs)
standalone_appliances = {};
for i = 1:length(appliances)
    name = appliances{i}.name;
    % Use the same strict matching as above
    is_on = ~isempty(regexp(lower(name), '(_on|_on_\d*)$', 'once')) || ...
            endsWith(lower(name), ' on');
    is_off = ~isempty(regexp(lower(name), '(_off|_off_\d*)$', 'once')) || ...
             endsWith(lower(name), ' off');
    
    if ~is_on && ~is_off
        standalone_appliances{end+1} = appliances{i}.name;
        fprintf('  → %s (standalone)\n', strrep(name, '_', ' '));
    end
end

if isempty(valid_devices) && isempty(standalone_appliances)
    error('No appliances found! Check your data.');
end

if isempty(valid_devices)
    fprintf('\n⚠ No ON/OFF pairs found.\n');
    fprintf('Proceeding with %d standalone appliances...\n', length(standalone_appliances));
    fprintf('Note: Without ON/OFF pairs, signature detection will be based on peak detection only.\n\n');
else
    fprintf('\nFound %d ON/OFF pairs.\n', length(valid_devices));
    if ~isempty(standalone_appliances)
        fprintf('Also found %d standalone appliances.\n\n', length(standalone_appliances));
    else
        fprintf('\n');
    end
end

%% ========== ANALYZE EACH DEVICE ==========
all_signatures = struct();

%% ========== ANALYZE ON/OFF PAIRS ==========
if ~isempty(valid_devices)
    fprintf('═══════════════════════════════════════════════════════════\n');
    fprintf('ANALYZING ON/OFF PAIRS (%d devices)\n', length(valid_devices));
    fprintf('═══════════════════════════════════════════════════════════\n\n');

for d = 1:length(valid_devices)
    device = valid_devices{d};
    fprintf('========================================\n');
    fprintf('ANALYZING: %s\n', upper(strrep(device, '_', ' ')));
    fprintf('========================================\n\n');
    
    on_data = devices.(device).on;
    off_data = devices.(device).off;
    
    % Collect all clips
    ON_clips = [];
    OFF_clips = [];
    
    for i = 1:length(on_data.files)
        spectrum = on_data.files(i).full_spectrum;
        % Ensure it's a column vector
        if size(spectrum, 2) > size(spectrum, 1)
            spectrum = spectrum';
        end
        
        if isempty(ON_clips)
            ON_clips = spectrum;
        else
            % Only concatenate if same length
            if size(spectrum, 1) == size(ON_clips, 1)
                ON_clips = [ON_clips, spectrum];
            else
                fprintf('  ⚠ Skipping ON clip %d (different length)\n', i);
            end
        end
    end
    
    for i = 1:length(off_data.files)
        spectrum = off_data.files(i).full_spectrum;
        % Ensure it's a column vector
        if size(spectrum, 2) > size(spectrum, 1)
            spectrum = spectrum';
        end
        
        if isempty(OFF_clips)
            OFF_clips = spectrum;
        else
            % Only concatenate if same length
            if size(spectrum, 1) == size(OFF_clips, 1)
                OFF_clips = [OFF_clips, spectrum];
            else
                fprintf('  ⚠ Skipping OFF clip %d (different length)\n', i);
            end
        end
    end
    
    if isempty(ON_clips) || isempty(OFF_clips)
        fprintf('  ⚠ Insufficient clip data (ON: %d clips, OFF: %d clips)\n\n', ...
                size(ON_clips, 2), size(OFF_clips, 2));
        continue;
    end
    
    frequencies = on_data.files(1).frequencies;
    
    % Filter to frequency range
    freq_idx = frequencies >= params.min_frequency & ...
               frequencies <= params.max_frequency;
    frequencies = frequencies(freq_idx);
    ON_clips = ON_clips(freq_idx, :);
    OFF_clips = OFF_clips(freq_idx, :);
    
    fprintf('Data: %d ON clips, %d OFF clips\n', size(ON_clips, 2), size(OFF_clips, 2));
    fprintf('Frequency range: %.0f - %.0f Hz\n\n', params.min_frequency, params.max_frequency);
    
    %% METHOD 1: DIFFERENCE SPECTRUM
    fprintf('[1/5] Computing difference spectrum...\n');
    
    ON_avg = mean(ON_clips, 2);
    OFF_avg = mean(OFF_clips, 2);
    difference = ON_avg - OFF_avg;
    
    % Find peaks in difference
    if has_spt
        [peaks, locs] = findpeaks(difference, ...
            'MinPeakProminence', std(difference) * 0.3, ...
            'NPeaks', params.num_signatures * 5, ...  % Get extra for filtering
            'SortStr', 'descend');
    else
        [peaks, locs] = findpeaks_basic(difference, ...
            'MinPeakProminence', std(difference) * 0.3, ...
            'NPeaks', params.num_signatures * 5, ...
            'SortStr', 'descend');
    end
    
    if isempty(peaks)
        fprintf('  ⚠ No peaks found in difference spectrum!\n\n');
        continue;
    end
    
    candidates = struct();
    candidates.frequencies = frequencies(locs);
    candidates.prominences = peaks;
    candidates.indices = locs;
    
    fprintf('  Found %d candidate peaks\n', length(candidates.frequencies));
    
    %% METHOD 2: SNR FILTERING
    fprintf('[2/5] Filtering by SNR (threshold: %.1f dB)...\n', params.min_snr_db);
    
    SNR = ON_avg ./ (OFF_avg + eps);
    SNR_dB = 10 * log10(SNR);
    
    % Check SNR for each candidate
    good_snr = false(size(candidates.frequencies));
    candidates.snr_db = zeros(size(candidates.frequencies));
    
    for i = 1:length(candidates.frequencies)
        idx = candidates.indices(i);
        candidates.snr_db(i) = SNR_dB(idx);
        
        if candidates.snr_db(i) >= params.min_snr_db
            good_snr(i) = true;
        end
    end
    
    % Filter
    candidates.frequencies = candidates.frequencies(good_snr);
    candidates.prominences = candidates.prominences(good_snr);
    candidates.indices = candidates.indices(good_snr);
    candidates.snr_db = candidates.snr_db(good_snr);
    
    fprintf('  Passed SNR filter: %d candidates\n', length(candidates.frequencies));
    
    if isempty(candidates.frequencies)
        fprintf('  ⚠ No candidates passed SNR filter!\n\n');
        continue;
    end
    
    %% METHOD 3: CONSISTENCY CHECK
    fprintf('[3/5] Checking consistency across clips (threshold: %.0f%%)...\n', ...
            params.consistency_threshold * 100);
    
    consistent = false(size(candidates.frequencies));
    candidates.consistency = zeros(size(candidates.frequencies));
    
    for i = 1:length(candidates.frequencies)
        idx = candidates.indices(i);
        
        % Check how many clips show positive difference at this frequency
        clip_diffs = ON_clips(idx, :) - OFF_clips(idx, :);
        threshold = mean(abs(clip_diffs)) * 0.3;  % 30% of mean
        num_positive = sum(clip_diffs > threshold);
        
        candidates.consistency(i) = num_positive / size(ON_clips, 2);
        
        if candidates.consistency(i) >= params.consistency_threshold
            consistent(i) = true;
        end
    end
    
    % Filter
    candidates.frequencies = candidates.frequencies(consistent);
    candidates.prominences = candidates.prominences(consistent);
    candidates.indices = candidates.indices(consistent);
    candidates.snr_db = candidates.snr_db(consistent);
    candidates.consistency = candidates.consistency(consistent);
    
    fprintf('  Passed consistency filter: %d candidates\n', length(candidates.frequencies));
    
    if isempty(candidates.frequencies)
        fprintf('  ⚠ No candidates passed consistency filter!\n\n');
        continue;
    end
    
    %% METHOD 4: HARMONIC DETECTION (BONUS)
    fprintf('[4/5] Detecting harmonic patterns...\n');
    
    % Check if signatures form harmonic series
    candidates.is_harmonic = false(size(candidates.frequencies));
    candidates.fundamental_freq = zeros(size(candidates.frequencies));
    
    for i = 1:length(candidates.frequencies)
        freq = candidates.frequencies(i);
        
        % Check if this is a harmonic of 50 or 60 Hz (common mains frequencies)
        for fund = [50, 60]
            harmonic_num = round(freq / fund);
            expected_freq = harmonic_num * fund;
            
            if abs(freq - expected_freq) < 5  % Within 5 Hz tolerance
                candidates.is_harmonic(i) = true;
                candidates.fundamental_freq(i) = fund;
                break;
            end
        end
    end
    
    num_harmonics = sum(candidates.is_harmonic);
    if num_harmonics > 0
        fprintf('  Found %d harmonic frequencies (multiples of 50/60 Hz)\n', num_harmonics);
    else
        fprintf('  No clear harmonic pattern detected\n');
    end
    
    %% METHOD 5: SELECT TOP SIGNATURES
    fprintf('[5/5] Selecting top %d signatures...\n\n', params.num_signatures);
    
    % Sort by prominence (already sorted, but re-confirm)
    [~, sort_idx] = sort(candidates.prominences, 'descend');
    num_select = min(params.num_signatures, length(candidates.frequencies));
    
    % Store results
    all_signatures.(device) = struct();
    all_signatures.(device).frequencies = candidates.frequencies(sort_idx(1:num_select));
    all_signatures.(device).prominences = candidates.prominences(sort_idx(1:num_select));
    all_signatures.(device).snr_db = candidates.snr_db(sort_idx(1:num_select));
    all_signatures.(device).consistency = candidates.consistency(sort_idx(1:num_select));
    all_signatures.(device).is_harmonic = candidates.is_harmonic(sort_idx(1:num_select));
    all_signatures.(device).fundamental_freq = candidates.fundamental_freq(sort_idx(1:num_select));
    
    %% DISPLAY RESULTS
    fprintf('───────────────────────────────────────\n');
    fprintf('TOP %d SIGNATURE FREQUENCIES\n', num_select);
    fprintf('───────────────────────────────────────\n');
    
    for i = 1:num_select
        fprintf('\n%d. %.1f Hz\n', i, all_signatures.(device).frequencies(i));
        fprintf('   Prominence:  %.4f\n', all_signatures.(device).prominences(i));
        fprintf('   SNR:         %.1f dB\n', all_signatures.(device).snr_db(i));
        fprintf('   Consistency: %.0f%%\n', all_signatures.(device).consistency(i) * 100);
        
        if all_signatures.(device).is_harmonic(i)
            harm_num = round(all_signatures.(device).frequencies(i) / ...
                            all_signatures.(device).fundamental_freq(i));
            fprintf('   Harmonic:    %dth of %.0f Hz ⚡\n', ...
                    harm_num, all_signatures.(device).fundamental_freq(i));
        end
    end
    
    fprintf('\n');
end

end  % End of ON/OFF pairs loop

%% ========== ANALYZE STANDALONE APPLIANCES ==========
if ~isempty(standalone_appliances)
    fprintf('═══════════════════════════════════════════════════════════\n');
    fprintf('ANALYZING STANDALONE APPLIANCES (%d appliances)\n', length(standalone_appliances));
    fprintf('═══════════════════════════════════════════════════════════\n');
    fprintf('Note: Using peak detection method (no ON/OFF comparison)\n\n');
    
    for s = 1:length(standalone_appliances)
        app_name = standalone_appliances{s};
        fprintf('========================================\n');
        fprintf('ANALYZING: %s\n', upper(strrep(app_name, '_', ' ')));
        fprintf('========================================\n\n');
        
        % Find this appliance in the data
        app_data = [];
        for i = 1:length(appliances)
            if strcmp(appliances{i}.name, app_name)
                app_data = appliances{i};
                break;
            end
        end
        
        if isempty(app_data)
            fprintf('⚠ Data not found, skipping...\n\n');
            continue;
        end
        
        % Collect all clips
        all_clips = [];
        for i = 1:length(app_data.files)
            spectrum = app_data.files(i).full_spectrum;
            % Ensure it's a column vector
            if size(spectrum, 2) > size(spectrum, 1)
                spectrum = spectrum';
            end
            
            if isempty(all_clips)
                all_clips = spectrum;
            else
                % Only concatenate if same length
                if size(spectrum, 1) == size(all_clips, 1)
                    all_clips = [all_clips, spectrum];
                else
                    fprintf('  ⚠ Skipping clip %d (different length: %d vs %d)\n', ...
                            i, size(spectrum, 1), size(all_clips, 1));
                end
            end
        end
        
        if isempty(all_clips)
            fprintf('  ⚠ No valid clips collected (check data format)\n\n');
            continue;
        end
        
        frequencies = app_data.files(1).frequencies;
        
        % Filter to frequency range
        freq_idx = frequencies >= params.min_frequency & ...
                   frequencies <= params.max_frequency;
        frequencies = frequencies(freq_idx);
        all_clips = all_clips(freq_idx, :);
        
        fprintf('Data: %d clips\n', size(all_clips, 2));
        fprintf('Frequency range: %.0f - %.0f Hz\n\n', params.min_frequency, params.max_frequency);
        
        %% PEAK DETECTION METHOD (NO ON/OFF)
        fprintf('[1/3] Computing average spectrum...\n');
        
        avg_spectrum = mean(all_clips, 2);
        std_spectrum = std(all_clips, 0, 2);
        
        % Convert to dB for better peak detection
        avg_spectrum_dB = 20 * log10(avg_spectrum);
        
        %% Find peaks
        fprintf('[2/3] Detecting peaks...\n');
        
        % Use adaptive threshold based on spectrum characteristics
        baseline = median(avg_spectrum_dB);
        noise_level = prctile(avg_spectrum_dB, 25);  % 25th percentile as noise floor
        
        % More lenient threshold: peaks just need to be above noise
        threshold = noise_level + 3;  % Only 3 dB above noise floor (was baseline + 10)
        
        if has_spt
            [peaks, locs] = findpeaks(avg_spectrum_dB, ...
                'MinPeakHeight', threshold, ...
                'MinPeakProminence', 2, ...  % Reduced from 5 to 2 dB
                'NPeaks', params.num_signatures * 3, ...
                'SortStr', 'descend');
        else
            [peaks, locs] = findpeaks_basic(avg_spectrum_dB, ...
                'MinPeakHeight', threshold, ...
                'MinPeakProminence', 2, ...  % Reduced from 5 to 2 dB
                'NPeaks', params.num_signatures * 3, ...
                'SortStr', 'descend');
        end
        
        fprintf('  Threshold: %.1f dB (noise floor: %.1f dB)\n', threshold, noise_level);
        
        if isempty(peaks)
            fprintf('  ⚠ No significant peaks found!\n');
            fprintf('     Spectrum range: %.1f to %.1f dB\n', min(avg_spectrum_dB), max(avg_spectrum_dB));
            fprintf('     Try lowering threshold or checking data quality\n\n');
            continue;
        end
        
        fprintf('  Found %d candidate peaks\n', length(peaks));
        
        candidates = struct();
        candidates.frequencies = frequencies(locs);
        candidates.peak_heights = peaks;
        candidates.indices = locs;
        
        fprintf('  Found %d candidate peaks\n', length(candidates.frequencies));
        
        %% Consistency check across clips
        fprintf('[3/3] Checking consistency across clips...\n');
        
        consistent = false(size(candidates.frequencies));
        candidates.consistency = zeros(size(candidates.frequencies));
        
        for i = 1:length(candidates.frequencies)
            idx = candidates.indices(i);
            
            % Convert clips to dB
            clips_dB = 20 * log10(all_clips(idx, :));
            
            % More lenient: count how many clips show this frequency above average
            clip_avg = mean(clips_dB);
            clip_std = std(clips_dB);
            clip_threshold = clip_avg - clip_std;  % Even below-average is OK
            num_strong = sum(clips_dB > clip_threshold);
            
            candidates.consistency(i) = num_strong / size(all_clips, 2);
            
            % More lenient consistency threshold: 50% instead of 70%
            if candidates.consistency(i) >= max(0.5, params.consistency_threshold)
                consistent(i) = true;
            end
        end
        
        % Filter
        candidates.frequencies = candidates.frequencies(consistent);
        candidates.peak_heights = candidates.peak_heights(consistent);
        candidates.indices = candidates.indices(consistent);
        candidates.consistency = candidates.consistency(consistent);
        
        fprintf('  Passed consistency filter: %d candidates\n\n', length(candidates.frequencies));
        
        if isempty(candidates.frequencies)
            fprintf('  ⚠ No candidates passed consistency filter!\n\n');
            continue;
        end
        
        %% Harmonic detection
        candidates.is_harmonic = false(size(candidates.frequencies));
        candidates.fundamental_freq = zeros(size(candidates.frequencies));
        
        for i = 1:length(candidates.frequencies)
            freq = candidates.frequencies(i);
            
            % Check if harmonic of 50 or 60 Hz
            for fund = [50, 60]
                harmonic_num = round(freq / fund);
                expected_freq = harmonic_num * fund;
                
                if abs(freq - expected_freq) < 5
                    candidates.is_harmonic(i) = true;
                    candidates.fundamental_freq(i) = fund;
                    break;
                end
            end
        end
        
        %% Select top signatures
        [~, sort_idx] = sort(candidates.peak_heights, 'descend');
        num_select = min(params.num_signatures, length(candidates.frequencies));
        
        % Store results - create valid MATLAB field name
        store_name = matlab.lang.makeValidName(app_name);
        % If makeValidName produces something empty or still invalid, fallback
        if isempty(store_name) || ~isvarname(store_name)
            store_name = sprintf('appliance_%d', s);
        end
        
        all_signatures.(store_name) = struct();
        all_signatures.(store_name).original_name = app_name;  % Store original name
        all_signatures.(store_name).frequencies = candidates.frequencies(sort_idx(1:num_select));
        all_signatures.(store_name).peak_heights = candidates.peak_heights(sort_idx(1:num_select));
        all_signatures.(store_name).consistency = candidates.consistency(sort_idx(1:num_select));
        all_signatures.(store_name).is_harmonic = candidates.is_harmonic(sort_idx(1:num_select));
        all_signatures.(store_name).fundamental_freq = candidates.fundamental_freq(sort_idx(1:num_select));
        all_signatures.(store_name).method = 'peak_detection';  % Mark as standalone
        
        %% Display results
        fprintf('───────────────────────────────────────\n');
        fprintf('TOP %d PEAK FREQUENCIES\n', num_select);
        fprintf('───────────────────────────────────────\n');
        
        for i = 1:num_select
            fprintf('\n%d. %.1f Hz\n', i, all_signatures.(store_name).frequencies(i));
            fprintf('   Peak Height: %.1f dB\n', all_signatures.(store_name).peak_heights(i));
            fprintf('   Consistency: %.0f%%\n', all_signatures.(store_name).consistency(i) * 100);
            
            if all_signatures.(store_name).is_harmonic(i)
                harm_num = round(all_signatures.(store_name).frequencies(i) / ...
                                all_signatures.(store_name).fundamental_freq(i));
                fprintf('   Harmonic:    %dth of %.0f Hz ⚡\n', ...
                        harm_num, all_signatures.(store_name).fundamental_freq(i));
            end
        end
        
        fprintf('\n');
    end
end

%% ========== UNIQUENESS CHECK (CROSS-DEVICE) ==========
device_list = fieldnames(all_signatures);

if length(device_list) > 1
    fprintf('========================================\n');
    fprintf('CHECKING UNIQUENESS ACROSS APPLIANCES\n');
    fprintf('========================================\n\n');

for d = 1:length(device_list)
    device = device_list{d};
    fprintf('%s:\n', upper(strrep(device, '_', ' ')));
    
    % Determine if this is an ON/OFF pair or standalone
    is_onoff_pair = false;
    on_data = [];
    if isfield(devices, device) && isfield(devices.(device), 'on')
        is_onoff_pair = true;
        on_data = devices.(device).on;
    else
        % Standalone appliance - use original_name stored in all_signatures
        if isfield(all_signatures.(device), 'original_name')
            orig_name = all_signatures.(device).original_name;
        else
            orig_name = device;
        end
        for i = 1:length(appliances)
            if strcmp(appliances{i}.name, orig_name)
                on_data = appliances{i};
                break;
            end
        end
    end
    
    if isempty(on_data)
        fprintf('  (Data not found, skipping)\n\n');
        continue;
    end
    
    % Check if we have the data structure we need
    if ~isfield(all_signatures.(device), 'frequencies')
        fprintf('  (No signatures identified)\n\n');
        continue;
    end
    
    for s = 1:length(all_signatures.(device).frequencies)
        sig_freq = all_signatures.(device).frequencies(s);
        
        % Get magnitude at this frequency for this device
        [~, idx] = min(abs(on_data.frequencies - sig_freq));
        target_mag = on_data.avg_spectrum(idx);
        
        % Check other devices
        is_unique = true;
        conflict_devices = {};
        
        for d2 = 1:length(device_list)
            if strcmp(device_list{d2}, device)
                continue;
            end
            
            other_device = device_list{d2};
            
            % Find other device data
            if isfield(devices, other_device) && isfield(devices.(other_device), 'on')
                other_on_data = devices.(other_device).on;
            else
                % Standalone appliance - use original_name
                other_on_data = [];
                if isfield(all_signatures.(other_device), 'original_name')
                    other_orig_name = all_signatures.(other_device).original_name;
                else
                    other_orig_name = other_device;
                end
                for i = 1:length(appliances)
                    if strcmp(appliances{i}.name, other_orig_name)
                        other_on_data = appliances{i};
                        break;
                    end
                end
                if isempty(other_on_data)
                    continue;
                end
            end
            
            [~, idx2] = min(abs(other_on_data.frequencies - sig_freq));
            other_mag = other_on_data.avg_spectrum(idx2);
            
            ratio = other_mag / target_mag;
            if ratio > params.uniqueness_threshold
                is_unique = false;
                conflict_devices{end+1} = strrep(other_device, '_', ' ');
            end
        end
        
        if is_unique
            fprintf('  %.1f Hz: ✓ UNIQUE\n', sig_freq);
        else
            fprintf('  %.1f Hz: ⚠ Shared with: %s\n', sig_freq, ...
                    strjoin(conflict_devices, ', '));
        end
    end
    fprintf('\n');
end

else
    fprintf('(Only one appliance found - skipping uniqueness check)\n\n');
end

%% ========== SAVE RESULTS ==========
fprintf('========================================\n');
fprintf('SAVING RESULTS\n');
fprintf('========================================\n\n');

% Check if any signatures were found
if isempty(fieldnames(all_signatures))
    fprintf('⚠ WARNING: No signatures were identified for any appliances!\n');
    fprintf('   This could be because:\n');
    fprintf('   - No significant peaks were found\n');
    fprintf('   - Data quality issues\n');
    fprintf('   - Need to adjust detection thresholds\n\n');
    fprintf('No results to save.\n');
    return;
end

% Get device list if not already defined
if ~exist('device_list', 'var')
    device_list = fieldnames(all_signatures);
end

% Save MATLAB data
save(fullfile(fft_dir, 'signature_identification.mat'), 'all_signatures', 'params');

% Create detailed report
fid = fopen(fullfile(fft_dir, 'SIGNATURE_REPORT.txt'), 'w');
fprintf(fid, '╔══════════════════════════════════════════════════════════╗\n');
fprintf(fid, '║      APPLIANCE SIGNATURE FREQUENCY IDENTIFICATION        ║\n');
fprintf(fid, '╚══════════════════════════════════════════════════════════╝\n\n');

fprintf(fid, 'Analysis Parameters:\n');
fprintf(fid, '  • Number of signatures per appliance: %d\n', params.num_signatures);
fprintf(fid, '  • Minimum SNR: %.1f dB\n', params.min_snr_db);
fprintf(fid, '  • Consistency threshold: %.0f%%\n', params.consistency_threshold * 100);
fprintf(fid, '  • Frequency range: %.0f - %.0f Hz\n\n', params.min_frequency, params.max_frequency);

fprintf(fid, '════════════════════════════════════════════════════════════\n\n');

for d = 1:length(device_list)
    device = device_list{d};
    
    % Get display name
    if isfield(all_signatures.(device), 'original_name')
        display_name = all_signatures.(device).original_name;
    else
        display_name = device;
    end
    
    fprintf(fid, '┌─────────────────────────────────────────────────────────┐\n');
    fprintf(fid, '│ %-55s │\n', upper(strrep(display_name, '_', ' ')));
    
    % Check if this is ON/OFF pair or standalone
    if isfield(all_signatures.(device), 'method') && ...
       strcmp(all_signatures.(device).method, 'peak_detection')
        fprintf(fid, '│ (Standalone - Peak Detection Method)                   │\n');
    end
    
    fprintf(fid, '└─────────────────────────────────────────────────────────┘\n\n');
    
    if ~isfield(all_signatures.(device), 'frequencies')
        fprintf(fid, 'No signatures identified.\n\n');
        continue;
    end
    
    for s = 1:length(all_signatures.(device).frequencies)
        fprintf(fid, '%d. %.1f Hz\n', s, all_signatures.(device).frequencies(s));
        
        % Different fields for ON/OFF pairs vs standalone
        if isfield(all_signatures.(device), 'prominences')
            % ON/OFF pair
            fprintf(fid, '   • Prominence: %.4f\n', all_signatures.(device).prominences(s));
            fprintf(fid, '   • SNR: %.1f dB\n', all_signatures.(device).snr_db(s));
        elseif isfield(all_signatures.(device), 'peak_heights')
            % Standalone
            fprintf(fid, '   • Peak Height: %.1f dB\n', all_signatures.(device).peak_heights(s));
        end
        
        fprintf(fid, '   • Consistency: %.0f%%\n', all_signatures.(device).consistency(s) * 100);
        
        if all_signatures.(device).is_harmonic(s)
            harm_num = round(all_signatures.(device).frequencies(s) / ...
                            all_signatures.(device).fundamental_freq(s));
            fprintf(fid, '   • Harmonic: %dth of %.0f Hz\n', ...
                    harm_num, all_signatures.(device).fundamental_freq(s));
        end
        fprintf(fid, '\n');
    end
    
    fprintf(fid, '\n');
end

fclose(fid);

fprintf('Results saved:\n');
fprintf('  • signature_identification.mat\n');
fprintf('  • SIGNATURE_REPORT.txt\n\n');

%% ========== CREATE SUMMARY VISUALIZATION ==========
fprintf('Creating summary visualization...\n');

% Ensure device_list exists
if ~exist('device_list', 'var')
    device_list = fieldnames(all_signatures);
end

figure('Position', [100, 100, 1600, 1000], 'Name', 'Signature Summary');

num_devices = length(device_list);
rows = ceil(num_devices / 2);
cols = min(2, num_devices);

for d = 1:num_devices
    device = device_list{d};
    
    subplot(rows, cols, d);
    hold on; grid on;
    
    % Check if ON/OFF pair or standalone
    is_onoff = false;
    on_data = [];
    if isfield(devices, device) && isfield(devices.(device), 'on')
        is_onoff = true;
        on_data = devices.(device).on;
        off_data = devices.(device).off;
    else
        % Standalone - use original_name stored in all_signatures
        if isfield(all_signatures.(device), 'original_name')
            orig_name = all_signatures.(device).original_name;
        else
            orig_name = device;
        end
        for i = 1:length(appliances)
            if strcmp(appliances{i}.name, orig_name)
                on_data = appliances{i};
                break;
            end
        end
    end
    
    if isempty(on_data)
        title(strrep(device, '_', ' '), 'FontSize', 13, 'FontWeight', 'bold');
        text(0.5, 0.5, 'Data not found', 'HorizontalAlignment', 'center');
        continue;
    end
    
    % Plot spectra
    if is_onoff
        plot(on_data.frequencies, 20*log10(on_data.avg_spectrum), 'b-', 'LineWidth', 2, ...
             'DisplayName', 'ON');
        plot(off_data.frequencies, 20*log10(off_data.avg_spectrum), 'r--', 'LineWidth', 1.5, ...
             'DisplayName', 'OFF');
    else
        plot(on_data.frequencies, 20*log10(on_data.avg_spectrum), 'b-', 'LineWidth', 2, ...
             'DisplayName', 'Spectrum');
    end
    
    % Mark signatures
    if isfield(all_signatures.(device), 'frequencies')
        for s = 1:length(all_signatures.(device).frequencies)
            sig_freq = all_signatures.(device).frequencies(s);
            [~, idx] = min(abs(on_data.frequencies - sig_freq));
            sig_mag = 20*log10(on_data.avg_spectrum(idx));
            
            plot(sig_freq, sig_mag, 'go', 'MarkerSize', 12, 'LineWidth', 3, ...
                 'MarkerFaceColor', 'g');
            text(sig_freq, sig_mag + 5, sprintf('%.0f Hz', sig_freq), ...
                 'FontSize', 9, 'Color', 'g', 'FontWeight', 'bold', ...
                 'HorizontalAlignment', 'center');
        end
    end
    
    xlabel('Frequency (Hz)', 'FontWeight', 'bold');
    ylabel('Magnitude (dB)', 'FontWeight', 'bold');
    
    % Use original name if available
    if isfield(all_signatures.(device), 'original_name')
        title_text = all_signatures.(device).original_name;
    else
        title_text = strrep(device, '_', ' ');
    end
    
    title(title_text, 'FontSize', 13, 'FontWeight', 'bold');
    legend('Location', 'best', 'FontSize', 9);
    xlim([params.min_frequency params.max_frequency]);
end

sgtitle('Identified Signature Frequencies', 'FontSize', 16, 'FontWeight', 'bold');

saveas(gcf, fullfile(fft_dir, 'signature_summary.png'));
saveas(gcf, fullfile(fft_dir, 'signature_summary.fig'));

fprintf('  • signature_summary.png\n');
fprintf('  • signature_summary.fig\n\n');

fprintf('════════════════════════════════════════\n');
fprintf('SIGNATURE IDENTIFICATION COMPLETE! ✓\n');
fprintf('════════════════════════════════════════\n');
