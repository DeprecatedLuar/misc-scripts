#!/usr/bin/env bash
# Usage: ./skool-captions.sh "<manifest_url>" [output.txt]

MANIFEST_URL="$1"
OUTPUT="${2:-captions.txt}"

if [ -z "$MANIFEST_URL" ]; then
  echo "Usage: $0 '<manifest_url>' [output.txt]"
  exit 1
fi

echo "Fetching manifest..." >&2
CHUNKS=$(curl -s "$MANIFEST_URL" | grep "^https")
COUNT=$(echo "$CHUNKS" | wc -l)
echo "Found $COUNT chunks" >&2

i=1
while IFS= read -r url; do
  printf "\rDownloading chunk %d/%d..." "$i" "$COUNT" >&2
  curl -s "$url"
  ((i++))
done <<< "$CHUNKS" | awk '
function to_simple(ts,    parts, n, h, m, s) {
  n = split(ts, parts, ":")
  if (n == 3) { h = parts[1]+0; m = parts[2]+0; s = int(parts[3]) }
  else         { h = 0;          m = parts[1]+0; s = int(parts[2]) }
  return sprintf("%d:%02d", h * 60 + m, s)
}

/^WEBVTT/       { next }
/^[0-9]+$/      { next }
/^[0-9].* --> / {
  split($0, a, " --> ")
  cur_ts = to_simple(a[1])
  text = ""
  next
}
/^$/ {
  if (cur_ts != "" && text != "" && cur_ts != last_ts) {
    # If text is very short (continuation), append to previous line
    if (length(text) < 20 && NR > 1 && last_line != "") {
      last_line = last_line " " text
    } else {
      if (last_line != "") print last_line
      last_line = cur_ts " " text
    }
    last_ts = cur_ts
  }
  cur_ts = ""; text = ""
  next
}
cur_ts != "" {
  text = (text == "") ? $0 : text " " $0
}
END {
  if (last_line != "") print last_line
  if (cur_ts != "" && text != "" && cur_ts != last_ts)
    print cur_ts " " text
}
' > "$OUTPUT"

echo ""
echo "Done → $OUTPUT"
