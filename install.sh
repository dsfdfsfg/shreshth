#!/usr/bin/env bash
# =============================================================
# Arch Linux i3 Rice — Full Auto Install Script
# MacBook Pro 2012 | Catppuccin Mocha | Shreshth
# Run AFTER archinstall first boot, logged in as your user
# Usage: bash install.sh
# =============================================================

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'

log()    { echo -e "${GREEN}[OK]${NC} $1"; }
info()   { echo -e "${BLUE}[INFO]${NC} $1"; }
warn()   { echo -e "${YELLOW}[WARN]${NC} $1"; }
error()  { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }
header() { echo -e "\n${PURPLE}══════════════════════════════════════${NC}"; echo -e "${CYAN}  $1${NC}"; echo -e "${PURPLE}══════════════════════════════════════${NC}\n"; }

# ── Safety Checks ────────────────────────────────────────────
header "Pre-flight checks"

[[ $EUID -eq 0 ]] && error "Do not run as root. Run as your normal user."
ping -c 1 archlinux.org &>/dev/null || error "No internet. Connect first."

log "Running as $(whoami)"
log "Internet OK"

# ── Detect Hardware ──────────────────────────────────────────
header "Detecting hardware"

WIFI_IFACE=$(ip link | grep -E "wl" | head -1 | awk '{print $2}' | tr -d ':')
BATTERY=$(ls /sys/class/power_supply/ | grep -i "bat" | head -1)

[[ -z "$WIFI_IFACE" ]] && { warn "No WiFi detected. Defaulting to wlp2s0"; WIFI_IFACE="wlp2s0"; }
[[ -z "$BATTERY" ]]    && { warn "No battery detected. Defaulting to BAT0"; BATTERY="BAT0"; }

log "WiFi interface: $WIFI_IFACE"
log "Battery: $BATTERY"

echo ""
read -p "WiFi interface [$WIFI_IFACE]: " input; WIFI_IFACE="${input:-$WIFI_IFACE}"
read -p "Battery name   [$BATTERY]: "    input; BATTERY="${input:-$BATTERY}"

log "Using WiFi: $WIFI_IFACE | Battery: $BATTERY"

# ── Install Paru ─────────────────────────────────────────────
header "Installing paru (AUR helper)"

if command -v paru &>/dev/null; then
    log "paru already installed"
else
    sudo pacman -S --needed --noconfirm git base-devel
    cd /tmp && rm -rf paru
    git clone https://aur.archlinux.org/paru.git
    cd paru && makepkg -si --noconfirm
    cd ~
    log "paru installed"
fi

# ── System Packages ──────────────────────────────────────────
header "Installing system packages (this may take a while)"

sudo pacman -S --needed --noconfirm \
    xorg xorg-xinit xorg-xrandr \
    i3-wm \
    polybar \
    rofi \
    picom \
    dunst \
    feh \
    kitty \
    zsh zsh-autosuggestions zsh-syntax-highlighting \
    starship \
    ttf-jetbrains-mono-nerd ttf-font-awesome inter-font noto-fonts \
    papirus-icon-theme \
    lxappearance \
    thunar gvfs tumbler \
    firefox \
    polkit-gnome \
    pamixer brightnessctl playerctl \
    pipewire pipewire-pulse wireplumber \
    network-manager-applet \
    acpi \
    bat eza ripgrep fzf htop btop fastfetch \
    neovim nano \
    zathura zathura-pdf-mupdf \
    mpv imv \
    maim xclip xdotool \
    man-db man-pages \
    p7zip unzip wget curl \
    sddm \
    xterm

log "System packages installed"

# ── AUR Packages ─────────────────────────────────────────────
header "Installing AUR packages"

paru -S --needed --noconfirm \
    mbpfan \
    catppuccin-gtk-theme-mocha \
    catppuccin-cursors-mocha \
    i3lock-color \
    auto-cpufreq \
    sddm-theme-catppuccin 2>/dev/null || warn "Some AUR packages skipped — continuing"

log "AUR packages done"

# ── Enable Services ──────────────────────────────────────────
header "Enabling services"

