return {
	"nvim-treesitter/nvim-treesitter",
	branch = "master", -- a main é uma reescrita incompatível com esta config
	build = ":TSUpdate",
	config = function()
		local config = require("nvim-treesitter.configs")
		config.setup({
			ensure_installed = {
				"javascript", "typescript", "tsx", "json", "html", "css",
				"prisma", "dockerfile", "yaml", "lua", "c", "java", "markdown",
			},
			auto_install = true,
			highlight = { enable = true },
			indent = { enable = true },
		})
		vim.treesitter.language.register("json", "jsonc")
	end,
}
