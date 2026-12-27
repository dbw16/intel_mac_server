-- Migrated from iTerm2 (profile "Default", Keyboard Map): single-byte hex codes.
rex.bind("ctrl+2", "pane.send_key", { key = "ctrl+space" })   -- 0x00
rex.bind("ctrl+3", "pane.send_key", { key = "esc" })          -- 0x1b
rex.bind("ctrl+4", "pane.send_key", { key = "ctrl+\\" })      -- 0x1c
rex.bind("ctrl+5", "pane.send_key", { key = "ctrl+]" })       -- 0x1d
rex.bind("ctrl+6", "pane.send_key", { key = "ctrl+shift+6" }) -- 0x1e
rex.bind("ctrl+7", "pane.send_key", { key = "ctrl+shift+-" }) -- 0x1f
rex.bind("ctrl+8", "pane.send_key", { key = "backspace" })    -- 0x7f
rex.bind("ctrl+-", "pane.send_key", { key = "ctrl+shift+-" }) -- 0x1f

-- Give each new pane its own background color.
-- REX_PANE_BG gives the color to the programs in the pane. Claude uses it for the panes that it opens.
local term = "com.superlogical.terminal"
local colors = { "0a2344", "33363c", "000000", "1d3a5f", "1b1e24", "1f2a36" } -- navy, grey, black, steel blue, charcoal, slate
local color_of = {} -- block ID -> color

-- Return the color that the tab of this block uses least.
local function next_color(block_id)
  local count = {}
  for _, window in ipairs(rex.session.view{}.windows) do
    local here, n = false, {}
    for _, layer in ipairs(window.layers) do
      for _, block in ipairs(layer.blocks) do
        here = here or block.block_id == block_id
        local c = color_of[block.block_id]
        if c then n[c] = (n[c] or 0) + 1 end
      end
    end
    if here then count = n end
  end
  local best = colors[1]
  for _, c in ipairs(colors) do
    if (count[c] or 0) < (count[best] or 0) then best = c end
  end
  return best
end

-- Return the layout for a shell with this color, in the directory of the current pane.
local function shell(color)
  local process = rex.block.call(term, "process", {})
  return rex.layout.block{
    flavor = term .. ".shell",
    options = {
      command = { "/bin/sh", "-c", [[printf '\033]11;#%s\007' "$1"; REX_PANE_BG=$1 exec "${SHELL:-/bin/sh}" -li]], "sh", color },
      cwd = process and process.foreground and process.foreground.cwd,
    },
  }
end

local function split(ctx, direction)
  if direction == "auto" then
    local size = rex.block.call(term, "size", {})
    local wide = size and size.columns * size.cell_width_px >= size.rows * size.cell_height_px
    direction = wide and "right" or "down"
  end
  local color = next_color(ctx.block_id)
  local new, err = rex.session.new_split{
    anchor_id = ctx.block_id,
    direction = (direction == "left" or direction == "right") and "horizontal" or "vertical",
    side = (direction == "left" or direction == "up") and "before" or "after",
    focus = true,
    layout = shell(color),
  }
  if err ~= nil then error(err, 0) end
  color_of[new.block_ids[1]] = color
  return true
end

local function tab()
  local new, err = rex.session.new_window{ layout = shell(colors[1]) }
  if err ~= nil then error(err, 0) end
  if new.block_ids then color_of[new.block_ids[1]] = colors[1] end
  return true
end

for key, direction in pairs{
  ["cmd+enter"] = "auto",
  ["cmd+d"] = "right", ["shift+cmd+right"] = "right",
  ["shift+cmd+d"] = "down", ["shift+cmd+down"] = "down",
  ["shift+cmd+left"] = "left", ["shift+cmd+up"] = "up",
} do
  rex.bind(key, function(ctx) return split(ctx, direction) end)
end
rex.bind("cmd+t", tab)

rex.action{ name = "split_color", title = "Split Pane with New Color", run = function(ctx) split(ctx, "auto") end }
rex.action{ name = "tab_color", title = "New Tab with Color", run = tab }
