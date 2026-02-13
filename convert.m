% Get all subfolders (except mp3_output)
folders = dir('.');
folders = folders([folders.isdir]);
folders = folders(~ismember({folders.name}, {'.', '..', 'mp3_output'}));

% Create output directory
output_dir = 'mp3_output';
if ~exist(output_dir, 'dir')
    mkdir(output_dir);
end

% Process each folder
total_files = 0;
failed_files = 0;
for i = 1:length(folders)
    folder_name = folders(i).name;
    folder_path = fullfile('.', folder_name);
    
    % Get all WAV files in this folder
    wav_files = dir(fullfile(folder_path, '*.wav'));
    if isempty(wav_files)
        wav_files = dir(fullfile(folder_path, '*.WAV'));
    end
    
    if ~isempty(wav_files)
        % Create output subfolder
        output_subfolder = fullfile(output_dir, folder_name);
        if ~exist(output_subfolder, 'dir')
            mkdir(output_subfolder);
        end
        
        % Convert each WAV file
        for j = 1:length(wav_files)
            wav_file = wav_files(j).name;
            wav_path = fullfile(folder_path, wav_file);
            
            fprintf('[%d] Converting: %s/%s\n', total_files+failed_files+1, folder_name, wav_file);
            
            try
                % Check file size first
                file_info = dir(wav_path);
                if file_info.bytes < 100
                    fprintf('   ✗ File too small or empty (%.0f bytes), skipping\n\n', file_info.bytes);
                    failed_files = failed_files + 1;
                    continue;
                end
                
                % Read WAV file
                [y, Fs] = audioread(wav_path);
                
                % Check if audio data is empty
                if isempty(y)
                    fprintf('   ✗ No audio data found, skipping\n\n');
                    failed_files = failed_files + 1;
                    continue;
                end
                
                % Create MP3 filename
                mp3_file = strrep(wav_file, '.wav', '.mp3');
                mp3_file = strrep(mp3_file, '.WAV', '.mp3');
                mp3_path = fullfile(output_subfolder, mp3_file);
                
                % Write MP3 file
                audiowrite(mp3_path, y, Fs);
                
                % Show file sizes
                wav_info = dir(wav_path);
                mp3_info = dir(mp3_path);
                fprintf('   ✓ %.0f KB → %.0f KB (%.0f%% reduction)\n\n', ...
                    wav_info.bytes/1024, mp3_info.bytes/1024, ...
                    (1 - mp3_info.bytes/wav_info.bytes)*100);
                
                total_files = total_files + 1;
                
            catch ME
                fprintf('   ✗ Error: %s\n\n', ME.message);
                failed_files = failed_files + 1;
            end
        end
    end
end

fprintf('================================\n');
fprintf('Done!\n');
fprintf('Successfully converted: %d files\n', total_files);
fprintf('Failed/Skipped: %d files\n', failed_files);
fprintf('Check the mp3_output folder.\n');