extends Node
## Autoload: record / import / preview a short hurt clip (menu + in-game).

const MAX_SECONDS := 2.0
const SAVE_PATH := "user://hurt_sound.wav"
## Noise gate: samples below this (0-1) are silenced.
const GATE_THRESHOLD := 0.012
const GATE_HOLD := 0.02  ## seconds of soft hold
const ANTI_DELAY_SEC := 0.12  ## trim start (mic latency)
const TARGET_PEAK_DB := -6.0
const RECORD_BUS := "HurtRecord"
const MIC_PLAYER_NAME := "HurtMicInput"
const PREVIEW_PLAYER_NAME := "HurtPreview"

var stream: AudioStream = null
var source_label: String = ""  ## "Recorded sound" | filename | empty
var selected_device: String = ""
var system_default_device: String = ""  ## OS default at startup / refresh
var _recording: bool = false
var _record_effect: AudioEffectRecord = null
var _capture_effect: AudioEffectCapture = null
var _record_bus_idx: int = -1
var _mic_player: AudioStreamPlayer = null
var _preview_player: AudioStreamPlayer = null
var _peak: float = 0.0
var _peak_display: float = 0.0
## Full imported WAV kept for the trim UI (before the 2s window is applied).
var _import_full_wav: AudioStreamWAV = null
var _import_source_name: String = ""
var _import_duration_hint: float = 0.0

signal recording_finished(success: bool)
signal stream_changed(stream: AudioStream)
signal peak_changed(peak: float)


func _ready() -> void:
	_ensure_record_bus()
	_capture_system_default_device()
	load_from_disk()
	# Restore saved device if any (settings applies later too)
	_refresh_default_device()
	set_process(true)


func _process(delta: float) -> void:
	_update_peak(delta)


func has_stream() -> bool:
	return stream != null


func get_status_text() -> String:
	if stream == null:
		return "No hurt sound set"
	if source_label.is_empty():
		return "Hurt sound ready"
	return source_label


func get_input_devices() -> PackedStringArray:
	var list := AudioServer.get_input_device_list()
	var filtered := PackedStringArray()
	for d in list:
		var name := str(d)
		# Skip generic "Default" entry — we mark the real default device instead
		if name.strip_edges().to_lower() == "default":
			continue
		filtered.append(name)
	if filtered.is_empty():
		return list
	return filtered


func get_input_device_labels() -> PackedStringArray:
	## Display names with (default) on the OS default device.
	var devices := get_input_devices()
	var default_dev := get_default_input_device()
	var labels := PackedStringArray()
	for d in devices:
		if not default_dev.is_empty() and d == default_dev:
			labels.append("%s (default)" % d)
		else:
			labels.append(d)
	return labels


func _capture_system_default_device() -> void:
	## Resolve the real OS default *recording* device (not Godot list order).
	var devices := get_input_devices()
	var prev: String = str(AudioServer.input_device).strip_edges()

	var os_name := _query_os_default_recording_name()
	system_default_device = _match_device_name(os_name, devices)

	# Godot sometimes expands "Default" to a real name — use as secondary signal
	if system_default_device.is_empty():
		AudioServer.input_device = "Default"
		var resolved: String = str(AudioServer.input_device).strip_edges()
		if not resolved.is_empty() and resolved.to_lower() != "default":
			system_default_device = _match_device_name(resolved, devices)

	# Restore previous selection (never leave AudioServer stuck on a wrong probe)
	if not selected_device.is_empty() and selected_device in devices:
		AudioServer.input_device = selected_device
	elif not prev.is_empty() and prev.to_lower() != "default" and prev in devices:
		AudioServer.input_device = prev
	elif not system_default_device.is_empty():
		AudioServer.input_device = system_default_device
	elif devices.size() > 0:
		AudioServer.input_device = devices[0]


