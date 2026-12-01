import os, sys
out, root = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
for style in sorted(os.listdir(root)):
    files = sorted(os.listdir(os.path.join(root, style)))
    blobs = [open(os.path.join(root, style, f), 'rb').read() for f in files]
    idx = "".join(f"{f} {len(b)}\n" for f, b in zip(files, blobs))
    with open(os.path.join(out, style + ".pack"), 'wb') as fh:
        fh.write(b"TEDPACK1\n" + idx.encode() + b"END\n")
        for b in blobs: fh.write(b)
    print(style, len(files), sum(map(len, blobs)) // 1048576, "MB")
