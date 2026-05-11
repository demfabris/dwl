#!/usr/bin/env bash
set -euo pipefail

config_path="${DWL_CONFIG_PATH:-$HOME/.files/dwl/src/config.h}"

generate_bindings() {
	awk '
	function trim(s) {
		sub(/^[ \t\r\n]+/, "", s)
		sub(/[ \t\r\n]+$/, "", s)
		return s
	}

	function render_mods(mods, parts, n, i, token, out) {
		mods = trim(mods)
		if (mods == "" || mods == "0")
			return ""
		n = split(mods, parts, /\|/)
		for (i = 1; i <= n; i++) {
			token = trim(parts[i])
			if (token == "MODKEY")
				token = "Super"
			else if (token == "WLR_MODIFIER_SHIFT")
				token = "Shift"
			else if (token == "WLR_MODIFIER_CTRL")
				token = "Ctrl"
			else if (token == "WLR_MODIFIER_ALT")
				token = "Alt"
			out = out == "" ? token : out "+" token
		}
		return out
	}

	function render_key(key) {
		key = trim(key)
		sub(/^XKB_KEY_/, "", key)
		if (key in key_map)
			return key_map[key]
		if (key ~ /^XF86Switch_VT_[0-9]+$/) {
			sub(/^XF86Switch_VT_/, "F", key)
			return key
		}
		return key
	}

	function shortcut(mods, key, out) {
		out = render_mods(mods)
		key = render_key(key)
		return out == "" ? key : out "+" key
	}

	function describe(line, fn, key, desc) {
		if (fn == "spawn") {
			if (line ~ /sessionmenucmd/)
				return "Open session menu"
			if (line ~ /keyhintcmd/)
				return "Show keybindings"
			if (line ~ /menucmd/)
				return "Open app launcher"
			if (line ~ /termcmd/)
				return "Open terminal"
			if (line ~ /browsercmd/)
				return "Open browser"
			if (line ~ /lockcmd/)
				return "Lock screen"
			if (line ~ /restartdwlcmd/)
				return "Restart dwl"
			if (key == "XKB_KEY_XF86AudioLowerVolume")
				return "Lower volume"
			if (key == "XKB_KEY_XF86AudioRaiseVolume")
				return "Raise volume"
			if (key == "XKB_KEY_XF86AudioMute")
				return "Toggle mute"
			if (key == "XKB_KEY_XF86MonBrightnessUp")
				return "Increase brightness"
			if (key == "XKB_KEY_XF86MonBrightnessDown")
				return "Decrease brightness"
			if (key == "XKB_KEY_Print" && line ~ /slurp/)
				return "Copy area screenshot"
			if (key == "XKB_KEY_Print")
				return "Copy full screenshot"
			return "Run command"
		}
		if (fn == "zoom")
			return "Promote focused window to master"
		if (fn == "focusstack")
			return line ~ /\+1/ ? "Focus next window" : "Focus previous window"
		if (fn == "incnmaster")
			return line ~ /\+1/ ? "Increase master count" : "Decrease master count"
		if (fn == "setmfact")
			return line ~ /\+0\.05f/ ? "Grow master area" : "Shrink master area"
		if (fn == "view")
			return line ~ /~0/ ? "View all tags" : "View previous tag"
		if (fn == "toggleview")
			return "Toggle tag in view"
		if (fn == "tag")
			return line ~ /~0/ ? "Tag focused window on all tags" : "Tag focused window"
		if (fn == "toggletag")
			return "Toggle tag on focused window"
		if (fn == "killclient")
			return "Close focused window"
		if (fn == "setlayout") {
			if (line ~ /&layouts\[0\]/)
				return "Use tile layout"
			if (line ~ /&layouts\[1\]/)
				return "Use floating layout"
			if (line ~ /&layouts\[2\]/)
				return "Use monocle layout"
			return "Cycle layouts"
		}
		if (fn == "togglefloating")
			return "Toggle floating"
		if (fn == "togglefullscreen")
			return "Toggle fullscreen"
		if (fn == "focusmon")
			return line ~ /LEFT/ ? "Focus monitor to the left" : "Focus monitor to the right"
		if (fn == "tagmon")
			return line ~ /LEFT/ ? "Move window to monitor on the left" : "Move window to monitor on the right"
		if (fn == "quit")
			return "Quit dwl"
		if (fn == "chvt")
			return "Switch virtual terminal"
		return fn
	}

	function emit(shortcut_text, desc) {
		if (shortcut_text == "" || desc == "")
			return
		printf "%-26s  %s\n", shortcut_text, desc
	}

	BEGIN {
		key_map["Return"] = "Enter"
		key_map["space"] = "Space"
		key_map["Tab"] = "Tab"
		key_map["comma"] = ","
		key_map["period"] = "."
		key_map["less"] = "<"
		key_map["greater"] = ">"
		key_map["parenright"] = "0"
		key_map["parenleft"] = "9"
		key_map["exclam"] = "1"
		key_map["at"] = "2"
		key_map["numbersign"] = "3"
		key_map["dollar"] = "4"
		key_map["percent"] = "5"
		key_map["asciicircum"] = "6"
		key_map["ampersand"] = "7"
		key_map["asterisk"] = "8"
		key_map["Terminate_Server"] = "Backspace"
		key_map["XF86AudioLowerVolume"] = "AudioLower"
		key_map["XF86AudioRaiseVolume"] = "AudioRaise"
		key_map["XF86AudioMute"] = "AudioMute"
		key_map["XF86MonBrightnessUp"] = "BrightnessUp"
		key_map["XF86MonBrightnessDown"] = "BrightnessDown"
		key_map["Print"] = "Print"
		in_keys = 0
	}

	/^static const Key keys\[\] = \{/ {
		in_keys = 1
		next
	}

	in_keys && /^\};/ {
		for (tag = 1; tag <= 9; tag++) {
			emit("Super+" tag, "View tag " tag)
			emit("Super+Ctrl+" tag, "Toggle tag " tag " in view")
			emit("Super+Shift+" tag, "Tag focused window with tag " tag)
			emit("Super+Ctrl+Shift+" tag, "Toggle tag " tag " on focused window")
		}
		for (vt = 1; vt <= 12; vt++)
			emit("Ctrl+Alt+F" vt, "Switch to VT " vt)
		exit
	}

	!in_keys {
		next
	}

	{
		line = $0
		sub(/[ \t]*\/\*.*$/, "", line)
		line = trim(line)
		if (line == "")
			next
		if (line ~ /^TAGKEYS\(/ || line ~ /^#define CHVT/ || line ~ /^CHVT\(/)
			next
		if (line !~ /^\{/)
			next
		if (!match(line, /^\{[ \t]*([^,]+),[ \t]*([^,]+),[ \t]*([^,]+),/, parts))
			next
		mods = trim(parts[1])
		key = trim(parts[2])
		fn = trim(parts[3])
		emit(shortcut(mods, key), describe(line, fn, key))
	}
	' "$config_path"
}

if [[ ! -f "$config_path" ]]; then
	printf 'Missing dwl config: %s\n' "$config_path" >&2
	exit 1
fi

if [[ "${1:-}" == "--plain" ]]; then
	generate_bindings
	exit 0
fi

# whichkey-style: wider, more rows visible, no launching -- just a reference sheet
generate_bindings | tofi \
	--config "$HOME/.config/tofi/keybindings.conf" \
	>/dev/null
