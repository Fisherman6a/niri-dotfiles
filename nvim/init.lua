-- ==========================================================================
-- 1. 基础设置 (Basic Settings)
-- ==========================================================================
vim.g.mapleader = " "             -- 设置空格键为 Leader 键
vim.opt.number = true             -- 显示行号
vim.opt.relativenumber = true     -- 相对行号
vim.opt.mouse = "a"               -- 允许鼠标
vim.opt.termguicolors = true      -- 真彩色
vim.opt.clipboard = "unnamedplus" -- 也就是允许与系统剪贴板互通
vim.opt.ignorecase = true         -- 搜索忽略大小写
vim.opt.smartcase = true          -- 除非包含大写字母

-- -- 自动显示行诊断信息 (类似 VS Code)
-- vim.api.nvim_create_autocmd("CursorHold", {
--     callback = function()
--         vim.diagnostic.open_float(nil, {
--             focusable = false,
--             close_events = { "CursorMoved", "CursorMovedI", "BufLeave" },
--             focus = false,
--             border = "rounded", -- 让弹窗带圆角，更好看
--         })
--     end
-- })
--
-- vim.opt.updatetime = 300


-- ==========================================================================
-- 2. 插件管理器引导 (Bootstrap Lazy.nvim)
-- ==========================================================================
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.loop.fs_stat(lazypath) then
    vim.fn.system({
        "git", "clone", "--filter=blob:none",
        "https://github.com/folke/lazy.nvim.git", "--branch=stable", lazypath,
    })
end
vim.opt.rtp:prepend(lazypath)

-- ==========================================================================
-- 3. 插件配置 (Plugins)
-- ==========================================================================
require("lazy").setup({

    -- === A. 核心高亮与外观 ===
    { -- Treesitter: 语法高亮核心；兼容 Neovim 0.12 的新 nvim-treesitter
        "nvim-treesitter/nvim-treesitter",
        branch = "main",
        lazy = false, -- 新版 nvim-treesitter 不支持 lazy-loading
        build = ":TSUpdate",
        config = function()
            local ok, treesitter = pcall(require, "nvim-treesitter")
            if not ok then
                vim.notify("nvim-treesitter 加载失败，暂时跳过 Treesitter 高亮", vim.log.levels.WARN)
                return
            end

            -- main 分支的新接口：setup + install + vim.treesitter.start()
            if type(treesitter.setup) == "function" then
                treesitter.setup({
                    install_dir = vim.fn.stdpath("data") .. "/site",
                })
            end

            local parsers = {
                "c",
                "cpp",
                "lua",
                "python",
                "rust",
                "bash",
                "vim",
                "markdown",
                "markdown_inline",
            }

            -- 如果这里是 nil，说明你本机还在加载旧版/master 的 nvim-treesitter。
            -- 不强行调用旧版 require("nvim-treesitter.configs")，避免再次触发 Neovim 0.12 的 range() 报错。
            if type(treesitter.install) == "function" then
                treesitter.install(parsers)
            else
                vim.notify(
                    "nvim-treesitter 仍是旧版，请执行 :Lazy sync，或删除 ~/.local/share/nvim/lazy/nvim-treesitter 后重进 nvim",
                    vim.log.levels.WARN
                )
            end

            vim.api.nvim_create_autocmd("FileType", {
                group = vim.api.nvim_create_augroup("user-treesitter-start", { clear = true }),
                pattern = {
                    "c",
                    "cpp",
                    "lua",
                    "python",
                    "rust",
                    "sh",
                    "bash",
                    "vim",
                    "markdown",
                },
                callback = function(args)
                    pcall(vim.treesitter.start, args.buf)
                end,
            })
        end,
    },
    { -- 主题1: Tokyonight (当前使用)
        "folke/tokyonight.nvim",
        priority = 1000,
        config = function()
            vim.cmd.colorscheme 'tokyonight-night' -- 设置为深色夜间模式
        end,
    },
    { "catppuccin/nvim", name = "catppuccin" }, -- 主题2: Catppuccin (备用)

    -- === B. 文件搜索 (Telescope) ===
    {
        "nvim-telescope/telescope.nvim",
        branch = "0.1.x",
        dependencies = { "nvim-lua/plenary.nvim" },
        config = function()
            local builtin = require('telescope.builtin')
            -- 快捷键设置
            vim.keymap.set('n', '<leader>sf', builtin.find_files, { desc = '[S]earch [F]iles' }) -- 空格+s+f 找文件
            vim.keymap.set('n', '<leader>sw', builtin.live_grep, { desc = '[S]earch [W]ord' }) -- 空格+s+w 搜代码内容
            vim.keymap.set('n', '<leader>sd', builtin.diagnostics, { desc = '[S]earch [D]iagnostics' }) -- 找报错
        end
    },

    -- === C. LSP 配置 (语言服务器 & 智能感知) ===
    {
        "neovim/nvim-lspconfig",
        dependencies = {
            -- Mason: 负责自动下载编译器和LSP工具
            "williamboman/mason.nvim",
            "williamboman/mason-lspconfig.nvim",
            "WhoIsSethDaniel/mason-tool-installer.nvim",
            -- 自动补全的相关源
            "hrsh7th/cmp-nvim-lsp",
        },
        config = function()
            -- 1. 每次 LSP 启动时，自动绑定快捷键 (例如 gd 跳转定义)
            vim.api.nvim_create_autocmd('LspAttach', {
                group = vim.api.nvim_create_augroup('kickstart-lsp-attach', { clear = true }),
                callback = function(event)
                    local map = function(keys, func, desc)
                        vim.keymap.set('n', keys, func,
                            { buffer = event.buf, desc = 'LSP: ' .. desc })
                    end
                    -- 常用快捷键
                    map('gd', require('telescope.builtin').lsp_definitions, '[G]oto [D]efinition') -- gd 跳转定义
                    map('gr', require('telescope.builtin').lsp_references, '[G]oto [R]eferences') -- gr 查看引用
                    map('K', vim.lsp.buf.hover, 'Hover Documentation') -- K 查看文档悬浮窗
                    -- map('<leader>d', function() vim.diagnostic.open_float(nil, { border = "rounded" }) end,
                    --     'Show Line Diagnostics')                                        -- 空格+d 显示当前行详细报错
                    map('<leader>d', vim.diagnostic.open_float, 'Show Line Diagnostics') -- 空格+d 显示当前行详细报错
                    map('<leader>rn', vim.lsp.buf.rename, '[R]e[n]ame') -- 重命名变量
                end,
            })

            -- 2. 配置 Mason (自动安装器)
            require("mason").setup()

            -- 3. 只要你打开 Neovim，Mason 就会确保安装以下工具 (针对 CS 学生优化)
            local ensure_installed = {
                "clangd", -- C/C++ 语言服务
                "pyright", -- Python 语言服务
                "lua_ls", -- Lua 语言服务
                "rust_analyzer", -- Rust 语言服务
            }
            require("mason-tool-installer").setup({ ensure_installed = ensure_installed })

            -- 4. 自动配置这些 LSP
            require("mason-lspconfig").setup({
                handlers = {
                    function(server_name)
                        local capabilities = require('cmp_nvim_lsp').default_capabilities()
                        require('lspconfig')[server_name].setup({
                            capabilities = capabilities,
                        })
                    end,
                },
            })
        end,
    },

    -- === D. 自动补全 (Autocompletion) ===
    {
        "hrsh7th/nvim-cmp",
        event = "InsertEnter",
        dependencies = {
            "hrsh7th/cmp-nvim-lsp", -- 来源: LSP
            "hrsh7th/cmp-path", -- 来源: 文件路径
            "hrsh7th/cmp-buffer", -- 来源: 当前buffer内容
            "L3MON4D3/LuaSnip", -- 引擎: 代码片段
            "saadparwaiz1/cmp_luasnip",
        },
        config = function()
            local cmp = require 'cmp'
            local luasnip = require 'luasnip'
            luasnip.config.setup {}

            cmp.setup {
                snippet = {
                    expand = function(args)
                        luasnip.lsp_expand(args.body)
                    end,
                },
                completion = { completeopt = 'menu,menuone,noinsert' },
                -- 快捷键映射
                mapping = cmp.mapping.preset.insert {
                    ['<C-n>'] = cmp.mapping.select_next_item(), -- Ctrl+n 下一个
                    ['<C-p>'] = cmp.mapping.select_prev_item(), -- Ctrl+p 上一个
                    ['<CR>'] = cmp.mapping.confirm { select = true }, -- 回车确认
                    ['<C-Space>'] = cmp.mapping.complete {}, -- Ctrl+空格 强制触发补全
                },
                sources = {
                    { name = 'nvim_lsp' },
                    { name = 'luasnip' },
                    { name = 'path' },
                    { name = 'buffer' },
                },
            }
        end,
    },

    -- === E. 自动格式化 (Formatting) ===
    {
        "stevearc/conform.nvim",
        opts = {
            notify_on_error = false,
            format_on_save = { -- 保存时自动格式化
                timeout_ms = 500,
                lsp_fallback = true,
            },
            formatters_by_ft = {
                lua = { "stylua" },
                python = { "isort", "black" }, -- Python 自动整理 import 和 格式化
            },
        },
    },
})

