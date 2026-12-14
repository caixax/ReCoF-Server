#!/bin/sh
# ReCoF Server on LinuxGSM (https://linuxgsm.com): puts this package into a LinuxGSM Half-Life server (hldmserver),
# the same way OpenAG and other GoldSrc mods run on it, and points that server at Cry of Fear.
#
#   1. As your LinuxGSM user: ./linuxgsm.sh hldmserver, then ./hldmserver install (Steam's Half-Life server).
#   2. Copy the whole cryoffear folder of your Cry of Fear install into serverfiles/ (next to hlds_run).
#   3. Extract this package anywhere and run, from its folder:
#        ./linuxgsm-install.sh [LinuxGSM folder, default ~] [instance, default hldmserver]
#   4. Edit serverfiles/cryoffear/server.cfg, then ./hldmserver start.
#
# Run it again after ./hldmserver update or validate: those put Valve's engine back, which cannot run Cry of Fear.
# A second run replaces the program files and keeps your server.cfg, mapcycle.txt and plugin settings.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
lgsm=${1:-$HOME}
instance=${2:-hldmserver}
serverfiles="$lgsm/serverfiles"
config="$lgsm/lgsm/config-lgsm/hldmserver/$instance.cfg"

fail() {
	echo "linuxgsm-install.sh: $*" >&2
	exit 1
}

[ -f "$here/engine_i486.so" ] && [ -f "$here/cryoffear/cl_dlls/hl.so" ] || fail "run it from the extracted ReCoF Server package"
[ -x "$lgsm/$instance" ] || fail "no LinuxGSM script $lgsm/$instance: run ./linuxgsm.sh hldmserver in $lgsm first (or give the folder and the instance name)"
grep -q 'shortname="hldm"\|gameservername="hldmserver"' "$lgsm/$instance" || fail "$lgsm/$instance is not a LinuxGSM hldmserver script"
[ -f "$serverfiles/hlds_run" ] || fail "no Half-Life server in $serverfiles: run ./$instance install first"
[ -f "$config" ] || fail "no LinuxGSM config $config: run ./$instance once (for example ./$instance details) so it makes one"

# the game files, as start_server.sh checks them: a partial copy loads the maps but stops the server when a player
# draws a weapon whose model is missing
game="$serverfiles/cryoffear"
if [ ! -f "$game/maps/cof_campaign_01.bsp" ] || [ ! -f "$game/police/models/weapons/p345/p_p345.mdl" ] || [ ! -f "$game/gfx.wad" ]; then
	fail "the Cry of Fear game files are missing or incomplete in $game: copy the whole cryoffear folder of your game there (Steam: Library, right click Cry of Fear, Manage, Browse local files), every file and folder in it"
fi

if pgrep -f "hlds_linux.*-game cryoffear" >/dev/null 2>&1; then
	fail "the server is running: ./$instance stop first"
fi

# first run: everything; later runs keep the files a server owner edits
marker="$game/.recof-server"
first=1
[ -f "$marker" ] && first=0

copied=0
kept=0
cd "$here"
for f in $(find hlds_linux engine_i486.so filesystem_stdio.so libsteam_api.so cryoffear -type f); do
	dst="$serverfiles/$f"
	case "$f" in
	*.cfg | *.ini | cryoffear/mapcycle.txt)
		if [ "$first" = 0 ] && [ -f "$dst" ]; then
			kept=$((kept + 1))
			continue
		fi
		# the game's own server.cfg and mapcycle.txt are for its listen server: keep a copy
		if [ "$first" = 1 ] && [ -f "$dst" ] && [ ! -f "$dst.game" ]; then
			cp -p "$dst" "$dst.game"
		fi
		;;
	esac
	mkdir -p "$(dirname "$dst")"
	cp -p --remove-destination "$f" "$dst"
	copied=$((copied + 1))
done
chmod +x "$serverfiles/hlds_linux"
echo "ReCoF Server $(sed -n 's/^ReCoF Server \([^ ]*\) .*/\1/p' "$here/SOURCES.txt")" >"$marker"
echo "Copied $copied files into $serverfiles, kept $kept of your settings files."

# LinuxGSM reads its _default.cfg, then the instance's config: the lines below, between the two markers, point
# the Half-Life server at Cry of Fear. They are written again on every run; set your own values below the block.
begin="# ReCoF Server (linuxgsm-install.sh) begin"
end="# ReCoF Server (linuxgsm-install.sh) end"
tmp="$config.recof-tmp"
awk -v b="$begin" -v e="$end" '$0 == b { skip = 1 } !skip { print } $0 == e { skip = 0 }' "$config" >"$tmp"
cat >>"$tmp" <<'EOF'
# ReCoF Server (linuxgsm-install.sh) begin
# Cry of Fear co-op with ReCoF Server on LinuxGSM's Half-Life server. Written by the package's linuxgsm-install.sh
# and replaced each time it runs. Set ip and port above this block. For another map or number of players, copy the
# defaultmap or maxplayers line and the startparameters line below the end marker and change them there.
# After ./hldmserver update or validate, run linuxgsm-install.sh again: they put Valve's engine back.
defaultmap="cof_campaign_01"
maxplayers="4"
glibc="2.31"
updateonstart="off"
systemdir="${serverfiles}/cryoffear"
servercfgdir="${systemdir}"
servercfg="server.cfg"
servercfgdefault="server.cfg"
servercfgfullpath="${servercfgdir}/${servercfg}"
gamelogdir="${systemdir}/logs"
startparameters="-game cryoffear -insecure -strictportbind +ip ${ip} -port ${port} +clientport ${clientport} -dll addons/metamod/dlls/metamod_i386.so +maxplayers ${maxplayers} +map ${defaultmap} +servercfgfile ${servercfg}"
# ReCoF Server (linuxgsm-install.sh) end
EOF
mv "$tmp" "$config"
echo "Set up $config for Cry of Fear (map cof_campaign_01, 4 players)."
echo "Edit $game/server.cfg (name, passwords, difficulty), then: $lgsm/$instance start"