sudo systemctl enable sddm
sudo systemctl enable --now mbpfan        2>/dev/null || warn "mbpfan service not found"
sudo systemctl enable --now auto-cpufreq  2>/dev/null || warn "auto-cpufreq service not found"
sudo systemctl disable --now lvm2-monitor.service          2>/dev/null || true
sudo systemctl disable NetworkManager-wait-online.service  2>/dev/null || true
sudo systemctl mask systemd-rfkill.service                 2>/dev/null || true
sudo systemctl mask systemd-rfkill.socket                  2>/dev/null || true

log "Services configured"

# ── Set Zsh as Default Shell ─────────────────────────────────
header "Setting Zsh as default shell"

if [[ "$SHELL" != "/usr/bin/zsh" ]]; then
    chsh -s /usr/bin/zsh "$USER"
    log "Zsh set as default"
else
    log "Zsh already default"
fi

# ── Create Directories ───────────────────────────────────────
header "Creating config directories"

mkdir -p \
    ~/.config/i3 \
    ~/.config/polybar \
    ~/.config/rofi \
    ~/.config/picom \
    ~/.config/dunst \
    ~/.config/kitty \
    ~/.config/fastfetch \
    ~/.config/gtk-3.0 \
    ~/.config/gtk-4.0 \
    ~/.icons/default \
    ~/Pictures/wallpapers \
    ~/Pictures/screenshots

log "Directories created"

# ── Grub Optimization ────────────────────────────────────────
header "Optimizing Grub"

sudo sed -i 's/GRUB_TIMEOUT=.*/GRUB_TIMEOUT=0/' /etc/default/grub
grep -q "GRUB_TIMEOUT_STYLE" /etc/default/grub \
    && sudo sed -i 's/GRUB_TIMEOUT_STYLE=.*/GRUB_TIMEOUT_STYLE=hidden/' /etc/default/grub \
    || echo 'GRUB_TIMEOUT_STYLE=hidden' | sudo tee -a /etc/default/grub

sudo grub-mkconfig -o /boot/grub/grub.cfg
log "Grub configured — instant boot"

# ── mkinitcpio systemd hook ───────────────────────────────────
header "Optimizing initramfs"

sudo sed -i 's/^HOOKS=.*/HOOKS=(base systemd autodetect microcode modconf kms keyboard keymap consolefont block filesystems fsck)/' /etc/mkinitcpio.conf
sudo mkinitcpio -P
log "initramfs rebuilt with systemd hook"

# ── SDDM Theme ───────────────────────────────────────────────
header "Configuring SDDM"

sudo mkdir -p /etc/sddm.conf.d
cat << 'SDDMEOF' | sudo tee /etc/sddm.conf.d/theme.conf
[Theme]
Current=catppuccin-mocha
SDDMEOF
log "SDDM theme set"

# ── Zsh Config ───────────────────────────────────────────────
header "Writing Zsh config"

cat > ~/.zshrc << 'ZSHEOF'
source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

HISTSIZE=10000
SAVEHIST=10000
HISTFILE=~/.zsh_history
setopt appendhistory sharehistory histignorealldups autocd correct

alias ls='eza --icons --color=auto'
alias ll='eza -la --icons'
alias la='eza -a --icons'
alias grep='grep --color=auto'
alias cat='bat'
alias update='sudo pacman -Syu'
alias aur='paru -Syu'
alias cls='clear'
alias q='exit'
alias vi='nvim'
alias ..='cd ..'
alias ...='cd ../..'
alias mkdir='mkdir -pv'
alias ss='maim ~/Pictures/screenshots/$(date +%Y%m%d_%H%M%S).png'

fastfetch
eval "$(starship init zsh)"
ZSHEOF
log "Zsh config written"

# ── Starship Config ──────────────────────────────────────────
header "Writing Starship config"

cat > ~/.config/starship.toml << 'STAREOF'
format = """
[╭─](bold blue)$os$username$directory$git_branch$git_status
[╰─](bold blue)$character"""

[os]
disabled = false
style = "bold blue"

[os.symbols]
Linux = " "
Arch = " "

[username]
show_always = true
format = "[$user]($style)@"
style_user = "bold green"

[directory]
style = "bold cyan"
format = "[$path]($style)[$read_only]($read_only_style) "
truncation_length = 3
truncate_to_repo = true

[git_branch]
symbol = " "
format = "on [$symbol$branch]($style) "
style = "bold purple"

