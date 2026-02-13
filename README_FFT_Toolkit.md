# FFT Signature Visualization Toolkit
## Identifying Appliance Signatures from Audio Recordings

This toolkit helps you visualize and compare FFT spectra across different appliances and time periods to identify unique frequency signatures for appliance detection.

---

## 📁 Your Current Setup

Based on your `fft_analysis.m` script, your data structure should be:

```
your_project/
├── Appliance1_ON/      (e.g., Kettle_ON)
│   ├── clip1.wav
│   ├── clip2.wav
│   └── ...
├── Appliance1_OFF/     (e.g., Kettle_OFF)
│   ├── clip1.wav
│   └── ...
├── Appliance2_ON/
│   └── ...
└── fft_analysis/       (created by your script)
    ├── fft_results.mat
    └── frequency_summary.txt
```

---

## 🚀 Quick Start

### Option 1: Using Your Existing FFT Results

If you've already run your `fft_analysis.m` script:

1. **Run the enhanced version** to save full spectra:
   ```matlab
   fft_analysis_enhanced.m
   ```
   This creates `fft_results_full.mat` with complete spectral data.

2. **Visualize and compare**:
   ```matlab
   visualize_signatures.m
   ```
   This generates comparison plots and identifies signature frequencies.

### Option 2: Quick Direct Comparison

For immediate visualization without pre-processing:

1. **Edit configuration** in `quick_fft_comparison.m` (lines 9-15):
   ```matlab
   appliance_configs = {
       'Kettle_ON',    './Kettle_ON',    '*.wav';
       'Kettle_OFF',   './Kettle_OFF',   '*.wav';
       % Add your appliances here
   };
   ```

2. **Run**:
   ```matlab
   quick_fft_comparison.m
   ```

---

## 📊 What Each Script Does

### 1. `fft_analysis_enhanced.m`
**Purpose**: Enhanced version of your original script

**Improvements**:
- Saves **full FFT spectrum** (not just top 5 peaks)
- Calculates **average spectrum** per appliance
- Exports **CSV files** for each appliance
- Computes **standard deviation** across clips

**Output**:
```
fft_analysis/
├── [Appliance]/
│   ├── clip1_fft.png
│   ├── clip2_fft.png
│   └── ...
├── fft_results_full.mat       ← Full spectral data
├── [Appliance]_avg_spectrum.csv
└── frequency_summary.txt
```

**When to use**: Run this ONCE after collecting all recordings

---

### 2. `visualize_signatures.m`
**Purpose**: Load saved FFT data and create comparison visualizations

**Features**:
- **Overlay plots**: All appliances on one graph
- **Multi-scale views**: Full range, low freq (0-1kHz), mid freq (1-3kHz)
- **ON vs OFF comparison**: Side-by-side for each appliance
- **Difference spectra**: Highlights signature frequencies (ON - OFF)
- **Peak detection**: Automatically identifies top signature frequencies

**Output**:
```
fft_analysis/
├── comparison_overlay.png      ← All appliances compared
├── comparison_on_off.png       ← ON vs OFF for each
├── signature_frequencies.png   ← Difference spectra with peaks
├── signature_summary.txt       ← Top frequencies per appliance
└── signature_analysis.mat      ← Processed comparison data
```

**When to use**: After running `fft_analysis_enhanced.m`

---

### 3. `quick_fft_comparison.m`
**Purpose**: Fast visualization directly from WAV files

**Features**:
- No pre-processing required
- Loads WAV files on-the-fly
- Three frequency zoom levels
- ON vs OFF comparison
- Peak detection in difference spectra

**Output**:
```
quick_fft_comparison.png
quick_fft_comparison.fig
quick_fft_comparison.mat
```

**When to use**: 
- Quick exploration
- Testing with subset of data
- When you don't want to process all files

---

## 🎯 Workflow Recommendations

### For Initial Exploration
```matlab
% 1. Quick look at a few samples
quick_fft_comparison.m

% 2. Identify promising appliances/states
% 3. Collect more recordings if needed
```

### For Complete Analysis
```matlab
% 1. Process all recordings (run once)
fft_analysis_enhanced.m

% 2. Generate comparison visualizations
visualize_signatures.m

% 3. Analyze signature_summary.txt for feature selection
```

---

## 📈 Interpreting the Results

### 1. **Overlay Plots**
**What to look for**:
- ✅ Distinct peaks at different frequencies for each appliance
- ✅ Non-overlapping spectral regions
- ❌ Complete overlap = Poor discrimination

**Example interpretation**:
```
If Kettle shows strong peak at 250 Hz but Microwave doesn't
→ 250 Hz is a good signature feature for Kettle
```

### 2. **ON vs OFF Comparison**
**What to look for**:
- ✅ Clear magnitude difference in specific frequency bands
- ✅ New peaks appearing in ON state
- ✅ Harmonics (multiples of fundamental frequency)

