% Run this script while recording. Both CSV files are written beside it.
demo_dir = fileparts(mfilename('fullpath'));
Fs = 48000;
Fc = 2000;
h = fir1(81, Fc/(Fs/2), 'low', blackman(82));
q = max(-32768, min(32767, round(h * 32768)));
writematrix(q(:), fullfile(demo_dir, 'coeff_lowpass_q15.csv'));
fprintf('Lowpass: order=81, taps=%d, Fc=%g Hz, Fs=%g Hz\n', numel(q), Fc, Fs);
h_asym = zeros(1,82);
h_asym(1) = 0.5;
h_asym(2) = -0.25;
h_asym(82) = 0.125;
q_asym = round(h_asym * 32768);
writematrix(q_asym(:), fullfile(demo_dir, 'coeff_asymmetric_q15.csv'));
fprintf('Asymmetric: %d independently supplied coefficients\n', numel(q_asym));
freqz(q/32768, 1, 4096, Fs);
title('81st-order FIR: quantized coefficients');
