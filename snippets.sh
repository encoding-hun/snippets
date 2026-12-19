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

update_p10k() {
  # shellcheck disable=SC2154
  if [[ -n "$__p9k_root_dir" ]]; then
    git -C "$__p9k_root_dir" pull && exec zsh
  else
    echo "ERROR: powerlevel10k not found" >&2
    return 1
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

crushpng() { oxipng --strip safe -i 0 "$@"; }

rclonesrv() {
  while true; do
    for f in ~/.config/rclone/srv*.json; do
      rclone --drive-service-account-file "$f" --drive-stop-on-upload-limit "$@" && break 2
    done
  done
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
