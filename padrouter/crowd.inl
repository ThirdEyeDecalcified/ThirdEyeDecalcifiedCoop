// ============================================================================
// Crowd for every player (included by proxy.cpp, inside its scope)
// ----------------------------------------------------------------------------
// What the game does (read from its own code, exe offsets in kCrowdSites below):
//  * once a tick the crowd manager stores ONE player's position and view;
//  * a person or car wants a body within 65 m of that view and loses it past 70 m;
//  * everyone who wants a body is sorted by distance to that one position, and only the
//    nearest 20 people, 20 cars and 20 animals get one (some maps set other numbers);
//  * where new people appear, who may be removed, and which parked actors are switched on
//    are worked out from the same one player.
// So in co-op one player had the living crowd and the others had stand-ins.
//
// Here the same game code gets its answers for the player nearest to each person, and each
// player has the game's own number of real people, cars and animals. Players standing together
// share one crowd (they see the same people), so it costs nothing extra until they part.
// The people, their routes and their minds are the game's own: nothing is spawned by the mod.
//
// Each change replaces one CALL in the game's crowd code. All are found first; if any is
// missing or not unique, none is changed. With one player every hook just calls the original.
// ============================================================================
struct CrowdView
{
    FVec3 pawn{};       // where the player's character (or saucer) is
    FVec3 eye{};        // where they look from
    FVec3 rot{};        // pitch, yaw, roll as the game gives it
    FVec3 fwd{};        // the same as a direction
    bool ufo = false;
    float share = 1.0f; // their part of a full crowd (players together share one)
};
struct CrowdElem        // one row of the game's own list, 24 bytes
{
    uint8_t* entity;
    float dist;
    int32_t kind;       // 0 / 1 = wants a body, 2 = doesn't (the game sorts by this first)
    uint8_t visible;
    uint8_t pad[7];
};
static_assert(sizeof(CrowdElem) == 24, "crowd row size");

static const int kCrowdTypes = 3;                       // 0 cars, 1 people, 2 animals
static CrowdView g_CrowdViews[4];                       // game thread only
static int g_CrowdN = 0;                                // players in the list (0 / 1: hands off)
static int g_CrowdSpawnView = -1;
static std::atomic<int> g_CrowdPercent{0};              // from the Lua mod: 0 = off, 100 = full crowd each
static std::atomic<bool> g_CrowdInstalled{false};
static std::atomic<int> g_CrowdToken{0};
// what the log line shows
static std::atomic<int> g_CrowdStatN{0}, g_CrowdStatNear[4], g_CrowdStatReal[4], g_CrowdStatLimit[kCrowdTypes], g_CrowdStatBase[kCrowdTypes];
static std::atomic<int> g_CrowdStatUs{0};

using CrowdCacheFn = void (*)(uint8_t* mgr);
using CrowdViewFn = bool (*)(uint8_t* mgr, FVec3* loc, FVec3* rot, uint8_t* rotValid);
using CrowdSpotFn = float (*)(void* place, uint8_t* path);
using CrowdPathPointFn = void (*)(uint8_t* path, float at, FVec3* loc, FVec3* dir, uint8_t flat);
using CrowdSphereFn = bool (*)(const void* volume, const FVec3* centre, const float* radius);
using CrowdSortFn = void (*)(CrowdElem* rows, int64_t count, uint8_t less, void* pred);
using CrowdLodTickFn = void (*)(uint8_t* lod, float dt, const void* volume);
using CrowdActiveFn = void (*)(uint8_t* entry, bool active, float dt, bool delay);
using CrowdUfoFn = void* (*)(void* gameState);
static CrowdCacheFn g_CrowdCacheOrig = nullptr;
static CrowdViewFn g_CrowdViewOrig = nullptr;
static CrowdSpotFn g_CrowdSpotOrig = nullptr;
static CrowdPathPointFn g_CrowdPathPoint = nullptr;
static CrowdSphereFn g_CrowdSphereOrig = nullptr;
static CrowdSortFn g_CrowdSortOrig = nullptr;
static CrowdLodTickFn g_CrowdLodTickOrig = nullptr;
static CrowdActiveFn g_CrowdActiveOrig = nullptr;
static CrowdUfoFn g_CrowdUfoOrig = nullptr;
static void* (*g_CrowdUfoClass)() = nullptr;
static const int32_t* g_CrowdDefaults[kCrowdTypes] = {};   // the game's own 20 / 20 / 20

