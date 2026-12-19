# History: timestamped, shared, dedup'd. EXTENDED_HISTORY replaces OMZ HIST_STAMPS.
setopt EXTENDED_HISTORY
setopt HIST_EXPIRE_DUPS_FIRST
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_SPACE
setopt HIST_VERIFY
setopt INC_APPEND_HISTORY
setopt SHARE_HISTORY

# Navigation
setopt AUTO_CD
setopt AUTO_PUSHD
setopt PUSHD_IGNORE_DUPS
setopt PUSHD_SILENT

# Globbing
setopt EXTENDED_GLOB
setopt NO_CASE_GLOB
setopt NUMERIC_GLOB_SORT

# Line editor: emacs keymap. Without this zsh picks vi mode because EDITOR is nvim.
bindkey -e

# Misc
setopt INTERACTIVE_COMMENTS
setopt NO_BEEP
