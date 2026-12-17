-- nvim-treesitter "main" branch: it only installs parsers and queries.
-- Highlighting is started by the autocmd below, text objects are plain keymaps.

-- no-op for parsers that are already installed
require("nvim-treesitter").install({
    "c",
    "python",
    "java",
    "bash",
    "vim",
    "comment",
    "json", -- also used for jsonc
    "javascript",
    "typescript",
    "tsx",
    "html",
    "htmldjango",
    "css",
    "lua",
    "regex",
    "sql",
    "rust",
    "yaml",
})

if not vim.g.vscode then
    vim.api.nvim_create_autocmd("FileType", {
        group = "CustomAutoCmds",
        pattern = "*",
        callback = function(args)
            -- fails for filetypes without a parser, they keep the regex highlighting
            pcall(vim.treesitter.start, args.buf)
        end
    })
end

-- nvim-treesitter/nvim-treesitter-textobjects
require("nvim-treesitter-textobjects").setup({
    select = {
        -- Automatically jump forward to textobj, similar to targets.vim
        lookahead = true,
    },
    move = {
        set_jumps = true, -- whether to set jumps in the jumplist
    },
})

local select = require("nvim-treesitter-textobjects.select")
local move = require("nvim-treesitter-textobjects.move")

for key, object in pairs({ f = "function", l = "loop", i = "conditional" }) do
    local outer, inner = "@" .. object .. ".outer", "@" .. object .. ".inner"

    map({ "x", "o" }, "a" .. key, function() select.select_textobject(outer, "textobjects") end, "Around " .. object)
    map({ "x", "o" }, "i" .. key, function() select.select_textobject(inner, "textobjects") end, "Inside " .. object)
    map({ "n", "x", "o" }, "]" .. key, function() move.goto_next_start(outer, "textobjects") end, "Next " .. object)
    map({ "n", "x", "o" }, "[" .. key, function() move.goto_previous_start(outer, "textobjects") end,
        "Previous " .. object)
end
