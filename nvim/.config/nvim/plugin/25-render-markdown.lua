-- In-buffer markdown rendering (headings, checkboxes, tables, code blocks).
-- Complements markdown-preview.nvim (browser preview). Uses the markdown and
-- markdown_inline treesitter parsers bundled with Neovim.
vim.pack.add({
	gh("MeanderingProgrammer/render-markdown.nvim"),
})

require("render-markdown").setup({
	file_types = { "markdown" },
	-- Render in normal, command and terminal modes; raw text in insert mode
	render_modes = { "n", "c", "t" },
	completions = { blink = { enabled = true } },
})

vim.keymap.set("n", "<leader>mr", "<cmd>RenderMarkdown toggle<cr>", { desc = "Toggle markdown render" })