[git_status]
format = '([\[$all_status$ahead_behind\]]($style) )'
style = "bold red"

[character]
success_symbol = "[❯](bold green)"
error_symbol = "[❯](bold red)"
STAREOF
log "Starship config written"

# ── i3 Config ────────────────────────────────────────────────
header "Writing i3 config"

cat > ~/.config/i3/config << 'I3EOF'
set $mod Mod4
font pango:JetBrainsMono Nerd Font 10

set $base     #1E1E2E
set $text     #CDD6F4
set $lavender #B4BEFE
set $blue     #89B4FA
set $teal     #94E2D5
set $green    #A6E3A1
set $yellow   #F9E2AF
set $peach    #FAB387
set $red      #F38BA8
set $mauve    #CBA6F7
set $surface0 #313244
set $surface1 #45475A
set $overlay0 #6C7086

client.focused          $mauve    $base $text     $mauve    $mauve
client.focused_inactive $surface0 $base $text     $surface0 $surface0
client.unfocused        $surface0 $base $overlay0 $surface0 $surface0
client.urgent           $red      $base $red      $red      $red

gaps inner 8
gaps outer 4
smart_gaps on
smart_borders on
default_border pixel 2
default_floating_border pixel 2
hide_edge_borders smart

set $ws1  "1"
set $ws2  "2"
set $ws3  "3"
set $ws4  "4"
set $ws5  "5"
set $ws6  "6"
set $ws7  "7"
set $ws8  "8"
set $ws9  "9"
set $ws10 "10"

assign [class="kitty"]   $ws1
assign [class="firefox"] $ws2
assign [class="Code"]    $ws3
assign [class="Thunar"]  $ws4
assign [class="mpv"]     $ws5

bindsym $mod+Return      exec kitty
bindsym $mod+d           exec rofi -show drun
bindsym $mod+shift+d     exec rofi -show run
bindsym $mod+shift+q     kill
bindsym $mod+shift+c     reload
bindsym $mod+shift+r     restart
bindsym $mod+shift+e     exec i3-msg exit

bindsym $mod+h           focus left
bindsym $mod+j           focus down
bindsym $mod+k           focus up
bindsym $mod+l           focus right
bindsym $mod+Left        focus left
bindsym $mod+Down        focus down
bindsym $mod+Up          focus up
bindsym $mod+Right       focus right

bindsym $mod+shift+h     move left
bindsym $mod+shift+j     move down
bindsym $mod+shift+k     move up
bindsym $mod+shift+l     move right
bindsym $mod+shift+Left  move left
bindsym $mod+shift+Down  move down
bindsym $mod+shift+Up    move up
bindsym $mod+shift+Right move right

bindsym $mod+b           splith
bindsym $mod+v           splitv
bindsym $mod+s           layout stacking
bindsym $mod+w           layout tabbed
bindsym $mod+e           layout toggle split
bindsym $mod+f           fullscreen toggle
bindsym $mod+shift+space floating toggle
bindsym $mod+space       focus mode_toggle
bindsym $mod+a           focus parent

mode "resize" {
    bindsym h      resize shrink width  10px
    bindsym j      resize grow   height 10px
    bindsym k      resize shrink height 10px
    bindsym l      resize grow   width  10px
    bindsym Left   resize shrink width  10px
    bindsym Down   resize grow   height 10px
    bindsym Up     resize shrink height 10px
    bindsym Right  resize grow   width  10px
    bindsym Return mode "default"
    bindsym Escape mode "default"
    bindsym $mod+r mode "default"
}
bindsym $mod+r mode "resize"

bindsym $mod+1  workspace number $ws1
bindsym $mod+2  workspace number $ws2
bindsym $mod+3  workspace number $ws3
bindsym $mod+4  workspace number $ws4
bindsym $mod+5  workspace number $ws5
bindsym $mod+6  workspace number $ws6
bindsym $mod+7  workspace number $ws7
bindsym $mod+8  workspace number $ws8
bindsym $mod+9  workspace number $ws9
bindsym $mod+0  workspace number $ws10

