-- Every GTA V game build loads its own LOD lights (Rockstar re-split them at builds 2060 and 3751), so this MapData
-- ships one set per group of builds in variants/ and puts the set for this server's sv_enforceGameBuild into stream/.
-- It runs while the resource starts, before the server reads stream/ and before server.js lists it, so this start
-- already serves the right files. The file swap is the one from prompt_warehouses (server/patches.lua).
local RES = GetCurrentResourceName()
local function say(s) print('[' .. RES .. '] ' .. s) end
local function onDisk(p) return GetResourcePath(RES) .. '/' .. p end

-- FiveM GameBuilds.h aliases, as accepted by sv_enforceGameBuild.
local ALIASES = {
    mpchristmas2018 = 1604, mpsum = 2060, mpheist4 = 2189, mptuner = 2372, mpsecurity = 2545, mpg9ec = 2612,
    mpsum2 = 2699, mpchristmas3 = 2802, mp2023_01 = 2944, mp2023_02 = 3095, mp2024_01 = 3258, mp2024_02 = 3407,
    mp2025_01 = 3570, mp2025_02 = 3751, mp2026_patch_01 = 3788,
}

local function serverBuild()
    local v = GetConvar('sv_enforceGameBuild', ''):lower():match('^%s*(.-)%s*$')
    if v:match('^%d+$') then return tonumber(v) end
    if #v == 2 and v:sub(1, 1) == 'h' then v = 'mpheist' .. v:sub(2) end
    if v ~= '' and v:sub(1, 2) ~= 'mp' then v = 'mp' .. v end
    return ALIASES[v]
end

local function run()
    local src = LoadResourceFile(RES, 'variants/index.json')
    if not src then return say('ERROR: missing variants/index.json. Download this MapData again.') end
    local index = json.decode(src)
    local build = serverBuild()
    if not build then
        return say(('ERROR: cannot read sv_enforceGameBuild ("%s"); LOD lights left as they are.')
            :format(GetConvar('sv_enforceGameBuild', '')))
    end

    local group
    for _, g in ipairs(index.groups) do
        if build >= g.from and (not group or g.from > group.from) then group = g end
    end

    -- every LOD-light file any group ships: the chosen group's version, or none
    local wanted, all = {}, {}
    for _, g in ipairs(index.groups) do
        for _, f in ipairs(g.files) do
            if not all[f] then all[f] = true; all[#all + 1] = f end
            if g == group then wanted[f] = true end
        end
    end
    table.sort(all)

    local changes = {}
    for _, f in ipairs(all) do
        local data
        if wanted[f] then
            data = LoadResourceFile(RES, ('variants/%s/%s'):format(group.key, f))
            if not data then return say('ERROR: missing variants/' .. group.key .. '/' .. f .. '. Download this MapData again.') end
        end
        local cur = LoadResourceFile(RES, 'stream/' .. f)
        if cur ~= data then changes[#changes + 1] = { file = f, data = data, old = cur } end
    end

    -- Each new version is written under another name first, then the old file is removed and the new one renamed into
    -- its place (the server keeps hard links to the files it served last time; writing over one would change that old
    -- copy too). A failure puts back every file already swapped: half of a LOD-light pair from another build can crash
    -- the game.
    local done = {}
    local function fail(what, p)
        for i = #done, 1, -1 do
            local d = done[i]
            os.remove(onDisk('stream/' .. d.file))
            if d.old then SaveResourceFile(RES, 'stream/' .. d.file, d.old, #d.old) end
        end
        say(('ERROR: cannot %s %s in %s. The old LOD lights are kept. Let the server write there, then restart it.')
            :format(what, p, GetResourcePath(RES)))
    end
    for _, c in ipairs(changes) do
        local p, tmp = 'stream/' .. c.file, 'variants/_new_' .. c.file:gsub('/', '_')
        if c.data then
            if LoadResourceFile(RES, tmp) then os.remove(onDisk(tmp)) end
            if not (SaveResourceFile(RES, tmp, c.data, #c.data) and LoadResourceFile(RES, tmp) == c.data) then
                os.remove(onDisk(tmp))
                return fail('write', p)
            end
        end
        if c.old and not os.remove(onDisk(p)) then
            if c.data then os.remove(onDisk(tmp)) end
            return fail('remove', p)
        end
        if c.data and not os.rename(onDisk(tmp), onDisk(p)) then
            if c.old then SaveResourceFile(RES, p, c.old, #c.old) end
            os.remove(onDisk(tmp))
            return fail('write', p)
        end
        done[#done + 1] = c
    end
    say(('game build %d: LOD lights for builds %d+%s'):format(build, group.from == 0 and 0 or group.from,
        #changes > 0 and (' (' .. #changes .. ' files updated)') or ''))
end

run()
