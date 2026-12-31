# Finds Godot for Linux, or gets it the first time, and puts its place in GODOT.
# The scripts beside this one source it from the project folder.
version=4.8-stable
sha256=df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893
name="Godot_v${version}_linux.x86_64"
folder="${GODOT_FOLDER:-$HOME/.cache/wish-hero}"
GODOT="$folder/$name"

if [ ! -x "$GODOT" ]; then
  mkdir -p "$folder"
  if ! curl -fsSL --retry 3 -o "$folder/$name.zip" "https://github.com/godotengine/godot-builds/releases/download/$version/$name.zip"; then
    echo "error: Godot can't be downloaded here. Push your branch instead: GitHub runs the same tests on every claude/... branch." >&2
    return 1
  fi
  echo "$sha256  $folder/$name.zip" | sha256sum -c --quiet - || return 1
  python3 -m zipfile -e "$folder/$name.zip" "$folder" && chmod +x "$GODOT" && rm "$folder/$name.zip" || return 1
fi

# New pictures and scripts have to be imported before anything runs.
"$GODOT" --headless --path . --import > "$folder/import.txt" 2>&1