bindsym $mod+shift+1  move container to workspace number $ws1
bindsym $mod+shift+2  move container to workspace number $ws2
bindsym $mod+shift+3  move container to workspace number $ws3
bindsym $mod+shift+4  move container to workspace number $ws4
bindsym $mod+shift+5  move container to workspace number $ws5
bindsym $mod+shift+6  move container to workspace number $ws6
bindsym $mod+shift+7  move container to workspace number $ws7
bindsym $mod+shift+8  move container to workspace number $ws8
bindsym $mod+shift+9  move container to workspace number $ws9
bindsym $mod+shift+0  move container to workspace number $ws10

bindsym XF86AudioRaiseVolume  exec pamixer -i 5
bindsym XF86AudioLowerVolume  exec pamixer -d 5
bindsym XF86AudioMute         exec pamixer -t
bindsym XF86MonBrightnessUp   exec brightnessctl set +10%
bindsym XF86MonBrightnessDown exec brightnessctl set 10%-

bindsym Print           exec maim ~/Pictures/screenshots/$(date +%Y%m%d_%H%M%S).png
bindsym $mod+Print      exec maim -s ~/Pictures/screenshots/$(date +%Y%m%d_%H%M%S).png
bindsym $mod+ctrl+Print exec maim -s | xclip -selection clipboard -t image/png

for_window [window_role="pop-up"]   floating enable
for_window [window_role="dialog"]   floating enable
for_window [window_type="dialog"]   floating enable
for_window [class="Pavucontrol"]    floating enable
for_window [class="Lxappearance"]   floating enable
floating_modifier $mod

exec_always --no-startup-id ~/.config/polybar/launch.sh
exec_always --no-startup-id picom --config ~/.config/picom/picom.conf -b
exec_always --no-startup-id dunst
exec_always --no-startup-id feh --bg-scale ~/.config/wallpaper.jpg
exec --no-startup-id nm-applet
exec --no-startup-id /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1

bar {
    mode hide
    hidden_state hide
}
I3EOF
log "i3 config written"

# ── Polybar Launch Script ────────────────────────────────────
header "Writing Polybar configs"

cat > ~/.config/polybar/launch.sh << 'PLEOF'
#!/usr/bin/env bash
killall -q polybar
while pgrep -u $UID -x polybar >/dev/null; do sleep 1; done
polybar main 2>&1 | tee -a /tmp/polybar.log & disown
PLEOF
chmod +x ~/.config/polybar/launch.sh

cat > ~/.config/polybar/config.ini << POLYEOF
[colors]
base     = #1E1E2E
surface0 = #313244
surface1 = #45475A
overlay0 = #6C7086
text     = #CDD6F4
lavender = #B4BEFE
blue     = #89B4FA
mauve    = #CBA6F7
red      = #F38BA8
green    = #A6E3A1
yellow   = #F9E2AF
peach    = #FAB387
teal     = #94E2D5

[bar/main]
width            = 100%
height           = 28
radius           = 0
fixed-center     = true
background       = \${colors.base}
foreground       = \${colors.text}
line-size        = 2
border-size      = 0
padding-left     = 1
padding-right    = 1
module-margin    = 1
font-0           = JetBrainsMono Nerd Font:style=Regular:size=10;2
font-1           = Font Awesome 6 Free:style=Solid:size=10;2
font-2           = Font Awesome 6 Brands:style=Regular:size=10;2
modules-left     = i3 title
modules-center   = date
modules-right    = cpu memory battery wifi volume
tray-position    = right
tray-padding     = 4
cursor-click     = pointer
enable-ipc       = true

[module/i3]
type                       = internal/i3
format                     = <label-state> <label-mode>
index-sort                 = true
wrapping-scroll            = false
pin-workspaces             = true
label-focused              = %index%
label-focused-foreground   = \${colors.base}
label-focused-background   = \${colors.mauve}
label-focused-padding      = 2
label-unfocused            = %index%
label-unfocused-foreground = \${colors.overlay0}
label-unfocused-padding    = 2
label-urgent               = %index%
label-urgent-foreground    = \${colors.base}
label-urgent-background    = \${colors.red}
label-urgent-padding       = 2

[module/title]
type             = internal/xwindow
label            = %title:0:50:...%
label-foreground = \${colors.text}
label-padding    = 1

[module/cpu]
type                     = internal/cpu
interval                 = 2
format-prefix            = "  "
format-prefix-foreground = \${colors.blue}
label                    = %percentage:2%%

