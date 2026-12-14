# Đổi giọng Piper (.onnx + .onnx.json) thành gói sherpa-onnx int8 có sẵn trong app (assets/tts/<id>/).
# Cần: pip install onnx onnxruntime
#   python tool/piper_to_sherpa_int8.py hoaimy.onnx hoaimy.onnx.json assets/tts/piper-hoaimy-int8
"""Piper .onnx + .onnx.json -> sherpa-onnx int8 (model.onnx, tokens.txt, voice.json), như giọng NGHI-TTS int8."""
import json, os, sys
import onnx
from onnxruntime.quantization import QuantType, quantize_dynamic

src, cfg_path, out = sys.argv[1:4]
cfg = json.load(open(cfg_path, encoding="utf-8"))
os.makedirs(out, exist_ok=True)

ids = sorted(((v[0], k) for k, v in cfg["phoneme_id_map"].items()))
with open(os.path.join(out, "tokens.txt"), "w", encoding="utf-8", newline="\n") as f:
    for i, sym in ids:
        f.write(f"{i}\n" if sym == " " else f"{sym} {i}\n")  # sherpa: dòng chỉ có id = khoảng trắng

tmp = os.path.join(out, "_int8.onnx")
quantize_dynamic(src, tmp, weight_type=QuantType.QUInt8)
m = onnx.load(tmp)
meta = {
    "model_type": "vits", "comment": "piper", "language": "vi", "voice": cfg["espeak"]["voice"],
    "has_espeak": "1", "n_speakers": str(cfg["num_speakers"]), "sample_rate": str(cfg["audio"]["sample_rate"]),
}
del m.metadata_props[:]
for k, v in meta.items():
    m.metadata_props.add(key=k, value=v)
onnx.save(m, os.path.join(out, "model.onnx"))
os.remove(tmp)
with open(os.path.join(out, "voice.json"), "w", encoding="utf-8", newline="") as f:
    f.write(json.dumps({"model": "model.onnx", "tokens": "tokens.txt", "espeak": cfg["espeak"]["voice"]}, separators=(",", ":")))
print(out, os.path.getsize(os.path.join(out, "model.onnx")))
