local fmt = string.format

vim.g.loaded_node_provider = 0    -- To disable Node.js support
vim.g.loaded_perl_provider = 0    -- To disable Perl support
vim.g.loaded_ruby_provider = 0    -- To disable Ruby support
vim.g.loaded_python3_provider = 0 -- To disable Python3 support

vim.g.mapleader = " "
vim.g.maplocalleader = ","

local set = vim.o
local set_t = vim.opt
set.modeline = false
set.modelines = 0
set.mousemodel = "extend"
set.confirm = true
set.lazyredraw = true
set.nrformats = ""   -- For <C-a> and <C-x>
set.scrolloff = 5
set.splitright = true
set.splitbelow = true
set.fileencodings = "ucs-bom,utf-8,cp936,default,latin1"  -- NOTE: cp936 is a superset of gbk
set.foldenable = false
set.exrc = true
set.spelllang = "en_us"
set.wrap = false
set.formatoptions = "qj"  -- q: gq can format comment, j: remove comment leader
set.dictionary = "/usr/share/dict/words"
set.path = ".,,**"
set.wildignore = "*.o,*.a,*.so,tags,GPATH,GRTAGS,GTAGS"
set.ignorecase = true
set.smartcase = true
set.follow = true
set_t.diffopt:append('algorithm:histogram')
set_t.sessionoptions:append('localoptions')
set_t.shortmess:append("c")
-- NOTE: completion
set.completeopt = "menuone,noselect"
set.complete = ".,w,b"
-- NOTE: indentation configuration `:h 30.5`
-- `tabstop` keep it with the default value
set.shiftwidth = 4    -- i_<C-t> i_<C-d>
set.expandtab = true  -- use spaces
set.softtabstop = -1  -- use the value of shiftwidth. controls where the <tab> stops
set.smarttab = false  -- its value doesn't matter at all
set.shiftround = true -- make << and >> respecting the value of shiftwidth
-- NOTE: only use undofile
set.backup = false
set.swapfile = false
set.undofile = true
set.undodir = fmt("/tmp/.nvim-%d-undodir", vim.uv.getuid())

vim.diagnostic.config({ signs = false, virtual_text = true })

-- disable lsp-semantic-highlight
vim.lsp.semantic_tokens.enable(false)
vim.lsp.enable({ "lua" })

local kit = require('kit')
local keymap = vim.keymap.set
local keymap_opts = { silent = true }
-- NOTE: basic keymaps
keymap({ "", "i" }, "<C-j>", "<C-[>", keymap_opts)
keymap("n", "s", "<Nop>")
keymap("n", "S", "<Nop>")
keymap("n", "C", "<Nop>")
keymap("n", "<C-f>", "<Nop>")  -- only use <C-u>
keymap("n", "<C-b>", "<Nop>")  -- only use <C-d>
keymap("n", "-", "<Plug>(nvim-dir-up)", keymap_opts)
keymap({"n", "v"}, "<Space>", "<NOP>", keymap_opts)
keymap("v", "J", ":m '>+1<cr>gv=gv", keymap_opts)
keymap("v", "K", ":m '<-2<cr>gv=gv", keymap_opts)
keymap("n", "<leader>/", [[/\<\><left><left>]])
keymap("t", "<Esc>", [[<C-\><C-n>]], keymap_opts)
keymap("n", "<leader>qq", function() kit.toggle_qf_list("quickfix", "c") end, keymap_opts)
keymap("n", "<leader>ql", function() kit.toggle_qf_list("loclist", "l") end, keymap_opts)
keymap("n", "<leader>fc", function() -- clean trailing spaces and lines
    local cpos = vim.api.nvim_win_get_cursor(0)
    vim.cmd([[%s/\s\+$//ge]])
    vim.cmd([[%s/\(\n\)\+\%$//ge]])
    pcall(vim.api.nvim_win_set_cursor, 0, cpos)
    vim.cmd.nohlsearch()
end, keymap_opts)

local command = vim.api.nvim_create_user_command
command("AI", [[echo "I want AI to do my laundry and dishes so that I can do art and writing, not for AI to do my art and writing so that I can do my laundry and dishes."]], { nargs = 0 })
command("Cc", function(args) vim.fn.setreg('+', vim.fn.getreg(args.reg == "" and '"' or args.reg)) end, { nargs = 0, register = true })
command("SudoWrite", kit.sudo_write, { nargs = 0 })
command("Yf", function() kit.copy_file_path_lnum("t") end, { nargs = 0 })
command("Yr", function() kit.copy_file_path_lnum(nil) end, { nargs = 0 })
command("Yp", function() kit.copy_file_path_lnum("p") end, { nargs = 0 })
command("Df", function() kit.copy_file_path_lnum("t", true) end, { nargs = 0 })
command("Dr", function() kit.copy_file_path_lnum(nil, true) end, { nargs = 0 })
command("Todo", function()
    if vim.fn.filereadable(vim.fn.expand("~/media/GDrive/todo.md")) == 1 then
        vim.cmd(":edit ~/media/GDrive/todo.md")
    else
        kit.echo_err_msg("File `~/media/GDrive/todo.md` doesn't exist or is not readable!!!")
    end
end, { nargs = 0 })

vim.api.nvim_create_autocmd("BufReadPost", {
    pattern = "*",
    group = vim.api.nvim_create_augroup("JSJ_restore_cursor_pos_augroup", { clear = true }),
    callback = function()
        local r_c = vim.api.nvim_buf_get_mark(0, '"')
        local max_lnum = vim.api.nvim_buf_line_count(0)
        if r_c[1] > 0 and r_c[1] <= max_lnum then
            pcall(vim.api.nvim_win_set_cursor, 0, r_c)
        end
    end
})

require("ui")
require("surround")
require("align")
require("dir")
