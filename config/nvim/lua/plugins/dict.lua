-- dict.nvim, the owner's DICT client, developed in hypatia-tile/dict.nvim.
-- `dev = true` runs the local checkout (see `dev` in config/lazy.lua), and
-- lazy.nvim keeps such a plugin out of lazy-lock.json, so it is not pinned.
-- Keymaps wait for the plugin's `lookup()` (#287).
return {
  "hypatia-tile/dict.nvim",
  dev = true,
  cmd = "Dict",
  opts = {},
}
