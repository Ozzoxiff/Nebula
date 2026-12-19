class_name AudioGen
extends RefCounted

static func make_clay_sound(is_place: bool) -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.14
	var cnt := int(rate * dur)
	var data := PackedByteArray()
	data.resize(cnt * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337 if is_place else 7331
	var lp := 0.0
	for i in range(cnt):
		var t := float(i) / float(rate)
		var env := exp(-t * 34.0) * (1.0 - exp(-t * 300.0))
		var f0 := 170.0 if is_place else 130.0
		var f1 := 70.0 if is_place else 55.0
		var freq := lerpf(f0, f1, clampf(t / dur, 0.0, 1.0))
		var thump := sin(TAU * freq * t) * env
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		var crunch := lp * exp(-t * 55.0) * (1.0 - exp(-t * 600.0)) * (0.55 if is_place else 0.35)
		var click := sin(TAU * 950.0 * t) * exp(-t * 160.0) * (0.25 if is_place else 0.1)
		data.encode_s16(i * 2, int(clamp(thump * 0.75 + crunch + click, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

static func make_water_splash_soft() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.26
	var cnt := int(rate * dur)
	var data := PackedByteArray()
	data.resize(cnt * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var lp1 := 0.0
	var lp2 := 0.0
	for i in range(cnt):
		var t := float(i) / float(rate)
		var f_bub := lerpf(260.0, 115.0, clampf(t / 0.14, 0.0, 1.0))
		var bub := sin(TAU * f_bub * t) * (1.0 - exp(-t * 140.0)) * exp(-t * 26.0) * 0.55
		var tb := t - 0.055
		var bub2 := 0.0
		if tb > 0.0:
			var f2 := lerpf(210.0, 130.0, clampf(tb / 0.09, 0.0, 1.0))
			bub2 = sin(TAU * f2 * tb) * exp(-tb * 38.0) * 0.26
		lp1 = lerpf(lp1, rng.randf_range(-1.0, 1.0), 0.08)
		lp2 = lerpf(lp2, lp1, 0.18)
		var soft_whoosh := lp2 * (1.0 - exp(-t * 70.0)) * exp(-t * 16.0) * 0.38
		data.encode_s16(i * 2, int(clamp(bub + bub2 + soft_whoosh, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

static func _add_epiano(buf: PackedFloat32Array, rate: int, start_t: float, dur: float, freq: float, amp: float) -> void:
	var i0 := int(start_t * rate)
	var count := int(dur * rate)
	var n := buf.size()
	for k in range(count):
		var idx := i0 + k
		if idx < 0 or idx >= n: continue
		var t := float(k) / float(rate)
		var fade := clampf(float(count - k) / float(rate) * 12.0, 0.0, 1.0)
		var env := (1.0 - exp(-t * 55.0)) * exp(-t * 2.4) * fade
		var ph := TAU * freq * t
		var trem := 1.0 + 0.04 * sin(TAU * 4.5 * t)
		buf[idx] += (sin(ph) + 0.28 * sin(2.0 * ph) * exp(-t * 5.0) + 0.08 * sin(3.0 * ph) * exp(-t * 8.0)) * env * trem * amp

static func _add_bass(buf: PackedFloat32Array, rate: int, start_t: float, dur: float, freq: float, amp: float) -> void:
	var i0 := int(start_t * rate)
	var count := int(dur * rate)
	var n := buf.size()
	for k in range(count):
		var idx := i0 + k
		if idx < 0 or idx >= n: continue
		var t := float(k) / float(rate)
		var fade := clampf(float(count - k) / float(rate) * 10.0, 0.0, 1.0)
		var env := (1.0 - exp(-t * 75.0)) * exp(-t * 3.2) * fade
		var ph := TAU * freq * t
		buf[idx] += (sin(ph) + 0.32 * sin(2.0 * ph) * exp(-t * 9.0)) * env * amp

static func _add_brush(buf: PackedFloat32Array, rate: int, start_t: float, dur: float, amp: float, rng: RandomNumberGenerator) -> void:
	var i0 := int(start_t * rate)
	var count := int(dur * rate)
	var n := buf.size()
	var lp := 0.0
	for k in range(count):
		var idx := i0 + k
		if idx < 0 or idx >= n: continue
		var t := float(k) / float(rate)
		var env := (1.0 - exp(-t * 110.0)) * exp(-t * 22.0)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.2)
		buf[idx] += lp * env * amp

static func _add_hat(buf: PackedFloat32Array, rate: int, start_t: float, dur: float, amp: float, rng: RandomNumberGenerator) -> void:
	var i0 := int(start_t * rate)
	var count := int(dur * rate)
	var n := buf.size()
	var lp := 0.0
	for k in range(count):
		var idx := i0 + k
		if idx < 0 or idx >= n: continue
		var t := float(k) / float(rate)
		var env := exp(-t * 48.0) * (1.0 - exp(-t * 400.0))
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.55)
		buf[idx] += (noise - lp * 0.75) * env * amp

static func make_jazz_loop() -> AudioStreamWAV:
	var rate := 12000
	var bars := 8
	var bar_dur := 2.0
	var dur := float(bars) * bar_dur
	var cnt := int(rate * dur)
	var buf := PackedFloat32Array()
	buf.resize(cnt)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9090
	var chords: Array = [
		[146.83, 174.61, 220.00, 261.63, 329.63], [98.00, 123.47, 174.61, 220.00, 293.66],
		[130.81, 164.81, 196.00, 246.94, 329.63], [110.00, 164.81, 196.00, 261.63, 329.63],
		[146.83, 174.61, 220.00, 261.63, 329.63], [98.00, 123.47, 174.61, 220.00, 293.66],
		[164.81, 196.00, 246.94, 293.66], [110.00, 164.81, 196.00, 277.18]
	]
	var bass_notes: Array = [
		[73.42, 87.31, 110.00, 130.81], [98.00, 123.47, 146.83, 174.61],
		[65.41, 82.41, 98.00, 123.47], [55.00, 65.41, 82.41, 98.00],
		[73.42, 87.31, 110.00, 130.81], [98.00, 123.47, 146.83, 174.61],
		[82.41, 98.00, 123.47, 146.83], [55.00, 82.41, 110.00, 138.59]
	]
	for bar in range(bars):
		var t_bar := float(bar) * bar_dur
		var chord: Array = chords[bar]
		var bass: Array = bass_notes[bar]
		for b in range(4): _add_bass(buf, rate, t_bar + float(b) * 0.5, 0.46, float(bass[b]), 0.34)
		var comp_times: Array = [0.0, 0.75] if bar < 4 else [0.25, 1.0]
		for note_f in chord:
			_add_epiano(buf, rate, t_bar + float(comp_times[0]), 1.05, float(note_f), 0.085)
			_add_epiano(buf, rate, t_bar + float(comp_times[1]), 0.80, float(note_f), 0.058)
		_add_brush(buf, rate, t_bar + 0.5, 0.28, 0.14, rng)
		_add_brush(buf, rate, t_bar + 1.5, 0.28, 0.14, rng)
		for step in range(8):
			var swing := 0.09 if (step % 2 == 1) else 0.0
			_add_hat(buf, rate, t_bar + float(step) * 0.25 + swing, 0.08, 0.045 if step % 2 == 0 else 0.03, rng)
	var mel: Array = [
		[0.0, 440.00], [0.75, 523.25], [1.5, 392.00], [2.0, 493.88], [2.75, 440.00], [3.5, 392.00],
		[4.0, 329.63], [4.75, 392.00], [5.5, 493.88], [6.0, 523.25], [6.75, 440.00], [7.5, 349.23],
		[8.0, 440.00], [8.75, 392.00], [9.5, 349.23], [10.0, 392.00], [10.75, 349.23], [11.5, 293.66],
		[12.0, 329.63], [12.75, 392.00], [13.5, 493.88], [14.0, 440.00], [14.75, 415.30], [15.5, 349.23]
	]
	for m in mel: _add_epiano(buf, rate, float(m[0]), 0.75, float(m[1]), 0.095)
	var peak := 0.001
	for i in range(cnt):
		if absf(buf[i]) > peak: peak = absf(buf[i])
	var gain := 0.55 / peak
	var data := PackedByteArray()
	data.resize(cnt * 2)
	for i in range(cnt): data.encode_s16(i * 2, int(clamp(buf[i] * gain, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = cnt
	return wav

static func get_track_names() -> Array[String]:
	return [
		"1. Острівний Джаз",
		"2. Лоу-фай Дощ",
		"3. Морський Вальс",
		"4. Нічний Синт",
		"5. Ранковий Бриз ★"
	]

static func make_track(idx: int) -> AudioStreamWAV:
	match clampi(idx, 0, 4):
		1: return make_lofi_rain_loop()
		2: return make_waltz_loop()
		3: return make_synth_loop()
		4: return make_breeze_loop()
		_: return make_jazz_loop()

static func make_chime_sound() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.85
	var cnt := int(rate * dur)
	var data := PackedByteArray()
	data.resize(cnt * 2)
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.50]
	for i in range(cnt):
		var t := float(i) / float(rate)
		var s := 0.0
		for n_i in range(notes.size()):
			var tn := t - float(n_i) * 0.09
			if tn < 0.0: continue
			var env := (1.0 - exp(-tn * 140.0)) * exp(-tn * 4.5)
			var f: float = notes[n_i]
			s += (sin(TAU * f * tn) + 0.25 * sin(TAU * f * 2.0 * tn) * exp(-tn * 9.0)) * env * 0.24
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

# Track 5 (Secret Reward): Bright marimba/harp morning breeze (F major)
static func make_breeze_loop() -> AudioStreamWAV:
	var rate := 12000
	var bars := 4
	var bar_dur := 2.4
	var cnt := int(rate * float(bars) * bar_dur)
	var buf := PackedFloat32Array()
	buf.resize(cnt)
	var chords: Array = [
		[174.61, 220.00, 261.63, 329.63],
		[146.83, 174.61, 220.00, 261.63],
		[116.54, 146.83, 174.61, 220.00],
		[130.81, 164.81, 196.00, 261.63]
	]
	var mel: Array = [
		[523.25, 659.25, 783.99, 659.25, 880.00, 783.99],
		[587.33, 698.46, 880.00, 698.46, 659.25, 587.33],
		[466.16, 587.33, 698.46, 587.33, 659.25, 523.25],
		[523.25, 659.25, 783.99, 1046.50, 880.00, 783.99]
	]
	for bar in range(bars):
		var t0 := float(bar) * bar_dur
		for f in chords[bar]:
			_add_pad(buf, rate, t0, bar_dur + 0.12, float(f), 0.10)
		var bar_mel: Array = mel[bar]
		for i in range(bar_mel.size()):
			_add_epiano(buf, rate, t0 + float(i) * 0.4, 0.72, float(bar_mel[i]), 0.125)
	return _finalize_loop(buf, rate, 0.50)

static func _finalize_loop(buf: PackedFloat32Array, rate: int, target_amp := 0.52) -> AudioStreamWAV:
	var cnt := buf.size()
	var peak := 0.001
	for i in range(cnt):
		if absf(buf[i]) > peak: peak = absf(buf[i])
	var gain := target_amp / peak
	var data := PackedByteArray()
	data.resize(cnt * 2)
	for i in range(cnt):
		data.encode_s16(i * 2, int(clampf(buf[i] * gain, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = cnt
	return wav

static func _add_pad(buf: PackedFloat32Array, rate: int, start_t: float, dur: float, freq: float, amp: float) -> void:
	var i0 := int(start_t * rate)
	var count := int(dur * rate)
	var n := buf.size()
	for k in range(count):
		var idx := i0 + k
		if idx < 0 or idx >= n: continue
		var t := float(k) / float(rate)
		var attack := clampf(t / 0.55, 0.0, 1.0)
		var release := clampf(float(count - k) / float(rate) / 0.65, 0.0, 1.0)
		var env := attack * release
		var ph := TAU * freq * t
		buf[idx] += (sin(ph) * 0.65 + sin(ph * 1.004) * 0.35 + sin(ph * 2.0) * 0.10) * env * amp

static func _add_kick(buf: PackedFloat32Array, rate: int, start_t: float, amp: float) -> void:
	var i0 := int(start_t * rate)
	var count := int(0.18 * rate)
	var n := buf.size()
	var ph := 0.0
	for k in range(count):
		var idx := i0 + k
		if idx < 0 or idx >= n: continue
		var t := float(k) / float(rate)
		var freq := lerpf(135.0, 42.0, clampf(t / 0.09, 0.0, 1.0))
		ph += TAU * freq / float(rate)
		var env := exp(-t * 22.0) * (1.0 - exp(-t * 400.0))
		buf[idx] += sin(ph) * env * amp

static func _add_snare(buf: PackedFloat32Array, rate: int, start_t: float, amp: float, rng: RandomNumberGenerator) -> void:
	var i0 := int(start_t * rate)
	var count := int(0.16 * rate)
	var n := buf.size()
	var lp := 0.0
	for k in range(count):
		var idx := i0 + k
		if idx < 0 or idx >= n: continue
		var t := float(k) / float(rate)
		var env := exp(-t * 28.0) * (1.0 - exp(-t * 500.0))
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.35)
		var body := sin(TAU * 185.0 * t) * exp(-t * 45.0) * 0.35
		buf[idx] += (lp * 0.8 + body) * env * amp

static func _add_saw_bass(buf: PackedFloat32Array, rate: int, start_t: float, dur: float, freq: float, amp: float) -> void:
	var i0 := int(start_t * rate)
	var count := int(dur * rate)
	var n := buf.size()
	var lp := 0.0
	for k in range(count):
		var idx := i0 + k
		if idx < 0 or idx >= n: continue
		var t := float(k) / float(rate)
		var fade := clampf(float(count - k) / float(rate) * 18.0, 0.0, 1.0)
		var env := (1.0 - exp(-t * 120.0)) * exp(-t * 5.0) * fade
		var raw := 2.0 * fmod(freq * t, 1.0) - 1.0
		lp = lerpf(lp, raw, 0.24)
		buf[idx] += (lp * 0.75 + sin(TAU * freq * t) * 0.45) * env * amp

static func _add_flute(buf: PackedFloat32Array, rate: int, start_t: float, dur: float, freq: float, amp: float) -> void:
	var i0 := int(start_t * rate)
	var count := int(dur * rate)
	var n := buf.size()
	for k in range(count):
		var idx := i0 + k
		if idx < 0 or idx >= n: continue
		var t := float(k) / float(rate)
		var attack := clampf(t / 0.07, 0.0, 1.0)
		var release := clampf(float(count - k) / float(rate) / 0.12, 0.0, 1.0)
		var vib := 1.0 + 0.006 * sin(TAU * 5.4 * t)
		var ph := TAU * freq * vib * t
		buf[idx] += (sin(ph) * 0.8 + sin(2.0 * ph) * 0.18 + sin(3.0 * ph) * 0.04) * attack * release * amp

# Track 2: Slow dusty Lo-Fi Rain beat (72 BPM, C minor / Ab major feel)
static func make_lofi_rain_loop() -> AudioStreamWAV:
	var rate := 12000
	var bars := 4
	var bar_dur := 3.2
	var cnt := int(rate * float(bars) * bar_dur)
	var buf := PackedFloat32Array()
	buf.resize(cnt)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31415
	# Soft rain / vinyl crackle bed
	var rlp := 0.0
	for i in range(cnt):
		var n := rng.randf_range(-1.0, 1.0)
		rlp = lerpf(rlp, n, 0.09)
		var crackle := 0.0
		if rng.randf() < 0.0018:
			crackle = rng.randf_range(-0.22, 0.22)
		buf[i] += rlp * 0.055 + crackle * 0.35
	var chords: Array = [
		[130.81, 155.56, 196.00, 233.08], # Cm7
		[103.83, 155.56, 196.00, 233.08], # Abmaj7
		[116.54, 174.61, 207.65, 261.63], # Bb7sus
		[98.00, 146.83, 174.61, 233.08]   # Gm7
	]
	var bell: Array = [
		[0.0, 523.25], [1.2, 466.16], [2.4, 392.00],
		[0.4, 622.25], [1.6, 523.25], [2.8, 466.16],
		[0.0, 587.33], [1.2, 523.25], [2.0, 466.16],
		[0.8, 392.00], [1.8, 466.16], [2.6, 523.25]
	]
	for bar in range(bars):
		var t0 := float(bar) * bar_dur
		for f in chords[bar]:
			_add_pad(buf, rate, t0, bar_dur + 0.1, float(f), 0.11)
		_add_kick(buf, rate, t0 + 0.0, 0.42)
		_add_kick(buf, rate, t0 + 1.8, 0.32)
		_add_snare(buf, rate, t0 + 0.8, 0.22, rng)
		_add_snare(buf, rate, t0 + 2.4, 0.22, rng)
		for i in range(3):
			var b: Array = bell[bar * 3 + i]
			_add_epiano(buf, rate, t0 + float(b[0]), 1.15, float(b[1]), 0.10)
	return _finalize_loop(buf, rate, 0.50)

# Track 3: Cheerful 3/4 Sea Waltz (G major, boom-chick-chick!)
static func make_waltz_loop() -> AudioStreamWAV:
	var rate := 12000
	var bars := 8
	var beat := 0.52
	var bar_dur := beat * 3.0
	var cnt := int(rate * float(bars) * bar_dur)
	var buf := PackedFloat32Array()
	buf.resize(cnt)
	var roots: Array = [98.00, 98.00, 130.81, 146.83, 123.47, 130.81, 146.83, 98.00]
	var chords: Array = [
		[196.00, 246.94, 293.66], [196.00, 246.94, 293.66],
		[261.63, 329.63, 392.00], [293.66, 369.99, 440.00],
		[246.94, 293.66, 392.00], [261.63, 329.63, 392.00],
		[293.66, 369.99, 440.00], [196.00, 246.94, 293.66]
	]
	var mel: Array = [
		[392.00, 493.88, 587.33], [659.25, 587.33, 493.88],
		[523.25, 659.25, 523.25], [587.33, 440.00, 493.88],
		[587.33, 659.25, 783.99], [659.25, 523.25, 587.33],
		[493.88, 440.00, 369.99], [392.00, 0.0, 0.0]
	]
	for bar in range(bars):
		var t0 := float(bar) * bar_dur
		_add_bass(buf, rate, t0, beat * 0.9, float(roots[bar]), 0.36)
		for b_i in [1, 2]:
			for f in chords[bar]:
				_add_epiano(buf, rate, t0 + float(b_i) * beat, beat * 0.55, float(f), 0.075)
		var bar_mel: Array = mel[bar]
		for m_i in range(3):
			var mf: float = float(bar_mel[m_i])
			if mf > 0.0:
				var dur := beat * (2.6 if bar == 7 and m_i == 0 else 0.92)
				_add_flute(buf, rate, t0 + float(m_i) * beat, dur, mf, 0.14)
	return _finalize_loop(buf, rate, 0.52)

# Track 4: Retro Night Synthwave (A minor, driving 8th-note bass + arp)
static func make_synth_loop() -> AudioStreamWAV:
	var rate := 12000
	var bars := 4
	var bar_dur := 2.4
	var cnt := int(rate * float(bars) * bar_dur)
	var buf := PackedFloat32Array()
	buf.resize(cnt)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8080
	var roots: Array = [55.00, 43.65, 65.41, 49.00] # A, F, C, G
	var arps: Array = [
		[440.00, 523.25, 659.25, 523.25],
		[349.23, 440.00, 523.25, 440.00],
		[523.25, 659.25, 783.99, 659.25],
		[392.00, 493.88, 587.33, 493.88]
	]
	for bar in range(bars):
		var t0 := float(bar) * bar_dur
		var rf: float = float(roots[bar])
		_add_pad(buf, rate, t0, bar_dur + 0.08, rf * 4.0, 0.08)
		_add_pad(buf, rate, t0, bar_dur + 0.08, rf * 6.0, 0.06)
		for step in range(8):
			var ts := t0 + float(step) * (bar_dur / 8.0)
			_add_saw_bass(buf, rate, ts, 0.24, rf * (2.0 if step % 2 == 1 else 1.0), 0.28)
			var af: float = float(arps[bar][step % 4])
			_add_flute(buf, rate, ts, 0.22, af, 0.075)
			if step == 0 or step == 4:
				_add_kick(buf, rate, ts, 0.44)
			elif step == 2 or step == 6:
				_add_snare(buf, rate, ts, 0.26, rng)
			_add_hat(buf, rate, ts + 0.15, 0.05, 0.025, rng)
	return _finalize_loop(buf, rate, 0.54)