[module/memory]
type                     = internal/memory
interval                 = 2
format-prefix            = "  "
format-prefix-foreground = \${colors.mauve}
label                    = %percentage_used:2%%

[module/battery]
type                          = internal/battery
battery                       = $BATTERY
adapter                       = AC
full-at                       = 98
low-at                        = 15
format-charging               = <animation-charging> <label-charging>
format-discharging            = <ramp-capacity> <label-discharging>
format-full-prefix            = "  "
format-full-prefix-foreground = \${colors.green}
label-charging                = %percentage%%
label-discharging             = %percentage%%
ramp-capacity-0               = 
ramp-capacity-1               = 
ramp-capacity-2               = 
ramp-capacity-3               = 
ramp-capacity-4               = 
ramp-capacity-foreground      = \${colors.yellow}
animation-charging-0          = 
animation-charging-1          = 
animation-charging-2          = 
animation-charging-3          = 
animation-charging-4          = 
animation-charging-foreground = \${colors.green}
animation-charging-framerate  = 750

[module/wifi]
type                          = internal/network
interface                     = $WIFI_IFACE
interval                      = 3
format-connected              = <ramp-signal> <label-connected>
label-connected               = %essid%
label-connected-foreground    = \${colors.teal}
format-disconnected           = <label-disconnected>
label-disconnected            = "offline"
label-disconnected-foreground = \${colors.red}
ramp-signal-0                 = 
ramp-signal-1                 = 
ramp-signal-2                 = 
ramp-signal-3                 = 
ramp-signal-4                 = 
ramp-signal-foreground        = \${colors.teal}

[module/volume]
type                           = internal/pulseaudio
format-volume                  = <ramp-volume> <label-volume>
label-volume                   = %percentage%%
ramp-volume-0                  = 
ramp-volume-1                  = 
ramp-volume-2                  = 
ramp-volume-foreground         = \${colors.peach}
format-muted-prefix            = " "
format-muted-prefix-foreground = \${colors.red}
label-muted                    = muted
label-muted-foreground         = \${colors.overlay0}

[module/date]
type             = internal/date
interval         = 1
date             = "%a %d %b"
time             = "%H:%M"
label            = " %date%   %time%"
label-foreground = \${colors.lavender}
POLYEOF
log "Polybar config written (WiFi: $WIFI_IFACE, Battery: $BATTERY)"

# ── Rofi Config ──────────────────────────────────────────────
header "Writing Rofi config"

cat > ~/.config/rofi/config.rasi << 'ROFIEOF'
configuration {
    modi:                "drun,run,window";
    show-icons:          true;
    icon-theme:          "Papirus-Dark";
    font:                "JetBrainsMono Nerd Font 11";
    drun-display-format: "{name}";
    display-drun:        " Apps";
    display-run:         " Run";
    display-window:      " Windows";
}

* {
    bg0: #1E1E2Eee;
    bg1: #313244;
    bg2: #45475A;
    fg0: #CDD6F4;
    fg1: #BAC2DE;
    ac:  #CBA6F7;
    background-color: transparent;
    text-color:       @fg0;
}

window {
    background-color: @bg0;
    border:           2px solid;
    border-color:     @ac;
    border-radius:    12px;
    width:            500px;
}

mainbox {
    background-color: transparent;
    children:         [ inputbar, listview ];
    padding:          12px;
    spacing:          8px;
}

inputbar {
    background-color: @bg1;
    border-radius:    8px;
    padding:          8px 12px;
    children:         [ prompt, entry ];
    spacing:          6px;
}

prompt { text-color: @ac; }

entry {
    background-color: transparent;
    text-color:       @fg0;
    placeholder:      "Search...";
}

listview {
    background-color: transparent;
    lines:            8;
    scrollbar:        false;
    spacing:          4px;
}

element {
    background-color: transparent;
    border-radius:    6px;
    padding:          8px 10px;
    spacing:          10px;
}

element selected {
    background-color: @bg2;
    text-color:       @ac;
}

element-icon { size: 24px; }
element-text { vertical-align: 0.5; }
ROFIEOF
log "Rofi config written"

# ── Picom Config ─────────────────────────────────────────────
header "Writing Picom config"

cat > ~/.config/picom/picom.conf << 'PICOMEOF'
backend         = "glx";
vsync           = true;
glx-no-stencil  = true;

