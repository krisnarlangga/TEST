--[[
  Zekio Supreme - PATCHER
  Fungsi: ambil sumber script ASLI (yang tidak di-pack), terapkan perbaikan, lalu jalankan.

  Perbaikan:
   1. Mode collect default = Remote (ambil dari jauh, TIDAK jalan/menyentuh -> tidak lambat)
   2. "Collect di sekitar karakter" otomatis aktif
   3. Radius collect default 5 tile, slider sampai 10
   4. Opsi baru "Jangan ambil Gems" (default aktif)
   5. Batas pengambilan paralel 4 -> 8
   6. Jeda tunggu drop muncul sesudah block pecah dipersingkat

  CARA PAKAI:
   A) Upload file sumber (yang tidak di-pack) ke GitHub-mu, misal zekio_src.lua,
      lalu isi SRC_URL di bawah dengan link RAW-nya.
   B) ATAU simpan file sumber itu di folder workspace executor dengan nama zekio_src.lua
      (patcher akan membaca file lokal dulu).
]]

local SRC_URL = "https://raw.githubusercontent.com/USERNAME/REPO/main/zekio_src.lua"
local LOCAL_FILE = "zekio_src.lua"
local NEW_NAME = "Destruction"   -- nama baru yang tampil menggantikan "Zekio supreme"

-- ============ ambil sumber ============
local src
if type(isfile) == "function" and type(readfile) == "function" then
    local okF, has = pcall(isfile, LOCAL_FILE)
    if okF and has then
        local okR, data = pcall(readfile, LOCAL_FILE)
        if okR and type(data) == "string" and #data > 1000 then src = data end
    end
end
if not src then
    local ok, data = pcall(game.HttpGet, game, SRC_URL)
    if ok and type(data) == "string" and #data > 1000 then
        src = data
    else
        error("[Patcher] Gagal ambil sumber. Isi SRC_URL dengan benar atau simpan " .. LOCAL_FILE .. " di workspace.", 0)
    end
end
if src:find("^%s*return%(function%(%.%.%.%)") then
    error("[Patcher] Sumber ini masih versi PACKED. Pakai file yang tidak di-pack (v5.9.27).", 0)
end

-- ============ daftar patch ============
local patches = {
    {
        "default radius 5 + SkipGems",
        "CollectRadius = 3,",
        "CollectRadius = 5,\n    SkipGems = true,",
    },
    {
        "default mode collect = Remote",
        'CollectMode = "Sentuhan",',
        'CollectMode = "Remote",',
    },
    {
        "default collect di sekitar karakter = aktif",
        "CollectAround = false,",
        "CollectAround = true,",
    },
    {
        "simpan SkipGems di config",
        '"CollectAround", "CollectRadius", "CollectMode",',
        '"CollectAround", "CollectRadius", "CollectMode", "SkipGems",',
    },
    {
        "paksa pengaturan collect setelah config dimuat",
        "-- update 1084: game memberi jeda minimal antar aksi",
        [=[State.CollectMode = "Remote"
State.CollectAround = true
if (tonumber(State.CollectRadius) or 0) < 5 then State.CollectRadius = 5 end
-- update 1084: game memberi jeda minimal antar aksi]=],
    },
    {
        "skip gems di canTry",
        "if not Drops.record(d) or d.taking or d.pending or d.display or d.n <= 0 then return false end",
        [=[if not Drops.record(d) or d.taking or d.pending or d.display or d.n <= 0 then return false end
    if State.SkipGems and d.id == 112 then return false end]=],
    },
    {
        "skip gems di takeDrop",
        "local function takeDrop(d)",
        [=[local function takeDrop(d)
    if State.SkipGems and type(d) == "table" and d.id == 112 then return false end]=],
    },
    {
        "paralel takeDrop 4 -> 8",
        "if pool.busy >= 4 then return false end",
        "if pool.busy >= 8 then return false end",
    },
    {
        "paralel remoteTick 4 -> 8",
        "or not alive() or Drops.pool().busy >= 4 then break end",
        "or not alive() or Drops.pool().busy >= 8 then break end",
    },
    {
        "paralel prepareWork 4 -> 8",
        "if queued >= 4 or Drops.pool().busy >= 4 then break end",
        "if queued >= 8 or Drops.pool().busy >= 8 then break end",
    },
    {
        "jeda tunggu drop muncul dipersingkat",
        "local limit = math.clamp(0.7 + 4 * ping, 0.9, 2)",
        "local limit = math.clamp(0.4 + 3 * ping, 0.5, 1.2)",
    },
    {
        "slider radius sampai 10",
        "Min = 1, Max = 5, Step = 1, Default = State.CollectRadius,",
        "Min = 1, Max = 10, Step = 1, Default = State.CollectRadius,",
    },
    {
        "toggle menu Jangan ambil Gems",
        "-- ===== TAB: CLEAR WORLD =====",
        [=[safe(function()
    Box.FarmCtl:Toggle({
        Title = "Jangan ambil Gems",
        Desc = "Gems dilewati, hanya item lain yang diambil (mode Remote)",
        Value = State.SkipGems,
        Callback = function(on) State.SkipGems = on end,
    })
end)

-- ===== TAB: CLEAR WORLD =====]=],
    },
}

-- ============ terapkan ============
local function replaceFirst(text, find, rep)
    local i, j = string.find(text, find, 1, true)
    if not i then return text, false end
    return string.sub(text, 1, i - 1) .. rep .. string.sub(text, j + 1), true
end

local failed = {}
for _, p in ipairs(patches) do
    local ok
    src, ok = replaceFirst(src, p[2], p[3])
    if not ok then failed[#failed + 1] = p[1] end
end

if #failed > 0 then
    warn("[Patcher] " .. #failed .. " patch GAGAL (versi sumber beda?): " .. table.concat(failed, " | "))
else
    print("[Patcher] Semua " .. #patches .. " patch berhasil diterapkan")
end

-- ============ ganti nama tampilan ============
-- Hanya teks yang terlihat; nama internal (variabel, folder config) tidak diubah
-- supaya config lama tetap terbaca.
do
    local function swap(text, from, to)
        local out, pos = {}, 1
        while true do
            local i, j = string.find(text, from, pos, true)
            if not i then break end
            out[#out + 1] = string.sub(text, pos, i - 1)
            out[#out + 1] = to
            pos = j + 1
        end
        out[#out + 1] = string.sub(text, pos)
        return table.concat(out)
    end
    src = swap(src, "Zekio supreme", NEW_NAME)
    src = swap(src, "Zekio Supreme", NEW_NAME)
    src = swap(src, "ZEKIO SUPREME", string.upper(NEW_NAME))
end

-- ============ jalankan ============
local chunk, err = loadstring(src, "=ZekioSupremePatched")
if not chunk then error("[Patcher] Hasil patch tidak valid: " .. tostring(err), 0) end
return chunk()
