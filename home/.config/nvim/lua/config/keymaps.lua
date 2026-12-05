local map = vim.keymap.set

map("n", "<Esc>", "<cmd>nohlsearch<CR>", { desc = "Clear search highlight" })
map("n", "<leader>w", "<cmd>write<CR>", { desc = "Save buffer" })
map("n", "<leader>q", "<cmd>quit<CR>", { desc = "Quit" })
map("n", "<leader>Q", "<cmd>quitall<CR>", { desc = "Quit all" })

-- Zen mode (distraction-free writing)
map("n", "<leader>z", function()
  require("zen-mode").toggle()
end, { desc = "Toggle zen mode" })

-- Markdown render toggle
map("n", "<leader>mr", "<cmd>RenderMarkdown toggle<CR>", { desc = "Toggle markdown render" })