active-opacity            = 1.0;
inactive-opacity          = 0.92;
frame-opacity             = 0.9;
inactive-opacity-override = false;

opacity-rule = [
    "95:class_g = 'kitty'",
    "100:class_g = 'firefox'",
    "100:fullscreen"
];

blur-method     = "dual_kawase";
blur-strength   = 3;
blur-background = true;
blur-background-exclude = [
    "window_type = 'dock'",
    "window_type = 'desktop'"
];

fading        = true;
fade-delta    = 5;
fade-in-step  = 0.03;
fade-out-step = 0.03;

shadow          = true;
shadow-radius   = 12;
shadow-offset-x = -12;
shadow-offset-y = -12;
shadow-opacity  = 0.5;
shadow-exclude  = [
    "window_type = 'dock'",
    "window_type = 'desktop'"
];

corner-radius = 8;
rounded-corners-exclude = [
    "window_type = 'dock'",
    "window_type = 'desktop'"
];

use-damage = true;
log-level  = "warn";
PICOMEOF
log "Picom config written"

# ── Dunst Config ─────────────────────────────────────────────
header "Writing Dunst config"

cat > ~/.config/dunst/dunstrc << 'DUNSTEOF'
[global]
    monitor              = 0
    follow               = mouse
    width                = 300
    height               = 120
    origin               = top-right
    offset               = 12x48
    notification_limit   = 5
    progress_bar         = true
    progress_bar_height  = 10
    transparency         = 10
    separator_height     = 2
    padding              = 10
    horizontal_padding   = 12
    frame_width          = 2
    frame_color          = "#CBA6F7"
    font                 = JetBrainsMono Nerd Font 10
    markup               = full
    format               = "<b>%s</b>\n%b"
    alignment            = left
    corner_radius        = 8
    icon_theme           = Papirus-Dark
    icon_position        = left
    min_icon_size        = 32
    max_icon_size        = 64
    mouse_left_click     = close_current
    mouse_right_click    = close_all

[urgency_low]
    background  = "#1E1E2E"
    foreground  = "#CDD6F4"
    frame_color = "#45475A"
    timeout     = 4

[urgency_normal]
    background  = "#1E1E2E"
    foreground  = "#CDD6F4"
    frame_color = "#CBA6F7"
    timeout     = 6

[urgency_critical]
    background  = "#1E1E2E"
    foreground  = "#F38BA8"
    frame_color = "#F38BA8"
    timeout     = 0
DUNSTEOF
log "Dunst config written"

# ── Kitty Config ─────────────────────────────────────────────
header "Writing Kitty config"

cat > ~/.config/kitty/kitty.conf << 'KITTYEOF'
font_family           JetBrainsMono Nerd Font
font_size             13.0
cursor_shape          beam
cursor_blink_interval 0.5
window_padding_width  12
hide_window_decorations yes
background_opacity    0.92
tab_bar_style         powerline
shell                 /usr/bin/zsh

foreground           #CDD6F4
background           #1E1E2E
selection_foreground #1E1E2E
selection_background #F5E0DC
color0  #45475A
color1  #F38BA8
color2  #A6E3A1
color3  #F9E2AF
color4  #89B4FA
color5  #F5C2E7
color6  #94E2D5
color7  #BAC2DE
color8  #585B70
color9  #F38BA8
color10 #A6E3A1
color11 #F9E2AF
color12 #89B4FA
color13 #F5C2E7
color14 #94E2D5
color15 #A6ADC8
KITTYEOF
log "Kitty config written"

# ── GTK Theme ────────────────────────────────────────────────
header "Writing GTK theme"

cat > ~/.config/gtk-3.0/settings.ini << 'GTKEOF'
[Settings]
gtk-theme-name=catppuccin-mocha-standard-mauve-dark
gtk-icon-theme-name=Papirus-Dark
gtk-font-name=Inter 10
gtk-cursor-theme-name=Catppuccin-Mocha-Dark-Cursors
gtk-cursor-theme-size=24
gtk-xft-antialias=1
gtk-xft-hinting=1
gtk-xft-hintstyle=hintfull
gtk-xft-rgba=rgb
GTKEOF

cp ~/.config/gtk-3.0/settings.ini ~/.config/gtk-4.0/settings.ini

