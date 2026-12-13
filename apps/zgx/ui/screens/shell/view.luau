-- How the main window is laid out, as chosen: the sidebar collapsed away (kept across launches), and each session's panel open or not.

local route = require("@app/screens/shell/route")

local M = {}

M.rail = false
-- The collapsed sidebar's rail docked instead: a narrow card down the window's
-- left edge, under the top bar, the sidebar's icons in a column (its actions,
-- then each group's tile, opening its flyout). It eases in as the sidebar folds
-- and out as it comes back (screens/shell/init). Off: collapsed, the sidebar
-- folds away entirely. (Off while the app rail stands there: below.)
M.rail_docked = false
-- The app's rail, always there down the window's left edge, left of the
-- sidebar (screens/shell/rail): New chat, Search and plugins' pages, you and
-- Settings at its foot, which the sidebar's foot row gives up for it. Off: the
-- sidebar runs to the window's edge, you and Settings at its foot.
M.app_rail = true
-- Its width (screens/shell/rail `W`): what stands left of the sidebar.
M.app_rail_w = 46

M.collapsed = ui.persist("shell_collapsed", false)
M.panels = ui.state("shell_panel_open", {} :: { [string]: boolean })
M.expanded_panels = ui.state("shell_panel_expanded", {} :: { [string]: boolean })
local function owner(c: any): string?
	if c.name == "plugin" and c.plugin and c.page then
		return `page:{c.plugin}/{c.page}`
	end
	if c.name == "home" then
		return "home"
	end
	return if c.name == "session" then c.session else nil
end
local function session(): string?
	return owner(route.chat:get())
end
local split_grouped = ui.shared("split.grouped", {} :: { string })
local function sharing(id: string, peek: boolean?): { string }
	local g = if peek then split_grouped:peek() else split_grouped:get()
	if table.find(g, id) then
		return g
	end
	return { id }
end
M.files = ui.computed(function(): boolean
	local id = session()
	if id == nil then
		return false
	end
	local open = M.panels:get()
	for _, member in sharing(id) do
		if open[member] == true then
			return true
		end
	end
	return false
end)
function M.set_files(on: boolean)
	local id = owner(route.chat:peek())
	if not id then
		return
	end
	local members = sharing(id, true)
	local was_open = M.files:peek()
	local now = table.clone(M.panels:peek())
	for _, member in members do
		now[member] = if on then true else nil
	end
	M.panels:set(now)
	if not on then
		for _, member in members do
			if M.expanded_panels:peek()[member] then
				M.expanded_panels:set_key(member, nil)
			end
		end
	else
		require("@app/screens/shell/fit").panel_opened(was_open)
	end
end
function M.toggle_files()
	M.set_files(not M.files:peek())
end
M.expanded = ui.computed(function(): boolean
	local id = session()
	return id ~= nil and M.files:get() and M.expanded_panels:get()[id] == true
end)
function M.toggle_expanded()
	local id = owner(route.chat:peek())
	if not id or not M.files:peek() then
		return
	end
	M.expanded_panels:set_key(id, if M.expanded:peek() then nil else true)
end
M.sidebar_shown = ui.state("shell_sidebar_shown", 0)
M.seam_reset = ui.state("shell_seam_reset", 0)
M.palette = ui.state("shell_palette_open", false)
M.add_project = ui.state("shell_add_project_open", false)

return M
