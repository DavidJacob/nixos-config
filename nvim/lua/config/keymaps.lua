-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

vim.keymap.set("i", "jk", "<Esc>")

-- Focus on the snacks explorer for the currently active buffer
vim.keymap.set("n", "<leader>o", function()
  local explorer = Snacks.picker.get({ source = "explorer" })[1]
  if explorer and not explorer:is_focused() then
    -- it's open somewhere else — jump to it instead of toggling closed
    explorer:focus()
  else
    Snacks.explorer.open()
  end
end, { desc = "Focus explorer" })

-- Emoji picker: type to search by name, Enter copies the emoji to the system
-- clipboard (paste anywhere with Ctrl+V, or `p` in Neovim).
-- Uses snacks.nvim's icons picker limited to emoji; the emoji list is
-- downloaded once and cached. (<leader>si is LazyVim's picker for all icons,
-- which inserts the icon into the buffer instead.)
vim.keymap.set("n", "<leader>se", function()
  Snacks.picker.icons({
    icon_sources = { "emoji" },
    confirm = function(picker, item)
      picker:close()
      if item then
        vim.fn.setreg("+", item.icon)
        Snacks.notify("Copied " .. item.icon .. " " .. item.name, { title = "Emoji" })
      end
    end,
  })
end, { desc = "Emoji (copy)" })

-- CodeCompanion: open a new chat and show the /resume picker straight away, to
-- continue one of Claude Code's earlier sessions (pick one, then Enter).
-- /resume only works before the first message, and only once the chat's
-- connection to Claude Code is ready (a few seconds after it opens; the chat
-- then fires CodeCompanionACPConnected). So: listen for that event once, open
-- the chat, and run /resume in it when the event arrives.
vim.keymap.set("n", "<leader>ar", function()
  vim.api.nvim_create_autocmd("User", {
    pattern = "CodeCompanionACPConnected",
    once = true,
    callback = function(ev)
      local chat = require("codecompanion").buf_get_chat(ev.data.bufnr)
      if not chat then
        return
      end
      require("codecompanion.interactions.chat.slash_commands").run({
        label = "resume",
        config = require("codecompanion.config").interactions.chat.slash_commands.resume,
      }, chat)
    end,
  })
  vim.cmd("CodeCompanionChat")
end, { desc = "CodeCompanion: new chat + resume session" })
