return {
	"mfussenegger/nvim-jdtls",
	ft = "java",
	dependencies = {
		{
			"mfussenegger/nvim-dap",
			tag = "0.9.0", -- compatível com o nvim 0.10
			config = function()
				local dap = require("dap")
				vim.keymap.set("n", "<leader>db", dap.toggle_breakpoint)
				vim.keymap.set("n", "<leader>dc", dap.continue)
				vim.keymap.set("n", "<leader>do", dap.step_over)
				vim.keymap.set("n", "<leader>di", dap.step_into)
				vim.keymap.set("n", "<leader>dr", dap.repl.open)
			end,
		},
	},
}
