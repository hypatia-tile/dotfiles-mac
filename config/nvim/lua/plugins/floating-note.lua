return {
  "hypatia-tile/floating-note.nvim",
  config = function()
    local fn = require "floating-note"
    fn.setup {
      notes = {
        diary = vim.tbl_extend("force", fn.presets.diary, { key = "<Leader>od" }),
        todo = {
          path = "~/notes/todo.md",
          title = "Todo",
          key = "<Leader>ot",
          window = { width = 60, height = 0.5 },
        },
      },
    }
  end,
}
