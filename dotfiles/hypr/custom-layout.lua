-- Hyprland 0.56 Lua layout provider. Load with dofile() before selecting it.
-- Change these defaults to suit your monitor.
local DEFAULT_COLUMNS = 1
local MASTER_FRACTION = 0.7
local ROWS = 3
local MAX_COLUMNS = 12
-- Highlight at the edge facing additional windows. Use a Hyprland color string.
local INDICATOR_COLOR = "rgb(ffbb33)"
local TAG_UP = "master-scroll-more-above"
local TAG_DOWN = "master-scroll-more-below"

-- Only IDs and numbers are retained; layout target objects are callback-scoped.
local workspaces = {}
local handling_focus = false

local function border_color(key, fallback)
    local value = hl.get_config(key)
    return value and value.colors and value.colors[1] or fallback
end

local active_border = border_color("general:col.active_border", "rgb(33ccff)")
local inactive_border = border_color("general:col.inactive_border", "rgb(595959)")

-- The tagged rule is removed naturally when the tag is removed, revealing the
-- user's original per-window or global border rule. Use a vertical gradient
-- with several base-color stops to keep most of the side edges unchanged.
local function gradient(base, above)
    local colors = { base, base, base, base, base }
    colors[above and 1 or 5] = INDICATOR_COLOR
    return table.concat(colors, " ") .. " 90deg"
end

for _, item in ipairs({ { TAG_UP, true }, { TAG_DOWN, false } }) do
    hl.window_rule({
        name = item[1],
        match = { tag = item[1], float = false },
        border_color = gradient(active_border, item[2]) .. " " .. gradient(inactive_border, item[2]),
    })
end

local function update_indicators(state, cols)
    local desired = {}
    for c, col in ipairs(cols) do
        local offset = state.offsets[c]
        local first = offset > 0 and col[offset + 1]
        local last = #col > offset + ROWS and col[offset + ROWS]
        if first and first.window then desired[first.window.stable_id] = TAG_UP end
        if last and last.window then desired[last.window.stable_id] = TAG_DOWN end
    end
    state.indicators = desired
end

-- Tag changes can update window rules and cause further compositor work; apply
-- them outside layout callbacks. Also clear stale tags after moves, floating,
-- or a workspace layout change (including after a config reload).
local function sync_indicators()
    for _, w in ipairs(hl.get_windows()) do
        local ws = w.workspace
        local layout = w.layout
        local state = ws and workspaces[ws.addressable_name]
        local wanted = not w.floating and layout and layout.name == "lua:master-scroll"
            and state and state.indicators and state.indicators[w.stable_id] or nil
        local tags = {}
        for _, tag in ipairs(w.tags or {}) do tags[tag] = true end
        for _, tag in ipairs({ TAG_UP, TAG_DOWN }) do
            if tags[tag] and tag ~= wanted then
                hl.dispatch(hl.dsp.window.tag({ window = w, tag = "-" .. tag }))
            end
        end
        if wanted and not tags[wanted] then
            hl.dispatch(hl.dsp.window.tag({ window = w, tag = "+" .. wanted }))
        end
    end
end
hl.timer(sync_indicators, { timeout = 150, type = "repeat" })

local function workspace_key(ctx)
    for _, target in ipairs(ctx.targets) do
        local w = target.window
        if w and w.workspace then return w.workspace.addressable_name end
    end
end

local function state_for(ctx)
    local key = workspace_key(ctx)
    if not key then return nil end
    if not workspaces[key] then
        workspaces[key] = { columns = DEFAULT_COLUMNS, offsets = {}, master_fraction = MASTER_FRACTION,
                            weights = {}, column_weights = {} }
    end
    return workspaces[key]
end

