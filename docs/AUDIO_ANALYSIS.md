# Music analysis

1. Decode locally. Cache validated chart JSON using SHA-256, genre and analysis version 9. The digest only identifies a cache entry and score. On cache hits recompute visual envelopes and rests.
2. Sample 10 ms frames. Two filters split low, middle and high energy. A 256-point Hann-windowed FFT measures positive spectral change. Combine it with weighted band changes to find onsets with a 150 ms refractory period.
3. Estimate pulse spacing with onset autocorrelation over eight seconds, moving two seconds per estimate. Accept 60–180 BPM candidates with at least 35% onset support. Briefly carry the last reliable estimate and suppress likely octave jumps. Otherwise use energy and separated onsets.
4. Classify energy transitions. Compare normalized RMS and three band averages to reuse similar phrase IDs. This is a timbral similarity heuristic. It does not identify lyrics, instruments or exact chorus boundaries.
5. Schedule volleys on a subset of beats. Fill long gaps from audible attack templates. The Director chooses directions and forms at warning time. Local tempo and energy drive cruising speed up to 1.65×. Short pulses can reach 2.5×. Player velocity stays constant.
6. Very low energy lasting at least 250 ms freezes danger. Thawing grants 150 ms of grace. A track with no audible events is rejected.

F2 shows tempo, relative speed, confidence and band activity. Confidence describes the last stored tempo marker, not a calibrated probability. Changes to feature extraction require a cache version bump.