func _match_device_name(os_name: String, devices: PackedStringArray) -> String:
	## Map OS friendly name → Godot AudioServer device string.
	if os_name.is_empty() or devices.is_empty():
		return ""
	var want := os_name.strip_edges().to_lower()
	# Exact
	for d in devices:
		if str(d).to_lower() == want:
			return d
	# Godot often formats "Name (Adapter)" — match if either side contains the other
	for d in devices:
		var dl := str(d).to_lower()
		if want in dl or dl in want:
			return d
	# Token overlap (e.g. "Analogue 1 + 2" vs "Analogue 1 + 2 (Focusrite Usb Audio)")
	var best := ""
	var best_score := 0
	var tokens := want.split(" ", false)
	for d in devices:
		var dl := str(d).to_lower()
		var score := 0
		for tok in tokens:
			if tok.length() < 2:
				continue
			if tok in dl:
				score += tok.length()
		if score > best_score:
			best_score = score
			best = d
	# Require a meaningful overlap so we don't pick a random Patchd bus
	if best_score >= 6:
		return best
	return ""


func _query_os_default_recording_name() -> String:
	## Windows 10+: default capture device friendly name (matches Sound Settings).
	if OS.get_name() != "Windows":
		return ""
	# 1) WinRT GetDefaultAudioCaptureId → GUID → registry FriendlyName
	var ps := """
$ErrorActionPreference = 'SilentlyContinue'
try {
  [Windows.Media.Devices.MediaDevice,Windows.Media.Devices,ContentType=WindowsRuntime] | Out-Null
  $id = [Windows.Media.Devices.MediaDevice]::GetDefaultAudioCaptureId([Windows.Media.Devices.AudioDeviceRole]::Default)
  if (-not $id) { return }
  # id contains {0.0.1.00000000}.{GUID}
  if ($id -match '\\{([0-9a-fA-F-]{36})\\}') {
    $guid = $Matches[1]
    $base = "HKLM:\\SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\MMDevices\\Audio\\Capture\\{$guid}\\Properties"
    # PKEY_Device_FriendlyName
    $prop = Get-ItemProperty -Path $base -Name '{a45c254e-df1c-4efd-8020-67d146a850e0},14' -ErrorAction SilentlyContinue
    if ($prop) {
      $val = $prop.'{a45c254e-df1c-4efd-8020-67d146a850e0},14'
      if ($val) { $val; return }
    }
  }
} catch {}
try {
  # 2) Fallback COM enumerator with correct vtable (EnumAudioEndpoints first)
  Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class DefRec {
  [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class Enu {}
  [Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IMMDeviceEnumerator {
    void EnumAudioEndpoints(int dataFlow, int state, out IntPtr devices);
    void GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice device);
  }
  [Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IMMDevice {
    void Activate(ref Guid id, int ctx, IntPtr p, out IntPtr o);
    void OpenPropertyStore(int access, out IPropertyStore store);
  }
  [Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IPropertyStore {
    void GetCount(out uint cProps);
    void GetAt(uint iProp, out PROPERTYKEY pkey);
    void GetValue(ref PROPERTYKEY key, out PROPVARIANT pv);
  }
  [StructLayout(LayoutKind.Sequential)] public struct PROPERTYKEY { public Guid fmtid; public uint pid; }
  [StructLayout(LayoutKind.Sequential)] public struct PROPVARIANT {
    public short vt; public short w1; public short w2; public short w3; public IntPtr p; public int p2;
  }
  public static string Run() {
    var enu = (IMMDeviceEnumerator)(object)new Enu();
    IMMDevice dev;
    enu.GetDefaultAudioEndpoint(1, 0, out dev); // eCapture, eConsole
    IPropertyStore store;
    dev.OpenPropertyStore(0, out store);
    var key = new PROPERTYKEY();
    key.fmtid = new Guid("A45C254E-DF1C-4EFD-8020-67D146A850E0");
    key.pid = 14;
    PROPVARIANT pv;
    store.GetValue(ref key, out pv);
    if (pv.vt == 31 || pv.vt == 8) return Marshal.PtrToStringUni(pv.p);
    return "";
  }
}
'@
  [DefRec]::Run()
} catch { }
"""
	var out: Array = []
	var _err: Array = []
	var code := OS.execute(
		"powershell",
		PackedStringArray(["-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", ps]),
		out,
		true,
		false
	)
	if code != 0 and out.is_empty():
		return ""
	for line in out:
		var s := str(line).strip_edges()
		# Skip PowerShell noise
		if s.is_empty():
			continue
		if s.begins_with("Exception") or s.begins_with("At ") or s.begins_with("+"):
			continue
		return s
	return ""


