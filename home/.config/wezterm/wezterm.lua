-- WezTerm (~/.config/wezterm/wezterm.lua)
--
-- 本体は手元のマシン (macOS は packages/Brewfile、Windows は winget) で入れる。
-- リモートの Linux では使わないので mise には入れていない。設定だけ全マシンに配る。
local wezterm = require 'wezterm'
local config = wezterm.config_builder()

-- フォント (macOS は packages/Brewfile で入れる)
config.font = wezterm.font_with_fallback {
  { family = 'FiraCode Nerd Font', weight = 'Regular' },
  'Hack Nerd Font',
  'monospace',
}
config.font_size = 13.0

-- 配色
config.color_scheme = 'Catppuccin Mocha'
config.window_background_opacity = 0.9
config.window_decorations = 'RESIZE'

-- タブバー
config.use_fancy_tab_bar = false
config.tab_bar_at_bottom = false
config.hide_tab_bar_if_only_one_tab = false

-- スクロールバック
config.scrollback_lines = 10000

-- Kitty graphics protocol (既定 false)。SSH 先の herdr ペイン内から手元の WezTerm に
-- 画像を描画するのに要る。herdr 側の experimental.kitty_graphics とセットで動く。
config.enable_kitty_graphics = true

-- リーダーキー
config.leader = { key = 'w', mods = 'CTRL', timeout_milliseconds = 1500 }

return config