**Example**:
```
Kettle OFF: Flat spectrum ~-60 dB
Kettle ON:  Strong peaks at 50, 100, 150, 200 Hz
→ Mains frequency (50 Hz) harmonics from resistive heating
```

### 3. **Difference Spectra (Signature Frequencies)**
**What to look for**:
- ✅ Strong positive peaks = frequencies increased when ON
- ✅ Minimal overlap between different appliances
- ✅ Consistent across multiple clips

**Red flags**:
- ❌ All differences near zero = No signature
- ❌ Large variability = Inconsistent operation

---

## 🔧 Customization

### Adjust Frequency Range
In any script, modify:
```matlab
freq_max = 5000;  % Change to 10000 for higher frequencies
```

### Change Number of Peaks Detected
```matlab
findpeaks(..., 'NPeaks', 10)  % Default is 5
```

### Modify Peak Detection Sensitivity
```matlab
findpeaks(..., 'MinPeakProminence', std(diff)*0.3)  % Lower = more peaks
```

### Focus on Specific Frequency Bands
```matlab
% Only analyze 0-1 kHz
idx = freq >= 0 & freq <= 1000;
plot(freq(idx), mag(idx), ...)
```

---

## 📝 Expected Signature Characteristics

Based on typical appliances:

| Appliance | Expected Signatures |
|-----------|---------------------|
| **Kettle/Heater** | Strong 50/60 Hz + harmonics (100, 150, 200 Hz) |
| **Microwave** | 50/60 Hz + magnetron switching (~40-50 kHz if sampled high enough) |
| **Washing Machine** | Motor fundamentals: 30-90 Hz, variable during cycles |
| **Refrigerator** | Compressor: 40-70 Hz with periodic on/off |
| **Fan** | Blade pass frequency + motor harmonics |
| **Pump** | Characteristic motor frequency + harmonics |

---

## 🐛 Troubleshooting

### Problem: "No data loaded"
**Solution**: Check folder paths in configuration
```matlab
% In quick_fft_comparison.m, verify:
appliance_configs = {
    'Name', './correct/folder/path', '*.wav';
};
```

### Problem: All spectra look the same
**Causes**:
1. Recording too far from appliances
2. High background noise
3. All recordings are actually OFF state

**Solutions**:
- Record closer to appliances
- Use difference spectra (ON - OFF)
- Verify recordings are during operation

### Problem: No clear peaks in difference spectrum
**Solutions**:
- Lower peak detection threshold
- Try different frequency ranges (zoom in)
- Average more clips to reduce noise
- Check if appliance actually has acoustic signature

### Problem: Sampling rate mismatch
**Error**: "Skipping file (different sampling rate)"
**Solution**: 
```matlab
% Resample all files to same rate first
[y, Fs] = audioread('file.wav');
y_resampled = resample(y, 44100, Fs);
audiowrite('file_resampled.wav', y_resampled, 44100);
```

---

## 💡 Tips for Best Results

### 1. **Recording Quality**
- ✅ Record as close as possible to appliance
- ✅ Minimize background noise
- ✅ Use consistent recording duration (e.g., 5 seconds)
- ✅ Ensure appliance is at steady-state operation

### 2. **Data Organization**
- ✅ Use clear naming: `[Appliance]_[State]` (e.g., `Kettle_ON`)
- ✅ Record multiple clips for averaging
- ✅ Include both ON and OFF states
- ✅ Record at same time of day to minimize ambient variation

### 3. **Analysis Strategy**
1. Start with 3-5 clips per appliance/state
2. Identify if signatures exist
3. If promising, collect 10-20 clips for robust averaging
4. Use signatures for feature engineering

### 4. **Feature Selection** (for ML)
Once you have signature frequencies:
```matlab
% Good features to extract:
% 1. Magnitude at signature frequencies
% 2. Energy in frequency bands
% 3. Presence/absence of specific harmonics
% 4. Spectral centroid, spread
% 5. Peak-to-average ratio
```

---

## 📚 Next Steps

After identifying signatures:

1. **Export features**: Use signature frequencies as features for ML
2. **Build classifier**: k-NN, SVM, or neural network
3. **Validate**: Test on held-out recordings
4. **Real-time**: Implement streaming detection

For your 4YP project, this connects to:
- **NILM (Non-Intrusive Load Monitoring)**: Audio-based alternative
- **Privacy-preserving**: On-device FFT processing
- **Unsupervised clustering**: Can cluster based on spectral features

---

## 📖 References

Based on your project literature:
- Oort (2025): FFT vs Hi-Feat clustering for heat pumps
- Petralia (2023): Appliance detection from smart meter data
- Armel (2012): Fourier harmonics for appliance signatures

---

## 🆘 Need Help?

Common issues and their solutions are in the Troubleshooting section above.

For MATLAB-specific questions:
- Check if required toolboxes are installed: `ver`
- Signal Processing Toolbox may be needed for some functions

For data issues:
- Verify WAV files are readable: `audioinfo('file.wav')`
- Check folder structure matches configuration