func get_default_input_device() -> String:
	if system_default_device.is_empty():
		_capture_system_default_device()
	return system_default_device


func set_input_device(device_name: String) -> void:
	selected_device = device_name
	if not device_name.is_empty():
		AudioServer.input_device = device_name


func _refresh_default_device() -> void:
	if selected_device.is_empty():
		selected_device = get_default_input_device()
	if not selected_device.is_empty():
		AudioServer.input_device = selected_device


func load_from_disk() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		stream = null
		source_label = ""
		return
	var bytes := FileAccess.get_file_as_bytes(SAVE_PATH)
	stream = _wav_from_bytes(bytes)
	if stream is AudioStreamWAV:
		stream = _ensure_stereo(stream as AudioStreamWAV)
		(stream as AudioStreamWAV).save_to_wav(SAVE_PATH)
		source_label = "Recorded sound"
	elif stream:
		source_label = "Recorded sound"
	stream_changed.emit(stream)


func supported_import_extensions() -> PackedStringArray:
	return PackedStringArray(["wav", "ogg", "mp3", "oga"])


func import_from_path(path: String) -> bool:
	## Loads a file into `_import_full_wav` when possible. Prefer `import_and_trim` / trim UI.
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	var loaded: AudioStream = _load_audio_file(path)
	if loaded == null:
		return false
	_import_source_name = path.get_file()
	_import_duration_hint = 0.0
	if loaded != null:
		var L0: float = loaded.get_length()
		if L0 > 0.0 and not is_inf(L0):
			_import_duration_hint = L0
	var wav := _to_wav(loaded)
	if wav == null or wav.data.is_empty():
		# Non-WAV (OGG/MP3): store stream; trim UI may still show length via get_length()
		stream = loaded
		_import_full_wav = null
		source_label = path.get_file()
		stream_changed.emit(stream)
		_push_stream_to_network()
		return true
	wav = _ensure_stereo(wav)
	_import_full_wav = wav
	# Do not auto-slice yet — trim dialog chooses the window
	stream = wav
	source_label = path.get_file()
	return true


func _load_audio_file(path: String) -> AudioStream:
	if path.begins_with("res://"):
		var res = load(path)
		return res as AudioStream if res is AudioStream else null
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var lower := path.get_extension().to_lower()
	match lower:
		"wav":
			return _wav_from_bytes(bytes)
		"ogg", "oga":
			# load_from_buffer is a static method on AudioStreamOggVorbis (Godot 4.x)
			return AudioStreamOggVorbis.load_from_buffer(bytes)
		"mp3":
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			return mp3
		_:
			# Last resort: try WAV parse (some files mislabeled)
			var as_wav := _wav_from_bytes(bytes)
			if as_wav:
				return as_wav
			return null


func _to_wav(s: AudioStream) -> AudioStreamWAV:
	if s is AudioStreamWAV:
		return (s as AudioStreamWAV)
	return null


func get_import_duration() -> float:
	if _import_full_wav != null and _import_full_wav.mix_rate > 0:
		var ch := 2 if _import_full_wav.stereo else 1
		var bps := 1 if _import_full_wav.format == AudioStreamWAV.FORMAT_8_BITS else 2
		if _import_full_wav.format != AudioStreamWAV.FORMAT_IMA_ADPCM and not _import_full_wav.data.is_empty():
			var frames := _import_full_wav.data.size() / maxi(ch * bps, 1)
			return float(frames) / float(_import_full_wav.mix_rate)
	if _import_duration_hint > 0.0:
		return _import_duration_hint
	if stream != null:
		var L: float = stream.get_length()
		if L > 0.0 and not is_inf(L):
			return L
	return 0.0


