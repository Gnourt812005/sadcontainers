#!/usr/bin/env bash
# SPOILER: exit 0 = solved. Runs as root inside the lab via stdin.
root=/srv/photos

# Expected content (sha256) of every file. Paths are the originals: none may be removed or renamed.
declare -A want=(
  [2024-trip/IMG_0101.jpg]=7842413df37ad33b549bea5d543b6d6a631680c21f016bebf45cbfe509dc7ecb
  [inbox/IMG_0101.jpg]=7842413df37ad33b549bea5d543b6d6a631680c21f016bebf45cbfe509dc7ecb
  [2024-trip/IMG_0102.jpg]=a60db857c259db0c35212aa310628fe88ec44d8453c3d92fe5db4d65620c173b
  [archive/2023/IMG_0102.jpg]=a60db857c259db0c35212aa310628fe88ec44d8453c3d92fe5db4d65620c173b
  [2024-trip/IMG_0103.jpg]=2a4eefa02b4b8bbc6a4912cb1ab1ee433c57d2bf80cc2160efdcaaeaa5b98085
  [archive/2023/IMG_0103.jpg]=17a1523343a35c3e535d408be0690fdc2c4d4d01d2ec7e24e9586a8f22f95857
  [inbox/notes.txt]=e6a32bdfb623f00f0f380ef843b176f2d27c86892c62a0f209c95bf2a1b27d66
)
declare -A inode_of_hash=() hash_of_inode=()
for rel in "${!want[@]}"; do
  f=$root/$rel
  # A symlink is not a copy of the data: it must be a real file.
  [[ -f $f && ! -L $f ]] || { echo "$rel is missing or not a regular file"; exit 1; }
  h=${want[$rel]}
  [[ $(sha256sum "$f" | cut -d' ' -f1) == "$h" ]] || { echo "$rel content changed"; exit 1; }
  ino=$(stat -c %i "$f")
  # Identical content must share one inode (one copy of the data on disk).
  if [[ -n ${inode_of_hash[$h]:-} && ${inode_of_hash[$h]} != "$ino" ]]; then
    echo "$rel has the same content as another file but is stored separately"; exit 1
  fi
  inode_of_hash[$h]=$ino
  # Different content must never share an inode.
  if [[ -n ${hash_of_inode[$ino]:-} && ${hash_of_inode[$ino]} != "$h" ]]; then
    echo "$rel shares its data with a file that has different content"; exit 1
  fi
  hash_of_inode[$ino]=$h
done
