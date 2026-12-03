local o = vim.opt
local vf = vim.fn
local api = vim.api
local autocmd = api.nvim_create_autocmd
local command = vim.api.nvim_create_user_command
local keymap = vim.keymap.set
local keymap_opts = { silent = true }
local kit = require('kit')
local fmt = string.format

o.modeline = false
o.modelines = 0

vim.g.loaded_node_provider = 0    -- To disable Node.js support
vim.g.loaded_perl_provider = 0    -- To disable Perl support
vim.g.loaded_ruby_provider = 0    -- To disable Ruby support
vim.g.loaded_python3_provider = 0 -- To disable Python3 support

vim.g.mapleader = " "
vim.g.maplocalleader = ","

-- NOTE: basic keymaps
keymap({ "", "i" }, "<C-j>", "<C-[>", keymap_opts)
keymap("n", "s", "<Nop>")
keymap("n", "S", "<Nop>")
keymap("n", "C", "<Nop>")
keymap("n", "<C-f>", "<Nop>")  -- only use <C-u>
keymap("n", "<C-b>", "<Nop>")  -- only use <C-d>
keymap({"n", "v"}, "<Space>", "<NOP>", keymap_opts)
keymap("v", "J", ":m '>+1<cr>gv=gv", keymap_opts)
keymap("v", "K", ":m '<-2<cr>gv=gv", keymap_opts)
keymap("n", "<leader>/", [[/\<\><left><left>]])  -- NOTE: `:h pattern.txt{magic}` `:h :substitute`
keymap("n", "Q", "q:", keymap_opts)
keymap("t", "<Esc>", [[<C-\><C-n>]], keymap_opts)
-- https://www.reddit.com/r/neovim/comments/1kv7som/search_within_selection_in_neovim/
keymap('x', '/', [[<C-\><C-n>`</\%V]], { desc = 'Search forward within visual selection' })
keymap('x', '?', [[<C-\><C-n>`>?\%V]], { desc = 'Search backward within visual selection' })

-- NOTE: netrw
-- https://vonheikemen.github.io/devlog/tools/using-netrw-vim-builtin-file-explorer/
vim.g.netrw_banner = 0    -- disable annoying banner
vim.g.netrw_browse_split = 0
vim.g.netrw_liststyle = 0 -- tree view
vim.g.netrw_keepdir = 1
vim.g.netrw_hide = 1
vim.g.netrw_list_hide = [[\(^\|\s\s\)\zs\.\S\+]]
vim.g.netrw_dirhistmax = 0  -- disable history (unfortunately, bookmark also being disable)

-- misc
o.mousemodel = "extend"
o.title = true
o.wrap = false
o.formatoptions:remove({ "c", "t" })
o.hidden = true
o.confirm = true
o.lazyredraw = true
o.nrformats = ""   -- For <C-a> and <C-x>
o.diffopt:append('algorithm:histogram')
vim.g.editorconfig = true  -- EditorConfig  `:h editorconfig`
o.colorcolumn = "79"
o.scrolloff = 6
o.splitright = true
o.splitbelow = true
o.laststatus = 3
o.fileencodings = "ucs-bom,utf-8,cp936,default,latin1"  -- NOTE: cp936 is a superset of gbk
o.foldenable = false
o.updatetime = 500   -- 1. CursorHold event 2. write back swap file(not used) to disk
o.exrc = true
o.secure = true
o.sessionoptions:append('localoptions')
o.spelllang = "en_us"

-- NOTE: completion
o.completeopt = "menuone,noselect"
o.dictionary = "/usr/share/dict/words"
o.complete = ".,w,b"
o.path:append("**")
o.pumblend = 7
o.pumborder = "rounded"
o.pumheight = 15
o.shortmess:append("c")
o.wildignore:append("*.o,*.a,*.so,tags")

-- NOTE: search
o.ignorecase = true
o.smartcase = true

-- NOTE: indentation configuration `:h 30.5`
-- `tabstop` keep it with the default value
o.shiftwidth = 4    -- i_<C-t> i_<C-d>
o.expandtab = true  -- use spaces
o.softtabstop = -1  -- use the value of shiftwidth. controls where the <tab> stops
o.smarttab = false  -- its value doesn't matter at all
o.shiftround = true -- make << and >> respecting the value of shiftwidth

