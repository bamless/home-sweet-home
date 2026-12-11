--!nonstrict
-- Bar widget mirroring the dGPU's runtime power-management state.

-- PCI address of the discrete GPU (see `lspci -D | grep -i nvidia`).
local POWER_DIR = "/sys/bus/pci/devices/0000:01:00.0/power/"

local GLYPHS = {
	active = "bolt",
	resuming = "loader-2",
	suspending = "loader-2",
	suspended = "zzz",
	error = "alert-triangle",
	unsupported = "cpu-off",
	unreadable = "alert-triangle",
}

local BROKEN = { error = true, unreadable = true }
local IDLE_MS = 500
local SPIN_MS = 50
local SPIN_STEP = 24
local SPINNING = { suspending = true, resuming = true }
local angle = 0
local hovered = false


local function readAttr(name)
	local contents = noctalia.readFile(POWER_DIR .. name)
	if contents == nil then
		return nil
	end
	return (string.gsub(contents, "%s+$", ""))
end

local function formatMs(raw)
	local ms = tonumber(raw)
	if ms == nil then
		return "?"
	end
	local s = math.floor(ms / 1000)
	return string.format("%dh %02dm %02ds", s // 3600, (s // 60) % 60, s % 60)
end

local function updateTooltip(status)
	barWidget.setTooltip({
		{ key = "GPU", value = status },
		{ key = "Active", value = formatMs(readAttr("runtime_active_time")) },
		{ key = "Suspended", value = formatMs(readAttr("runtime_suspended_time")) },
	})
end

local drawnStatus = nil

-- Returns whether the status icon is spinning, so update() can pick the rate.
local function render()
	local status = readAttr("runtime_status") or "unreadable"
	local spinning = SPINNING[status] == true

	if spinning or status ~= drawnStatus then
		angle = if spinning then (angle + SPIN_STEP) % 360 else 0

		-- Tabler has no GPU glyph; a monitor ("device-desktop") stands in for it.
		local container = barWidget.isVertical() and ui.column or ui.row
		barWidget.render(container({ gap = 4, align = "center" }, {
			ui.glyph({ name = "device-desktop", size = 14 }),
			ui.glyph({
				name = GLYPHS[status] or "question-mark",
				size = 14,
				rotation = angle,
				color = if BROKEN[status] then "error" else nil,
			}),
		}))
		drawnStatus = status
	end

	if hovered then
		updateTooltip(status)
	end

	return spinning
end

function update()
	local spinning = render()
	noctalia.setUpdateInterval(if spinning then SPIN_MS else IDLE_MS)
end

function onHover(entered)
	hovered = entered
	if entered then
		updateTooltip(readAttr("runtime_status") or "unreadable")
	end
end
