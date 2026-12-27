#!/bin/bash
# Run as root. Unpack the downloaded Bazzite OCI image into a NEW directory tree beside the live system.
# Nothing under the live /usr or /etc is touched.
#   stage-extract.sh [VERSION]     -> /ps5-deploy/VERSION/root/{usr,etc,...}
set -euo pipefail
OCI=/var/home/ps5/ps5-linux/bazzite/oci
VER=${1:-$(cut -d' ' -f1 /var/home/ps5/ps5-linux/bazzite/TARGET)}
DEST=/ps5-deploy/$VER
[ -e "$DEST/root/.extract-complete" ] && { echo "already extracted: $DEST/root"; exit 0; }
rm -rf "$DEST/root.partial"; mkdir -p "$DEST/root.partial"; chmod 755 /ps5-deploy "$DEST" "$DEST/root.partial"
MAN=$(python3 -c "import json;print(json.load(open('$OCI/index.json'))['manifests'][0]['digest'].split(':')[1])")
python3 -c "
import json
m=json.load(open('$OCI/blobs/sha256/$MAN'))
for l in m['layers']: print(l['digest'].split(':')[1])" > "$DEST/layers.list"
n=0; total=$(wc -l < "$DEST/layers.list")
while read -r blob; do
	n=$((n+1))
	# Layers never overlap (checked: no path occurs in two layers, no whiteouts), so plain extraction is exact.
	zstd -dc "$OCI/blobs/sha256/$blob" | tar -x -C "$DEST/root.partial" -p --numeric-owner --xattrs --xattrs-include='*' --delay-directory-restore
	[ $((n % 32)) -eq 0 ] && echo "  $n/$total layers"
done < "$DEST/layers.list"
sync
touch "$DEST/root.partial/.extract-complete"
mv "$DEST/root.partial" "$DEST/root"
echo "extracted $n layers to $DEST/root: $(du -sh "$DEST/root" | cut -f1)"
