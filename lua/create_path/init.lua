local M = {}

local config = {
	open = false,
	base = "ask",
	notify = true,
	select = "snacks",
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

local function normalize(raw)
	local path = raw:gsub("^[`'\"%s]+", ""):gsub("[`'\",%)%]>%s]+$", "")
	if path == "" then
		return nil
	end

	local is_dir = path:sub(-1) == "/"
	path = vim.fn.expand(path)
	return path, is_dir
end

local function root_dir()
	local name = vim.api.nvim_buf_get_name(0)
	local source = name
	if source == "" then
		source = uv().cwd()
	end

	if vim.fs and vim.fs.root then
		local root = vim.fs.root(source, { ".git" })
		if root and root ~= "" then
			return root
		end
	end

	local out = vim.fn.systemlist("git -C " .. vim.fn.shellescape(vim.fn.fnamemodify(source, ":h")) .. " rev-parse --show-toplevel")
	if vim.v.shell_error == 0 and out[1] and out[1] ~= "" then
		return out[1]
	end

	return uv().cwd()
end

local function base_dir(base)
	if base == "cwd" then
		return uv().cwd()
	end

	if base == "root" then
		return root_dir()
	end

	local dir = vim.fn.expand("%:p:h")
	if dir == nil or dir == "" or dir == "." then
		return uv().cwd()
	end
	return dir
end

local function display_path(path)
	path = vim.fn.fnamemodify(path, ":~")
	local limit = math.max(30, vim.o.columns - 40)
	if #path <= limit then
		return path
	end

	local tail_start = #path + 1
	if path:sub(-1) == "/" then
		tail_start = tail_start - 1
	end
	for _ = 1, 2 do
		local prev_sep = path:sub(1, tail_start - 1):match(".*()/")
		if not prev_sep then
			break
		end
		tail_start = prev_sep
	end
	local tail = path:sub(tail_start)

	local head_len = limit - 1 - #tail
	if head_len < 1 then
		head_len = 1
	end
	return path:sub(1, head_len) .. "…" .. tail
end

local function resolve_base_dirs()
	return {
		file = base_dir("file"),
		root = base_dir("root"),
		cwd = base_dir("cwd"),
	}
end

local function make_absolute(path, is_dir, base, base_dirs)
	if path:sub(1, 1) ~= "/" then
		local dir = (base_dirs and base_dirs[base]) or base_dir(base)
		path = dir .. "/" .. path
	end

	path = vim.fn.fnamemodify(path, ":p")
	if is_dir and path:sub(-1) ~= "/" then
		path = path .. "/"
	end
	return path
end

local function create_absolute(path, is_dir, opts)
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

local function pick(items, opts, on_choice, select_backend)
	if select_backend == "snacks" then
		local ok, snacks = pcall(require, "snacks")
		if ok and snacks and snacks.picker and type(snacks.picker.select) == "function" then
			local selected = pcall(snacks.picker.select, items, opts, on_choice)
			if selected then
				return
			end
		end
	end

	vim.ui.select(items, opts, on_choice)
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

	local path, is_dir = normalize(raw)
	if not path then
		if opts.notify then
			vim.notify("create-path: could not resolve path: " .. raw, vim.log.levels.WARN)
		end
		return nil
	end

	local base_dirs = resolve_base_dirs()

	local function with_base(base)
		local absolute = make_absolute(path, is_dir, base, base_dirs)
		return create_absolute(absolute, is_dir, opts)
	end

	if path:sub(1, 1) == "/" then
		return with_base("file")
	end

	if opts.base ~= "ask" then
		return with_base(opts.base)
	end

	local choices = {
		{ label = "Current file directory", base = "file" },
		{ label = "Repository root", base = "root" },
		{ label = "Current working directory", base = "cwd" },
	}

	pick(choices, {
		prompt = "Create " .. (is_dir and "directory" or "file") .. " relative to:",
		format_item = function(item)
			return item.label .. " (" .. display_path(base_dirs[item.base] or "") .. ")"
		end,
	}, function(choice)
		if not choice then
			return
		end
		with_base(choice.base)
	end, opts.select)
end

return M
