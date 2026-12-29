# tmux with the colour theme (theme.conf). Keys mostly follow Omarchy's:
#   prefix    Ctrl+Space or Ctrl+B; prefix q reloads
#   panes     Ctrl+Enter / Ctrl+Shift+Enter split, Ctrl+Escape close, Ctrl+Up/Down cycle,
#             Ctrl+Alt+arrows move (+Shift resize)
#   windows   Alt+1..9, Alt+Left/Right (+Shift move), Ctrl+Shift+T new, Ctrl+Shift+W close
#   sessions  Alt+Up/Down; prefix C new, R rename, K close
{ config, lib, pkgs, ... }:

let
  theme = "${config.xdg.configHome}/tmux/theme.conf";
in
{
  options.workstation = {
    tmux.enable = lib.mkEnableOption "tmux";
  };

  config = lib.mkIf config.workstation.tmux.enable {
    programs.tmux = {
      enable = true;
      # tmux-256color has italics and true colour
      terminal = "tmux-256color";
      escapeTime = 10;
      # Alt+1 is the first window
      baseIndex = 1;
      keyMode = "vi";
      mouse = true;
      historyLimit = 50000;
      extraConfig = ''
        # True colour, and keys with modifiers (CSI u)
        set -as terminal-features ",xterm-ghostty:RGB:extkeys,xterm-256color:RGB"
        set -g extended-keys on
        set -g extended-keys-format csi-u

        set -g renumber-windows on
        set -g detach-on-destroy off

        set -g prefix C-Space
        set -g prefix2 C-b
        bind C-Space send-prefix

        bind q source-file ${config.xdg.configHome}/tmux/tmux.conf \; display "Configuration reloaded"

        bind -T copy-mode-vi v send -X begin-selection
        bind -T copy-mode-vi y send -X copy-selection-and-cancel

        # Panes
        # Ctrl, not Omarchy's Alt: Ghostty sends these as CSI u codes.
        bind -n C-Enter split-window -h -c "#{pane_current_path}"
        bind -n C-S-Enter split-window -v -c "#{pane_current_path}"
        bind -n C-Escape kill-pane
        bind h split-window -v -c "#{pane_current_path}"
        bind v split-window -h -c "#{pane_current_path}"
        bind x kill-pane

        bind -n C-M-Left select-pane -L
        bind -n C-M-Right select-pane -R
        bind -n C-M-Up select-pane -U
        bind -n C-M-Down select-pane -D
        # Ctrl+Left/Right stay with programs, for bash's word jumps.
        bind -n C-Down select-pane -t :.+
        bind -n C-Up select-pane -t :.-
        bind -n C-M-S-Left resize-pane -L 5
        bind -n C-M-S-Down resize-pane -D 5
        bind -n C-M-S-Up resize-pane -U 5
        bind -n C-M-S-Right resize-pane -R 5

        # Windows
        bind r command-prompt -I "#W" "rename-window -- '%%'"
        bind c new-window -c "#{pane_current_path}"
        bind k kill-window
        # With Shift, so Ctrl+T and Ctrl+W still reach programs.
        bind -n C-S-t new-window -c "#{pane_current_path}"
        bind -n C-S-w kill-window
        ${builtins.concatStringsSep "\n" (map (n: "bind -n M-${n} select-window -t ${n}")
          [ "1" "2" "3" "4" "5" "6" "7" "8" "9" ])}
        bind -n M-Left select-window -t -1
        bind -n M-Right select-window -t +1
        bind -n M-S-Left swap-window -t -1 \; select-window -t -1
        bind -n M-S-Right swap-window -t +1 \; select-window -t +1

        # Sessions
        bind R command-prompt -I "#S" "rename-session -- '%%'"
        bind C new-session -c "#{pane_current_path}"
        bind K kill-session
        bind P switch-client -p
        bind N switch-client -n
        bind -n M-Up switch-client -p
        bind -n M-Down switch-client -n

        # -q: no error before `theme` has written it
        source-file -q ${theme}
      '';
    };

    home.packages = [
      (pkgs.writeShellApplication {
        name = "tmux-session";
        runtimeInputs = [ config.programs.tmux.package pkgs.gawk ];
        text = ''
          # By id, as names may hold spaces
          id=$(tmux list-sessions -F "#{session_attached} #{session_id}" 2>/dev/null \
            | awk '$1 == 0 { print $2; exit }' || true)
          if [ -n "$id" ]; then
            exec tmux attach-session -t "$id"
          fi
          exec tmux new-session
        '';
      })
    ];

    workstation.colors.templates.tmux = {
      template = ./theme.conf;
      target = theme;
      reload = "tmux=${lib.getExe config.programs.tmux.package}; ! \$tmux info >/dev/null 2>&1 || \$tmux source-file ${config.xdg.configHome}/tmux/tmux.conf";
    };
  };
}
