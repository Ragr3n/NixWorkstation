# tmux, themed to match: matugen colours and slanted tabs. The theme is a
# matugen template, dotfiles/matugen/templates/tmux-theme.conf, that the config
# loads; edit the theme there and run matugen to apply it.
#
# Keys are Omarchy's (github.com/basecamp/omarchy, config/tmux/tmux.conf):
#   prefix          Ctrl+Space, or Ctrl+B
#   panes           Alt+Enter split below, Alt+Shift+Enter split right,
#                   Alt+Escape close; Ctrl+Alt+arrows move, add Shift to resize;
#                   prefix h / v split, x close
#   windows         Alt+1..9 go to, Alt+Left/Right previous/next, add Shift to
#                   move the window; Ctrl+Shift+T or prefix c new, r rename,
#                   Ctrl+Shift+W or prefix k close
#   sessions        Alt+Up/Down previous/next; prefix C new, R rename, K close,
#                   P / N previous/next
#   copy mode       vi keys: v select, y copy
#   prefix q        reload this config, e.g. after matugen changes the colours
{ config, osConfig, ... }:

let
  theme = "${config.xdg.configHome}/tmux/theme.conf";
in
{
  programs.tmux = {
    enable = true;
    # Instead of "screen", which lacks italics and true colour.
    terminal = "tmux-256color";
    # Instead of 500ms, which delays Escape in editors.
    escapeTime = 10;
    # Instead of 0, so Alt+1 is the first window.
    baseIndex = 1;
    keyMode = "vi";
    mouse = true;
    # Instead of 2000 lines per pane.
    historyLimit = 50000;
    extraConfig = ''
      # Pass the theme's hex colours through as they are, not rounded to 256,
      # and ask Ghostty for keys like Alt+Shift+Enter that it can't send plainly.
      set -as terminal-features ",xterm-ghostty:RGB:extkeys,xterm-256color:RGB"
      set -g extended-keys on
      set -g extended-keys-format csi-u

      # Keep window numbers 1..n when one closes, and stay in tmux when a
      # session closes, switching to another.
      set -g renumber-windows on
      set -g detach-on-destroy off

      set -g prefix C-Space
      set -g prefix2 C-b
      bind C-Space send-prefix

      bind q source-file ${config.xdg.configHome}/tmux/tmux.conf \; display "Configuration reloaded"

      bind -T copy-mode-vi v send -X begin-selection
      bind -T copy-mode-vi y send -X copy-selection-and-cancel

      # Panes
      bind -n M-Enter split-window -v -c "#{pane_current_path}"
      bind -n M-S-Enter split-window -h -c "#{pane_current_path}"
      bind -n M-Escape kill-pane
      bind h split-window -v -c "#{pane_current_path}"
      bind v split-window -h -c "#{pane_current_path}"
      bind x kill-pane

      bind -n C-M-Left select-pane -L
      bind -n C-M-Right select-pane -R
      bind -n C-M-Up select-pane -U
      bind -n C-M-Down select-pane -D
      bind -n C-M-S-Left resize-pane -L 5
      bind -n C-M-S-Down resize-pane -D 5
      bind -n C-M-S-Up resize-pane -U 5
      bind -n C-M-S-Right resize-pane -R 5

      # Windows
      bind r command-prompt -I "#W" "rename-window -- '%%'"
      bind c new-window -c "#{pane_current_path}"
      bind k kill-window
      # Not Omarchy's: like a browser's tabs. With Shift, so Ctrl+T and Ctrl+W
      # still reach programs (bash, Vim). Ghostty sends them so tmux can tell them apart.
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

      # "-q": no error before matugen has written it.
      source-file -q ${theme}
    '';
  };

  # Written with the other colour files, outside the repo.
  workstation.matugen.templates.tmux = {
    input = "${osConfig.workstation.repoPath}/dotfiles/matugen/templates/tmux-theme.conf";
    output = theme;
  };
}