static float CrowdDist2(const FVec3& a, const FVec3& b)
{
    const float x = a.X - b.X, y = a.Y - b.Y, z = a.Z - b.Z;
    return x * x + y * y + z * z;
}
static bool CrowdOn() { return g_CrowdN >= 2; }
// the manager is filling a new area at a fixed spot (level start): its own rules stay
static bool CrowdFilling(const uint8_t* mgr) { return mgr[0x30] != 0 || mgr[0x564] != 0; }
static int CrowdNearest(const FVec3& at, float* outD2 = nullptr)
{
    int best = 0;
    float bd = CrowdDist2(at, g_CrowdViews[0].pawn);
    for (int i = 1; i < g_CrowdN; ++i)
    {
        const float dd = CrowdDist2(at, g_CrowdViews[i].pawn);
        if (dd < bd) { bd = dd; best = i; }
    }
    if (outD2) { *outD2 = bd; }
    return best;
}
// in front of this player (a wide cone, about 70 degrees each way) and no further than 'range'
static bool CrowdSees(const CrowdView& v, const FVec3& at, float range)
{
    const float x = at.X - v.eye.X, y = at.Y - v.eye.Y, z = at.Z - v.eye.Z;
    const float d2 = x * x + y * y + z * z;
    if (d2 > range * range) { return false; }
    const float along = x * v.fwd.X + y * v.fwd.Y + z * v.fwd.Z;
    return along > 0 && along * along > 0.12f * d2;
}
static uint8_t* CrowdPtr(const uint8_t* at) { return *reinterpret_cast<uint8_t* const*>(at); }

// Each player's part of a full crowd: 1 on their own, 1/2 each for two side by side, sliding
// smoothly between the two over 60 m so nobody pops as players walk apart or together.
static void CrowdShares(CrowdView* v, int n)
{
    for (int i = 0; i < n; ++i)
    {
        float together = 1.0f;
        for (int j = 0; j < n; ++j)
        {
            if (j == i) { continue; }
            const float d = std::sqrt(CrowdDist2(v[i].pawn, v[j].pawn));
            together += std::max(0.0f, 1.0f - d / 6000.0f);
        }
        v[i].share = 1.0f / together;
    }
}

static bool CrowdIsUfo(const uint8_t* pawn)
{
    const uint8_t* cls = g_CrowdUfoClass ? static_cast<const uint8_t*>(g_CrowdUfoClass()) : nullptr;
    const uint8_t* own = CrowdPtr(pawn + 0x10);
    if (!cls || !own) { return false; }
    const int32_t depth = *reinterpret_cast<const int32_t*>(cls + 0x38);
    if (depth > *reinterpret_cast<const int32_t*>(own + 0x38)) { return false; }
    return reinterpret_cast<const uint8_t* const*>(CrowdPtr(own + 0x30))[depth] == cls + 0x30;
}

