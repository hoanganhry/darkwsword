// DarkSword core - doc thuc the tu memory
//
// Toan bo offset lay tu schema.json (sinh tu dump.cs) + config, khong hard-code
// offset nao cua rieng game trong code.
#pragma once
#include <cstdint>
#include <string>
#include <vector>

#include "ds_chain.h"
#include "ds_math.h"
#include "ds_memory.h"

namespace ds {

struct EntityLayout {
    // --- offset trong object entity (tu dump.cs) ---
    uint32_t transform_off = 0;   // Player.m_TransformObject -> GameObject, hoac Transform truc tiep
    uint32_t transform_is_go = 0; // 1: field la GameObject (phai +0x10 ra Transform)
    uint32_t head_tf_off = 0;     // field Transform cua dau (neu co)
    uint32_t hp_off = 0;
    uint32_t hp_max_off = 0;
    uint32_t team_off = 0;
    uint32_t name_off = 0;
    uint32_t dead_off = 0;
    uint32_t player_id_off = 0;

    // --- offset trong Unity Transform (native, phu thuoc Unity version) ---
    uint32_t tf_position = 0x90;  // Vector3 localPosition
    uint32_t tf_rotation = 0x9C;  // Quaternion
    float head_height = 1.55f;    // dung khi khong doc duoc bone dau

    bool hp_is_byte = false;      // HP dang byte (0-255) thay vi int
    bool team_is_byte = false;

    static EntityLayout fromConfig(const Config& cfg);
    void applyConfig(const Config& cfg);
};

struct Entity {
    uint64_t addr = 0;
    uint64_t transform = 0;
    Vec3 pos{};        // chan
    Vec3 head{};       // dau/nguc
    Vec3 vel{};        // van toc (neu doc duoc)
    float dist = 0.f;
    float hp_pct = 1.f;
    int hp = -1, hp_max = -1, team = -1, player_id = -1;
    bool dead = false;
    bool valid = false;
    std::string name;
};

class EntityReader {
  public:
    EntityReader(Memory& mem, EntityLayout layout) : mem_(mem), layout_(layout) {}

    bool readTransformPos(uint64_t transform, Vec3& out);
    bool readEntity(uint64_t addr, const Vec3& camPos, Entity& out);

    // doc 1 danh sach dia chi entity
    std::vector<Entity> readAll(const std::vector<uint64_t>& addrs, const Vec3& camPos,
                                bool skipDead, bool skipInvalid);

    // lay danh sach entity tu 1 chain tro toi Unity List<...>
    std::vector<uint64_t> collectFromListChain(const std::string& chain, const ChainContext& ctx,
                                               size_t maxCount = 512);

    const EntityLayout& layout() const { return layout_; }
    void setLayout(const EntityLayout& l) { layout_ = l; }

  private:
    Memory& mem_;
    EntityLayout layout_;
};

}  // namespace ds