-- ==========================================================================
-- 4. Neovide 专属特效配置
-- ==========================================================================
if vim.g.neovide then
    -- 字体设置 (建议换成你喜欢的 Nerd Font)
    vim.o.guifont = "CaskaydiaCove Nerd Font:h14"

    -- 特效设置
    vim.g.neovide_cursor_vfx_mode = "railgun" -- 轨道炮特效
    vim.g.neovide_transparency = 0.9    -- 窗口半透明
    vim.g.neovide_floating_blur_amount_x = 2.0 -- 浮窗模糊
    vim.g.neovide_floating_blur_amount_y = 2.0
    vim.g.neovide_refresh_rate = 60     -- 刷新率
end


vim.keymap.set('n', '<leader>w', '<C-w>w', { desc = '循环切换窗口' })
vim.keymap.set('n', '<leader><Left>', '<C-w>h', { desc = '移动到左侧窗口' })
vim.keymap.set('n', '<leader><Down>', '<C-w>j', { desc = '移动到下方窗口' })
vim.keymap.set('n', '<leader><Up>', '<C-w>k', { desc = '移动到上方窗口' })
vim.keymap.set('n', '<leader><Right>', '<C-w>l', { desc = '移动到右侧窗口' })

vim.keymap.set('n', '<leader>\\', '<C-w>v', { desc = '垂直分屏' })
vim.keymap.set('n', '<leader>-', '<C-w>s', { desc = '水平分屏' })

vim.keymap.set('n', '<leader>q', '<C-w>q', { desc = '关闭当前窗口' })
vim.keymap.set('n', '<leader>=', '<C-w>=', { desc = '平均分配窗口大小' })

vim.keymap.set('n', '<C-Up>', ':resize +2<CR>')
vim.keymap.set('n', '<C-Down>', ':resize -2<CR>')
vim.keymap.set('n', '<C-Left>', ':vertical resize -2<CR>')
vim.keymap.set('n', '<C-Right>', ':vertical resize +2<CR>')