static void CrowdLook(uint8_t* gs)
{
    int n = 0;
    if (g_CrowdPercent.load(std::memory_order_relaxed) > 0)
    {
        uint8_t* world = gs ? reinterpret_cast<uint8_t* (*)(void*)>((*reinterpret_cast<void***>(gs))[0x140 / 8])(gs) : nullptr;
        if (world)
        {
            const int count = *reinterpret_cast<int32_t*>(world + g_OffPcCount);
            // (one player: nothing past the count is read or called)
            uint8_t* list = count >= 2 ? CrowdPtr(world + g_OffPcList) : nullptr;
            for (int i = 0; list && i < count && i < 8 && n < 4; ++i)
            {
                auto pc = static_cast<uint8_t*>(reinterpret_cast<WeakGetFn>(g_GfpcWeakGet)(list + i * 8));
                uint8_t* pawn = pc ? CrowdPtr(pc + 0x410) : nullptr;
                uint8_t* root = pawn ? CrowdPtr(pawn + 0x180) : nullptr;
                if (!root) { continue; }
                CrowdView& v = g_CrowdViews[n];
                std::memcpy(&v.pawn, root + 0x1d0, sizeof(FVec3));
                v.eye = v.pawn;
                v.rot = FVec3{};
                reinterpret_cast<void (*)(void*, FVec3*, FVec3*)>((*reinterpret_cast<void***>(pc))[0x6d8 / 8])(pc, &v.eye, &v.rot);
                const float k = 3.14159265f / 180.0f;
                const float p = v.rot.X * k, y = v.rot.Y * k;
                v.fwd = FVec3{std::cos(p) * std::cos(y), std::cos(p) * std::sin(y), std::sin(p)};
                v.ufo = CrowdIsUfo(pawn);
                ++n;
            }
        }
    }
    CrowdShares(g_CrowdViews, n);
    g_CrowdN = n;
    g_CrowdStatN.store(n, std::memory_order_relaxed);
}

// 1. The tick's "where is the player": the game's own, then every player's.
static void CrowdCacheHook(uint8_t* mgr)
{
    g_CrowdCacheOrig(mgr);
    CrowdLook(CrowdPtr(mgr + 0x90));
}

static bool CrowdGiveView(int i, FVec3* loc, FVec3* rot, uint8_t* rotValid)
{
    *loc = g_CrowdViews[i].eye;
    *rot = g_CrowdViews[i].rot;
    *rotValid = 1;
    return true;
}

// 2. "How far is this person from the player's view" (body or stand-in; which stand-ins can be
// shot): the nearest player's view. 'entity' is the person's body holder.
static bool CrowdEntityViewHook(uint8_t* mgr, FVec3* loc, FVec3* rot, uint8_t* rotValid, uint8_t* entity)
{
    const bool ok = g_CrowdViewOrig(mgr, loc, rot, rotValid);
    if (!CrowdOn() || CrowdFilling(mgr)) { return ok; }
    const uint8_t* agent = CrowdPtr(entity + 0x2a8);
    if (!agent) { return ok; }
    FVec3 at;
    std::memcpy(&at, agent + 0x4d0, sizeof(at));
    return CrowdGiveView(CrowdNearest(at), loc, rot, rotValid);
}

// 3. "May this person be removed": the game allows it far away or behind the view. Asked of a
// player who can see them if there is one, else of the nearest.
static bool CrowdDespawnViewHook(uint8_t* mgr, FVec3* loc, FVec3* rot, uint8_t* rotValid, uint8_t* agent)
{
    const bool ok = g_CrowdViewOrig(mgr, loc, rot, rotValid);
    if (!CrowdOn() || CrowdFilling(mgr)) { return ok; }
    FVec3 at;
    std::memcpy(&at, agent + 0x4d0, sizeof(at));
    int who = -1;
    float bd = 0;
    for (int i = 0; i < g_CrowdN; ++i)
    {
        const float dd = CrowdDist2(at, g_CrowdViews[i].eye);
        if (CrowdSees(g_CrowdViews[i], at, 6000.0f) && (who < 0 || dd < bd)) { who = i; bd = dd; }
    }
    return CrowdGiveView(who >= 0 ? who : CrowdNearest(at), loc, rot, rotValid);
}

