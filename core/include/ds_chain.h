// DarkSword core - pointer chain + config
#pragma once
#include <cstdint>
#include <map>
#include <string>
#include <vector>

#include "ds_memory.h"

namespace ds {

// Chain syntax:
//   "UnityFramework+0x1234]0x10]0x28"      module + offset, roi doc con tro
//   "0x100000000+0x10"                    dia chi tuyet doi
//   "base]0x18]0x20"                      dung base dang set trong ChainContext
struct ChainContext {
    Memory* mem = nullptr;
    uint64_t moduleBase = 0;
    uint64_t base = 0;
};

uint64_t resolveChain(const std::string& chain, const ChainContext& ctx);

// doc Vector3 tai (transform + offset)
Vec3 readVec3(Memory& mem, uint64_t addr);
Vec3 readVec3At(Memory& mem, uint64_t base, uint32_t offset);

// ---------------------------------------------------------------- config
// dinh dang:  key = value   (xuong dong, # hoac ; la comment)
//             [section]    -> key thanh "section.key"
class Config {
  public:
    bool load(const std::string& path);
    void parse(const std::string& text);

    bool has(const std::string& key) const { return kv_.count(key) > 0; }
    std::string str(const std::string& key, const std::string& def = "") const;
    int i(const std::string& key, int def = 0) const;
    float f(const std::string& key, float def = 0.f) const;
    bool b(const std::string& key, bool def = false) const;
    void set(const std::string& key, const std::string& v) { kv_[key] = v; }
    void dump() const;
    // ghi lai thanh text dang section (giu toan bo key dang co)
    std::string serialize() const;

  private:
    std::map<std::string, std::string> kv_;
};

}  // namespace ds
