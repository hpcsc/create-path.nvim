local M = {}

local config = {
	open = false,
	base = "file",
	notify = true,
}

local function uv()
	return vim.uv or vim.loop
end

local function in_backticks(line, col)
	local search_from = 1
	while true do
		local s, e, inner = line:find("`([^`]+)`", search_from)
		if not s then
			return nil
		end
		if col >= s and col <= e then
			return inner
		end
		search_from = e + 1
	end
end

local function token_around_col(line, col)
	if #line == 0 then
		return nil
	end

	col = math.max(1, math.min(col, #line))

	local function is_path_char(ch)
		return ch:match("[%w%._~/%+@#%%%-]") ~= nil
	end

	if not is_path_char(line:sub(col, col)) then
		if col < #line and is_path_char(line:sub(col + 1, col + 1)) then
			col = col + 1
		else
			return nil
		end
	end

	local s, e = col, col
	while s > 1 and is_path_char(line:sub(s - 1, s - 1)) do
		s = s - 1
	end
	while e < #line and is_path_char(line:sub(e + 1, e + 1)) do
		e = e + 1
	end
	return line:sub(s, e)
end

local function path_under_cursor()
	local line = vim.api.nvim_get_current_line()
	local col = vim.api.nvim_win_get_cursor(0)[2] + 1

	local quoted = in_backticks(line, col)
	if quoted and quoted ~= "" then
		return quoted
	end

	local token = token_around_col(line, col)
	if token and token ~= "" then
		return token
	end

	local cfile = vim.fn.expand("<cfile>")
	if cfile ~= nil and cfile ~= "" then
		return cfile
	end

	return nil
end

local function resolve(raw, opts)
	local path = raw:gsub("^[`'\"%s]+", ""):gsub("[`'\",%)%]>%s]+$", "")
	if path == "" then
		return nil
	end

	local is_dir = path:sub(-1) == "/"
	path = vim.fn.expand(path)

	if path:sub(1, 1) ~= "/" then
		local base
		if opts.base == "cwd" then
			base = uv().cwd()
		else
			base = vim.fn.expand("%:p:h")
			if base == nil or base == "" or base == "." then
				base = uv().cwd()
			end
		end
		path = base .. "/" .. path
	end

	path = vim.fn.fnamemodify(path, ":p")
	if is_dir and path:sub(-1) ~= "/" then
		path = path .. "/"
	end

	return path, is_dir
end

function M.setup(opts)
	config = vim.tbl_deep_extend("force", config, opts or {})
end

function M.create(opts)
	opts = vim.tbl_deep_extend("force", config, opts or {})

	local raw = path_under_cursor()
	if not raw then
		if opts.notify then
			vim.notify("create-path: no path under cursor", vim.log.levels.WARN)
		end
		return nil
	end

	local path, is_dir = resolve(raw, opts)
	if not path then
		if opts.notify then
			vim.notify("create-path: could not resolve path: " .. raw, vim.log.levels.WARN)
		end
		return nil
	end

	if is_dir then
		local dir = path:gsub("/+$", "")
		local ok = vim.fn.mkdir(dir, "p")
		if ok == 0 and vim.fn.isdirectory(dir) == 0 then
			vim.notify("create-path: failed to create directory: " .. dir, vim.log.levels.ERROR)
			return nil
		end
		if opts.notify then
			vim.notify("create-path: directory ready: " .. dir)
		end
		if opts.open then
			vim.cmd.edit(vim.fn.fnameescape(dir))
		end
		return dir
	end

	local parent = vim.fn.fnamemodify(path, ":h")
	vim.fn.mkdir(parent, "p")

	if vim.fn.filereadable(path) == 0 and vim.fn.isdirectory(path) == 0 then
		local fd, err = uv().fs_open(path, "w", tonumber("0644", 8))
		if not fd then
			vim.notify("create-path: failed to create file: " .. (err or path), vim.log.levels.ERROR)
			return nil
		end
		uv().fs_close(fd)
		if opts.notify then
			vim.notify("create-path: created file: " .. path)
		end
	elseif opts.notify then
		vim.notify("create-path: already exists: " .. path)
	end

	if opts.open then
		vim.cmd.edit(vim.fn.fnameescape(path))
	end
	return path
end

return M