// 4. Where a new person appears on a route: the game picks a spot 10 m or more away and behind
// the player. Worked out for the player nearest to the route, then checked against the others.
static bool CrowdSpawnViewHook(uint8_t* mgr, FVec3* loc, FVec3* rot, uint8_t* rotValid)
{
    const bool ok = g_CrowdViewOrig(mgr, loc, rot, rotValid);
    if (g_CrowdSpawnView < 0 || !CrowdOn() || g_CrowdSpawnView >= g_CrowdN || CrowdFilling(mgr)) { return ok; }
    return CrowdGiveView(g_CrowdSpawnView, loc, rot, rotValid);
}
static int CrowdWhoWouldSee(const FVec3& at, int except)
{
    for (int i = 0; i < g_CrowdN; ++i)
    {
        if (i == except) { continue; }
        if (CrowdDist2(at, g_CrowdViews[i].eye) < 1000.0f * 1000.0f || CrowdSees(g_CrowdViews[i], at, 8000.0f)) { return i; }
    }
    return -1;
}
static float CrowdSpotHook(void* place, uint8_t* path)
{
    const uint8_t* mgr = path ? CrowdPtr(path + 0x78) : nullptr;
    if (!CrowdOn() || !mgr || CrowdFilling(mgr)) { return g_CrowdSpotOrig(place, path); }
    FVec3 ends[2], dir[4];
    g_CrowdPathPoint(path, 0.0f, &ends[0], &dir[0], 0);
    g_CrowdPathPoint(path, 1.0e9f, &ends[1], &dir[0], 0);   // (the game stops at the route's end)
    float d0 = 0, d1 = 0;
    const int a = CrowdNearest(ends[0], &d0), b = CrowdNearest(ends[1], &d1);
    int who = d0 <= d1 ? a : b;
    float at = -1.0f;
    for (int tries = 0; tries < 2; ++tries)
    {
        g_CrowdSpawnView = who;
        at = g_CrowdSpotOrig(place, path);
        g_CrowdSpawnView = -1;
        if (at < 0) { return at; }
        FVec3 spot;
        g_CrowdPathPoint(path, at, &spot, &dir[0], 0);
        const int seer = CrowdWhoWouldSee(spot, who);
        if (seer < 0) { return at; }
        who = seer;
    }
    return -1.0f;   // the game's own "no spot now": it asks again shortly
}

// 5. "Can the player see this person" (seen people are updated every frame): any player.
static bool CrowdSphereHook(const void* volume, const FVec3* centre, const float* radius)
{
    if (g_CrowdSphereOrig(volume, centre, radius)) { return true; }
    if (!CrowdOn()) { return false; }
    for (int i = 0; i < g_CrowdN; ++i) { if (CrowdSees(g_CrowdViews[i], *centre, 12000.0f)) { return true; } }
    return false;
}

// 6. Who gets a body. The game's list is about to be sorted (kind, seen, distance) and the
// first 20 of each type kept. The rows get a place in the queue of the player nearest to them
// instead of a distance, so the queues are served side by side, and the limit is every
// player's part added up (never more than the people actually wanting one).
static uint8_t* g_CrowdLimitMgr = nullptr;
static int32_t g_CrowdLimitWas[kCrowdTypes];

struct CrowdKey { int kind; bool unseen; float d; int row; };
static void CrowdQueue(CrowdElem* rows, int n, const int32_t* base, float percent, int32_t* limits)
{
    static std::vector<CrowdKey> keys[4][kCrowdTypes];
    for (auto& p : keys) { for (auto& t : p) { t.clear(); } }
    for (int i = 0; i < n; ++i)
    {
        const uint8_t* agent = CrowdPtr(rows[i].entity + 0x2a8);
        // (never seen: the game reads it for every row itself, just before and after. Last, uncounted)
        if (!agent) { rows[i].dist = 1.0e30f; rows[i].visible = 0; continue; }
        FVec3 at;
        std::memcpy(&at, agent + 0x4d0, sizeof(at));
        float dd = 0;
        const int who = CrowdNearest(at, &dd);
        const int type = std::min<int>(agent[0x79], kCrowdTypes - 1);
        keys[who][type].push_back({rows[i].kind, rows[i].visible == 0, dd, i});
    }
    for (int t = 0; t < kCrowdTypes; ++t)
    {
        limits[t] = 0;
        for (int p = 0; p < g_CrowdN; ++p)
        {
            auto& k = keys[p][t];
            std::sort(k.begin(), k.end(), [](const CrowdKey& a, const CrowdKey& b) {
                if (a.kind != b.kind) { return a.kind < b.kind; }
                if (a.unseen != b.unseen) { return b.unseen; }
                return a.d != b.d ? a.d < b.d : a.row < b.row;
            });
            const float part = std::max(0.05f, g_CrowdViews[p].share);
            int wanting = 0;
            for (size_t r = 0; r < k.size(); ++r)
            {
                rows[k[r].row].dist = float(r) / part;
                rows[k[r].row].visible = 0;
                if (k[r].kind < 2) { ++wanting; }
            }
            limits[t] += std::min(wanting, int(std::ceil(float(base[t]) * part * percent / 100.0f)));
        }
    }
}

