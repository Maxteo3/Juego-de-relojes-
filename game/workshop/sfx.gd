class_name Sfx
extends AudioStreamPlayer
## Sonidos provisionales generados por código (hasta tener audio real).

var _bank: Dictionary = {}


func _ready() -> void:
	_bank["remove"] = _tone(1800.0, 0.05, 0.25)
	_bank["install"] = _tone(950.0, 0.07, 0.3)
	_bank["error"] = _tone(170.0, 0.18, 0.25, true)
	_bank["reveal"] = _tone(1250.0, 0.18, 0.25)
	_bank["tool"] = _tone(2600.0, 0.025, 0.15)


func play_sfx(id: String) -> void:
	if _bank.has(id):
		stream = _bank[id]
		play()


static func _tone(freq: float, dur: float, vol: float, square := false) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var env := pow(1.0 - float(i) / n, 2.0)
		var s := sin(TAU * freq * t)
		if square:
			s = signf(s) * 0.6
		data.encode_s16(i * 2, int(clampf(s * env * vol, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w
