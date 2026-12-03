return {
  "olimorris/codecompanion.nvim",
  dependencies = {
    "nvim-lua/plenary.nvim",
    "nvim-treesitter/nvim-treesitter",
  },
  opts = {
    display = {
      chat = {
        -- Don't fold the agent's thinking ("reasoning"). CodeCompanion folds
        -- from the start of the whole reply, not the start of the thinking,
        -- so explanations written before a command were folded away too.
        fold_reasoning = false,
      },
    },
    interactions = {
      chat = {
        adapter = "claude_code",
      },
      cli = {
        agent = "claude_code",
        agents = {
          claude_code = {
            cmd = "claude",
            args = {},
            description = "Claude Code CLI",
            provider = "terminal",
          },
        },
      },
    },
  },
}
