return {
  "L3MON4D3/LuaSnip",
  -- master, not a v2.* release: v2.5.0 calls vim.F.if_nil, which Neovim
  -- nightly deprecates, and the fix (e2b7972) is not released yet. Go back to
  -- version = "v2.*" once a release includes it.
  branch = "master",
  -- install jsregexp (optional!). Remove the old module first: Neovim has it
  -- loaded while `Lazy restore` rebuilds it, and `make` copies over it in
  -- place, which crashed Neovim with a segfault on Linux (#394).
  build = "rm -f deps/luasnip-jsregexp.so && make install_jsregexp",

  config = function()
    local ls = require "luasnip"
    local keymap = require "shino.keymap"
    keymap.map({ "i" }, "<C-K><C-K>", function()
      ls.expand()
    end, { desc = "LuaSnip: Expand" })
    keymap.map({ "i", "s" }, "<C-K><C-L>", function()
      ls.jump(1)
    end, { desc = "LuaSnip: Jump forward" })
    keymap.map({ "i", "s" }, "<C-K><C-J>", function()
      ls.jump(-1)
    end, { desc = "LuaSnip: Jump backward" })

    keymap.map({ "i", "s" }, "<C-K><C-E>", function()
      if ls.choice_active() then
        ls.change_choice(1)
      end
    end, { desc = "LuaSnip: Next choice" })

    -- Load snippets from separate files
    local snippet_files = {
      { lang = "all", file = "all" },
      { lang = "c", file = "c" },
      { lang = "cpp", file = "c" },
      { lang = "lua", file = "lua" },
      { lang = "nix", file = "nix" },
    }

    for _, spec in ipairs(snippet_files) do
      local ok, snippets = pcall(require, "snippets." .. spec.file)
      if ok then
        ls.add_snippets(spec.lang, snippets)
      else
        vim.notify(string.format("Failed to load snippets for %s: %s", spec.lang, snippets), vim.log.levels.WARN)
      end
    end
  end,
}
