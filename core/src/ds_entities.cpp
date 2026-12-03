#include "ds_entities.h"

#include <algorithm>

namespace ds {

EntityLayout EntityLayout::fromConfig(const Config& cfg) {
    EntityLayout l;
    l.applyConfig(cfg);
    return l;
}

void EntityLayout::applyConfig(const Config& cfg) {
    transform_off = (uint32_t)cfg.i("layout.transform_off", (int)transform_off);
    transform_is_go = (uint32_t)cfg.i("layout.transform_is_gameobject", (int)transform_is_go);
    head_tf_off = (uint32_t)cfg.i("layout.head_transform_off", (int)head_tf_off);
    hp_off = (uint32_t)cfg.i("layout.hp_off", (int)hp_off);
    hp_max_off = (uint32_t)cfg.i("layout.hp_max_off", (int)hp_max_off);
    team_off = (uint32_t)cfg.i("layout.team_off", (int)team_off);
    name_off = (uint32_t)cfg.i("layout.name_off", (int)name_off);
    dead_off = (uint32_t)cfg.i("layout.dead_off", (int)dead_off);
    player_id_off = (uint32_t)cfg.i("layout.player_id_off", (int)player_id_off);
    tf_position = (uint32_t)cfg.i("layout.tf_position", (int)tf_position);
    tf_rotation = (uint32_t)cfg.i("layout.tf_rotation", (int)tf_rotation);
    head_height = cfg.f("layout.head_height", head_height);
    hp_is_byte = cfg.b("layout.hp_is_byte", hp_is_byte);
    team_is_byte = cfg.b("layout.team_is_byte", team_is_byte);
}

bool EntityReader::readTransformPos(uint64_t transform, Vec3& out) {
    if (!transform) return false;
    Vec3 v = readVec3At(mem_, transform, layout_.tf_position);
    if (!v.valid()) return false;
    if (fabsf(v.x) > 20000.f || fabsf(v.z) > 20000.f) return false;
    out = v;
    return true;
}

bool EntityReader::readEntity(uint64_t addr, const Vec3& camPos, Entity& out) {
    out = Entity{};
    if (!addr) return false;

    out.addr = addr;

    if (layout_.transform_off) {
        uint64_t t = mem_.rdPtr(addr + layout_.transform_off);
        if (t && layout_.transform_is_go) t = mem_.rdPtr(t + 0x10);  // GameObject -> Transform
        out.transform = t;
    }
    if (!out.transform) return false;
    if (!readTransformPos(out.transform, out.pos)) return false;

    // --- chet ---
    if (layout_.dead_off) out.dead = mem_.rd<uint8_t>(addr + layout_.dead_off, 0) != 0;

    // --- hp ---
    if (layout_.hp_off) {
        out.hp = layout_.hp_is_byte ? (int)mem_.rd<uint8_t>(addr + layout_.hp_off, 0)
                                    : mem_.rd<int32_t>(addr + layout_.hp_off, 0);
        if (layout_.hp_max_off)
            out.hp_max = mem_.rd<int32_t>(addr + layout_.hp_max_off, 0);
        if (out.hp_max > 0 && out.hp >= 0)
            out.hp_pct = std::min(1.f, std::max(0.f, (float)out.hp / (float)out.hp_max));
        else if (out.hp > 0)
            out.hp_pct = std::min(1.f, out.hp / 100.f);
    }

    // --- team ---
    if (layout_.team_off)
        out.team = layout_.team_is_byte ? (int)mem_.rd<uint8_t>(addr + layout_.team_off, 0)
                                        : mem_.rd<int32_t>(addr + layout_.team_off, 0);

    if (layout_.player_id_off) out.player_id = mem_.rd<int32_t>(addr + layout_.player_id_off, 0);

    // --- ten ---
    if (layout_.name_off) {
        uint64_t s = mem_.rdPtr(addr + layout_.name_off);
        if (s) mem_.readStr(s, out.name, 32);
    }

    // --- dau ---
    out.head = out.pos;
    if (layout_.head_tf_off) {
        uint64_t h = mem_.rdPtr(addr + layout_.head_tf_off);
        if (h) {
            if (layout_.transform_is_go) h = mem_.rdPtr(h + 0x10);
            Vec3 hp{};
            if (readTransformPos(h, hp)) out.head = hp;
        }
    } else {
        out.head.y += layout_.head_height;
    }

    out.dist = (out.pos - camPos).len();
    out.valid = out.pos.valid() && out.head.valid() && out.dist > 0.05f && fabsf(out.dist) < 2000.f;
    return out.valid;
}

std::vector<Entity> EntityReader::readAll(const std::vector<uint64_t>& addrs, const Vec3& camPos,
                                          bool skipDead, bool skipInvalid) {
    std::vector<Entity> out;
    out.reserve(addrs.size());
    for (uint64_t a : addrs) {
        Entity e;
        if (!readEntity(a, camPos, e)) {
            if (!skipInvalid) out.push_back(e);
            continue;
        }
        if (skipDead && e.dead) continue;
        out.push_back(e);
    }
    return out;
}

std::vector<uint64_t> EntityReader::collectFromListChain(const std::string& chain,
                                                         const ChainContext& ctx,
                                                         size_t maxCount) {
    std::vector<uint64_t> out;
    uint64_t listAddr = resolveChain(chain, ctx);
    if (!listAddr) return out;
    out = mem_.readUnityObjList(listAddr, maxCount);
    // loc con tro ngoai heap (gia tri rac)
    out.erase(std::remove_if(out.begin(), out.end(),
                             [](uint64_t p) { return p < 0x10000 || (p >> 48) != 0; }),
              out.end());
    return out;
}

}  // namespace ds
