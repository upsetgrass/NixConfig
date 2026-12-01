-- Save window proportions, not absolute sizes from a different terminal.
local M = {}

local function available_rows()
  local tabline = vim.o.showtabline == 2 or (vim.o.showtabline == 1 and vim.fn.tabpagenr("$") > 1)
  return vim.o.lines - vim.o.cmdheight - (tabline and 1 or 0)
end

function M.capture()
  local sizes = {}
  for nr = 1, vim.fn.winnr("$") do
    local info = vim.fn.getwininfo(vim.fn.win_getid(nr))[1]
    sizes[nr] = { width = info.width, height = info.height + info.winbar, status = info.status_height }
  end
  return { columns = vim.o.columns, rows = available_rows(), sizes = sizes }
end

-- Old JSON files contain only winrestcmd. Infer their screen dimensions from
-- the restored split topology so they can scale without deleting old sessions.
function M.from_legacy(command)
  if type(command) ~= "string" then return end
  local sizes = {}
  for part in command:gmatch("[^|]+") do
    local nr, size = part:match("^vert (%d+)resize (%d+)$")
    local dimension = "width"
    if not nr then
      nr, size = part:match("^(%d+)resize (%d+)$")
      dimension = "height"
    end
    if nr then
      nr, size = tonumber(nr), tonumber(size)
      sizes[nr] = sizes[nr] or { status = 1 }
      sizes[nr][dimension] = size
    end
  end
  local function extent(layout)
    if layout[1] == "leaf" then
      local size = sizes[vim.fn.win_id2win(layout[2])]
      if not size or not size.width or not size.height then return end
      return size.width, size.height + size.status
    end
    local width, height = 0, 0
    for index, child in ipairs(layout[2]) do
      local w, h = extent(child)
      if not w then return end
      if layout[1] == "row" then
        width, height = width + w + (index > 1 and 1 or 0), math.max(height, h)
      else
        width, height = math.max(width, w), height + h
      end
    end
    return width, height
  end
  local columns, rows = extent(vim.fn.winlayout())
  if columns then return { columns = columns, rows = rows, sizes = sizes } end
end

function M.apply(geometry)
  if type(geometry) ~= "table" or type(geometry.sizes) ~= "table"
    or #geometry.sizes ~= vim.fn.winnr("$") then return end
  if not geometry.columns or not geometry.rows or geometry.columns < 1 or geometry.rows < 1 then return end
  local sx, sy = vim.o.columns / geometry.columns, available_rows() / geometry.rows
  -- Resize twice: changing one split can initially constrain its neighbours.
  -- Account for status lines separately; they always occupy one physical row.
  for _ = 1, 2 do
    for nr, size in ipairs(geometry.sizes) do
      local width = math.max(1, math.floor(size.width * sx + 0.5))
      local height = math.max(1, math.floor((size.height + size.status) * sy + 0.5) - size.status)
      pcall(vim.cmd, string.format("silent %dresize %d", nr, height))
      pcall(vim.cmd, string.format("silent vert %dresize %d", nr, width))
    end
  end
  vim.opt.cmdheight = 1
end

function M.setup()
  vim.opt.cmdheight = 1
  local previous
  local resizing = false
  local resize_timer
  local group = vim.api.nvim_create_augroup("NixProportionalLayout", { clear = true })
  vim.api.nvim_create_autocmd({ "WinResized", "WinNew", "WinClosed", "TabEnter" }, {
    group = group,
    callback = function()
      vim.schedule(function()
        if not resizing then previous = M.capture() end
      end)
    end,
  })
  vim.api.nvim_create_autocmd("VimResized", {
    group = group,
    callback = function()
      resizing = true
      if previous then M.apply(previous) end
      -- Retain the original proportions through repeated screen changes;
      -- recording rounded sizes after each resize would accumulate drift.
      if resize_timer then resize_timer:stop(); resize_timer:close() end
      resize_timer = vim.defer_fn(function()
        resizing = false
        resize_timer = nil
      end, 100)
    end,
  })
  vim.schedule(function() previous = M.capture() end)
end

return M
