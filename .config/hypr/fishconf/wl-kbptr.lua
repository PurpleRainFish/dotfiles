-- wl-kbptr cursor submap, ported to Hyprland's Lua config (0.55+)
-- Ported from the hyprlang example shipped with wl-kbptr:
--   https://github.com/AndreasBackx/wl-kbptr
-- Load it with: require("./fishconf/wl-kbptr.lua")

local mainMod = "SUPER"

-- Tuning
--   MOVE_STEP_MS / MOVE_STEP_PX : how often and how far the cursor moves while a move key is held
--   SCROLL_STEP_MS / SCROLL_STEP : same for scrolling (25/s matches the default key repeat rate)
-- Hyprland 0.57.2 accepts the `repeating` bind flag but does not actually re-fire these binds,
-- so movement and scrolling are driven by Lua timers polling `hl.is_key_down()` instead.
local MOVE_STEP_MS = 16 -- ~60 updates per second
local MOVE_STEP_PX = 6 -- ~375 px per second while held
local SCROLL_STEP_MS = 40
local SCROLL_STEP = 10

-- Auto-detection mode (requires a wl-kbptr build with `opencv`): screen areas are detected
-- automatically, labelled and clicked directly, similar to Vimium in a browser.
local KBPTR_CMD = "wl-kbptr -o modes=floating,click -o mode_floating.source=detect"

-- Stop every wl-kbptr instance and wait until the process is really gone, so the
-- layer-shell keyboard grab is released before the next action.
local KILL_KBPTR = [[
pkill -TERM -x wl-kbptr 2>/dev/null || true
for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
	pgrep -x wl-kbptr >/dev/null 2>&1 || break
	sleep 0.05
done
pkill -KILL -x wl-kbptr 2>/dev/null || true
]]

-- If wl-kbptr is already running, cancel it instead of spawning another instance
-- (multiple instances stack layer-shell grabs and leave the keyboard stuck).
-- Otherwise start it and keep the exit status, so the cursor submap can re-enter
-- only when wl-kbptr exits normally.
local KBPTR_TOGGLE = "if pgrep -x wl-kbptr >/dev/null 2>&1; then\n" .. KILL_KBPTR .. "\nelse\n" .. KBPTR_CMD .. "\nfi"

-- Remember the cursor settings that were active before entering the submap,
-- so exiting restores your own configuration instead of hardcoding it.
local prevCursorSettings

local moveTimer
local scrollTimer

local function setCursorSettings(timeout, hideOnKeyPress)
	hl.config({
		cursor = {
			inactive_timeout = timeout,
			hide_on_key_press = hideOnKeyPress,
		},
	})
end

local function inCursorMode()
	return hl.get_current_submap() == "cursor"
end

local function moveDirection()
	local dx, dy = 0, 0
	if hl.is_key_down("h") then
		dx = dx - MOVE_STEP_PX
	end
	if hl.is_key_down("l") then
		dx = dx + MOVE_STEP_PX
	end
	if hl.is_key_down("k") then
		dy = dy - MOVE_STEP_PX
	end
	if hl.is_key_down("j") then
		dy = dy + MOVE_STEP_PX
	end
	return dx, dy
end

local function scrollDirection()
	local vertical, horizontal = 0, 0
	if hl.is_key_down("e") then
		vertical = vertical + SCROLL_STEP
	end
	if hl.is_key_down("r") then
		vertical = vertical - SCROLL_STEP
	end
	if hl.is_key_down("t") then
		horizontal = horizontal - SCROLL_STEP
	end
	if hl.is_key_down("g") then
		horizontal = horizontal + SCROLL_STEP
	end
	return vertical, horizontal
end

local function moveBy(dx, dy)
	if dx == 0 and dy == 0 then
		return
	end

	local pos = hl.get_cursor_pos()
	if not pos then
		return
	end

	-- hl.dsp.cursor.move() takes absolute layout coordinates
	hl.dispatch(hl.dsp.cursor.move({ x = pos.x + dx, y = pos.y + dy }))
end

local function scrollBy(vertical, horizontal)
	if vertical == 0 and horizontal == 0 then
		return
	end

	hl.dispatch(hl.dsp.exec_cmd(string.format("wlrctl pointer scroll %d %d", vertical, horizontal)))
end

local function pollMove()
	local dx, dy = moveDirection()
	if not inCursorMode() or (dx == 0 and dy == 0) then
		moveTimer:set_enabled(false)
		return
	end

	moveBy(dx, dy)
end

local function pollScroll()
	local vertical, horizontal = scrollDirection()
	if not inCursorMode() or (vertical == 0 and horizontal == 0) then
		scrollTimer:set_enabled(false)
		return
	end

	scrollBy(vertical, horizontal)
