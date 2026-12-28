return {
	"nvimtools/none-ls.nvim",
	-- último commit compatível com o nvim 0.10 (depois usa API do 0.11)
	commit = "7f9301e416533b5d74e2fb3b1ce5059eeaed748b",
	config = function()
		local null_ls = require("null-ls")
		null_ls.setup({
			sources = {
				null_ls.builtins.formatting.stylua,
				null_ls.builtins.formatting.prettier,
				null_ls.builtins.formatting.clang_format,
			},
		})
		vim.keymap.set("n", "<leader>gf", vim.lsp.buf.format, {})
	end,
}
