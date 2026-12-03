// DarkSword core - memory abstraction
//
// Moi backend (Mach task port / kernel rw / file dump) deu implement ds::Memory,
// nen toan bo logic game/ESP/aim khong biet minh dang doc tu dau.
#pragma once
#include <cstdint>
#include <cstring>
#include <string>
#include <vector>

#include "ds_math.h"

namespace ds {

struct Region {
    uint64_t start = 0;
    uint64_t end = 0;
    bool readable = true;
    bool writable = false;
    bool executable = false;
};

class Memory {
  public:
    virtual ~Memory() = default;

    virtual bool read(uint64_t addr, void* out, size_t n) = 0;
    virtual bool write(uint64_t addr, const void* in, size_t n) { (void)addr; (void)in; (void)n; return false; }
    virtual std::vector<Region> regions() { return {}; }
    virtual bool alive() const { return true; }

    template <typename T>
    bool rd(uint64_t addr, T& out) {
        return read(addr, &out, sizeof(T));
    }
    template <typename T>
    T rd(uint64_t addr, T fallback = T{}) {
        T v{};
        return read(addr, &v, sizeof(T)) ? v : fallback;
    }
    template <typename T>
    bool wr(uint64_t addr, const T& v) {
        return write(addr, &v, sizeof(T));
    }

    uint64_t rdPtr(uint64_t addr) { return rd<uint64_t>(addr, 0); }
    float rdF(uint64_t addr) { return rd<float>(addr, 0.f); }
    int32_t rdI32(uint64_t addr) { return rd<int32_t>(addr, 0); }

    bool readStr(uint64_t addr, std::string& out, size_t maxLen = 64) {
        out.clear();
        if (!addr) return false;
        // IL2CPP string: [0x10] length (int32), [0x14] utf16 chars
        int32_t len = rd<int32_t>(addr + 0x10, -1);
        if (len <= 0 || (size_t)len > maxLen) return false;
        std::vector<uint16_t> buf((size_t)len);
        if (!read(addr + 0x14, buf.data(), buf.size() * 2)) return false;
        for (uint16_t c : buf) {
            if (c < 0x80) out.push_back((char)c);
            else out.push_back('?');
        }
        return true;
    }

    // ---- Unity IL2CPP List<T> ----
    // [0x10] T[] items, [0x18] int32 size
    std::vector<uint64_t> readUnityObjList(uint64_t listAddr, size_t maxCount = 512,
                                           size_t stride = 8) {
        std::vector<uint64_t> out;
        if (!listAddr) return out;
        uint64_t items = rdPtr(listAddr + 0x10);
        int32_t size = rdI32(listAddr + 0x18);
        if (!items || size <= 0) return out;
        if ((size_t)size > maxCount) size = (int32_t)maxCount;
        out.resize((size_t)size);
        if (!read(items + 0x20, out.data(), (size_t)size * stride)) out.clear();
        return out;
    }

    // ---- module ----
    uint64_t moduleBase(const std::string& name);
    struct ModuleRange {
        uint64_t start = 0, end = 0;
        std::string segment;
    };
    std::vector<ModuleRange> moduleRanges(const std::string& name);

    // ---- pattern scan ----
    // "48 8B ?? E8 ??" - ?? la wildcard
    uint64_t aob(const char* pattern, uint64_t start = 0, uint64_t end = 0, int align = 1);
    std::vector<uint64_t> aobAll(const char* pattern, uint64_t start = 0, uint64_t end = 0,
                                 size_t limit = 64, int align = 1);
};

// ---------------------------------------------------------------- file dump
class FileMemory : public Memory {
  public:
    explicit FileMemory(const std::string& path);
    ~FileMemory() override;
    bool ok() const { return data_ != nullptr; }
    bool read(uint64_t addr, void* out, size_t n) override;
    bool write(uint64_t addr, const void* in, size_t n) override;
    std::vector<Region> regions() override;

  private:
    uint8_t* data_ = nullptr;
    size_t size_ = 0;
};

// ------------------------------------------- kernel r/w (jailbreak bridge)
// Ban dua vao 2 con tro ham tu primitive cua ban (kread/kwrite).
// Vi du: kfd, libkernrw, hay hook cua jailbreak.
class KernelRWMemory : public Memory {
  public:
    using ReadFn = bool (*)(uint64_t kaddr, void* out, size_t n);
    using WriteFn = bool (*)(uint64_t kaddr, const void* in, size_t n);
    using KbaseFn = uint64_t (*)();

    KernelRWMemory(ReadFn r, WriteFn w, KbaseFn kb = nullptr, uint64_t kslide = 0)
        : readFn_(r), writeFn_(w), kbaseFn_(kb), kslide_(kslide) {}

    void setSlide(uint64_t s) { kslide_ = s; }
    void setUbase(uint64_t u) { ubase_ = u; }

    bool read(uint64_t addr, void* out, size_t n) override;
    bool write(uint64_t addr, const void* in, size_t n) override;

  private:
    ReadFn readFn_;
    WriteFn writeFn_;
    KbaseFn kbaseFn_;
    uint64_t kslide_ = 0;
    uint64_t ubase_ = 0;
};

// ---------------------------------------------------------------- helpers
bool parsePattern(const char* pattern, std::vector<int>& bytes);  // -1 = wildcard

}  // namespace ds
