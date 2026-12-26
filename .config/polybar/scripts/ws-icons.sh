#!/usr/bin/env bash

SCRIPT_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
INI_FILE="$SCRIPT_DIR/../colors.ini"

foreground=""
while IFS='=' read -r key value; do
    [[ "${key//[[:space:]]/}" == "foreground" ]] || continue
    foreground="${value//[[:space:]]/}"
    break
done < "$INI_FILE"

hex="${foreground#\#}"
printf -v FG_COLOR "#%02X%02X%02X" \
    $((255 - 16#${hex:0:2})) \
    $((255 - 16#${hex:2:2})) \
    $((255 - 16#${hex:4:2}))
BG_COLOR="$foreground"

prev=""
render() {
    local out active
    active=$(i3-msg -t get_workspaces | jq -r '.[] | select(.focused) | .name')
    out=$(i3-msg -t get_tree | jq -r \
        --arg BG_COLOR "$BG_COLOR" \
        --arg FG_COLOR "$FG_COLOR" \
        --arg ACTIVE_WS "$active" '

def icon($class; $title):
  ($class // "") as $c
| ($title // "") as $t
| if   ($c|test("[Ff]irefox|[Zz]en"; "i")) then
      if     ($t|test("youtube"; "i")) then " "
      elif   ($t|test("amazon"; "i")) then " "
      elif   ($t|test("reddit"; "i")) then " "
      else "󰈹 "
      end
  elif   ($t|test("Picture-in-Picture")) then " "
  elif   ($c|test("kitty|alacritty|kitty-dropterminal|alacritty-dropterminal"; "i")) then " "
  elif   ($c|test("Chromium|Brave"; "i")) then " "
  elif   ($c|test("[Tt]elegram"; "i")) then " "
  elif   ($c|test("[Ll]ocal[Ss]end"; "i")) then "󰀃 "
  elif   ($c|test("dev.zed.Zed")) then "󰨞 "
  elif   ($c|test("[Aa]rduino [Ii][Dd][Ee]")) then " "
  elif   ($c|test("GitHub Desktop|desktop-plus")) then " "
  elif   ($c|test("[Tt]hunar"; "i")) then "󰝰 "
  elif   ($c|test("[Ff]ile[Rr]oller"; "i")) then " "
  elif   ($c|test("[Tt]hunderbird|[Tt]hunderbird-esr")) then " "
  elif   ($c|test("[Zz]apfast")) then " "
  elif   ($c|test("[Dd]iscord|[Vv]esktop")) then " "
  elif   ($c|test("mpv"; "i")) then " "
  elif   ($c|test("ytm-rs"; "i")) then " "
  elif   ($c|test("virt-manager|[Oo]rg.gnome.Boxes")) then " "
  elif   ($c|test("libreoffice-writer|DesktopEditors|ONLYOFFICE")) then " "
  elif   ($c|test("libreoffice-startcenter")) then "󰏆 "
  elif   ($c|test("obsidian")) then " "
  elif   ($c|test("com.obsproject.Studio|obs")) then "󰢘 "
  elif   ($c|test("[Pp]olkit-gnome-authentication-agent-1")) then "󰒃 "
  elif   ($c|test("[Nn]wg-look|[Ll]xappearance")) then "󱠓 "
  elif   ($c|test("[Mm]ate-display-properties")) then "󰹑 "
  elif   ($c|test("vlc"; "i")) then "󰕼 "
  elif   ($c|test("[Ss]team"; "i")) then "󰓓 "
  elif   ($c|test("gamehub|omikuji"; "i")) then "󰊴 "
  elif   ($c|test("mcpelauncher-client"; "i")) then "󰍳 "
  elif   ($c|test("stalonetray"; "i")) then ""
  else " "
  end;

[
  recurse(.nodes[]?)
  | select(.type == "workspace")
  | select(.name != "__i3_scratch")
  | {
      name: .name,
      icons: (
        [
          recurse(.nodes[]?, .floating_nodes[]?)
          | select(.window_properties)
          | icon(.window_properties.class; .name)
        ] | join("")
      ),
      urgent: (
        any(
          recurse(.nodes[]?, .floating_nodes[]?);
          .urgent? == true
        )
      )
    }
    | .output =
        (if .name == $ACTIVE_WS then
            "%{T2}%{T-}"
          + "%{B"+ $BG_COLOR+ "}%{F" + $FG_COLOR + "}"
         elif .urgent then
            "%{A1:i3-msg workspace " + .name + ":}"
          + "%{F#FF2222}"
          + "%{T2}%{T-}%{F-}"
          + "%{B#FF2222}%{F#FFFFFF}"
         else
            "%{A1:i3-msg workspace " + .name + ":}"
          + "%{T1}%{F" + $BG_COLOR + "}"
         end)

      + .name

      + (if .icons != "" then " " + .icons else "" end)

      + (if .name == $ACTIVE_WS then
            "%{F-}%{B-}%{T2}%{T-}"
         elif .urgent then
            "%{F-}%{B-}"
          + "%{F#FF2222}"
          + "%{T2}%{T-}%{F-}%{A}"
         else
            "%{F-}%{T-}%{A}"
         end)
    | .output
]
| join(" ")
')
    [[ "$out" == "$prev" ]] && return
    prev="$out"
    echo "$out"
}

render

while IFS= read -r _; do
    render
done < <(i3-msg -t subscribe '[ "workspace", "window" ]')