static void CrowdSortHook(CrowdElem* rows, int64_t count, uint8_t less, void* pred)
{
    uint8_t* mgr = g_CrowdLimitMgr;   // (set by the tick hook around this call)
    if (mgr && CrowdOn() && !CrowdFilling(mgr) && count > 0 && count < 20000)
    {
        LARGE_INTEGER t0, t1, f;
        QueryPerformanceCounter(&t0);
        auto field = reinterpret_cast<int32_t*>(mgr + 0x3f8);
        int32_t base[kCrowdTypes], limits[kCrowdTypes];
        for (int t = 0; t < kCrowdTypes; ++t) { base[t] = field[t] == -1 ? *g_CrowdDefaults[t] : field[t]; }
        CrowdQueue(rows, int(count), base, float(g_CrowdPercent.load(std::memory_order_relaxed)), limits);
        for (int t = 0; t < kCrowdTypes; ++t)
        {
            field[t] = limits[t];       // put back by the tick hook
            g_CrowdStatLimit[t].store(limits[t], std::memory_order_relaxed);
            g_CrowdStatBase[t].store(base[t], std::memory_order_relaxed);
        }
        int near_[4] = {}, real[4] = {};
        for (int64_t i = 0; i < count; ++i)
        {
            const uint8_t* agent = CrowdPtr(rows[i].entity + 0x2a8);
            if (!agent || agent[0x79] != 1) { continue; }
            FVec3 at;
            std::memcpy(&at, agent + 0x4d0, sizeof(at));
            for (int p = 0; p < g_CrowdN; ++p)
            {
                if (CrowdDist2(at, g_CrowdViews[p].pawn) > 6000.0f * 6000.0f) { continue; }
                ++near_[p];
                if (CrowdPtr(rows[i].entity + 0x2b0)) { ++real[p]; }
            }
        }
        for (int p = 0; p < 4; ++p)
        {
            g_CrowdStatNear[p].store(near_[p], std::memory_order_relaxed);
            g_CrowdStatReal[p].store(real[p], std::memory_order_relaxed);
        }
        QueryPerformanceCounter(&t1);
        QueryPerformanceFrequency(&f);
        g_CrowdStatUs.store(int((t1.QuadPart - t0.QuadPart) * 1000000 / f.QuadPart), std::memory_order_relaxed);
    }
    g_CrowdSortOrig(rows, count, less, pred);
}
static void CrowdLodTickHook(uint8_t* lod, float dt, const void* volume)
{
    uint8_t* mgr = CrowdPtr(lod + 0x28);
    if (mgr)
    {
        std::memcpy(g_CrowdLimitWas, mgr + 0x3f8, sizeof(g_CrowdLimitWas));
        g_CrowdLimitMgr = mgr;
    }
    g_CrowdLodTickOrig(lod, dt, volume);
    if (mgr) { std::memcpy(mgr + 0x3f8, g_CrowdLimitWas, sizeof(g_CrowdLimitWas)); }
    g_CrowdLimitMgr = nullptr;
}