cat > ~/.icons/default/index.theme << 'CURSOREOF'
[Icon Theme]
Name=Default
Inherits=Catppuccin-Mocha-Dark-Cursors
CURSOREOF
log "GTK theme configured"

# ── Fastfetch Config ─────────────────────────────────────────
header "Writing Fastfetch config"

cat > ~/.config/fastfetch/config.jsonc << 'FFEOF'
{
    "$schema": "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json",
    "logo": { "source": "arch" },
    "display": {
        "separator": " → ",
        "color": { "keys": "blue", "title": "cyan" }
    },
    "modules": [
        "title", "separator", "os", "kernel", "uptime",
        "packages", "shell", "wm", "terminal",
        "cpu", "memory", "disk", "separator", "colors"
    ]
}
FFEOF
log "Fastfetch config written"

# ── xinitrc ──────────────────────────────────────────────────
header "Writing xinitrc"

cat > ~/.xinitrc << 'XINITEOF'
#!/bin/sh
xrandr --dpi 96
/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 &
exec i3
XINITEOF
log "xinitrc written"

# ── SDDM i3 Session Entry ────────────────────────────────────
header "Creating i3 SDDM session"

cat << 'SESEOF' | sudo tee /usr/share/xsessions/i3.desktop
[Desktop Entry]
Name=i3
Comment=Improved tiling window manager
Exec=i3
TryExec=i3
Type=Application
SESEOF
log "i3 session entry created"

# ── Download Wallpaper ───────────────────────────────────────
header "Downloading wallpaper"

WALLPAPER_URL="https://raw.githubusercontent.com/catppuccin/wallpapers/main/landscapes/evening-sky.png"
WALLPAPER_PATH="$HOME/Pictures/wallpapers/catppuccin.png"

if wget -q --timeout=15 -O "$WALLPAPER_PATH" "$WALLPAPER_URL" 2>/dev/null; then
    cp "$WALLPAPER_PATH" ~/.config/wallpaper.jpg
    log "Wallpaper downloaded"
else
    warn "Wallpaper download failed. Add one to ~/Pictures/wallpapers/ and run:"
    warn "cp ~/Pictures/wallpapers/yourwallpaper.jpg ~/.config/wallpaper.jpg"
fi

# ── Validate i3 Config ───────────────────────────────────────
header "Validating i3 config"

if i3 -C ~/.config/i3/config 2>&1 | grep -qi "error"; then
    warn "i3 config may have errors — check ~/.config/i3/config"
else
    log "i3 config valid"
fi

# ── Done ─────────────────────────────────────────────────────
echo ""
echo -e "${PURPLE}╔══════════════════════════════════════════╗${NC}"
echo -e "${PURPLE}║${NC}   ${GREEN}Installation Complete!${NC}                  ${PURPLE}║${NC}"
echo -e "${PURPLE}╠══════════════════════════════════════════╣${NC}"
echo -e "${PURPLE}║${NC}   WiFi interface : ${CYAN}$WIFI_IFACE${NC}"
echo -e "${PURPLE}║${NC}   Battery        : ${CYAN}$BATTERY${NC}"
echo -e "${PURPLE}║${NC}                                          ${PURPLE}║${NC}"
echo -e "${PURPLE}║${NC}   ${YELLOW}At SDDM login screen:${NC}                  ${PURPLE}║${NC}"
echo -e "${PURPLE}║${NC}   Select session → i3                    ${PURPLE}║${NC}"
echo -e "${PURPLE}║${NC}                                          ${PURPLE}║${NC}"
echo -e "${PURPLE}║${NC}   ${YELLOW}Key shortcuts:${NC}                         ${PURPLE}║${NC}"
echo -e "${PURPLE}║${NC}   Super+Enter → terminal                 ${PURPLE}║${NC}"
echo -e "${PURPLE}║${NC}   Super+D     → app launcher             ${PURPLE}║${NC}"
echo -e "${PURPLE}║${NC}   Super+1-9   → switch workspace         ${PURPLE}║${NC}"
echo -e "${PURPLE}╚══════════════════════════════════════════╝${NC}"
echo ""
read -p "Reboot now? [y/N]: " reboot_choice
[[ "$reboot_choice" =~ ^[Yy]$ ]] && sudo reboot
