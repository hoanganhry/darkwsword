#include "ds_memory.h"

#include <algorithm>
#include <cctype>
#include <cstdio>
#include <cstdlib>

namespace ds {

// ---------------------------------------------------------------- pattern
bool parsePattern(const char* pattern, std::vector<int>& bytes) {
    bytes.clear();
    if (!pattern) return false;
    const char* p = pattern;
    while (*p) {
        while (*p == ' ') ++p;
        if (!*p) break;
        if (p[0] == '?' && p[1] == '?') {
            bytes.push_back(-1);
            p += 2;
        } else if (std::isxdigit((unsigned char)p[0]) && std::isxdigit((unsigned char)p[1])) {
            char tmp[3] = {p[0], p[1], 0};
            bytes.push_back((int)strtol(tmp, nullptr, 16));
            p += 2;
        } else {
            return false;
        }
    }
    return !bytes.empty();
}

// ---------------------------------------------------------------- aob scan
uint64_t Memory::aob(const char* pattern, uint64_t start, uint64_t end, int align) {
    std::vector<int> pat;
    if (!parsePattern(pattern, pat)) return 0;
    auto rs = regions();
    if (rs.empty()) {
        rs.push_back({start, end ? end : (start + 0x4000000ull)});
    }
    std::vector<uint8_t> buf;
    for (const auto& r : rs) {
        uint64_t s = std::max(r.start, start);
        uint64_t e = end ? std::min(r.end, end) : r.end;
        if (s >= e) continue;
        size_t sz = (size_t)(e - s);
        if (sz > 64u * 1024u * 1024u) sz = 64u * 1024u * 1024u;  // gioi han 1 lan doc
        buf.resize(sz);
        if (!read(s, buf.data(), sz)) continue;
        const size_t n = pat.size();
        for (size_t i = 0; i + n <= sz; i += (align > 1 ? align : 1)) {
            bool hit = true;
            for (size_t k = 0; k < n; ++k) {
                if (pat[k] >= 0 && buf[i + k] != (uint8_t)pat[k]) {
                    hit = false;
                    break;
                }
            }
            if (hit) return s + i;
        }
    }
    return 0;
}

std::vector<uint64_t> Memory::aobAll(const char* pattern, uint64_t start, uint64_t end,
                                     size_t limit, int align) {
    std::vector<uint64_t> out;
    std::vector<int> pat;
    if (!parsePattern(pattern, pat)) return out;
    auto rs = regions();
    std::vector<uint8_t> buf;
    for (const auto& r : rs) {
        uint64_t s = std::max(r.start, start);
        uint64_t e = end ? std::min(r.end, end) : r.end;
        if (s >= e) continue;
        size_t sz = (size_t)(e - s);
        if (sz > 64u * 1024u * 1024u) sz = 64u * 1024u * 1024u;
        buf.resize(sz);
        if (!read(s, buf.data(), sz)) continue;
        const size_t n = pat.size();
        for (size_t i = 0; i + n <= sz; i += (align > 1 ? align : 1)) {
            bool hit = true;
            for (size_t k = 0; k < n; ++k) {
                if (pat[k] >= 0 && buf[i + k] != (uint8_t)pat[k]) {
                    hit = false;
                    break;
                }
            }
            if (hit) {
                out.push_back(s + i);
                if (out.size() >= limit) return out;
            }
        }
    }
    return out;
}

// ---------------------------------------------------------------- mach-o
namespace {

struct MachHeader64 {
    uint32_t magic;
    int32_t cputype;
    int32_t cpusubtype;
    uint32_t filetype;
    uint32_t ncmds;
    uint32_t sizeofcmds;
    uint32_t flags;
    uint32_t reserved;
};

struct LoadCommand {
    uint32_t cmd;
    uint32_t cmdsize;
};

struct SegmentCommand64 {
    uint32_t cmd;
    uint32_t cmdsize;
    char segname[16];
    uint64_t vmaddr;
    uint64_t vmsize;
    uint64_t fileoff;
    uint64_t filesize;
    int32_t maxprot;
    int32_t initprot;
    uint32_t nsects;
    uint32_t flags;
};

struct DylibCommand {
    uint32_t cmd;
    uint32_t cmdsize;
    uint32_t name;  // offset
    uint32_t timestamp;
    uint32_t current_version;
    uint32_t compatibility_version;
};

constexpr uint32_t MH_MAGIC_64 = 0xfeedfacfu;
constexpr uint32_t LC_SEGMENT_64 = 0x19;
constexpr uint32_t LC_ID_DYLIB = 0xd;

bool iequalsContains(const std::string& hay, const std::string& needle) {
    if (needle.empty()) return true;
    std::string a = hay, b = needle;
    std::transform(a.begin(), a.end(), a.begin(), ::tolower);
    std::transform(b.begin(), b.end(), b.begin(), ::tolower);
    return a.find(b) != std::string::npos;
}

}  // namespace

uint64_t Memory::moduleBase(const std::string& name) {
    for (const auto& r : regions()) {
        if (!r.readable) continue;
        MachHeader64 h{};
        if (!read(r.start, &h, sizeof(h))) continue;
        if (h.magic != MH_MAGIC_64) continue;
        if (h.ncmds == 0 || h.ncmds > 4096 || h.sizeofcmds > 0x40000) continue;

        std::vector<uint8_t> cmds(h.sizeofcmds);
        if (!read(r.start + sizeof(h), cmds.data(), cmds.size())) continue;

        uint64_t textVm = 0;
        std::string imageName;
        size_t off = 0;
        for (uint32_t i = 0; i < h.ncmds && off + 8 <= cmds.size(); ++i) {
            LoadCommand lc{};
            memcpy(&lc, cmds.data() + off, sizeof(lc));
            if (lc.cmdsize < 8 || off + lc.cmdsize > cmds.size()) break;
            if (lc.cmd == LC_SEGMENT_64) {
                SegmentCommand64 seg{};
                memcpy(&seg, cmds.data() + off, std::min<size_t>(sizeof(seg), lc.cmdsize));
                if (strncmp(seg.segname, "__TEXT", 16) == 0) textVm = seg.vmaddr;
            } else if (lc.cmd == LC_ID_DYLIB) {
                DylibCommand dl{};
                memcpy(&dl, cmds.data() + off, std::min<size_t>(sizeof(dl), lc.cmdsize));
                if (dl.name < lc.cmdsize) {
                    const char* p = (const char*)cmds.data() + off + dl.name;
                    size_t maxLen = lc.cmdsize - dl.name;
                    imageName.assign(p, strnlen(p, maxLen));
                }
            }
            off += lc.cmdsize;
        }
        if (imageName.empty() || textVm == 0) continue;
        if (!iequalsContains(imageName, name)) continue;
        return r.start - textVm;  // slide
    }
    return 0;
}

std::vector<Memory::ModuleRange> Memory::moduleRanges(const std::string& name) {
    std::vector<ModuleRange> out;
    uint64_t base = moduleBase(name);
    if (!base) return out;
    for (const auto& r : regions()) {
        MachHeader64 h{};
        if (!read(r.start, &h, sizeof(h))) continue;
        // khong mo lai tung module; chi tra ve vung co cung slide voi module da tim
        (void)h;
    }
    // lay segment tu chinh header module
    uint64_t hdr = 0;
    for (const auto& r : regions()) {
        MachHeader64 h{};
        if (!read(r.start, &h, sizeof(h))) continue;
        if (h.magic != MH_MAGIC_64) continue;
        std::vector<uint8_t> cmds(h.sizeofcmds);
        if (h.sizeofcmds == 0 || h.sizeofcmds > 0x40000) continue;
        if (!read(r.start + sizeof(h), cmds.data(), cmds.size())) continue;
        size_t off = 0;
        bool isOurs = false;
        std::vector<ModuleRange> tmp;
        for (uint32_t i = 0; i < h.ncmds && off + 8 <= cmds.size(); ++i) {
            LoadCommand lc{};
            memcpy(&lc, cmds.data() + off, sizeof(lc));
            if (lc.cmdsize < 8 || off + lc.cmdsize > cmds.size()) break;
            if (lc.cmd == LC_ID_DYLIB) {
                DylibCommand dl{};
                memcpy(&dl, cmds.data() + off, std::min<size_t>(sizeof(dl), lc.cmdsize));
                if (dl.name < lc.cmdsize) {
                    const char* p = (const char*)cmds.data() + off + dl.name;
                    std::string nm(p, strnlen(p, lc.cmdsize - dl.name));
                    isOurs = iequalsContains(nm, name);
                }
            } else if (lc.cmd == LC_SEGMENT_64) {
                SegmentCommand64 seg{};
                memcpy(&seg, cmds.data() + off, std::min<size_t>(sizeof(seg), lc.cmdsize));
                tmp.push_back({base + seg.vmaddr, base + seg.vmaddr + seg.vmsize,
                               std::string(seg.segname, strnlen(seg.segname, 16))});
            }
            off += lc.cmdsize;
        }
        if (isOurs) return tmp;
        hdr = r.start;
        (void)hdr;
    }
    return out;
}

// ---------------------------------------------------------------- file
FileMemory::FileMemory(const std::string& path) {
    FILE* f = fopen(path.c_str(), "rb");
    if (!f) return;
    fseek(f, 0, SEEK_END);
    long sz = ftell(f);
    fseek(f, 0, SEEK_SET);
    if (sz <= 0) {
        fclose(f);
        return;
    }
    data_ = (uint8_t*)malloc((size_t)sz);
    if (!data_) {
        fclose(f);
        return;
    }
    size_ = fread(data_, 1, (size_t)sz, f);
    fclose(f);
}

FileMemory::~FileMemory() { free(data_); }

bool FileMemory::read(uint64_t addr, void* out, size_t n) {
    if (!data_ || addr >= size_ || n == 0 || addr + n > size_) return false;
    memcpy(out, data_ + addr, n);
    return true;
}

bool FileMemory::write(uint64_t addr, const void* in, size_t n) {
    if (!data_ || addr >= size_ || n == 0 || addr + n > size_) return false;
    memcpy(data_ + addr, in, n);
    return true;
}

std::vector<Region> FileMemory::regions() {
    return {{0, (uint64_t)size_, true, true, false}};
}

// ---------------------------------------------------------------- kernel rw
bool KernelRWMemory::read(uint64_t addr, void* out, size_t n) {
    if (!readFn_ || !addr) return false;
    uint64_t target = addr + ubase_;
    return readFn_(target, out, n);
}

bool KernelRWMemory::write(uint64_t addr, const void* in, size_t n) {
    if (!writeFn_ || !addr) return false;
    return writeFn_(addr + ubase_, in, n);
}

}  // namespace ds