func apply_trim_window(start_sec: float, duration_sec: float = MAX_SECONDS) -> bool:
	## Slice `_import_full_wav` (or current stream if WAV) into [start, start+duration] and save.
	var src: AudioStreamWAV = _import_full_wav
	if src == null and stream is AudioStreamWAV:
		src = stream as AudioStreamWAV
	if src == null:
		return false
	var dur := clampf(duration_sec, 0.05, MAX_SECONDS)
	var start := maxf(start_sec, 0.0)
	var total := get_import_duration()
	if total <= 0.0 and src == _import_full_wav:
		# recompute from src
		var ch0 := 2 if src.stereo else 1
		var bps0 := 1 if src.format == AudioStreamWAV.FORMAT_8_BITS else 2
		total = float(src.data.size() / maxi(ch0 * bps0, 1)) / float(maxi(src.mix_rate, 1))
	if total > 0.0 and start + dur > total:
		start = maxf(total - dur, 0.0)
	var sliced := _slice_wav(src, start, dur)
	if sliced == null:
		return false
	sliced = _ensure_stereo(sliced)
	sliced = _normalize_peak(sliced, TARGET_PEAK_DB)
	stream = sliced
	sliced.save_to_wav(SAVE_PATH)
	if not _import_source_name.is_empty():
		source_label = "%s (%.2fs–%.2fs)" % [_import_source_name, start, start + dur]
	stream_changed.emit(stream)
	_push_stream_to_network()
	return true


func _slice_wav(wav: AudioStreamWAV, start_sec: float, duration_sec: float) -> AudioStreamWAV:
	if wav == null or wav.data.is_empty() or wav.mix_rate <= 0:
		return null
	if wav.format == AudioStreamWAV.FORMAT_IMA_ADPCM:
		return wav
	var ch := 2 if wav.stereo else 1
	var bps := 1 if wav.format == AudioStreamWAV.FORMAT_8_BITS else 2
	var frame_bytes := ch * bps
	var start_frame := int(start_sec * float(wav.mix_rate))
	var n_frames := int(duration_sec * float(wav.mix_rate))
	var start_b := start_frame * frame_bytes
	var end_b := mini((start_frame + n_frames) * frame_bytes, wav.data.size())
	if start_b >= wav.data.size() or end_b <= start_b:
		return null
	var out := AudioStreamWAV.new()
	out.format = wav.format
	out.mix_rate = wav.mix_rate
	out.stereo = wav.stereo
	out.data = wav.data.slice(start_b, end_b)
	return out


func start_recording() -> bool:
	if _recording:
		return false
	_refresh_default_device()
	_ensure_record_bus()
	if _record_effect == null:
		return false
	if selected_device.is_empty():
		selected_device = get_default_input_device()
	if not selected_device.is_empty():
		AudioServer.input_device = selected_device
	if _mic_player == null or not is_instance_valid(_mic_player):
		_mic_player = AudioStreamPlayer.new()
		_mic_player.name = MIC_PLAYER_NAME
		add_child(_mic_player)
	_mic_player.stream = AudioStreamMicrophone.new()
	_mic_player.bus = RECORD_BUS
	_mic_player.volume_db = 0.0
	_mic_player.play()
	# Clear previous recording buffer
	_record_effect.set_recording_active(false)
	_record_effect.set_recording_active(true)
	_recording = true
	_peak = 0.0
	get_tree().create_timer(MAX_SECONDS).timeout.connect(func() -> void:
		if _recording:
			stop_recording()
	, CONNECT_ONE_SHOT)
	return true


func stop_recording() -> void:
	if not _recording:
		return
	_recording = false
	if _mic_player and is_instance_valid(_mic_player):
		_mic_player.stop()
	if _record_effect:
		_record_effect.set_recording_active(false)
		var rec: AudioStreamWAV = _record_effect.get_recording()
		if rec and rec.data.size() > 0:
			stream = _trim_stream(rec, MAX_SECONDS)
			if stream is AudioStreamWAV:
				# Clean path: latency trim, stereo, short fade-in (anti-click), light normalize.
				# No gate / noise-floor math (those distorted the voice).
				stream = _trim_start(stream as AudioStreamWAV, ANTI_DELAY_SEC)
				stream = _ensure_stereo(stream as AudioStreamWAV)
				stream = _apply_fade_in(stream as AudioStreamWAV, 0.012)
				stream = _normalize_peak(stream as AudioStreamWAV, TARGET_PEAK_DB)
				(stream as AudioStreamWAV).save_to_wav(SAVE_PATH)
			source_label = "Recorded sound"
			stream_changed.emit(stream)
			recording_finished.emit(true)
			_push_stream_to_network()
		else:
			recording_finished.emit(false)
	else:
		recording_finished.emit(false)


