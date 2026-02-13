% Get all subfolders
folders = dir('.');
folders = folders([folders.isdir]);
folders = folders(~ismember({folders.name}, {'.', '..', 'mp3_output', 'fft_analysis'}));

% Create output directory
output_dir = 'fft_analysis';
if ~exist(output_dir, 'dir')
    mkdir(output_dir);
end

% Store all results in a cell array instead of struct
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
                
                % Store results
                file_result.filename = wav_file;
                file_result.dominant_frequencies = dominant_freqs;
                file_result.magnitudes = dominant_mags;
                appliance_results.files = [appliance_results.files; file_result];
                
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
        
        % Add appliance results to main results
        all_results{i} = appliance_results;
        fprintf('\n');
    end
end

% Save summary results to file
save(fullfile(output_dir, 'fft_results.mat'), 'all_results');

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
fprintf('FFT Analysis Complete!\n');
fprintf('Results saved in: %s\n', output_dir);
fprintf('- Individual FFT plots for each file\n');
fprintf('- frequency_summary.txt with dominant frequencies\n');
fprintf('- fft_results.mat with all data\n');