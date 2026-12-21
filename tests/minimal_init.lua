vim.opt.runtimepath:append(vim.fn.getcwd())

local plenary = vim.env.PLENARY_PATH or vim.fn.stdpath("data") .. "/lazy/plenary.nvim"
if vim.fn.isdirectory(plenary) == 0 then
	plenary = "/tmp/plenary.nvim"
end
vim.opt.runtimepath:append(plenary)

vim.cmd.runtime({ args = { "plugin/plenary.vim" }, bang = false })
