local icons = require("helpers.icon-map")
local theme = require("theme")

local LIST_WORKSPACES =
	'aerospace list-workspaces --all --json --format "%{workspace}%{monitor-appkit-nsscreen-screens-id}%{workspace-is-visible}"'
local LIST_WINDOWS = 'aerospace list-windows --all --json --format "%{workspace}%{app-name}"'

local spaces = {} -- workspaceId -> item
local order = {} -- workspaceIds, sorted
local state = {} -- workspaceId -> { visible, display, label, rendered = { drawing, display, color, label } }

local function compareIds(a, b)
	local na, nb = tonumber(a), tonumber(b)
	if na and nb then
		return na < nb
	end
	return a < b
end

-- AeroSpace creates non-persistent workspaces on the fly, so items are added lazily.
local function ensure(workspaceId)
	if spaces[workspaceId] then
		return false
	end

	spaces[workspaceId] = sbar.add("item", "space" .. workspaceId, {
		drawing = false,
		icon = {
			string = workspaceId,
			font = {
				family = theme.fonts.text,
				style = "Semibold",
				size = 11.0,
			},
			color = theme.colors.medium_gray,
			padding_left = 5,
			padding_right = 4,
		},
		label = {
			string = "",
			font = {
				family = theme.fonts.app_icons,
				style = "Regular",
				size = 11.0,
			},
			color = theme.colors.medium_gray,
			padding_left = 2,
			padding_right = 5,
		},
		background = {
			height = 20,
			corner_radius = 6,
			padding_left = -10,
			padding_right = 15,
			color = theme.colors.gray,
		},
		click_script = "aerospace workspace " .. workspaceId,
	})

	order[#order + 1] = workspaceId
	table.sort(order, compareIds)
	state[workspaceId] = { visible = false, display = 1, label = "", rendered = { drawing = false } }
	return true
end

local function reorder()
	local names = {}
	for _, id in ipairs(order) do
		names[#names + 1] = "space" .. id
	end
	sbar.exec("sketchybar --reorder " .. table.concat(names, " ") .. " aerospace.observer")
end

local function render(workspaceId)
	local s = state[workspaceId]
	local hasWindows = s.label ~= ""
	local drawing = s.visible or hasWindows
	local color = s.visible and theme.colors.white or theme.colors.medium_gray
	local label = drawing and s.label or ""

	local r = s.rendered
	if r.drawing == drawing and r.display == s.display and r.color == color and r.label == label then
		return
	end
	r.drawing, r.display, r.color, r.label = drawing, s.display, color, label

	spaces[workspaceId]:set({
		drawing = drawing,
		display = s.display,
		icon = { color = color },
		label = { string = label, color = color },
	})
end

local refreshing = false
local pending = false

local function refresh()
	if refreshing then
		pending = true
		return
	end
	refreshing = true

	local workspaces, windows

	local function apply()
		if not (workspaces and windows) then
			return
		end

		local labels = {}
		for _, window in ipairs(windows) do
			local id = window.workspace
			labels[id] = (labels[id] or "") .. (icons[window["app-name"]] or "")
		end

		local added = false
		local seen = {}
		for _, workspace in ipairs(workspaces) do
			local id = workspace.workspace
			added = ensure(id) or added
			seen[id] = true
			local s = state[id]
			s.visible = workspace["workspace-is-visible"]
			s.display = workspace["monitor-appkit-nsscreen-screens-id"]
			s.label = labels[id] or ""
			render(id)
		end

		-- Workspaces AeroSpace destroyed since the last refresh.
		for _, id in ipairs(order) do
			if not seen[id] then
				local s = state[id]
				s.visible = false
				s.label = ""
				render(id)
			end
		end

		if added then
			reorder()
		end

		refreshing = false
		if pending then
			pending = false
			refresh()
		end
	end

	sbar.exec(LIST_WORKSPACES, function(result)
		workspaces = type(result) == "table" and result or {}
		apply()
	end)
	sbar.exec(LIST_WINDOWS, function(result)
		windows = type(result) == "table" and result or {}
		apply()
	end)
end

-- Instant highlight from the event payload, before the async refresh lands.
local function focus(workspaceId)
	if ensure(workspaceId) then
		reorder()
	end
	local focused = state[workspaceId]
	for _, id in ipairs(order) do
		local s = state[id]
		if id == workspaceId then
			s.visible = true
		elseif s.display == focused.display then
			s.visible = false
		end
		render(id)
	end
end

sbar.exec("aerospace list-workspaces --all --json", function(workspaces)
	for _, workspace in ipairs(workspaces) do
		ensure(workspace.workspace)
	end

	local observer = sbar.add("item", "aerospace.observer", { drawing = false })

	observer:subscribe("aerospace_workspace_change", function(env)
		if env.FOCUSED_WORKSPACE then
			focus(env.FOCUSED_WORKSPACE)
		end
		refresh()
	end)

	observer:subscribe({ "forced", "space_windows_change", "display_change", "system_woke" }, refresh)

	refresh()
end)
