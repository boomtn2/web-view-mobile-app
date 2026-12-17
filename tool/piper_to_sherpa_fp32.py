# Đổi giọng Piper gốc (.onnx + .onnx.json) thành file dùng thẳng với sherpa-onnx, giữ nguyên chất lượng (fp32):
# chỉ nối metadata sherpa-onnx vào cuối mô hình và tạo tokens.txt. Không cần thư viện ngoài.
#   py -3 tool/piper_to_sherpa_fp32.py hoaimy.onnx hoaimy.onnx.json out/piper-hoaimy-hd
# Ra out/piper-hoaimy-hd.onnx và out/piper-hoaimy-hd-tokens.txt (đưa lên GitHub Release, xem sherpa_voices.dart).
"""Piper .onnx + .onnx.json -> <out>.onnx (có metadata sherpa) + <out>-tokens.txt."""
import hashlib, json, shutil, sys

src, cfg_path, out = sys.argv[1:4]
cfg = json.load(open(cfg_path, encoding="utf-8"))


def varint(n):
    b = bytearray()
    while True:
        x, n = n & 0x7F, n >> 7
        b.append(x | (0x80 if n else 0))
        if not n:
            return bytes(b)


def field(no, data):  # protobuf, kiểu length-delimited
    return varint(no << 3 | 2) + varint(len(data)) + data


# ONNX ModelProto: metadata_props là trường lặp số 14 (StringStringEntryProto {key = 1; value = 2}),
# nối vào cuối file là đủ, không phải đọc lại cả mô hình.
voice = cfg["espeak"]["voice"]
meta = {
    "model_type": "vits", "comment": "piper", "language": voice, "voice": voice, "has_espeak": "1",
    "n_speakers": str(cfg.get("num_speakers", 1)), "sample_rate": str(cfg["audio"]["sample_rate"]),
}
shutil.copyfile(src, out + ".onnx")
with open(out + ".onnx", "ab") as f:
    for k, v in meta.items():
        f.write(field(14, field(1, k.encode()) + field(2, v.encode())))

ids = sorted((v[0], k) for k, v in cfg["phoneme_id_map"].items())
with open(out + "-tokens.txt", "w", encoding="utf-8", newline="\n") as f:
    for i, sym in ids:
        f.write(f"{i}\n" if sym == " " else f"{sym} {i}\n")  # sherpa: dòng chỉ có id = khoảng trắng

for p in (out + ".onnx", out + "-tokens.txt"):
    print(p, hashlib.sha256(open(p, "rb").read()).hexdigest())