// 7. Parked actors (switched off when the one player is far): near any player they stay on.
// And while only some players are in saucers, the things the game hides from the air stay.
static void CrowdActiveHook(uint8_t* entry, bool active, float dt, bool delay)
{
    if (!active && CrowdOn())
    {
        const uint8_t* actor = CrowdPtr(entry + 8);
        const uint8_t* root = actor ? CrowdPtr(actor + 0x180) : nullptr;
        if (root)
        {
            FVec3 at;
            std::memcpy(&at, root + 0x1d0, sizeof(at));
            for (int i = 0; i < g_CrowdN && !active; ++i)
            {
                const float x = at.X - g_CrowdViews[i].pawn.X, y = at.Y - g_CrowdViews[i].pawn.Y;
                float reach2;                                   // (squared already in the game's list)
                std::memcpy(&reach2, entry + (g_CrowdViews[i].ufo ? 0x24 : 0x20), 4);
                active = x * x + y * y < reach2;
            }
        }
    }
    g_CrowdActiveOrig(entry, active, dt, delay);
}
static void* CrowdUfoHook(void* gameState)
{
    CrowdLook(static_cast<uint8_t*>(gameState));   // (first thing in that tick, and the crowd's own may be resting)
    if (CrowdOn()) { for (int i = 0; i < g_CrowdN; ++i) { if (!g_CrowdViews[i].ufo) { return nullptr; } } }
    return g_CrowdUfoOrig(gameState);
}

struct CrowdSite { const char* name; const char* pattern; int call; void* hook; bool passRbx; };
static const CrowdSite kCrowdSites[] = {
    {"view of the tick", "48 89 9F C0 03 00 00 48 8B CF E8 ?? ?? ?? ?? 48 8B 07 48 8B CF", 10, (void*)&CrowdCacheHook, false},                                 // exe+0xC78899
    {"body or stand-in", "48 8B CF 4C 8D 44 24 30 48 8D 54 24 20 E8 ?? ?? ?? ?? 84 C0 74 77", 13, (void*)&CrowdEntityViewHook, true},                        // exe+0xC28D18
    {"stand-ins hit", "48 8D 54 24 20 48 8B 88 98 04 00 00 E8 ?? ?? ?? ?? 84 C0 75 06", 12, (void*)&CrowdEntityViewHook, true},                              // exe+0xC3714B
    {"removal", "C6 45 67 00 48 8D 55 B7 E8 ?? ?? ?? ?? 84 C0 0F 84 ?? ?? ?? ??", 8, (void*)&CrowdDespawnViewHook, true},                                    // exe+0xC39267
    {"new person's view", "4C 8D 44 24 50 48 8D 54 24 30 49 8B 4D 78 E8 ?? ?? ?? ?? 84 C0 75 13", 14, (void*)&CrowdSpawnViewHook, false},                    // exe+0xC2433D
    {"new person's spot", "48 8B D9 84 C0 0F 85 ?? ?? ?? ?? E8 ?? ?? ?? ?? 0F 28 C8 0F 57 C0", 11, (void*)&CrowdSpotHook, false},                             // exe+0xC36BD2
    {"seen (update)", "48 8D 8F 20 04 00 00 49 8B D7 4C 8D 44 24 34 E8 ?? ?? ?? ?? 84 C0 75 39", 15, (void*)&CrowdSphereHook, false},                        // exe+0xC78F41
    {"seen (bodies)", "F2 0F 11 45 A0 8B 40 08 89 45 A8 E8 ?? ?? ?? ?? 88 45 88 88 43 58", 11, (void*)&CrowdSphereHook, false},                              // exe+0xC7990D
    {"queue", "44 0F B6 44 24 20 48 8B D7 49 8B CE E8 ?? ?? ?? ?? 33 FF 49 8B D6", 12, (void*)&CrowdSortHook, false},                                        // exe+0xC79AEC
    {"bodies tick", "4C 8D 87 20 04 00 00 41 0F 28 C8 E8 ?? ?? ?? ?? 4C 8B BC 24 20 01 00 00", 11, (void*)&CrowdLodTickHook, false},                         // exe+0xC795E0
    {"parked actors", "40 0F B6 D7 48 8B CB E8 ?? ?? ?? ?? 48 81 C3 D0 00 00 00 49 3B DF", 7, (void*)&CrowdActiveHook, false},                               // exe+0xAA1861
    {"seen from the air", "4C 89 A4 24 A8 00 00 00 E8 ?? ?? ?? ?? 48 8B 4D 30 48 85 C0", 8, (void*)&CrowdUfoHook, false},                                     // exe+0xAA15D5
};
static const int kCrowdSiteCount = int(sizeof(kCrowdSites) / sizeof(kCrowdSites[0]));

