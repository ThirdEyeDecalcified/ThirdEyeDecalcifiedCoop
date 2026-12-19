--[[
    Third Eye Decalcified Co-op - the jukebox (loaded by main.lua)
    Two radio stations in the trainer (World page): the game's own music, or the mod's music
    (the songs listed in Mods\OverkillCoop\Music\playlist.txt). Off by default.
    The controller DLL (xinput1_3.dll) does the playing; this file tells it what to do through
    overkill_music.txt next to the game exe. Like the game's own music, the mod's music stops
    while the game is paused, in cutscenes and menus, while loading, and when the game isn't
    the window in front.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local function jlog(fmt, ...) log("Jukebox: " .. fmt, ...) end

local CMD_FILE = "overkill_music.txt"
local STATUS_FILE = "overkill_music_status.txt"

local juke = { station = "Game music", playing = false, volume = 75, track = 1, gen = 0, written = nil }
state.jukebox = juke

------------------------------------------------------------------------------------------
-- The songs: Music\playlist.txt, one file name per line (mp3 or wav), next to this mod
------------------------------------------------------------------------------------------
local musicDir = nil
local function findMusicDir()
    if musicDir then return musicDir end
    local src = (debug.getinfo(1, "S").source or ""):gsub("^@", ""):gsub("/", "\\")
    local base = src:match("^(.*\\)Scripts\\[^\\]+$")
    local tries = {}
    if base then tries[#tries + 1] = base; tries[#tries + 1] = "ue4ss\\" .. base end
    tries[#tries + 1] = "ue4ss\\Mods\\OverkillCoop\\"
    tries[#tries + 1] = "Mods\\OverkillCoop\\"
    for _, t in ipairs(tries) do
        local f = io.open(t .. "Music\\playlist.txt", "r")
        if f then f:close(); musicDir = t .. "Music\\"; return musicDir end
    end
    -- no playlist.txt: the mod's own Music folder
    if state.musicFolderFiles and #state.musicFolderFiles() > 0 then
        musicDir = tries[#tries - 1] .. "Music\\"
        return musicDir
    end
    return nil
end
local tracks = {}   -- { name, path }
-- every song file dropped into the Music folder is picked up by itself (no list to edit);
-- playlist.txt, if there, only sets the order of the ones it names
local SONG_EXT = { mp3 = true, wav = true, ogg = true }
-- the folder is listed through UE4SS (no command window: listing it with a "dir" command
-- flashed a small window open every time the game started)
state.musicFolderFiles = function(sub)
    local out = {}
    pcall(function()
        local d = IterateGameDirectories().Game.Binaries.Win64.ue4ss.Mods.OverkillCoop.Music
        if sub then d = d[sub] end
        for _, f in pairs(d.__files or {}) do
            local n = f.__name
            if type(n) == "string" then out[#out + 1] = n end
        end
    end)
    table.sort(out)
    return out
end
local function folderSongs(dir, sub)
    local out = {}
    for _, line in ipairs(state.musicFolderFiles(sub)) do
        local ext = (line:match("%.(%w+)$") or ""):lower()
        if SONG_EXT[ext] then out[#out + 1] = line end
    end
    return out
end
local function loadPlaylist()
    tracks = {}
    local dir = findMusicDir()
    if not dir then jlog("no Music folder found"); return end
    local listed = {}
    local f = io.open(dir .. "playlist.txt", "r")
    if not f then
        for _, file in ipairs(folderSongs(dir)) do
            tracks[#tracks + 1] = { name = file:gsub("%.[^.]+$", ""):gsub("_", " "), path = dir .. file }
        end
        jlog("%d song(s) in the Music folder", #tracks)
        return
    end
    for line in f:lines() do
        local file = line:gsub("^%s+", ""):gsub("%s+$", "")
        if file ~= "" and not file:find("^#") then
            local probe = io.open(dir .. file, "rb")
            if probe then
                probe:close()
                local name = file:gsub("%.[^.]+$", ""):gsub("_", " ")
                tracks[#tracks + 1] = { name = name, path = dir .. file }
                listed[file:lower()] = true
            else
                jlog("playlist: %s isn't in the Music folder", file)
            end
        end
    end
    f:close()
    -- and any song in the folder the list doesn't name, after the listed ones
    local extra = 0
    for _, file in ipairs(folderSongs(dir)) do
        if not listed[file:lower()] then
            tracks[#tracks + 1] = { name = file:gsub("%.[^.]+$", ""):gsub("_", " "), path = dir .. file }
            extra = extra + 1
        end
    end
    jlog("%d song(s): %d from playlist.txt, %d more found in the folder", #tracks, #tracks - extra, extra)
end
loadPlaylist()
local modTracks = tracks
-- The stations: "Modded" is the Music folder (above). "2005 soundtrack" and "Custom" are the
-- Music\2005 and Music\Custom folders, for songs you drop in yourself (nothing is shipped
-- in them). 2005 rule: a song whose file name has a map's name in it (santamodesta,
-- rockwell, area42, uniontown, capitolcity, turnipseed, mothership, menu) plays only on that
-- map; songs without one play anywhere.
local MAP_WORDS = { "santamodesta", "rockwell", "area42", "uniontown", "capitolcity", "turnipseed", "mothership", "menu" }
local function subTracks(sub)
    local dir = findMusicDir()
    if not dir then return {} end
    local out = {}
    for _, file in ipairs(folderSongs(dir, sub)) do
        out[#out + 1] = { name = file:gsub("%.[^.]+$", ""):gsub("_", " "), path = dir .. sub .. "\\" .. file, file = file:lower() }
    end
    return out
end
local function mapWord()
    local wn = ""
    pcall(function() wn = OK.nameOf(OK.getWorld()):lower() end)
    if wn:find("mainmenu") then return "menu" end
    for _, w in ipairs(MAP_WORDS) do if wn:find(w, 1, true) then return w end end
    return nil
end
local function stationTracks(st)
    if st == "2005 soundtrack" then
        local all = subTracks("2005")
        local here, anywhere = {}, {}
        local mw = mapWord()
        for _, t in ipairs(all) do
            local tagged = nil
            local flat = t.file:gsub("[%s_%-]", "")
            for _, w in ipairs(MAP_WORDS) do if flat:find(w, 1, true) then tagged = w end end
            if not tagged then anywhere[#anywhere + 1] = t elseif tagged == mw then here[#here + 1] = t end
        end
        local pick = #here > 0 and here or anywhere
        jlog("2005 soundtrack: %d song(s) for this map (%s), %d for anywhere, %d in all", #here, tostring(mw), #anywhere, #all)
        return #pick > 0 and pick or all
    elseif st == "Custom" then
        return subTracks("Custom")
    end
    return modTracks
end

------------------------------------------------------------------------------------------
-- The game's own music: muted while the mod station is on (its sound class volume)
------------------------------------------------------------------------------------------
local musicClasses = nil   -- { {obj, volume} }
local function findMusicClasses()
    if musicClasses then return musicClasses end
    musicClasses = {}
    local names = {}
    pcall(function()
        for _, sc in ipairs(FindAllOf("SoundClass") or {}) do
            if valid(sc) then
                local n = OK.nameOf(sc)
                names[#names + 1] = OK.shortName and OK.shortName(sc) or n
                if n:lower():find("music") then
                    local okV, v = pcall(function() return sc.Properties.Volume end)
                    musicClasses[#musicClasses + 1] = { obj = sc, volume = okV and v or 1.0 }
                end
            end
        end
    end)
    jlog("sound classes: %s; muting %d for the mod station", table.concat(names, ", "), #musicClasses)
    return musicClasses
end
local gameMuted = false
local function muteGameMusic(on)
    if on == gameMuted then return end
    for _, e in ipairs(findMusicClasses()) do
        if valid(e.obj) then pcall(function() e.obj.Properties.Volume = on and 0.0 or e.volume end) end
    end
    gameMuted = on
end
OK.onWorldChange(function() musicClasses = nil; gameMuted = false end)

------------------------------------------------------------------------------------------
-- When music may play (the same moments the game's own music stops)
------------------------------------------------------------------------------------------
local function musicAllowed()
    local world = OK.getWorld()
    if not world then return false, "no map" end
    local wn = OK.nameOf(world)
    if wn:find("MainMenu") or wn:find("/Menus/") or wn:find("Loading") then return false, "menu" end
    local okP, paused = pcall(function() return OK.getStatics():IsGamePaused(world) end)
    if okP and paused then return false, "paused" end
    -- a cutscene = one of the game's cutscene sequences actually playing (the controller's
    -- "cinematic mode" flag stayed on in normal play, so the music never started)
    local playing = false
    for _, sp in ipairs(FindAllOf("LevelSequencePlayer") or {}) do
        local okP, on = pcall(function() return sp:IsPlaying() end)
        if okP and on then playing = OK.shortName(sp) break end
    end
    if playing then return false, "cutscene: " .. tostring(playing) end
    if state.trainerOpen then return true, nil end
    return true, nil
end

------------------------------------------------------------------------------------------
-- Telling the DLL
------------------------------------------------------------------------------------------
local function writeCommand(want)
    local t = tracks[juke.track]
    local lines = {
        "gen=" .. juke.gen,
        "state=" .. want,
        "volume=" .. juke.volume,
        "index=" .. (juke.track - 1),
    }
    for _, tr in ipairs(tracks) do lines[#lines + 1] = "track=" .. tr.path end
    local text = table.concat(lines, "\n") .. "\n"
    if text == juke.written then return end
    local f = io.open(CMD_FILE, "w")
    if not f then return end
    f:write(text)
    f:close()
    juke.written = text
    juke.writtenAt = os.clock()
    if t then jlog("%s: %s (volume %d%%)", want, t.name, juke.volume) end
end
local function bump() juke.gen = juke.gen + 1 end
-- the DLL moves on to the next song by itself and says which one it's on
local function readStatus()
    -- just after a pick, the player's report still names the old song: don't take it back
    -- (counted from when the pick was really sent: the loading screen picks its song before
    -- the jukebox job starts, and the old song's report took the pick back, so the screen
    -- named one song while another played)
    if juke.pickAt and (not juke.writtenAt or juke.writtenAt < juke.pickAt or os.clock() - juke.writtenAt < 3) then return end
    local f = io.open(STATUS_FILE, "r")
    if not f then return end
    local text = f:read("*a") or ""
    f:close()
    local idx = tonumber(text:match("index=(%d+)"))
    if idx and tracks[idx + 1] then juke.track = idx + 1 end
end
local lastWhy = nil
-- the loading screen's song: a random mod song from the moment the mod starts loading in
-- the menu until it's done (the game's menu music muted meanwhile)
state.loadingSong = function(on)
    if on == "name" then return tracks[juke.track] and tracks[juke.track].name or nil end
    if on then
        if #tracks == 0 then return false end
        juke.track = math.random(#tracks)
        juke.loadingPlay = true
        juke.loadTrack = juke.track
        -- (half volume under the loading screen; the station's own volume comes back after)
        juke.volumeWas = juke.volume
        juke.volume = CFG.LOAD_SCREEN_SONG_VOLUME or 50
        juke.pickAt = os.clock()
        bump()
        jlog("loading song: %s", tracks[juke.track].name)
        return tracks[juke.track].name

    elseif juke.loadingPlay then
        juke.loadingPlay = false
        if juke.volumeWas then juke.volume = juke.volumeWas; juke.volumeWas = nil end
        bump()
    end
    return true
end
OK.addTickJob("jukebox", 0.5, function()
    local modStation = juke.station == "Mod music" or juke.loadingPlay == true
    if not modStation and juke.written == nil then return end   -- never used: nothing to do
    if #tracks == 0 then return end
    readStatus()
    -- (the loading screen's song over and the player gone on to the next: the menu's own
    -- music back instead - the next song kept it quiet)
    if juke.loadingPlay and juke.loadTrack and juke.track ~= juke.loadTrack and juke.pickAt and os.clock() - juke.pickAt > 5 then
        jlog("loading song over: the menu's music back")
        state.loadingSong(false)
        modStation = juke.station == "Mod music"
        if not modStation then muteGameMusic(false); writeCommand("stop"); return end
    end
    local allowed, why = musicAllowed()
    muteGameMusic(modStation)
    local want = "stop"
    if modStation then want = (juke.playing and allowed) and "play" or "pause" end
    if juke.loadingPlay then want = "play" end
    if why ~= lastWhy then lastWhy = why; if why and modStation and juke.playing then jlog("waiting (%s)", why) end end
    writeCommand(want)
end)
-- a clean start: nothing playing left over from last time
pcall(function() local f = io.open(CMD_FILE, "w"); if f then f:write("gen=0\nstate=stop\n"); f:close() end end)

------------------------------------------------------------------------------------------
-- Trainer rows (World page)
------------------------------------------------------------------------------------------
state.trainerExtras = state.trainerExtras or {}
local function add(e) state.trainerExtras[#state.trainerExtras + 1] = e end
-- One song row per kind of music, each listing all of its own songs (the game's own songs have
-- their row further down): A plays the song shown, A on the one playing stops it. Picking a
-- song tunes the radio to that kind, so it carries on with that kind's songs.
local songRowOf = {}   -- station word -> { list = tracks, names = names }
local function songRow(key, label, st, listFn)
    local names = {}
    local row = { names = names, list = {} }
    local function refresh()
        row.list = listFn() or {}
        for i = #names, 1, -1 do names[i] = nil end
        for _, t in ipairs(row.list) do names[#names + 1] = t.name end
        if #names == 0 then names[1] = "(no songs - see Music\\README.txt)" end
    end
    refresh()
    row.refresh = refresh
    songRowOf[st] = row
    add({ key = key, page = 16, label = label, options = names, nosave = true,
        get = function()
            if juke.rowStation == st and tracks == row.list and tracks[juke.track] then return tracks[juke.track].name end
            return names[1]
        end,
        set = function(v)
            -- only a press in the open trainer plays a song (never a remembered setting at start-up)
            if not state.trainerOpen then return end
            refresh()
            local idx = nil
            for i, t in ipairs(row.list) do if t.name == v then idx = i end end
            if not idx then return end
            juke.pickAt = os.clock()
            if juke.playing and juke.rowStation == st and tracks == row.list and juke.track == idx then
                juke.playing = false
                jlog("%s stopped", label:match("^(.-) %(") or label)
            else
                if state.stopGameSong then pcall(state.stopGameSong) end   -- one song at a time
                tracks, juke.track, juke.rowStation = row.list, idx, st
                if state.jukeStationPickFor then pcall(state.jukeStationPickFor, st) end
                juke.station, juke.playing = "Mod music", true
                jlog("%s: %s", st, v)
            end
            bump()
        end,
        reset = function() end })
end
juke.rowStation = "Modded"
songRow("j_track", "Modded song (A: play / stop)", "Modded", function() return modTracks end)
songRow("j_track2005", "2005 soundtrack song (A: play / stop)", "2005 soundtrack", function() return subTracks("2005") end)
songRow("j_trackcustom", "Custom song (A: play / stop)", "Custom", function() return subTracks("Custom") end)
local STATIONS = { "Vanilla (the game's own music)", "Modded (Music folder)", "2005 soundtrack (Music\\2005)", "Custom (Music\\Custom)" }
local STATION_OF = { [STATIONS[2]] = "Modded", [STATIONS[3]] = "2005 soundtrack", [STATIONS[4]] = "Custom" }
juke.stationPick = STATIONS[1]
local function useStation(v)
    juke.stationPick = v
    local st = STATION_OF[v]
    if not st then
        juke.playing = false
        juke.station = "Game music"
        tracks = modTracks
        jlog("station: Vanilla (the game's own music)")
    else
        tracks = stationTracks(st)
        juke.rowStation = st
        if songRowOf[st] then pcall(songRowOf[st].refresh) end
        if #tracks == 0 then
            jlog("station %s: no songs in its folder (see Music\\README.txt)", st)
            juke.station, juke.playing = "Game music", false
        else
            juke.track = math.random(#tracks)
            if state.stopGameSong then pcall(state.stopGameSong) end
            -- (only a press in the open trainer starts it playing; a remembered pick waits)
            juke.station, juke.playing = "Mod music", state.trainerOpen == true or juke.playing
            jlog("station: %s (%d songs)", st, #tracks)
        end
    end
    bump()
end
-- (a song picked on a song row shows its kind here, without picking a new random song)
state.jukeStationPickFor = function(st) for name, w in pairs(STATION_OF) do if w == st then juke.stationPick = name end end end
-- (the row itself is gone from the page: each kind of music has its own song row now; a pick
-- remembered from before still works)
add({ key = "j_station", page = 16, label = "Radio station", options = STATIONS, show = function() return false end,
    get = function() return juke.stationPick end,
    set = function(v) useStation(v) end,
    reset = function() useStation(STATIONS[1]) end })
-- (the 2005 station's songs follow the map)
OK.onWorldChange(function()
    if STATION_OF[juke.stationPick] == "2005 soundtrack" then OK.later(2.0, "juke2005", function() useStation(juke.stationPick) end) end
end)
add({ key = "j_volume", page = 16,
 label = "Mod music volume", options = { "25%", "50%", "75%", "100%" },
    get = function() return juke.volume .. "%" end,
    set = function(v) juke.volume = tonumber(v:match("%d+")) or 75; bump() end,
    reset = function() end })

-- The game's own songs (Content/Audio/Waves/Music, found by Keaton): picked here, played by
-- the game itself over its usual music
local GAME_SONGS = {
    "m_mainmenu", "m_maintheme_excerpt_0_35", "m_maintheme_excerpt_1_05", "music_outerspace_master", "Credits_song_vs4",
    "m_santamodesta_default_master2_part1", "m_santamodesta_combat_master2_part1", "m_santamodesta_stealth_master2_part1", "santamodesta_music_undisguised_edit",
    "m_rockwell_default_master2_part1", "m_rockwell_combat_master2_part1", "m_rockwell_stealth_master2_part1",
    "m_area42_default_master2_part1", "m_area42_combat_master2_part1", "m_area42_stealth_master2_part1",
    "m_uniontown_default_master2_part1", "m_uniontown_combat_master2_part1", "m_uniontown_stealth_master2_part1",
    "m_capitolcity_default_master2_part1", "m_capitolcity_combat_master2_part1", "m_capitolcity_stealth_master2_part1",
    "m_mm04_poolparty_loop", "m_mm04_poolparty_start", "m_silhouettemarch", "m_celloriff", "m_triplebrass", "m_sadbrass",
    "m_jingle_victory_01", "m_jingle_defeat",
}
-- the game's songs are loaded in the main menu (nothing loads from disk inside a map)
if state.bankAdd then for _, n in ipairs(GAME_SONGS) do state.bankAdd("/Game/Audio/Waves/Music/" .. n .. "." .. n) end end
-- (first choice: the game's own music as normal - mod music and any picked song stopped)
local GAME_NORMAL = "Game's own music (as normal)"
local gameSongNames = { GAME_NORMAL }
for _, n in ipairs(GAME_SONGS) do gameSongNames[#gameSongNames + 1] = n end
local gameSong = { name = "Off", comp = nil, all = {} }
local function stopGameSong()
    -- every one started, not just the last (they used to pile up)
    for _, c in ipairs(gameSong.all) do
        pcall(function() c:Stop() end)
        pcall(function() c:SetPaused(true) end)
        pcall(function() c:K2_DestroyComponent(c) end)
    end
    gameSong.all, gameSong.comp = {}, nil
end
state.stopGameSong = function() stopGameSong(); gameSong.name = "Off" end
OK.onWorldChange(function() gameSong.comp = nil end)
add({ key = "j_gamesong", page = 16, label = "Vanilla song - the game's own music (A: play / stop)", options = gameSongNames, nosave = true,
    get = function() return gameSong.name == "Off" and GAME_NORMAL or gameSong.name end,
    set = function(v)
        if not state.trainerOpen then return end   -- never from a remembered setting
        local again = (v == gameSong.name) and #gameSong.all > 0
        stopGameSong()
        if again then gameSong.name = "Off"; jlog("game song stopped") return end
        gameSong.name = v
        if v == GAME_NORMAL or v == "Off" then
            gameSong.name = "Off"
            -- back to the game's own music: mod music off, the radio on Vanilla
            if juke.playing or juke.station ~= "Game music" then pcall(useStation, STATIONS[1]) end
            jlog("the game's own music, as normal")
            return
        end
        local path = "/Game/Audio/Waves/Music/" .. v .. "." .. v
        local snd = StaticFindObject(path)
        if not valid(snd) then pcall(function() LoadAsset(path) end); snd = StaticFindObject(path) end
        if not valid(snd) then jlog("game song %s: not found", v) return end
        -- mod music pauses while a game song plays
        if juke.playing then juke.playing = false; juke.station = "Game music"; bump() end
        local gs = OK.getStatics()
        local ok, c = pcall(function() return gs:SpawnSound2D(OK.getWorld(), snd, (juke.volume or 75) / 100, 1, 0, nil, true, true) end)
        if not (ok and valid(c)) then ok, c = pcall(function() return gs:SpawnSound2D(OK.getWorld(), snd, (juke.volume or 75) / 100) end) end
        gameSong.comp = (ok and c) or nil
        if gameSong.comp then gameSong.all[#gameSong.all + 1] = gameSong.comp end
        jlog("game song %s: %s", v, gameSong.comp and "playing" or ("couldn't play: " .. tostring(c)))
    end,
    reset = function() stopGameSong(); gameSong.name = "Off" end })

jlog("loaded (trainer > World > Radio station)")
