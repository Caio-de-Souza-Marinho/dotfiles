-- Usado pelo setup.sh: instala, em modo headless e esperando terminar, os
-- parsers do treesitter e os pacotes do Mason listados na config do nvim.
-- (O mason-lspconfig não instala nada sozinho em modo headless.)

local JAVA = { ["jdtls"] = true, ["java-debug-adapter"] = true, ["java-test"] = true }
local skip_java = vim.env.DOTFILES_JAVA == "0"
local failed = {}

local function say(msg) io.stdout:write(msg .. "\n") end

local function main()
	require("nvim-treesitter.install").ensure_installed_sync(
		require("nvim-treesitter.configs").get_ensure_installed_parsers()
	)
	for _, lang in ipairs(require("nvim-treesitter.configs").get_ensure_installed_parsers()) do
		if #vim.api.nvim_get_runtime_file("parser/" .. lang .. ".so", false) == 0 then
			table.insert(failed, "parser " .. lang)
		end
	end

	local registry = require("mason-registry")
	local updated
	registry.update(function(ok) updated = ok and "ok" or "erro" end)
	vim.wait(120000, function() return updated ~= nil end, 100)
	if updated ~= "ok" then error("não foi possível atualizar o registry do Mason") end

	local names = {}
	local to_package = require("mason-lspconfig.mappings.server").lspconfig_to_package
	for _, server in ipairs(require("mason-lspconfig.settings").current.ensure_installed) do
		table.insert(names, to_package[server] or server)
	end
	vim.list_extend(names, require("lazy.core.config").plugins["mason-tool-installer.nvim"].opts.ensure_installed)

	for _, name in ipairs(names) do
		if not (skip_java and JAVA[name]) then
			local ok, pkg = pcall(registry.get_package, name)
			if ok and not pkg:is_installed() then
				local closed = false
				pkg:install():once("closed", function() closed = true end)
				vim.wait(300000, function() return closed end, 100)
			end
			local installed = ok and pkg:is_installed()
			say((installed and "ok      " or "FALHOU  ") .. name)
			if not installed then table.insert(failed, name) end
		end
	end
end

local ok, err = xpcall(main, debug.traceback)
if not ok then
	say(err)
	table.insert(failed, "script")
end
if #failed > 0 then
	say("Falharam: " .. table.concat(failed, ", "))
	vim.cmd("cquit 1")
end
vim.cmd("qall!")