func is_recording() -> bool:
	return _recording


func play_preview() -> bool:
	if stream == null:
		return false
	if _preview_player == null or not is_instance_valid(_preview_player):
		_preview_player = AudioStreamPlayer.new()
		_preview_player.name = PREVIEW_PLAYER_NAME
		add_child(_preview_player)
	_preview_player.stream = stream
	_preview_player.bus = "Master"
	_preview_player.play()
	return true


func get_stream_bytes() -> PackedByteArray:
	if FileAccess.file_exists(SAVE_PATH):
		return FileAccess.get_file_as_bytes(SAVE_PATH)
	return PackedByteArray()


func decode_wav_bytes(bytes: PackedByteArray) -> AudioStream:
	return _wav_from_bytes(bytes)


func set_stream_from_bytes(bytes: PackedByteArray) -> void:
	if bytes.is_empty():
		return
	var s := _wav_from_bytes(bytes)
	if s:
		stream = s
		source_label = "Recorded sound"
		stream_changed.emit(stream)


func get_peak() -> float:
	return _peak_display


func _update_peak(delta: float) -> void:
	var level := 0.0
	if _recording and _capture_effect:
		var frames: PackedVector2Array = _capture_effect.get_buffer(_capture_effect.get_frames_available())
		if frames.size() > 0:
			var acc := 0.0
			for f in frames:
				acc = maxf(acc, maxf(absf(f.x), absf(f.y)))
			level = clampf(acc, 0.0, 1.0)
	elif _preview_player and is_instance_valid(_preview_player) and _preview_player.playing:
		# Approximate while preview plays
		level = 0.35
	_peak = maxf(level, _peak * exp(-delta * 6.0))
	_peak_display = lerpf(_peak_display, _peak, clampf(delta * 12.0, 0.0, 1.0))
	peak_changed.emit(_peak_display)


func _ensure_record_bus() -> void:
	_record_bus_idx = AudioServer.get_bus_index(RECORD_BUS)
	if _record_bus_idx < 0:
		AudioServer.add_bus()
		_record_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_record_bus_idx, RECORD_BUS)
		# Mute so mic doesn't loop to speakers while recording
		AudioServer.set_bus_mute(_record_bus_idx, true)
		AudioServer.set_bus_send(_record_bus_idx, "Master")
	_record_effect = null
	_capture_effect = null
	for i in range(AudioServer.get_bus_effect_count(_record_bus_idx)):
		var fx := AudioServer.get_bus_effect(_record_bus_idx, i)
		if fx is AudioEffectRecord:
			_record_effect = fx as AudioEffectRecord
		elif fx is AudioEffectCapture:
			_capture_effect = fx as AudioEffectCapture
	if _record_effect == null:
		_record_effect = AudioEffectRecord.new()
		AudioServer.add_bus_effect(_record_bus_idx, _record_effect)
	if _capture_effect == null:
		_capture_effect = AudioEffectCapture.new()
		AudioServer.add_bus_effect(_record_bus_idx, _capture_effect)


func _trim_stream(s: AudioStream, max_sec: float) -> AudioStream:
	if s is AudioStreamWAV:
		var wav := s as AudioStreamWAV
		var rate := wav.mix_rate
		if rate <= 0:
			return wav
		var max_samples := int(max_sec * rate)
		var bytes_per_sample := 2
		if wav.format == AudioStreamWAV.FORMAT_8_BITS:
			bytes_per_sample = 1
		elif wav.format == AudioStreamWAV.FORMAT_IMA_ADPCM:
			return wav
		var channels := 2 if wav.stereo else 1
		var max_bytes := max_samples * bytes_per_sample * channels
		if wav.data.size() > max_bytes:
			wav.data = wav.data.slice(0, max_bytes)
		return wav
	return s



