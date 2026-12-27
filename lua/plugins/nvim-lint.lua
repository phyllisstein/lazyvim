return {
    { "mfussenegger/nvim-lint", enabled = false },
    {
        -- LazyVim's lang.markdown extra would otherwise reinstall markdownlint-cli2.
        "mason-org/mason.nvim",
        opts = function(_, opts)
            opts.ensure_installed = vim.tbl_filter(function(name)
                return name ~= "markdownlint-cli2"
            end, opts.ensure_installed)
        end,
    },
}