// The jump each replaced call goes through. passRbx: the game keeps the person in rbx there; it
// is handed over as a fifth argument.
static size_t CrowdStub(uint8_t* out, void* hook, bool passRbx)
{
    const uintptr_t h = reinterpret_cast<uintptr_t>(hook);
    if (!passRbx)
    {
        const uint8_t jmp[6] = {0xFF, 0x25, 0, 0, 0, 0};    // jmp [next 8 bytes]
        std::memcpy(out, jmp, 6);
        std::memcpy(out + 6, &h, 8);
        return 14;
    }
    static const uint8_t code[] = {
        0x48, 0x83, 0xEC, 0x38,              // sub rsp, 0x38
        0x48, 0x89, 0x5C, 0x24, 0x20,        // mov [rsp+20h], rbx
        0x48, 0xB8, 0, 0, 0, 0, 0, 0, 0, 0,  // mov rax, hook
        0xFF, 0xD0,                          // call rax
        0x48, 0x83, 0xC4, 0x38,              // add rsp, 0x38
        0xC3,                                // ret
    };
    std::memcpy(out, code, sizeof(code));
    std::memcpy(out + 11, &h, 8);
    return sizeof(code);
}

static void InstallCrowd()
{
    if (!g_Cfg.CrowdEveryPlayer) { Log("Crowd for every player: off (CrowdEveryPlayer=0)"); return; }
    if (!g_GfpcWeakGet) { Log("Crowd for every player: not installed (needs the player context)"); return; }
    uintptr_t call[kCrowdSiteCount], target[kCrowdSiteCount];
    for (int i = 0; i < kCrowdSiteCount; ++i)
    {
        const uintptr_t at = FindUnique(kCrowdSites[i].pattern, kCrowdSites[i].name);
        if (!at) { Log("Crowd for every player: not installed (game code differs: %s)", kCrowdSites[i].name); return; }
        call[i] = at + kCrowdSites[i].call;
        target[i] = Rel32Target(call[i]);
        if (!g_Text.contains(target[i])) { Log("Crowd for every player: not installed (%s was changed by something else)", kCrowdSites[i].name); return; }
    }
    // the same helpers must be behind the places that share them
    if (target[1] != target[2] || target[1] != target[3] || target[1] != target[4] || target[6] != target[7])
    {
        Log("Crowd for every player: not installed (the helpers don't match)");
        return;
    }
    // the game's own 20 / 20 / 20, the saucer's class and a route's point: from the code around
    const uintptr_t lim = FindUnique("48 8B 5E 28 44 8B 0D ?? ?? ?? ?? 44 8B 15 ?? ?? ?? ?? 44 8B 1D ?? ?? ?? ??", "crowd limits");
    uintptr_t ufo = 0;      // (in the view function: "is their pawn a saucer")
    {
        const std::vector<int> pat = ParsePattern("48 8B 98 10 04 00 00 48 85 DB 0F 84 ?? ?? ?? ?? E8 ?? ?? ?? ?? 48 8B 53 10 4C 8D 40 30");
        for (uintptr_t a = target[0]; a < target[0] + 0x120 && !ufo; ++a)
        {
            size_t i = 0;
            while (i < pat.size() && (pat[i] < 0 || *reinterpret_cast<const uint8_t*>(a + i) == pat[i])) { ++i; }
            if (i == pat.size()) { ufo = a; }
        }
    }
    const uintptr_t pt = FindUnique("C6 44 24 20 00 4C 8D 44 24 40 0F 28 CE 49 8B CD E8 ?? ?? ?? ?? F3 44 0F 10 4C 24 30", "route point");
    if (!lim || !ufo || !pt) { Log("Crowd for every player: not installed (game code differs)"); return; }
    for (int t = 0; t < kCrowdTypes; ++t)
    {
        const uintptr_t at = lim + 4 + t * 7;           // mov r9d/r10d/r11d, [rip+x]
        int32_t d;
        std::memcpy(&d, reinterpret_cast<void*>(at + 3), 4);
        g_CrowdDefaults[t] = reinterpret_cast<const int32_t*>(at + 7 + d);
    }
    g_CrowdUfoClass = reinterpret_cast<void* (*)()>(Rel32Target(ufo + 16));
    g_CrowdPathPoint = reinterpret_cast<CrowdPathPointFn>(Rel32Target(pt + 16));
    g_CrowdCacheOrig = reinterpret_cast<CrowdCacheFn>(target[0]);
    g_CrowdViewOrig = reinterpret_cast<CrowdViewFn>(target[1]);
    g_CrowdSpotOrig = reinterpret_cast<CrowdSpotFn>(target[5]);
    g_CrowdSphereOrig = reinterpret_cast<CrowdSphereFn>(target[6]);
    g_CrowdSortOrig = reinterpret_cast<CrowdSortFn>(target[8]);
    g_CrowdLodTickOrig = reinterpret_cast<CrowdLodTickFn>(target[9]);
    g_CrowdActiveOrig = reinterpret_cast<CrowdActiveFn>(target[10]);
    g_CrowdUfoOrig = reinterpret_cast<CrowdUfoFn>(target[11]);

    uint8_t* mem = AllocNear(call[0]);
    if (!mem) { Log("Crowd for every player: no memory near the game code"); return; }
    uintptr_t stub[kCrowdSiteCount];
    size_t used = 0;
    for (int i = 0; i < kCrowdSiteCount; ++i)
    {
        stub[i] = reinterpret_cast<uintptr_t>(mem + used);
        CrowdStub(mem + used, kCrowdSites[i].hook, kCrowdSites[i].passRbx);
        used += 32;
        const int64_t rel = int64_t(stub[i]) - int64_t(call[i] + 5);
        if (rel <= INT32_MIN || rel >= INT32_MAX) { Log("Crowd for every player: not installed (memory too far)"); return; }
    }
    FlushInstructionCache(GetCurrentProcess(), mem, used);
    int done = 0;
    for (; done < kCrowdSiteCount; ++done)
    {
        const int32_t rel = int32_t(int64_t(stub[done]) - int64_t(call[done] + 5));
        if (!WriteCode(call[done] + 1, &rel, 4)) { break; }
    }
    if (done < kCrowdSiteCount)
    {
        for (int i = 0; i < done; ++i)
        {
            const int32_t rel = int32_t(int64_t(target[i]) - int64_t(call[i] + 5));
            WriteCode(call[i] + 1, &rel, 4);
        }
        Log("Crowd for every player: FAILED at %s, all put back", kCrowdSites[done].name);
        return;
    }
    g_CrowdInstalled = true;
    Log("Crowd for every player: installed (%d places; the game's own limits %d cars, %d people, %d animals)", kCrowdSiteCount,
        *g_CrowdDefaults[0], *g_CrowdDefaults[1], *g_CrowdDefaults[2]);
}

// Tells the Lua mod it's working (with the number that mod sent this session, so an old file
// never counts) and what each player has around them.
static void ReportCrowd()
{
    if (!g_CrowdInstalled || !g_CrowdToken.load()) { return; }
    FILE* f = _wfopen(L"padrouter_crowd.txt", L"w");
    if (!f) { return; }
    std::fprintf(f, "token=%d\npercent=%d\nplayers=%d\n", g_CrowdToken.load(), g_CrowdPercent.load(), g_CrowdStatN.load());
    for (int p = 0; p < g_CrowdStatN.load() && p < 4; ++p) { std::fprintf(f, "p%d=%d/%d\n", p + 1, g_CrowdStatReal[p].load(), g_CrowdStatNear[p].load()); }
    std::fprintf(f, "limits=%d,%d,%d\nbase=%d,%d,%d\nus=%d\nend\n", g_CrowdStatLimit[0].load(), g_CrowdStatLimit[1].load(), g_CrowdStatLimit[2].load(),
        g_CrowdStatBase[0].load(), g_CrowdStatBase[1].load(), g_CrowdStatBase[2].load(), g_CrowdStatUs.load());
    std::fclose(f);
}