func _ensure_stereo(wav: AudioStreamWAV) -> AudioStreamWAV:
	if wav == null or wav.data.is_empty():
		return wav
	if not wav.stereo:
		wav = _mono_to_stereo(wav)
	else:
		wav = _copy_left_to_right_if_silent(wav)
	return wav


func _mono_to_stereo(wav: AudioStreamWAV) -> AudioStreamWAV:
	var src := wav.data
	var out := PackedByteArray()
	if wav.format == AudioStreamWAV.FORMAT_8_BITS:
		out.resize(src.size() * 2)
		for i in range(src.size()):
			var s: int = src[i]
			out[i * 2] = s
			out[i * 2 + 1] = s
	else:
		var n: int = src.size()
		out.resize(n * 2)
		var oi: int = 0
		var i: int = 0
		while i + 1 < n:
			out[oi] = src[i]
			out[oi + 1] = src[i + 1]
			out[oi + 2] = src[i]
			out[oi + 3] = src[i + 1]
			oi += 4
			i += 2
	wav.data = out
	wav.stereo = true
	return wav


func _copy_left_to_right_if_silent(wav: AudioStreamWAV) -> AudioStreamWAV:
	## Stereo buffer with silent right (common for mono mics) → duplicate L into R.
	if not wav.stereo or wav.data.is_empty():
		return wav
	var data := wav.data
	var right_energy: float = 0.0
	var left_energy: float = 0.0
	var frames: int = 0
	if wav.format == AudioStreamWAV.FORMAT_8_BITS:
		var i: int = 0
		while i + 1 < data.size():
			var l: float = absf((float(data[i]) - 128.0) / 128.0)
			var r: float = absf((float(data[i + 1]) - 128.0) / 128.0)
			left_energy += l
			right_energy += r
			frames += 1
			i += 2
		if frames > 0 and right_energy / float(frames) < 0.002 and left_energy / float(frames) > 0.002:
			i = 0
			while i + 1 < data.size():
				data[i + 1] = data[i]
				i += 2
			wav.data = data
	else:
		var i2: int = 0
		while i2 + 3 < data.size():
			var l_s: int = data[i2] | (data[i2 + 1] << 8)
			if l_s >= 32768:
				l_s -= 65536
			var r_s: int = data[i2 + 2] | (data[i2 + 3] << 8)
			if r_s >= 32768:
				r_s -= 65536
			left_energy += absf(float(l_s) / 32768.0)
			right_energy += absf(float(r_s) / 32768.0)
			frames += 1
			i2 += 4
		if frames > 0 and right_energy / float(frames) < 0.002 and left_energy / float(frames) > 0.002:
			i2 = 0
			while i2 + 3 < data.size():
				data[i2 + 2] = data[i2]
				data[i2 + 3] = data[i2 + 1]
				i2 += 4
			wav.data = data
	return wav


func _apply_fade_in(wav: AudioStreamWAV, seconds: float) -> AudioStreamWAV:
	## Linear fade-in to remove start click without changing tone.
	if wav == null or seconds <= 0.0 or wav.data.is_empty():
		return wav
	var rate: int = maxi(wav.mix_rate, 1)
	var fade_frames: int = int(seconds * float(rate))
	if fade_frames <= 1:
		return wav
	var data := wav.data
	var channels: int = 2 if wav.stereo else 1
	if wav.format == AudioStreamWAV.FORMAT_8_BITS:
		var frame_bytes: int = channels
		var max_f: int = mini(fade_frames, data.size() / frame_bytes)
		for f in range(max_f):
			var g: float = float(f) / float(max_f)
			var base: int = f * frame_bytes
			for c in range(channels):
				var v: float = (float(data[base + c]) - 128.0) * g
				data[base + c] = int(clampf(v + 128.0, 0.0, 255.0))
	else:
		var frame_bytes2: int = 2 * channels
		var max_f2: int = mini(fade_frames, data.size() / frame_bytes2)
		for f2 in range(max_f2):
			var g2: float = float(f2) / float(max_f2)
			var base2: int = f2 * frame_bytes2
			for c2 in range(channels):
				var o: int = base2 + c2 * 2
				var s: int = data[o] | (data[o + 1] << 8)
				if s >= 32768:
					s -= 65536
				var v2: float = float(s) * g2
				var si: int = int(clampf(v2, -32768.0, 32767.0))
				if si < 0:
					si += 65536
				data[o] = si & 0xFF
				data[o + 1] = (si >> 8) & 0xFF
	wav.data = data
	return wav