end

local function stopTimers()
	if moveTimer then
		moveTimer:set_enabled(false)
	end
	if scrollTimer then
		scrollTimer:set_enabled(false)
	end
end

local function startMovement()
	-- move immediately so a short tap still moves one step
	local dx, dy = moveDirection()
	moveBy(dx, dy)

	if moveTimer then
		moveTimer:set_enabled(true)
	else
		moveTimer = hl.timer(pollMove, { timeout = MOVE_STEP_MS, type = "repeat" })
	end
end

local function startScrolling()
	local vertical, horizontal = scrollDirection()
	scrollBy(vertical, horizontal)

	if scrollTimer then
		scrollTimer:set_enabled(true)
	else
		scrollTimer = hl.timer(pollScroll, { timeout = SCROLL_STEP_MS, type = "repeat" })
	end
end

-- Stop any running wl-kbptr, restore the cursor settings saved on entry and
-- leave the cursor submap. Safe to call even when wl-kbptr is not running.
local function exitCursorMode()
	stopTimers()
	hl.dispatch(hl.dsp.exec_cmd(KILL_KBPTR))
	if prevCursorSettings then
		setCursorSettings(prevCursorSettings.timeout, prevCursorSettings.hide)
		prevCursorSettings = nil
	end
	hl.dispatch(hl.dsp.submap("reset"))
end

-- Leave the submap so wl-kbptr receives the typed labels, then re-enter it
-- once wl-kbptr exits normally. If wl-kbptr was already running, KBPTR_TOGGLE
-- cancels it instead of spawning a second instance.
local function startKbptrFromCursor()
	stopTimers()
	hl.dispatch(hl.dsp.submap("reset"))
	hl.dispatch(hl.dsp.exec_cmd(KBPTR_TOGGLE .. [[ && hyprctl dispatch 'hl.dsp.submap("cursor")']]))
end

-- Entrypoint
-- If you do not use cursor timeout or cursor:hide_on_key_press,
-- you can drop the hl.config / hl.get_config calls.
hl.bind(mainMod .. " + F", function()
	prevCursorSettings = prevCursorSettings
		or {
			timeout = hl.get_config("cursor:inactive_timeout"),
			hide = hl.get_config("cursor:hide_on_key_press"),
		}
	setCursorSettings(0, false)
	hl.dispatch(hl.dsp.submap("cursor"))
end, { description = "Enter wl-kbptr cursor mode" })

-- ALT + F is a toggle:
--   * outside cursor mode: start wl-kbptr, or cancel the running instance
--   * in cursor mode: launch wl-kbptr like `f`
--   * while wl-kbptr is running from cursor mode: cancel it and leave cursor mode
hl.bind("CTRL + ALT + F", function()
	if prevCursorSettings then
		if inCursorMode() then
			startKbptrFromCursor()
		else
			exitCursorMode()
		end
	else
		hl.dispatch(hl.dsp.exec_cmd(KBPTR_TOGGLE))
	end
end, { description = "Toggle wl-kbptr auto-detect" })

hl.define_submap("cursor", function()
	-- Jump/click with wl-kbptr in auto-detection mode.
	-- Leave the submap first so wl-kbptr receives the typed labels,
	-- then re-enter it once wl-kbptr exits (same as the old `&&` chain).
	hl.bind("f", startKbptrFromCursor, { description = "Jump/click with wl-kbptr (auto-detect)" })

	-- Cursor movement, held keys keep moving (supports diagonals)
	hl.bind("h", startMovement, { description = "Move cursor left" })
	hl.bind("j", startMovement, { description = "Move cursor down" })
	hl.bind("k", startMovement, { description = "Move cursor up" })
	hl.bind("l", startMovement, { description = "Move cursor right" })

	-- Left button
	hl.bind("a", hl.dsp.exec_cmd("wlrctl pointer click left"))
	-- Middle button
	hl.bind("s", hl.dsp.exec_cmd("wlrctl pointer click middle"))
	-- Right button
	hl.bind("d", hl.dsp.exec_cmd("wlrctl pointer click right"))

	-- Scroll up and down, held keys keep scrolling
	hl.bind("e", startScrolling, { description = "Scroll up" })
	hl.bind("r", startScrolling, { description = "Scroll down" })

	-- Scroll left and right, held keys keep scrolling
	hl.bind("t", startScrolling, { description = "Scroll left" })
	hl.bind("g", startScrolling, { description = "Scroll right" })

	-- Exit cursor submap and restore the previous cursor settings.
	-- If Hyprland 0.57 refuses to match keys while SUPER is still held,
	-- add { submap_universal = true } to the entry bind above.
	hl.bind("escape", exitCursorMode, { description = "Exit wl-kbptr cursor mode" })
end)