-- NOTE: substitute
o.inccommand = "nosplit"  -- explicitly disable this

-- NOTE: quickfix
o.switchbuf = "uselast"

-- NOTE: only use undofile
o.backup = false
o.swapfile = false
o.undofile = true
o.undodir = fmt("/tmp/.nvim-%d-undodir", vim.uv.getuid())

-- NOTE: colorscheme
o.signcolumn = "no"
o.cursorline = true
o.list = true
o.listchars = { trail = "·", tab = "» ", extends = "…", precedes = "…" }
o.termguicolors = true
o.background = "dark"
local jsj_colorscheme_autogroup = api.nvim_create_augroup("JSJ_colorscheme_augroup", { clear = true })
vim.api.nvim_create_autocmd("ColorScheme", {
    group = jsj_colorscheme_autogroup,
    pattern = "*",
    callback = kit.colorscheme_change_cb,
})
keymap("n", "<leader>tt", kit.toggle_theme_transparent, keymap_opts)
require('statusline').setup()
vim.cmd.colorscheme("jsj")

-- NOTE: autogroups
local JSJ_useful_autogroup = api.nvim_create_augroup("JSJ_useful_augroup", { clear = true })
autocmd("BufReadPost", {
    pattern = "*",
    group = JSJ_useful_autogroup,
    callback = function()
        local r_c = vim.api.nvim_buf_get_mark(0, '"')
        local max_lnum = vim.api.nvim_buf_line_count(0)
        if r_c[1] > 0 and r_c[1] <= max_lnum then
            pcall(vim.api.nvim_win_set_cursor, 0, r_c)
        end
    end
})
autocmd("TextYankPost", {
    pattern = "*",
    group = JSJ_useful_autogroup,
    callback = function()
        vim.hl.on_yank({ higroup = "IncSearch", timeout = 300 })
    end,
})

-- NOTE: commands
command("AI", [[echo "I want AI to do my laundry and dishes so that I can do art and writing, not for AI to do my art and writing so that I can do my laundry and dishes."]], { nargs = 0 })
command("Cc", function(args) vf.setreg('+', vf.getreg(args.reg == "" and "0" or args.reg)) end, { nargs = 0, register = true })
command("SudoWrite", kit.sudo_write, { nargs = 0 })
command("Yf", function() kit.copy_file_path_lnum("t") end, { nargs = 0 })
command("Yr", function() kit.copy_file_path_lnum(nil) end, { nargs = 0 })
command("Yp", function() kit.copy_file_path_lnum("p") end, { nargs = 0 })
command("Df", function() kit.copy_file_path_lnum("t", true) end, { nargs = 0 })
command("Dr", function() kit.copy_file_path_lnum(nil, true) end, { nargs = 0 })
command("E", [[e %:h]], { nargs = 0 })
command("Todo", kit.edit_my_todolist, { nargs = 0 })

-- NOTE: keymaps
keymap("n", "<leader>fc", kit.clean_trailing_spaces_and_lines, keymap_opts)
keymap("n", "<leader>qq", function() kit.toggle_qf_list("quickfix", "c") end, keymap_opts)
keymap("n", "<leader>ql", function() kit.toggle_qf_list("loclist", "l") end, keymap_opts)

keymap("n", "cs", function()
    local esc_code = vim.keycode("<Esc>")
    local ok, src, dst
    ok, src = pcall(vim.fn.getcharstr)
    if not ok or src == esc_code then return end
    ok, dst = pcall(vim.fn.getcharstr)
    if not ok or dst == esc_code then return end
    kit.surround_dc(src, dst)
end, keymap_opts)
keymap("n", "ds", function()
    local ok, src = pcall(vim.fn.getcharstr)
    if not ok or src == vim.keycode("<Esc>") then return end
    kit.surround_dc(src)
end, keymap_opts)

vim.diagnostic.config({ signs = false, virtual_text = true })
vim.lsp.semantic_tokens.enable(false)  -- disable lsp-semantic-highlight
vim.lsp.enable({ "lua" })

require("dir")