func _trim_start(wav: AudioStreamWAV, seconds: float) -> AudioStreamWAV:
	if wav == null or seconds <= 0.0 or wav.data.is_empty():
		return wav
	var rate: int = maxi(wav.mix_rate, 1)
	var skip_frames: int = int(seconds * float(rate))
	var channels: int = 2 if wav.stereo else 1
	var bytes_per_sample: int = 1 if wav.format == AudioStreamWAV.FORMAT_8_BITS else 2
	var frame_bytes: int = bytes_per_sample * channels
	var skip_bytes: int = skip_frames * frame_bytes
	if skip_bytes >= wav.data.size():
		return wav
	wav.data = wav.data.slice(skip_bytes)
	return wav


func _normalize_peak(wav: AudioStreamWAV, target_db: float) -> AudioStreamWAV:
	if wav == null or wav.data.is_empty():
		return wav
	var data := wav.data
	var peak: float = 0.0
	if wav.format == AudioStreamWAV.FORMAT_8_BITS:
		for i in range(data.size()):
			peak = maxf(peak, absf((float(data[i]) - 128.0) / 128.0))
	else:
		var i: int = 0
		while i + 1 < data.size():
			var s: int = data[i] | (data[i + 1] << 8)
			if s >= 32768:
				s -= 65536
			peak = maxf(peak, absf(float(s) / 32768.0))
			i += 2
	if peak < 0.0001:
		return wav
	var target_lin: float = db_to_linear(target_db)
	var gain: float = target_lin / peak
	if absf(gain - 1.0) < 0.02:
		return wav
	if wav.format == AudioStreamWAV.FORMAT_8_BITS:
		for i in range(data.size()):
			var s2: float = (float(data[i]) - 128.0) * gain
			s2 = clampf(s2, -128.0, 127.0)
			data[i] = int(s2 + 128.0)
	else:
		var j: int = 0
		while j + 1 < data.size():
			var s3: int = data[j] | (data[j + 1] << 8)
			if s3 >= 32768:
				s3 -= 65536
			var v: float = clampf(float(s3) * gain, -32768.0, 32767.0)
			var si: int = int(v)
			if si < 0:
				si += 65536
			data[j] = si & 0xFF
			data[j + 1] = (si >> 8) & 0xFF
			j += 2
	wav.data = data
	return wav


