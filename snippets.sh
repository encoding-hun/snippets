#!/bin/bash

# updating snippets
# snippetek frissítése
update_snippets() {
  local file
  file=$(curl -fsSL https://raw.githubusercontent.com/encoding-hun/snippets/main/update_snippets.sh | bash -s - --selfupdate)
  if [[ -n "$file" ]]; then
    printf 'Sourcing %s\n' "$file"
    # shellcheck disable=SC1090
    source "$file"
  fi
}

# renames mkv title to the filename
# mkv fájlok címét a fájlnévre írja át
mkvtitles() {
  local i b
  for i in "$@"; do
    b=$(basename "$i")
    mkvpropedit "$i" -e info -s "title=${b%.mkv}"
  done
}

# extracting iso file
# iso fájl kibontása
isoextract() { local i; for i in "$@"; do 7z x "$i" -o"${i%.iso}"; done; }

# renames audio files that were demuxed with eac3to to a format that Dolby Media Producer understands
# eac3to-val demuxolt wavok átnevezése úgy, hogy Dolby Media Producer kezelje
renamewav() { local i; for i in "$@"; do rename 's/SL/Ls/; s/SR/Rs/; s/BL/Lrs/; s/BR/Rrs/' "$i"; done; }

# uploading to sxcu
# sxcu-ra képfeltöltés
sxcu() {
  local help site token f

  help="Usage: sxcu [-s SITE] [-t TOKEN] URL [URL..]"

  site=${SXCU_SITE:-sxcu.net}
  token=$SXCU_TOKEN

  while getopts ':hs:t:' OPTION; do
    case "$OPTION" in
      h) echo "$help"; return 0;;
      s) site=$OPTARG;;
      t) token=$OPTARG;;
      *) echo "ERROR: Invalid option: -$OPTARG" >&2; return 1;;
    esac
  done

  shift "$((OPTIND - 1))"

  if [[ $# -eq 0 ]]; then
    echo "$help"
    return 1
  fi

  for f in "$@"; do
    curl -fsS -F "image=@$f" -F "token=$token" -F "noembed=1" "https://$site/upload" | jq -r .url
  done
}

# ffmpeg frissítés
# updating ffmpeg
update_ffmpeg() {
  local url='https://github.com/BtbN/FFmpeg-Builds/releases/download/latest/ffmpeg-master-latest-linux64-gpl.tar.xz'
  if [[ $1 != -l && $1 != --local && $(sudo -n -l sh) ]]; then
    curl -#L "$url" | sudo tar --no-same-owner -C /usr/local/bin -xvJf - --strip 2 --wildcards '*/bin/ffmpeg' '*/bin/ffprobe'
  else
    curl -#L "$url" | tar -C ~/.local/bin -xvJf - --strip 2 --wildcards '*/bin/ffmpeg' '*/bin/ffprobe'
  fi
}

# AviSynth 2pass encode, the avs script can be written right in the command. The snippet contains settings, you only have to specify settings that you want to overwrite
# AviSynthes 2pass encode, az avs script magába a parancsba írható. A snippetben benne vannak a beállítások, csak azokat az opciókat kell megadni, amiket szeretnénk felülírni
# avsenc 'FFMS2("[source]").AutoResize("480")' --bitrate 1800 -- *mkv
avsenc() {
  local avs_script x264_opts arg f

  avs_script=$1
  shift
  # shellcheck disable=SC2054
  x264_opts=(--level 4.1 --preset veryslow --no-fast-pskip --keyint 240
             --colormatrix bt709  --vbv-maxrate 62500 --vbv-bufsize 78125 --merange 32
             --bframes 10 --deblock -3,-3 --qcomp 0.65 --aq-mode 3 --aq-strength 0.8 --psy-rd 1.2 --ipratio 1.3)

  for arg in "$@"; do
    if [[ $arg == '--' ]]; then
      shift
      break
    fi

    x264_opts+=("$arg")
    shift
  done

  for f in "$@"; do
    printf '%s\n' "${avs_script/'[source]'/"$f"}" > temp.avs
    x264.exe "${x264_opts[@]}" --pass 1 --output NUL temp.avs
    x264.exe "${x264_opts[@]}" --pass 2 --log-file "${f%.*}_log.txt" --output "${f%.*}_e.mkv" temp.avs
  done

  rm -f temp.avs
  rm -f x264*log
  rm -r x264*mbtree
}

extract2.0() {
  for i in "$@"; do
    b=$(basename "$i")
    ffmpeg -drc_scale 0 -i "$i" \
    -filter_complex "channelsplit=channel_layout=5.1[FL][FR]" \
    -c:a pcm_s24le -map "[FL]" "${b%.*}"_L.wav \
    -c:a pcm_s24le -map "[FR]" "${b%.*}"_R.wav
  done
}

extract5.1() {
  for i in "$@"; do
    b=$(basename "$i")
    ffmpeg -drc_scale 0 -i "$i" \
    -filter_complex "channelsplit=channel_layout=5.1[FL][FR][FC][LFE][BL][BR]" \
    -c:a pcm_s24le -map "[FL]" "${b%.*}"_L.wav \
    -c:a pcm_s24le -map "[FR]" "${b%.*}"_R.wav \
    -c:a pcm_s24le -map "[FC]" "${b%.*}"_C.wav \
    -c:a pcm_s24le -map "[LFE]" "${b%.*}"_LFE.wav \
    -c:a pcm_s24le -map "[BL]" "${b%.*}"_Ls.wav \
    -c:a pcm_s24le -map "[BR]" "${b%.*}"_Rs.wav
  done
}

extract7.1() {
  for i in "$@"; do
    b=$(basename "$i")
    ffmpeg -drc_scale 0 -i "$i" \
    -filter_complex "channelsplit=channel_layout=7.1[FL][FR][FC][LFE][BL][BR][SL][SR]" \
    -c:a pcm_s24le -map "[FL]" "${b%.*}"_L.wav \
    -c:a pcm_s24le -map "[FR]" "${b%.*}"_R.wav \
    -c:a pcm_s24le -map "[FC]" "${b%.*}"_C.wav \
    -c:a pcm_s24le -map "[LFE]" "${b%.*}"_LFE.wav \
    -c:a pcm_s24le -map "[SL]" "${b%.*}"_Ls.wav \
    -c:a pcm_s24le -map "[SR]" "${b%.*}"_Rs.wav \
    -c:a pcm_s24le -map "[BL]" "${b%.*}"_Lrs.wav \
    -c:a pcm_s24le -map "[BR]" "${b%.*}"_Rrs.wav
  done
}

# extracting links from a link pointing to a directory
# mappára mutató linkből visszadja a fájlok linkjeit
getlinks() {
  local link auth proto auth_param

  link=$1

  if [[ $link == *://*:*@* ]]; then
    auth=${link%%@*}
    auth=${auth#*://}
    proto=${link%%://*}
    link=${link##*@}
    link=$proto://$link
  fi

  if [[ -n "$auth" ]]; then
    auth_param=("-auth=$auth")
  fi

  lynx "${auth_param[@]}" -hiddenlinks=ignore -listonly -nonumbers -dump "$link" | grep -Ev '\?|/$' | sed -r 's/ /%20/g'
}

# downloading with aria2c
# több szálas letöltés aria2c-vel
fastgrab() {
  local url host http_code http_user http_passwd auth

  url="$1"

  host=${url#*//}
  host=${host%%/*}

  if [[ $host != *:*@* ]]; then
    http_code=$(curl -s -I -o/dev/null -w '%{http_code}' "$url")

    if [[ $http_code == 401 ]]; then
      printf 'Username for %s: ' "$host"
      read -r http_user
      printf 'Password for %s: ' "$host"
      read -rs http_passwd
    fi
  fi

  auth=("--http-user=${http_user}" "--http-passwd=${http_passwd}")

  local connections=128
  aria2c -x "$connections" &>/dev/null
  if [[ $? == 28 ]]; then
    # Unmodified aria2c build, can't handle more than 16 connections
    connections=16
  fi

  aria2c --auto-file-renaming=false --allow-overwrite=true --file-allocation=none -j "$connections" -x "$connections" -s "$connections" -Z "${auth[@]}" "$@"
}
fastgrabdir() {
  # shellcheck disable=SC2046
  fastgrab $(getlinks "$1")
}

# extracts chapters from input mpls files
# kibontja a chaptereket a megadott input mpls fájlokból
chapterextract() {
  local i
  for i in "$@"; do
    mkvmerge -o chapter.mks -A -D -S -B -T -M --no-global-tags "$i"
    mkvextract chapters chapter.mks -s > "${i%.*}.txt"
  done
  rm chapter.mks
}

# generates a 4x15 thumbnail image
# egy 4x15-ös thumbnailt generál
thumbnailgen() {
  local tilex tiley width border images x b i c seconds interval framepos timestamp

  tilex=4
  tiley=15
  width=1600
  border=0
  images=$(( tilex * tiley ))

  mkdir -p thumb_temp

  for x in "$@"; do
    b=$(basename "$x")
    printf '\r%s\n' "$b"
    seconds=$(ffprobe "$x" -v quiet -print_format json -show_format | jq -r '.format.duration')
    interval=$(bc <<< "scale=4; $seconds/($images+1)")
    for i in $(seq -f '%03.0f' 1 "$images"); do
      framepos=$(bc <<< "scale=4; $interval*$i")
      timestamp=$(date -d"@$framepos" -u +%H\\:%M\\:%S)
      ffmpeg -y -v quiet -ss "$framepos" -i "$x" -frames:v 1 -vf "scale=$(( width / tilex )):-1, drawtext=fontsize=14:box=1:boxcolor=black:boxborderw=3:fontcolor=white:x=8:y=H-th-8:text='${timestamp}'" "thumb_temp/$i.bmp"
      (( c++ ))
      printf '\rImages: %02d%% [%d/%d]' "$(bc <<< "$i*100/$images")" "$c" "$images"
    done
    montage thumb_temp/*bmp -tile "$tilex"x"$tiley" -geometry +"$border"+"$border" "${b%.*}_thumbnail.png"
  done
  printf '\n'
  rm -rf thumb_temp
}

# generates 6 images for each source
# 6 képet generál minden megadott forráshoz
imagegen() {
  local images x b i c seconds interval framepos

  images=6

  for x in "$@"; do
    b=$(basename "$x")
    printf '\r%s\n' "$b"
    seconds=$(ffprobe "$x" -v quiet -print_format json -show_format | jq -r '.format.duration')
    interval=$(bc <<< "scale=4; $seconds/($images+1)")
    for i in $(seq -f '%03.0f' 1 "$images"); do
      framepos=$(bc <<< "scale=4; $interval*$i")
      ffmpeg -y -v quiet -ss "$framepos" -i "$x" -frames:v 1 "${b%.*}_$i.png"
      (( c++ ))
      printf '\rSaving images: %02d%% [%d/%d]' "$(bc <<< "$i*100/$images")" "$c" "$images"
    done
  done
  printf '\n'
}

dvdtomkv() {
  local help mode x i

  help=$(cat <<'EOF'
Usage: dvdtomkv -m [mode] [input(s)]
  inputs can be both folders or ISO files.

Options:

  -m [mode]      Sets mode. [series/movie]
                 In series mode the first title of each source (which is all the episodes in one)
                 will be skipped. In movie mode all titles of all sources will be remuxed.
                 (default: series)

Examples:

  dvdtomkv DVD1 DVD2
  dvdtomkv *.iso
EOF
  )

  while getopts ':hm:' OPTION; do
    case "$OPTION" in
      h) echo "$help"; return 0;;
      m) mode=$OPTARG;;
      *) echo "ERROR: Invalid option: -$OPTARG" >&2; return 1;;
    esac
  done

  shift "$((OPTIND - 1))"

  if [[ $mode == series ]]; then dvdmode='1'
  elif [[ $mode == movie ]]; then dvdmode='0'
  else echo "ERROR: Unsupported DVD mode." >&2; return 1
  fi

  for x in "$@"; do
    mkdir -p out/"$x"
    if [[ $x == *.iso ]]; then
      title_number=$(makemkvcon info iso:"$x" | grep -c -E 'Title #.*was added')
      for i in $(seq "$dvdmode" "$(( title_number - 1 ))"); do
        makemkvcon mkv iso:"$x" "$i" out/"$x"
      done
    else
      title_number=$(makemkvcon info iso:"$x" | grep -c -E 'Title #.*was added')
      for i in $(seq "$dvdmode" "$(( title_number - 1 ))"); do
        makemkvcon mkv file:"$x" "$i" out/"$x"
      done
    fi
  done
}

update_p10k() {
  # shellcheck disable=SC2154
  if [[ -n "$__p9k_root_dir" ]]; then
    git -C "$__p9k_root_dir" pull && exec zsh
  else
    echo "ERROR: powerlevel10k not found" >&2
    return 1
  fi
}

# downloads dub links from list.txt
# szinkronok letöltése list.txt-ből
grabdub() { wget -i "$1" -P out -q --show-progress --trust-server-names --content-disposition --load-cookies "$2"; }

# uploads files to envs.sh
# fájlok feltöltése envs.sh-re
envs() {
  local i b
  if (( $# == 0 )); then
    curl -s -F "file=@-" "https://envs.sh"
  else
    for i in "$@"; do
      b=$(basename "$i")
      printf '%s: ' "$b"
      curl -s -F "file=@${i}" "https://envs.sh"
    done
  fi
}

ovpnto() {
  local i b
  if (( $# == 0 )); then
    curl -s -4 -F "fileToUpload=@-" -F "output=plain" -F "expire=1209600" -F "maxhits=0" https://up.ovpn.to/upload | sed -n '5,5p' | awk -v N=3 '{print $N}'
  else
    for i in "$@"; do
      b=$(basename "$i")
      printf '%s: ' "$b"
      curl -s -4 -F "fileToUpload=@$i" -F "output=plain" -F "expire=1209600" -F "maxhits=0" https://up.ovpn.to/upload | sed -n '5,5p' | awk -v N=3 '{print $N}'
    done
  fi
}

# install / update pip, setuptools and wheel to the latest version
# pip, setuptools és wheel telepítése / frissítése a legújabb verzióra
update_pip() {
  pip install --upgrade pip setuptools wheel
}

# install / update poetry to the latest version
# poetry telepítése / frissítése a legújabb verzióra
update_poetry() {
  pip uninstall -qq -y poetry  # remove other versions of poetry
  curl -fsSL https://install.python-poetry.org | python3 - "$@"
}

# update poetry virtualenv to a specific version from pyenv
# poetry virtualenv frissítése megadott verzióra pyenv-ből
poetry_use() {
  poetry env use ~/.pyenv/versions/"$1"/bin/python
  poetry install "${@:2}"
}

# get update with git then install with poetry
# telepítés / frissítés a legújabb verzióra
update_with_poetry() {
  git pull
  git submodule update --init
  poetry install
}

# get update with git then install with pdm
# telepítés / frissítés a legújabb verzióra
update_with_pdm() {
  git pull
  git submodule update --init
  pdm sync
}

# get update with git then install with uv
# telepítés / frissítés a legújabb verzióra
update_with_uv() {
  git pull
  git submodule update --init
  uv sync --frozen
}

# update outdated Python libraries
# Python library-k frissítése
update_libs() {
  local up
  up=$(pip list --outdated)
  if [[ -z "$up" ]]; then
    echo "Nothing to update!"
  else
    echo "$up" | grep -v '^\-e' | cut -d = -f 1  | xargs -n1 pip install --upgrade
  fi
}

# create pyenv virtualenv using global version or specified one
# pyenv virtualenv létrehozása globális vagy adott verzióval
# examples:
# pvenv
# pvenv 3.9.0
# pvenv 3.9.0 name
pvenv() (
  set -e

  version=${1:-$(pyenv global)}
  version=${version%% *}
  name=${2:-${PWD##*/}}

  echo "[+] Creating virtualenv $version/$name"
  pyenv virtualenv "$version" "$name"
  pyenv local "$name"

  echo '[+] Updating base packages'
  update_pip
)

# update pyenv virtualenv to global or specified version, keeping installed packages
# pyenv virtualenv frissítése globális vagy adott verzióra, telepített csomagok megtartásával
# examples:
# migrateenv
# migrateenv 3.9.0
migrateenv() (
  set -e

  if ! [[ -f poetry.lock || -f requirements.txt ]]; then
    tmpfile=$(mktemp /tmp/requirements.XXXXXXXXXX)

    echo "[+] Saving installed packages to $tmpfile"
    pip freeze >> "$tmpfile"
  fi

  echo '[+] Removing old virtualenv'
  pyenv uninstall -f "${PYENV_VIRTUAL_ENV##*/}"

  pvenv "$1"

  echo '[+] Reinstalling packages'

  if [[ -f poetry.lock ]]; then
    pyenv exec poetry install
  elif [[ -f requirements.txt ]]; then
    pip install -r requirements.txt
  else
    pip install -r "$tmpfile"
    rm -f "$tmpfile"
  fi
)

piprmall() {
  pip freeze | sed -r 's/\s*@.*//g' | xargs pip uninstall -y
}

winuptime() { uptime.exe | cut -c22-; }

decode_challenge() {
  curl -s 'https://integration.widevine.com/_/license_request' -H 'content-type: text/plain' --data-binary "${1:-$(cat)}" | tail +2 | jq
}

decode_license() {
  curl -s 'https://integration.widevine.com/_/license_response' -H 'content-type: text/plain' --data-binary "${1:-$(cat)}" | tail +2 | jq
}

decode_pssh() {
  curl -s 'https://integration.widevine.com/_/pssh_decode' -H 'content-type: text/plain' --data-binary "${1:-$(cat)}" | tail +2 | jq
}

cheatsh() {
  curl cheat.sh/"$1"
}

scat() {
  pygmentize -O style=native "$@"
}

showfunc() {
  local body

  if [[ $0 == *bash* ]]; then
    body=${BASH_ALIASES[$1]}
    if [[ -z "$body" ]]; then
      body=$(declare -f "$1")
    fi
  else  # zsh
    body=$(whence -f "$1")
  fi

  printf '%s\n' "$body" | sed -r 's/\t/    /g; s/    /  /g' | scat -l sh
}

getranges() {
  local start
  local end

  while read -r num; do
    if [[ -z "$start" ]]; then
      start="$num"
    elif [[ -z "$end" ]] || (( num == end + 1 )); then
      end="$num"
    else
      printf '%d %d\n' "$start" "$end"
      start="$num"
      end=""
    fi
  done

  if [[ -n "$start" ]] && [[ -n "$end" ]]; then
    printf '%d %d\n' "$start" "$end"
  fi
}

crushpng() { oxipng --strip safe -i 0 "$@"; }

fixbranch() {
  git branch -m master main
  git fetch origin
  git branch -u origin/main main
  git remote set-head origin -a
}

# create a torrent using mktorrent or pmktorrent
# torrent készítése mktorrent vagy pmktorrent-tel
createtorrent() {
  local i
  for i in "$@"; do
    if command -v mktorrent > /dev/null 2>&1; then
      mktorrent -l 24 "$i"
    else
      if command -v pmktorrent > /dev/null 2>&1; then
        pmktorrent -l 24 "$i"
      else
        echo "Error: Neither mktorrent nor pmktorrent found. Cannot create a torrent." >&2
        return 1
      fi
    fi
  done
}

rclonesrv() {
  while true; do
    for f in ~/.config/rclone/srv*.json; do
      rclone --drive-service-account-file "$f" --drive-stop-on-upload-limit "$@" && break 2
    done
  done
}

# run a command at a specified time
# parancs futtatása egy megadott időben
# example:
# at 12:00 echo hello
at() {
  now=$(date +%s)
  d=$(date +%s --date="$1")

  if (( now > d )); then
    d=$(date +%s --date="tomorrow $1")
  fi

  seconds=$(( d - now ))

  echo "Running in ${seconds}s: ${*:2}"
  sleep "$seconds"
  "${@:2}"
}

# crop RPU on an existing DV or DV.HDR file
# RPU cropolása meglévő DV vagy DV.HDR fájlon
# example: dvcrop dvhdr.mkv
dvcrop() {
  if [[ $# -lt 1 ]]; then
    echo "ERROR: Not enough arguments" >&2
    echo "Usage: dvcrop input.mkv [output.mkv]" >&2
    return 1
  fi

  if [[ $# -gt 2 ]]; then
    echo "ERROR: Too many arguments" >&2
    echo "Usage: dvcrop input.mkv [output.mkv]" >&2
    return 1
  fi

  ffmpeg -i "$1" -map 0:v:0 -c:v copy -bsf:v hevc_mp4toannexb -f hevc - | "$dovi_tool" "${args[@]}" -m 0 extract-rpu - -o temp_dv_cropped.bin
  mkvextract tracks "$1" 0:temp_dv.hevc
  dovi_tool demux temp_dv.hevc -b temp_hdr.hevc
  "$dovi_tool" inject-rpu -i temp_hdr.hevc --rpu-in temp_dv.bin -o temp_dv_cropped.hevc
  output=${2:-${1%.mkv}.cropped}
  output=${output%.mkv}
  language=$(mkvmerge -F json --identify "$1" | jq -r '.tracks[0].properties.language')
  mkvmerge -o "$output".mkv --title "$output" --language 0:"$language" temp_dv_cropped.hevc -D "$1"
  rm temp_dv* temp_hdr*
}

# merging DV and HDR into a single stream
# DV és HDR merge-dzselése egy streambe
# example: dvmerge dv.mkv hdr.mkv
dvmerge() {
  local args=()
  local crop=0

  if [[ $1 == -c || $1 == --crop ]]; then
    args+=(--crop)
    crop=1
    shift
  fi

  dovi_tool=$(command -v dovi_tool.exe || command -v dovi_tool)
  if [[ -z "$dovi_tool" ]]; then
    echo "ERROR: dovi_tool not found" >&2
    return 1
  fi

  if [[ $# -lt 2 ]]; then
    echo "ERROR: Not enough arguments" >&2
    echo "Usage: dvmerge dv.mkv hdr.mkv [dv.hdr.mkv]" >&2
    return 1
  fi

  if [[ $# -gt 3 ]]; then
    echo "ERROR: Too many arguments" >&2
    echo "Usage: dvmerge dv.mkv hdr.mkv [dv.hdr.mkv]" >&2
    return 1
  fi

  dv_res=$(mediainfo --Output=JSON "$1" | jq  -r '[.media.track[] | select(.["@type"] == "Video")][0] | "\(.Width)x\(.Height)"')
  hdr_res=$(mediainfo --Output=JSON "$2" | jq  -r '[.media.track[] | select(.["@type"] == "Video")][0] | "\(.Width)x\(.Height)"')

  if [[ "$dv_res" != "$hdr_res" ]] && ! (( crop )); then
    echo "ERROR: Resolutions are different (DV: $dv_res, HDR: $hdr_res), cannot merge." >&2
    return 1
  fi

  ffmpeg -i "$1" -map 0:v:0 -c:v copy -bsf:v hevc_mp4toannexb -f hevc - | "$dovi_tool" "${args[@]}" -m 3 extract-rpu - -o temp_dv.bin
  mkvextract tracks "$2" 0:temp_hdr.hevc
  "$dovi_tool" inject-rpu -i temp_hdr.hevc --rpu-in temp_dv.bin -o temp_dv.hevc
  output=${3:-$(basename "${1%.*}" | sed 's/DV/DV.HDR/; s/DoVi/DoVi.HDR/')}
  output=${output%.mkv}
  language=$(mkvmerge -F json --identify "$1" | jq -r '.tracks[0].properties.language')
  mkvmerge -o "$output".mkv --title "$output" --language 0:"$language" temp_dv.hevc -D "$1"
  rm temp_dv* temp_hdr*
}

createicon() {
  mkdir icon_temp
  for i in "$@"; do
    for r in 16 20 24 32 40 48 64 72 96 128 256; do
      convert "$i" -resize "$r"x"$r" icon_temp/"$r".png
    done
    convert icon_temp/16.png icon_temp/20.png icon_temp/24.png icon_temp/32.png icon_temp/40.png icon_temp/48.png icon_temp/64.png icon_temp/72.png icon_temp/96.png icon_temp/128.png icon_temp/256.png "${i%.*}.ico"
  done
  rm -rf icon_temp
}

# hdr10plus_tool frissítés
# updating hdr10plus_tool
update_hdr10plus_tool() {
  architecture=$(uname -m)
  url=$(curl -s https://api.github.com/repos/quietvoid/hdr10plus_tool/releases/latest | jq -r '.assets[] | .browser_download_url | select(endswith("'$architecture'-unknown-linux-musl.tar.gz"))') &&
  curl -sL "$url" | gzip -d | sudo tar --no-same-owner -C /usr/local/bin -xf - &&
  echo Update successful
  hdr10plus_tool --version
}

# dovi_tool frissítés
# updating dovi_tool
update_dovi_tool() {
  architecture=$(uname -m)
  url=$(curl -s https://api.github.com/repos/quietvoid/dovi_tool/releases/latest | jq -r '.assets[] | .browser_download_url | select(endswith("'$architecture'-unknown-linux-musl.tar.gz"))') &&
  curl -sL "$url" | gzip -d | sudo tar --no-same-owner -C /usr/local/bin -xf - &&
  echo Update successful
  dovi_tool --version
}

# edit a YAML file
# YAML fájl szerkesztése
yamledit() {
  yq -iyY --yml-out-ver=1.2 "$@"
}

# send notification to Telegram
# értesítés küldése Telegramra
tgnotify() (
  # shellcheck disable=SC1090
  source ~/.config/tgnotify/config || return

  if [[ -z "$TG_BOT_TOKEN" ]]; then
    echo "ERROR: Missing TG_BOT_TOKEN" >&2
    return 1
  fi

  if [[ -z "$TG_CHAT_ID" ]]; then
    echo "ERROR: Missing TG_CHAT_ID" >&2
    return 1
  fi

  curl -fsSL -o /dev/null "https://api.telegram.org/bot${TG_BOT_TOKEN}/sendMessage" -d "chat_id=${TG_CHAT_ID}" -d text="$*" -d "parse_mode=markdown"
)

scu() {
  systemctl --user "$@"
}

sc() {
  systemctl "$@"
}

jcu() {
  local lines="${2:-100}"
  journalctl --user-unit="$1" --no-pager -n "$lines"
}

rn() {
  if [ "$#" -lt 2 ]; then
    echo "Usage: \033[0;36mrn 's/from/to/' file(s)"; return 1
  fi

  search="$1"
  replace="$2"
  from=$(echo "$search" | sed 's#s/\([^/]*\)/.*#\1#')
  shift 1

  for file in "$@"; do
    newname=$(echo "$file" | sed "$search")
    if [ "$newname" != "$file" ]; then
      mv "$file" "$newname"
      printf "renaming \033[0;36m%s\033[0m -> \033[0;35m%s\033[0m...\n" "$(echo "$file" | sed "s/$from/$(printf '\033[0;35m')&$(printf '\033[0;36m')/g")" "$newname"
    fi
  done
}

# hola-proxy telepítése vagy frissítés
# installing or updating hola-proxy
update_hola_proxy() {
  if [[ $1 == -* ]]; then
    opt=$1
    shift
  fi

  url="https://github.com/Snawoot/hola-proxy/releases/latest/download/hola-proxy.linux-amd64"

  if [[ $opt != -l && $opt != --local && $(sudo -n -l sh) ]]; then
    if [ -e "/usr/local/bin/hola-proxy" ]; then
      sudo rm /usr/local/bin/hola-proxy
    fi
    sudo sh -c "curl -sL "$url" >> /usr/local/bin/hola-proxy"
    sudo chmod +x /usr/local/bin/hola-proxy
  else
    if [ -e "~/.local/bin/hola-proxy" ]; then
      rm ~/.local/bin/hola-proxy
    fi
    curl -sL "$url" >> ~/.local/bin/hola-proxy
    chmod +x ~/.local/bin/hola-proxy
  fi

  echo Successfully updated to $(hola-proxy -version)
}

# hola-proxy telepítése vagy frissítés
# installing or updating hola-proxy
update_opera_proxy() {
  if [[ $1 == -* ]]; then
    opt=$1
    shift
  fi

  url="https://github.com/Snawoot/opera-proxy/releases/latest/download/opera-proxy.linux-amd64"

  if [[ $opt != -l && $opt != --local && $(sudo -n -l sh) ]]; then
    if [ -e "/usr/local/bin/opera-proxy" ]; then
      sudo rm /usr/local/bin/opera-proxy
    fi
    sudo sh -c "curl -sL "$url" >> /usr/local/bin/opera-proxy"
    sudo chmod +x /usr/local/bin/opera-proxy
  else
    if [ -e "~/.local/bin/opera-proxy" ]; then
      rm ~/.local/bin/opera-proxy
    fi
    curl -sL "$url" >> ~/.local/bin/opera-proxy
    chmod +x ~/.local/bin/opera-proxy
  fi

  echo Successfully updated to $(opera-proxy -version)
}

# hola-proxy telepítése vagy frissítés
# installing or updating hola-proxy
update_windscribe_proxy() {
  if [[ $1 == -* ]]; then
    opt=$1
    shift
  fi

  url="https://github.com/Snawoot/windscribe-proxy/releases/latest/download/windscribe-proxy.linux-amd64"

  if [[ $opt != -l && $opt != --local && $(sudo -n -l sh) ]]; then
    if [ -e "/usr/local/bin/windscribe-proxy" ]; then
      sudo rm /usr/local/bin/windscribe-proxy
    fi
    sudo sh -c "curl -sL "$url" >> /usr/local/bin/windscribe-proxy"
    sudo chmod +x /usr/local/bin/windscribe-proxy
  else
    if [ -e "~/.local/bin/windscribe-proxy" ]; then
      rm ~/.local/bin/windscribe-proxy
    fi
    curl -sL "$url" >> ~/.local/bin/windscribe-proxy
    chmod +x ~/.local/bin/windscribe-proxy
  fi

  echo Successfully updated to $(windscribe-proxy -version)
}

# show ip address
# ip cím kiírása
myip() {
  curl -s ipinfo.io/json | jq
}

# fix env variable after sudo su login
# env variable javítása sudo su login után
fixlogin() {
  export XDG_RUNTIME_DIR=/run/user/$(id -u)
}

# get source code of snippet
# snippet forráskódjának kiírása
getsnippet() {
  if command -v bat &> /dev/null; then
    where "$1" | bat -pP -l bash
  else
    where "$1"
  fi
}
