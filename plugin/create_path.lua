if vim.g.loaded_create_path then
	return
end
vim.g.loaded_create_path = true

vim.api.nvim_create_user_command("CreatePath", function(cmd)
	local opts = {}
	if cmd.args == "open" then
		opts.open = true
	elseif cmd.args == "no-open" then
		opts.open = false
	end
	require("create_path").create(opts)
end, {
	desc = "Create file or folder at path under cursor",
	nargs = "?",
	complete = function()
		return { "open", "no-open" }
	end,
})