func _subtract_noise_floor(wav: AudioStreamWAV) -> AudioStreamWAV:
	## Estimate noise floor from quietest samples and soft-subtract (reduces hiss without hard cuts).
	if wav == null or wav.data.is_empty():
		return wav
	var data := wav.data
	var samples: Array[float] = []
	if wav.format == AudioStreamWAV.FORMAT_8_BITS:
		for i in range(data.size()):
			samples.append(absf((float(data[i]) - 128.0) / 128.0))
	else:
		var i: int = 0
		while i + 1 < data.size():
			var s: int = data[i] | (data[i + 1] << 8)
			if s >= 32768:
				s -= 65536
			samples.append(absf(float(s) / 32768.0))
			i += 2
	if samples.is_empty():
		return wav
	samples.sort()
	var idx: int = int(float(samples.size()) * 0.15)
	idx = clampi(idx, 0, samples.size() - 1)
	var floor_v: float = samples[idx] * 1.25
	floor_v = clampf(floor_v, 0.0, 0.08)
	if floor_v < 0.001:
		return wav
	if wav.format == AudioStreamWAV.FORMAT_8_BITS:
		for i2 in range(data.size()):
			var v: float = (float(data[i2]) - 128.0) / 128.0
			var a: float = absf(v)
			var out_a: float = maxf(a - floor_v, 0.0)
			if a > 0.0001:
				v = signf(v) * out_a
			else:
				v = 0.0
			data[i2] = int(clampf(v * 128.0 + 128.0, 0.0, 255.0))
	else:
		var j: int = 0
		while j + 1 < data.size():
			var s2: int = data[j] | (data[j + 1] << 8)
			if s2 >= 32768:
				s2 -= 65536
			var v2: float = float(s2) / 32768.0
			var a2: float = absf(v2)
			var out_a2: float = maxf(a2 - floor_v, 0.0)
			if a2 > 0.0001:
				v2 = signf(v2) * out_a2
			else:
				v2 = 0.0
			var si: int = int(clampf(v2 * 32768.0, -32768.0, 32767.0))
			if si < 0:
				si += 65536
			data[j] = si & 0xFF
			data[j + 1] = (si >> 8) & 0xFF
			j += 2
	wav.data = data
	return wav


func _apply_noise_gate(wav: AudioStreamWAV) -> AudioStreamWAV:
	## Soft gate: attenuate quiet samples instead of hard zero (avoids clicks).
	if wav == null or wav.data.is_empty():
		return wav
	var data := wav.data
	var thr: float = GATE_THRESHOLD
	if wav.format == AudioStreamWAV.FORMAT_8_BITS:
		for i in range(data.size()):
			var s: float = (float(data[i]) - 128.0) / 128.0
			var a: float = absf(s)
			if a < thr:
				# Smooth ratio toward silence
				var g: float = a / thr
				g = g * g  # gentle curve
				s *= g
			data[i] = int(clampf(s * 128.0 + 128.0, 0.0, 255.0))
		wav.data = data
		return wav
	var i: int = 0
	while i + 1 < data.size():
		var sample: int = data[i] | (data[i + 1] << 8)
		if sample >= 32768:
			sample -= 65536
		var s2: float = float(sample) / 32768.0
		var a2: float = absf(s2)
		if a2 < thr:
			var g2: float = a2 / thr
			g2 = g2 * g2
			s2 *= g2
		var si: int = int(clampf(s2 * 32768.0, -32768.0, 32767.0))
		if si < 0:
			si += 65536
		data[i] = si & 0xFF
		data[i + 1] = (si >> 8) & 0xFF
		i += 2
	wav.data = data
	return wav


func _wav_from_bytes(bytes: PackedByteArray) -> AudioStreamWAV:
	if bytes.is_empty() or bytes.size() < 44:
		return null
	var rate := int(bytes.decode_u32(24))
	var channels := int(bytes.decode_u16(22))
	var bits := int(bytes.decode_u16(34))
	var data_ofs := 44
	var i := 12
	while i + 8 < bytes.size():
		var chunk_id := bytes.slice(i, i + 4).get_string_from_ascii()
		var chunk_size := int(bytes.decode_u32(i + 4))
		if chunk_id == "data":
			data_ofs = i + 8
			break
		i += 8 + chunk_size
		if chunk_size < 0:
			break
	var wav := AudioStreamWAV.new()
	wav.mix_rate = rate if rate > 0 else 44100
	wav.stereo = channels > 1
	wav.format = AudioStreamWAV.FORMAT_8_BITS if bits == 8 else AudioStreamWAV.FORMAT_16_BITS
	wav.data = bytes.slice(data_ofs)
	return wav


func _push_stream_to_network() -> void:
	if multiplayer.multiplayer_peer == null:
		return
	var pm = get_node_or_null("/root/PlayerManager")
	if pm == null or not pm.has_method("broadcast_hurt_sound_data"):
		return
	var bytes := get_stream_bytes()
	if bytes.is_empty():
		return
	pm.broadcast_hurt_sound_data(multiplayer.get_unique_id(), bytes)
