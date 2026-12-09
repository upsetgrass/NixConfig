-- markdown-preview's echo message is plain text. Put its URL in a clickable
-- statusline region instead, and use the same opener for mouse and keyboard.
local M = {}
local urls = {}

function M.open(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  vim.api.nvim_buf_call(buf, function() vim.cmd("MarkdownPreview") end)
end

function M.setup()
  _G.NixMarkdownPreview = function(url)
    local buf = tonumber(url:match("/page/(%d+)$"))
    if not buf or not vim.api.nvim_buf_is_valid(buf) then return end
    urls[buf] = url
    local process, err = vim.ui.open(url)
    if not process then vim.notify(err, vim.log.levels.ERROR) end
    vim.cmd("redrawstatus")
  end
  _G.NixMarkdownPreviewClick = function(buf)
    M.open(buf)
  end
  _G.NixMarkdownPreviewStatus = function()
    local win = vim.g.statusline_winid
    local buf = win and vim.api.nvim_win_get_buf(win) or vim.api.nvim_get_current_buf()
    local url = urls[buf]
    if not url then return "" end
    return "%#Underlined#%" .. buf .. "@v:lua.NixMarkdownPreviewClick@ " .. url .. " %X%*"
  end
  vim.cmd([[
    function! NixMarkdownPreviewBrowser(url) abort
      call v:lua.NixMarkdownPreview(a:url)
    endfunction
  ]])
  vim.g.mkdp_browserfunc = "NixMarkdownPreviewBrowser"
  vim.g.mkdp_echo_preview_url = 0
  vim.opt.statusline:append("%{%v:lua.NixMarkdownPreviewStatus()%}")
  vim.api.nvim_create_autocmd("FileType", {
    pattern = "markdown",
    callback = function(event)
      vim.keymap.set("n", "<leader>mo", M.open, {
        buffer = event.buf, silent = true, desc = "Open Markdown preview in browser",
      })
    end,
  })
  vim.api.nvim_create_autocmd("BufWipeout", {
    callback = function(event) urls[event.buf] = nil end,
  })
end

return M
