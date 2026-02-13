% Enhanced FFT Analysis with Full Spectrum Storage
% This version saves complete FFT data for later comparison and signature analysis

% Get all subfolders
folders = dir('.');
folders = folders([folders.isdir]);
folders = folders(~ismember({folders.name}, {'.', '..', 'mp3_output', 'fft_analysis'}));

% Create output directory
output_dir = 'fft_analysis';
if ~exist(output_dir, 'dir')
    mkdir(output_dir);
end

% Store all results in a cell array
all_results = {};

for i = 1:length(folders)
    folder_name = folders(i).name;
    folder_path = fullfile('.', folder_name);
    
    % Get all WAV files
    wav_files = dir(fullfile(folder_path, '*.wav'));
    if isempty(wav_files)
        wav_files = dir(fullfile(folder_path, '*.WAV'));
    end
    
    if ~isempty(wav_files)
        fprintf('Processing: %s (%d files)\n', folder_name, length(wav_files));
        
        % Create subfolder for this appliance
        appliance_output = fullfile(output_dir, folder_name);
        if ~exist(appliance_output, 'dir')
            mkdir(appliance_output);
        end
        
        % Store results for this appliance
        appliance_results = struct();
        appliance_results.name = folder_name;
        appliance_results.files = [];
        
        % Initialize arrays for averaging
        all_spectra = [];
        common_freq = [];
        
        % Process each file
        for j = 1:length(wav_files)
            wav_file = wav_files(j).name;
            wav_path = fullfile(folder_path, wav_file);
            
            try
                % Read audio
                [y, Fs] = audioread(wav_path);
                
                % Convert to mono if stereo
                if size(y, 2) > 1
                    y = mean(y, 2);
                end
                
                % Perform FFT
                N = length(y);
                Y = fft(y);
                
                % Get magnitude and frequency
                P2 = abs(Y/N);
                P1 = P2(1:N/2+1);
                P1(2:end-1) = 2*P1(2:end-1);
                f = Fs*(0:(N/2))/N;
                
                % Find dominant frequencies (top 5)
                [sorted_mag, idx] = sort(P1, 'descend');
                dominant_freqs = f(idx(1:5));
                dominant_mags = sorted_mag(1:5);
                
                % Store FULL spectrum for this file
                file_result.filename = wav_file;
                file_result.dominant_frequencies = dominant_freqs;
                file_result.magnitudes = dominant_mags;
                file_result.full_spectrum = P1;  % NEW: Store complete spectrum
                file_result.frequencies = f;      % NEW: Store frequency vector
                file_result.sampling_rate = Fs;   % NEW: Store sampling rate
                appliance_results.files = [appliance_results.files; file_result];
                
                % Accumulate for averaging
                if isempty(all_spectra)
                    all_spectra = P1;
                    common_freq = f;
                else
                    % Only average if same length (same sampling rate)
                    if length(P1) == length(all_spectra)
                        all_spectra = [all_spectra, P1];
                    end
                end
                
                % Plot and save FFT spectrum
                figure('Visible', 'off');
                plot(f, P1);
                title(sprintf('FFT: %s', wav_file), 'Interpreter', 'none');
                xlabel('Frequency (Hz)');
                ylabel('Magnitude');
                xlim([0 5000]); % Focus on 0-5kHz range
                grid on;
                
                % Save plot
                plot_name = strrep(wav_file, '.wav', '_fft.png');
                plot_name = strrep(plot_name, '.WAV', '_fft.png');
                saveas(gcf, fullfile(appliance_output, plot_name));
                close(gcf);
                
                fprintf('  ✓ %s - Top freq: %.1f Hz\n', wav_file, dominant_freqs(1));
                
            catch ME
                fprintf('  ✗ Error processing %s: %s\n', wav_file, ME.message);
            end
        end
        
        % Calculate average spectrum for this appliance
        if ~isempty(all_spectra)
            appliance_results.avg_spectrum = mean(all_spectra, 2);
            appliance_results.std_spectrum = std(all_spectra, 0, 2);
            appliance_results.frequencies = common_freq;
        end
        
        % Add appliance results to main results
        all_results{i} = appliance_results;
        fprintf('\n');
    end
end

% Save complete results with full spectra
save(fullfile(output_dir, 'fft_results_full.mat'), 'all_results');

% Also save a CSV for each appliance with averaged spectrum
for i = 1:length(all_results)
    if ~isempty(all_results{i}) && isfield(all_results{i}, 'avg_spectrum')
        app_name = all_results{i}.name;
        freq = all_results{i}.frequencies;
        avg_spec = all_results{i}.avg_spectrum;
        std_spec = all_results{i}.std_spectrum;
        
        % Create CSV with: frequency, avg_magnitude, std_magnitude
        csv_data = [freq(:), avg_spec(:), std_spec(:)];
        csv_filename = fullfile(output_dir, sprintf('%s_avg_spectrum.csv', app_name));
        
        % Write CSV
        fid = fopen(csv_filename, 'w');
        fprintf(fid, 'Frequency_Hz,Average_Magnitude,Std_Magnitude\n');
        for j = 1:length(freq)
            fprintf(fid, '%.6f,%.10f,%.10f\n', csv_data(j,1), csv_data(j,2), csv_data(j,3));
        end
        fclose(fid);
        
        fprintf('Saved: %s\n', csv_filename);
    end
end

% Create summary report
fid = fopen(fullfile(output_dir, 'frequency_summary.txt'), 'w');
fprintf(fid, 'FFT Analysis Summary\n');
fprintf(fid, '====================\n\n');

for i = 1:length(all_results)
    if ~isempty(all_results{i})
        appliance_name = all_results{i}.name;
        fprintf(fid, '%s:\n', appliance_name);
        
        files = all_results{i}.files;
        for j = 1:length(files)
            fprintf(fid, '  %s\n', files(j).filename);
            fprintf(fid, '    Top 5 frequencies: ');
            for k = 1:length(files(j).dominant_frequencies)
                fprintf(fid, '%.1f Hz (%.4f), ', files(j).dominant_frequencies(k), files(j).magnitudes(k));
            end
            fprintf(fid, '\n');
        end
        fprintf(fid, '\n');
    end
end

fclose(fid);

fprintf('================================\n');
fprintf('Enhanced FFT Analysis Complete!\n');
fprintf('Results saved in: %s\n', output_dir);
fprintf('- Individual FFT plots for each file\n');
fprintf('- frequency_summary.txt with dominant frequencies\n');
fprintf('- fft_results_full.mat with COMPLETE spectral data\n');
fprintf('- [appliance]_avg_spectrum.csv for each appliance\n');
fprintf('================================\n');
