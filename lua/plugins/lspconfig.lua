vim.keymap.set("n", "<leader>uv", function()
  local current = vim.diagnostic.config().virtual_text
  vim.diagnostic.config({ virtual_text = not current })
end, { desc = "Toggle diagnostic virtual text" })

return {
    "neovim/nvim-lspconfig",
    keys = {
        {
            "<leader>uv",
            function()
                local current = vim.diagnostic.config().virtual_text
                vim.diagnostic.config({ virtual_text = not current })
            end,
            desc = "Toggle diagnostic virtual text",
        },
    },
    opts = {
        servers = {
            marksman = {
                enabled = false,
            },
            eslint = {
                enabled = false,
                settings = {
                    validate = "on",
                    packageManager = "yarn",
                    format = { enabled = false },
                    workingDirectory = { mode = "auto" },
                    quiet = true,
                    problems = { shortenToSingleLine = true },
                },
            },
            oxlint = {
                enabled = true,
                settings = {
                    oxlint = {
                        enabled = true,
                        lintOnInsert = true,
                        lintOnInsertDebounceMillis = 500,
                    },
                },
            },
            oxfmt = { enabled = false }, -- never: oxlint's fixes do the formatting
            stylelint_lsp = {
                mason = false, -- mason-lspconfig would install the wrong package (stylelint-lsp); see mason.lua
                settings = {
                    stylelint = { validate = { "css", "postcss", "scss" } },
                },
            },
            -- rust-analyzer is configured in lua/plugins/rustaceanvim.lua (rustaceanvim runs it).
        },
    },
    init = function()
        vim.api.nvim_create_autocmd("LspAttach", {
            callback = function(args)
                local client = vim.lsp.get_client_by_id(args.data.client_id)
                if not client then return end

                if client.name == "oxlint" then
                    -- Not :LspOxlintFixAll: it's asynchronous, so its fixes can land after the write.
                    vim.api.nvim_create_autocmd("BufWritePre", {
                        group = vim.api.nvim_create_augroup("oxlint_fix_" .. args.buf, { clear = true }),
                        buffer = args.buf,
                        callback = function()
                            local uri = vim.uri_from_bufnr(args.buf)
                            -- Overlapping fixes (nested indentation) take several passes; stop once one changes nothing.
                            for _ = 1, 5 do
                                -- fixAll reuses the last lint's edits, even if the text has changed since. Pulling
                                -- diagnostics forces a fresh lint, so fixes can't land in the wrong place.
                                local lint = client:request_sync("textDocument/diagnostic", { textDocument = { uri = uri } }, nil, args.buf)
                                if not lint or lint.err then break end

                                local tick = vim.api.nvim_buf_get_changedtick(args.buf)
                                local fix = client:request_sync("workspace/executeCommand", {
                                    command = "oxc.fixAll",
                                    arguments = { { uri = uri } },
                                }, nil, args.buf)
                                if not fix or fix.err or vim.api.nvim_buf_get_changedtick(args.buf) == tick then break end
                            end
                        end,
                    })
                elseif client.name == "stylelint_lsp" then
                    -- Not the server's formatting: that ignores the project's Stylelint rules.
                    vim.api.nvim_create_autocmd("BufWritePre", {
                        group = vim.api.nvim_create_augroup("stylelint_fix_" .. args.buf, { clear = true }),
                        buffer = args.buf,
                        callback = function()
                            if LazyVim.format.enabled(args.buf) then vim.cmd("LspStylelintFixAll") end
                        end,
                    })
                elseif client.name == "vtsls" or client.name == "ts_ls" or client.name == "tsserver" or client.name == "eslint" or client.name == "tsgo" then
                    client.server_capabilities.documentFormattingProvider = false
                    client.server_capabilities.documentRangeFormattingProvider = false
                    client.server_capabilities.documentOnTypeFormattingProvider = false
                end
            end,
        })
    end,
}
