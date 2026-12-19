--!strict
-- Eksport skryptów z place'a do JSON (uruchamiane w Studio, w trybie Edit).
--
-- Jak użyć:
--   1. Studio → View → Command Bar, wklej ten plik i uruchom
--      (albo agent: execute_luau z tym kodem).
--   2. Skrypt zbiera wszystkie Script / LocalScript / ModuleScript i dzieli je na paczki
--      po ~85 KB (narzędzia mają limit długości wyniku). Paczki trafiają do _G.__exportBatches.
--   3. Każdą paczkę pobierz osobno: HttpService:JSONEncode(_G.__exportBatches[i]),
--      zapisz do export/batch<i>.json i uruchom: node scripts/write-scripts.js
local HttpService = game:GetService("HttpService")

type Entry = { path: { string }, class: string, source: string }

local MAX_BATCH = 85000
local all: { Entry } = {}

for _, service in game:GetChildren() do
	local ok, descendants = pcall(function()
		return service:GetDescendants()
	end)
	if not ok then
		continue
	end
	for _, d in descendants do
		if d:IsA("LuaSourceContainer") then
			local okSource, source = pcall(function()
				return (d :: any).Source
			end)
			if okSource then
				local parts = {}
				local x: Instance? = d
				while x and x ~= game do
					table.insert(parts, 1, x.Name)
					x = x.Parent
				end
				table.insert(all, { path = parts, class = d.ClassName, source = source })
			end
		end
	end
end

local batches, current, size = {}, {}, 0
for _, entry in all do
	local s = #HttpService:JSONEncode(entry)
	if size + s > MAX_BATCH and #current > 0 then
		table.insert(batches, current)
		current, size = {}, 0
	end
	table.insert(current, entry)
	size += s
end
if #current > 0 then
	table.insert(batches, current)
end

_G.__exportBatches = batches
return `{#all} skryptów w {#batches} paczkach`