local function columns_for(ctx, state)
    -- Keep native target order: Hyprland's swap/move operations still work.
    local cols = {}
    local count = math.min(state.columns, math.max(0, #ctx.targets - 1))
    for i = 1, count do cols[i] = {} end
    for i = 2, #ctx.targets do
        local c = (i - 2) % count + 1
        cols[c][#cols[c] + 1] = ctx.targets[i]
    end
    return cols
end

-- A nil position follows the center as columns are added or removed.
local function master_slot(state, count)
    return math.max(0, math.min(count, state.master_slot or math.floor(count / 2)))
end

local function clamp_offset(state, col, n)
    local max_offset = math.max(0, n - ROWS)
    local offset = math.max(0, math.min(state.offsets[col] or 0, max_offset))
    state.offsets[col] = offset
    return offset
end

local function find_window(cols, id)
    if not id then return end
    for c, col in ipairs(cols) do
        for row, target in ipairs(col) do
            local w = target.window
            if w and w.stable_id == id then return c, row end
        end
    end
end

local function reveal(state, cols, id)
    local c, row = find_window(cols, id)
    if not c then return end
    local offset = clamp_offset(state, c, #cols[c])
    if row <= offset then offset = row - 1 end
    if row > offset + ROWS then offset = row - ROWS end
    state.offsets[c] = offset
end

local function active_id(ctx)
    for _, target in ipairs(ctx.targets) do
        local w = target.window
        if w and w.active then return w.stable_id end
    end
end

local function place(ctx, state, cols)
    local area = ctx.area
    local master = ctx.targets[1]
    if not master then return end
    local master_width = #cols == 0 and area.w or area.w * state.master_fraction
    local slot = master_slot(state, #cols)
    local total_width_weight, left_weight = 0, 0
    for c = 1, #cols do
        local weight = state.column_weights[c] or 1
        total_width_weight = total_width_weight + weight
        if c <= slot then left_weight = left_weight + weight end
    end
    local left_share = total_width_weight > 0 and left_weight / total_width_weight or 0
    local master_box = { x = area.x + (area.w - master_width) * left_share, y = area.y, w = master_width, h = area.h }
    master:place(master_box)
    local snapshot = { area = area, master = master.window and master.window.stable_id,
                       master_box = master_box, master_slot = slot, left_share = left_share,
                       windows = {}, columns = {}, widths = {} }
    if snapshot.master then snapshot.windows[snapshot.master] = master_box end
    state.snapshot = snapshot
    for c, col in ipairs(cols) do clamp_offset(state, c, #col) end
    update_indicators(state, cols)
    if #cols == 0 then return end

    local x = area.x
    for c, col in ipairs(cols) do
        if c == slot + 1 then x = x + master_width end
        local weight = state.column_weights[c] or 1
        local width = (area.w - master_width) * weight / total_width_weight
        snapshot.widths[c] = { width = width, weight = weight }
        local offset = state.offsets[c]
        local visible_count = math.min(ROWS, #col)
        local visible, total = {}, 0
        for i = 1, visible_count do
            local w = col[offset + i].window
            local id = w and w.stable_id or ("column:" .. c .. ":row:" .. (offset + i))
            local weight = state.weights[id] or 1
            total = total + weight
            visible[i] = { id = id, weight = weight }
        end
        snapshot.columns[c] = visible
        local y = area.y
        for row, target in ipairs(col) do
            local relative = row - offset
            local is_visible = relative >= 1 and relative <= visible_count
            local height = is_visible and area.h * visible[relative].weight / total or area.h / visible_count
            local box = { x = x, y = is_visible and y or (area.y - 1000000), w = width, h = height }
            target:place(box)
            if is_visible then
                local info = visible[relative]
                info.box = box
                snapshot.windows[info.id] = box
                y = y + height
            end
        end
        x = x + width
    end
end

local function focus_target(target)
    local w = target and target.window
    if not w then return end
    -- Guard against the window.active callback recursively invoking layout_msg.
    handling_focus = true
    local ok, err = pcall(function() hl.dispatch(hl.dsp.focus({ window = w })) end)
    handling_focus = false
    if not ok then error(err) end
end

hl.layout.register("master-scroll", {
    recalculate = function(ctx)
        local state = state_for(ctx)
        if not state then return end
        local cols = columns_for(ctx, state)
        -- A focus event can precede insertion of a new target. Reveal again
        -- when the target order changes (also covers swaps and removals).
        local ids = {}
        for _, target in ipairs(ctx.targets) do
            local w = target.window
            ids[#ids + 1] = w and w.stable_id or ("index:" .. target.index)
        end
        local order = table.concat(ids, ",")
        if state.order ~= order then
            state.order = order
            reveal(state, cols, active_id(ctx))
        end
        place(ctx, state, cols)
    end,

    layout_msg = function(ctx, msg)
        local state = state_for(ctx)
        if not state then return true end
        local cols = columns_for(ctx, state)
        local cmd, arg = msg:match("^%s*(%S+)%s*(.-)%s*$")
        if cmd == "refresh" then
            -- Mouse resize updates state before requesting a fresh placement.
        elseif cmd == "reveal" then
            reveal(state, cols, arg)
        elseif cmd == "columns" then
            local n = tonumber(arg)
            if not n or n ~= math.floor(n) or n < 1 or n > MAX_COLUMNS then
                return "master-scroll: columns expects an integer from 1 to " .. MAX_COLUMNS
            end
            state.columns, state.offsets = n, {}
            cols = columns_for(ctx, state)
            reveal(state, cols, active_id(ctx))
        elseif cmd == "master" then
            if arg == "center" then
                state.master_slot = nil
            elseif arg == "left" then
                state.master_slot = 0
            elseif arg == "right" then
                state.master_slot = #cols
            elseif arg == "prev" then
                state.master_slot = math.max(0, master_slot(state, #cols) - 1)
            elseif arg == "next" then
                state.master_slot = math.min(#cols, master_slot(state, #cols) + 1)
            else
                return "master-scroll: master expects left, center, right, prev, or next"
            end
        elseif cmd == "promote" then
            local id = active_id(ctx)
            local c, row = find_window(cols, id)
            local master = ctx.targets[1] and ctx.targets[1].window
            local selected = c and cols[c][row].window
            if selected and master then
                -- Swapping the real targets preserves Hyprland's native order,
                -- focus and window ownership; the old master takes this slot.
                hl.dispatch(hl.dsp.window.swap({ window = selected, target = master }))
            end
        elseif cmd == "up" or cmd == "down" then
            local c, row = find_window(cols, active_id(ctx))
            if not c then
                if cmd == "down" and cols[1] then c, row = 1, 0 else return true end
            end
            local next_row = math.max(1, math.min(#cols[c], row + (cmd == "down" and 1 or -1)))
            local target = cols[c][next_row]
            local w = target and target.window
            if w then
                reveal(state, cols, w.stable_id)
                -- Position first so focus cannot land on a parked window.
                place(ctx, state, cols)
                focus_target(target)
            end
        else
            return "master-scroll: expected up, down, promote, columns N, master POSITION, reveal ID, or refresh"
        end
        return true
    end,
})

-- External focus changes (including newly opened windows) bring a parked row
-- into view. Each workspace has its own column count and scroll offsets.
hl.on("window.active", function(w)
    if handling_focus or not w or not w.workspace then return end
    if w.workspace.tiled_layout ~= "lua:master-scroll" then return end
    hl.dispatch(hl.dsp.layout("reveal " .. w.stable_id))
end)

-- Hyprland's Lua layout adapter does not forward tiled resize callbacks. These
-- non-consuming bindings observe the existing Super+mouse drag/resize binds and
-- provide layout-specific resizing and drop-to-master without replacing them.
local mouse_resize, mouse_move

local function contains(box, p)
    return box and p and p.x >= box.x and p.x < box.x + box.w
        and p.y >= box.y and p.y < box.y + box.h
end

local function workspace_under_cursor()
    local mon = hl.get_monitor_at_cursor()
    return mon and (mon.active_special_workspace or mon.active_workspace)
end

local function mouse_start()
    local p, ws = hl.get_cursor_pos(), workspace_under_cursor()
    if not p or not ws or ws.tiled_layout ~= "lua:master-scroll" then return end
    local state = workspaces[ws.addressable_name]
    local snap = state and state.snapshot
    if not snap then return end
    -- Don't intercept a tiled window underneath a floating window.
    for _, w in ipairs(hl.get_windows()) do
        if w.floating and w.workspace and w.workspace.addressable_name == ws.addressable_name and w.at and w.size
            and contains({ x = w.at.x, y = w.at.y, w = w.size.x, h = w.size.y }, p) then return end
    end
    for id, box in pairs(snap.windows) do
        if contains(box, p) then
            return { workspace = ws.addressable_name, state = state, snapshot = snap,
                     id = id, start = p, last = p }
        end
    end
end

local function begin_move()
    mouse_move = mouse_start()
end

local function end_move()
    local drag, p = mouse_move, hl.get_cursor_pos()
    mouse_move = nil
    if not drag or not p then return end
    local ws = workspace_under_cursor()
    if not ws or ws.addressable_name ~= drag.workspace or ws.tiled_layout ~= "lua:master-scroll" then return end
    local was_master = drag.id == drag.snapshot.master
    local distance = math.abs(p.x - drag.start.x) + math.abs(p.y - drag.start.y)
    if not was_master and (distance < 10 or not contains(drag.snapshot.master_box, p)) then return end
    local current_master = was_master and drag.state.snapshot and drag.state.snapshot.master or drag.snapshot.master
    local moved, master
    for _, w in ipairs(hl.get_windows()) do
        if w.workspace and w.workspace.addressable_name == drag.workspace and not w.floating
            and w.layout and w.layout.name == "lua:master-scroll" then
            if w.stable_id == drag.id then moved = w end
            if w.stable_id == current_master then master = w end
        end
    end
    if not moved or not master then return end
    if was_master and distance >= 10 and contains(drag.snapshot.area, p) then
        for c, col in ipairs(drag.snapshot.columns) do
            local box = col[1] and col[1].box
            if box and p.x >= box.x and p.x < box.x + box.w then
                drag.state.master_slot = c <= drag.snapshot.master_slot and c - 1 or c
                break
            end
        end
    end
    -- Hyprland reinserts a dragged tiled target at the end of the Lua layout;
    -- restore the original master before applying its new position.
    if moved ~= master then
        hl.dispatch(hl.dsp.window.swap({ window = moved, target = master }))
    end
    if was_master then hl.dispatch(hl.dsp.layout("refresh")) end
end

local function prepare_resize(drag)
    mouse_resize = drag
    if not drag then return end
    drag.initial_fraction = drag.state.master_fraction
    -- Move the nearest horizontal divider between two visible stack rows.
    for _, col in ipairs(drag.snapshot.columns) do
        for i, row in ipairs(col) do
            if row.id == drag.id and #col > 1 and drag.resize_y ~= false then
                local boundary = drag.boundary or (drag.start.y < row.box.y + row.box.h / 2 and i - 1 or i)
                boundary = math.max(1, math.min(#col - 1, boundary))
                local a, b = col[boundary], col[boundary + 1]
                drag.pair = { a = a.id, b = b.id, height_a = a.box.h, height_b = b.box.h,
                              total_weight = a.weight + b.weight }
            end
        end
    end
end

local function begin_resize()
    local drag = mouse_start()
    if drag then drag.button = "super-right" end
    prepare_resize(drag)
end

-- Match Hyprland's border grab area against the actual window geometry, not
-- the larger logical tile. A normal click inside a client must never resize.
local function begin_edge_resize()
    if not hl.get_config("general:resize_on_border") then return end
    local p, ws = hl.get_cursor_pos(), workspace_under_cursor()
    if not p or not ws or ws.tiled_layout ~= "lua:master-scroll" then return end
    local state = workspaces[ws.addressable_name]
    local snap = state and state.snapshot
    if not snap or not contains(snap.area, p) then return end
    local grab = (hl.get_config("general:border_size") or 0) + (hl.get_config("general:extend_border_grab_area") or 0)
    if grab <= 0 then return end
    local best, distance
    for _, w in ipairs(hl.get_windows()) do
        if w.workspace and w.workspace.addressable_name == ws.addressable_name and w.at and w.size and w.mapped ~= false then
            local box = { x = w.at.x, y = w.at.y, w = w.size.x, h = w.size.y }
            local expanded = { x = box.x - grab, y = box.y - grab, w = box.w + 2 * grab, h = box.h + 2 * grab }
            if w.floating and contains(expanded, p) then return end
            if not w.floating and (not w.fullscreen or w.fullscreen == 0) and snap.windows[w.stable_id]
                and contains(expanded, p) and not contains(box, p) then
                local dx = p.x < box.x and box.x - p.x or (p.x >= box.x + box.w and p.x - box.x - box.w or 0)
                local dy = p.y < box.y and box.y - p.y or (p.y >= box.y + box.h and p.y - box.y - box.h or 0)
                local d = dx * dx + dy * dy
                if not distance or d < distance then best, distance = { id = w.stable_id, box = box }, d end
            end
        end
    end
    if not best then return end
    local left, right = p.x < best.box.x, p.x >= best.box.x + best.box.w
    local top, bottom = p.y < best.box.y, p.y >= best.box.y + best.box.h
    local resize_scale, boundary, column_boundary
    if best.id == snap.master then
        if left and snap.left_share > 0 then resize_scale = -1 / snap.left_share end
        if right and snap.left_share < 1 and #snap.columns > 0 then resize_scale = 1 / (1 - snap.left_share) end
    end
    for c, col in ipairs(snap.columns) do
        for i, row in ipairs(col) do
            if row.id == best.id then
                if right and c == snap.master_slot and snap.left_share > 0 then resize_scale = -1 / snap.left_share end
                if left and c == snap.master_slot + 1 and snap.left_share < 1 then resize_scale = 1 / (1 - snap.left_share) end
                if left and c > 1 and c - 1 ~= snap.master_slot then column_boundary = c - 1 end
                if right and c < #snap.columns and c ~= snap.master_slot then column_boundary = c end
                if top and i > 1 then boundary = i - 1 end
                if bottom and i < #col then boundary = i end
            end
        end
    end
    if not resize_scale and not column_boundary and not boundary then return end
    local column_pair
    if column_boundary then
        local a, b = snap.widths[column_boundary], snap.widths[column_boundary + 1]
        column_pair = { a = column_boundary, b = column_boundary + 1, width_a = a.width, width_b = b.width,
                        total_weight = a.weight + b.weight }
    end
    prepare_resize({ workspace = ws.addressable_name, state = state, snapshot = snap,
                     id = best.id, start = p, last = p, button = "edge-left",
                     resize_x = resize_scale ~= nil, resize_scale = resize_scale,
                     resize_y = boundary ~= nil, boundary = boundary, column_pair = column_pair })
end

local function resize_motion()
    local drag = mouse_resize
    if not drag then return end
    local p = hl.get_cursor_pos()
    local ws = hl.get_active_special_workspace() or hl.get_active_workspace()
    if not p or not ws or ws.addressable_name ~= drag.workspace or ws.tiled_layout ~= "lua:master-scroll" then
        mouse_resize = nil
        return
    end
    if p.x == drag.last.x and p.y == drag.last.y then return end
    drag.last = p
    local state, area = drag.state, drag.snapshot.area
    if drag.resize_x ~= false and #drag.snapshot.columns > 0 then
        state.master_fraction = math.max(0.2, math.min(0.8, drag.initial_fraction + (p.x - drag.start.x) / area.w * (drag.resize_scale or 1)))
    end
    if drag.column_pair then
        local pair = drag.column_pair
        local total = pair.width_a + pair.width_b
        local minimum = math.min(80, total / 3)
        local new_a = math.max(minimum, math.min(total - minimum, pair.width_a + p.x - drag.start.x))
        state.column_weights[pair.a] = pair.total_weight * new_a / total
        state.column_weights[pair.b] = pair.total_weight * (total - new_a) / total
    end
    if drag.pair then
        local pair = drag.pair
        local total = pair.height_a + pair.height_b
        local minimum = math.min(80, total / 3)
        local new_a = math.max(minimum, math.min(total - minimum, pair.height_a + p.y - drag.start.y))
        state.weights[pair.a] = pair.total_weight * new_a / total
        state.weights[pair.b] = pair.total_weight * (total - new_a) / total
    end
    hl.dispatch(hl.dsp.layout("refresh"))
end

hl.bind("SUPER + mouse:272", begin_move, { non_consuming = true, transparent = true })
hl.bind("SUPER + mouse:272", end_move, { release = true, non_consuming = true, transparent = true })
hl.bind("SUPER + mouse:273", begin_resize, { non_consuming = true, transparent = true })
hl.bind("SUPER + mouse:273", function()
    if mouse_resize and mouse_resize.button == "super-right" then resize_motion(); mouse_resize = nil end
end, { release = true, non_consuming = true, transparent = true })
hl.bind("mouse:272", begin_edge_resize, { non_consuming = true, transparent = true })
hl.bind("mouse:272", function()
    if mouse_resize and mouse_resize.button == "edge-left" then resize_motion(); mouse_resize = nil end
end, { release = true, non_consuming = true, transparent = true })
hl.timer(resize_motion, { timeout = 16, type = "repeat" })
