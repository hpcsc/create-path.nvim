local create_path = require("create_path")

local function set_line(line, col)
	vim.api.nvim_buf_set_lines(0, 0, -1, false, { line })
	vim.api.nvim_win_set_cursor(0, { 1, col })
end

local function temp_root()
	local root = vim.fn.tempname()
	vim.fn.mkdir(root, "p")
	return root
end

local function git(cmd, cwd)
	local prev = vim.fn.getcwd()
	vim.cmd.cd(vim.fn.fnameescape(cwd))
	vim.fn.system(cmd)
	vim.cmd.cd(vim.fn.fnameescape(prev))
	assert.are.equal(0, vim.v.shell_error)
end

describe("create_path.create", function()
	before_each(function()
		package.loaded["create_path"] = nil
		create_path = require("create_path")
		create_path.setup({ base = "file", notify = false, select = "vim_ui" })
		vim.cmd("enew")
	end)

	it("creates a relative file from a backticked path", function()
		local root = temp_root()
		vim.api.nvim_buf_set_name(0, root .. "/notes.md")
		set_line("see `path/to/a/file` here", 7)

		local result = create_path.create()

		assert.are.equal(root .. "/path/to/a/file", result)
		assert.are.equal(1, vim.fn.filereadable(root .. "/path/to/a/file"))
		assert.are.equal(root .. "/notes.md", vim.api.nvim_buf_get_name(0))
	end)

	it("creates an absolute directory when path ends with slash", function()
		local root = temp_root()
		local dir = root .. "/absolute/path/to/a/folder/"
		set_line("create " .. dir, 8)

		local result = create_path.create()

		assert.are.equal(root .. "/absolute/path/to/a/folder", result)
		assert.are.equal(1, vim.fn.isdirectory(root .. "/absolute/path/to/a/folder"))
	end)

	it("creates without opening by default", function()
		local root = temp_root()
		vim.api.nvim_buf_set_name(0, root .. "/notes.md")
		set_line("`file.txt`", 1)

		create_path.create()

		assert.are.equal(1, vim.fn.filereadable(root .. "/file.txt"))
		assert.are.equal(root .. "/notes.md", vim.api.nvim_buf_get_name(0))
	end)

	it("opens when open is true", function()
		local root = temp_root()
		vim.api.nvim_buf_set_name(0, root .. "/notes.md")
		set_line("`file.txt`", 1)

		create_path.create({ open = true })

		assert.are.equal(root .. "/file.txt", vim.api.nvim_buf_get_name(0))
	end)

	it("resolves relative paths from cwd when base is cwd", function()
		local root = temp_root()
		local previous = vim.fn.getcwd()
		vim.cmd.cd(vim.fn.fnameescape(root))
		set_line("`from-cwd/file.txt`", 1)

		local result = create_path.create({ base = "cwd" })

		vim.cmd.cd(vim.fn.fnameescape(previous))
		assert.are.equal(root .. "/from-cwd/file.txt", result)
		assert.are.equal(1, vim.fn.filereadable(root .. "/from-cwd/file.txt"))
	end)

	it("resolves relative paths from repository root when base is root", function()
		local root = temp_root()
		git({ "git", "init" }, root)
		local nested = root .. "/nested/deep"
		vim.fn.mkdir(nested, "p")
		vim.api.nvim_buf_set_name(0, nested .. "/notes.md")
		set_line("`from-root/file.txt`", 1)

		local result = create_path.create({ base = "root" })

		assert.are.equal(root .. "/from-root/file.txt", result)
		assert.are.equal(1, vim.fn.filereadable(root .. "/from-root/file.txt"))
	end)

	it("asks for base when base is ask", function()
		local root = temp_root()
		git({ "git", "init" }, root)
		local nested = root .. "/nested/deep"
		vim.fn.mkdir(nested, "p")
		vim.api.nvim_buf_set_name(0, nested .. "/notes.md")
		set_line("`asked/file.txt`", 1)

		local original_select = vim.ui.select
		local prompted = false
		local labels = {}
		vim.ui.select = function(items, opts, on_choice)
			prompted = true
			for _, item in ipairs(items) do
				table.insert(labels, opts.format_item(item))
			end
			on_choice(items[2])
		end

		create_path.create({ base = "ask" })
		vim.ui.select = original_select

		assert.is_true(prompted)
		assert.is_true(labels[2]:find(root, 1, true) ~= nil)
		assert.are.equal(1, vim.fn.filereadable(root .. "/asked/file.txt"))
		assert.are.equal(0, vim.fn.filereadable(nested .. "/asked/file.txt"))
	end)

	it("uses snacks picker when select is snacks", function()
		local root = temp_root()
		git({ "git", "init" }, root)
		local nested = root .. "/nested/deep"
		vim.fn.mkdir(nested, "p")
		vim.api.nvim_buf_set_name(0, nested .. "/notes.md")
		set_line("`asked/file.txt`", 1)

		local prompted = false
		package.loaded["snacks"] = {
			picker = {
				select = function(items, _, on_choice)
					prompted = true
					on_choice(items[2])
				end,
			},
		}

		create_path.create({ base = "ask", select = "snacks" })
		package.loaded["snacks"] = nil

		assert.is_true(prompted)
		assert.are.equal(1, vim.fn.filereadable(root .. "/asked/file.txt"))
	end)

	it("shows choices for the original buffer when picker changes buffer context", function()
		local root = temp_root()
		git({ "git", "init" }, root)
		local nested = root .. "/nested/deep"
		vim.fn.mkdir(nested, "p")
		vim.api.nvim_buf_set_name(0, nested .. "/notes.md")
		set_line("`asked/file.txt`", 1)

		local labels = {}
		package.loaded["snacks"] = {
			picker = {
				select = function(items, opts, on_choice)
					vim.cmd("enew")
					vim.api.nvim_buf_set_name(0, "")
					for _, item in ipairs(items) do
						table.insert(labels, opts.format_item(item))
					end
					vim.cmd("bprev")
					on_choice(items[1])
				end,
			},
		}

		create_path.create({ base = "ask", select = "snacks" })
		package.loaded["snacks"] = nil

		assert.is_true(labels[1]:find("nested/deep", 1, true) ~= nil)
		assert.is_true(labels[2]:find(root, 1, true) ~= nil)
		assert.is_true(labels[3]:find(vim.fn.fnamemodify(vim.fn.getcwd(), ":t"), 1, true) ~= nil)
		assert.are.equal(1, vim.fn.filereadable(nested .. "/asked/file.txt"))
	end)

	it("shortens long base paths without hiding the last directories", function()
		local root = temp_root()
		local nested = root .. "/one/two/three/four/five/six/seven/eight"
		vim.fn.mkdir(nested, "p")
		vim.api.nvim_buf_set_name(0, nested .. "/notes.md")
		set_line("`asked/file.txt`", 1)

		local labels = {}
		vim.ui.select = function(items, opts, on_choice)
			for _, item in ipairs(items) do
				table.insert(labels, opts.format_item(item))
			end
			on_choice(nil)
		end

		create_path.create({ base = "ask", select = "vim_ui" })

		assert.is_true(labels[1]:find("…", 1, true) ~= nil)
		assert.is_true(labels[1]:find("seven/eight", 1, true) ~= nil)
		assert.is_true(#labels[1] < #nested + 30)
	end)

	it("does not overwrite an existing file", function()
		local root = temp_root()
		local path = root .. "/existing.txt"
		vim.fn.writefile({ "original" }, path)
		vim.api.nvim_buf_set_name(0, root .. "/notes.md")
		set_line("`existing.txt`", 1)

		create_path.create()

		assert.are.same({ "original" }, vim.fn.readfile(path))
	end)
end)
