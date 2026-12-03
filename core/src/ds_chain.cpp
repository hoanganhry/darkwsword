#include "ds_chain.h"

#include <cctype>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <sstream>

namespace ds {

namespace {
std::string trim(const std::string& s) {
    size_t a = s.find_first_not_of(" \t\r\n");
    if (a == std::string::npos) return "";
    size_t b = s.find_last_not_of(" \t\r\n");
    return s.substr(a, b - a + 1);
}

uint64_t parseNum(const std::string& s, bool& ok) {
    ok = true;
    if (s.empty()) {
        ok = false;
        return 0;
    }
    char* end = nullptr;
    uint64_t v = strtoull(s.c_str(), &end, 0);
    if (end == s.c_str() || (end && *end != 0)) ok = false;
    return v;
}
}  // namespace

uint64_t resolveChain(const std::string& chain, const ChainContext& ctx) {
    if (chain.empty() || !ctx.mem) return 0;
    std::string cur = chain;

    // tach theo ']'
    std::vector<std::string> parts;
    size_t pos = 0;
    while (true) {
        size_t p = cur.find(']', pos);
        if (p == std::string::npos) {
            parts.push_back(cur.substr(pos));
            break;
        }
        parts.push_back(cur.substr(pos, p - pos));
        pos = p + 1;
    }

    uint64_t addr = 0;
    // phan dau: <module>+0xOFF | <hex>+0xOFF | base
    {
        std::string head = trim(parts[0]);
        uint64_t plus = head.rfind('+');
        std::string left = plus == std::string::npos ? head : head.substr(0, plus);
        std::string right = plus == std::string::npos ? "" : head.substr(plus + 1);
        left = trim(left);
        uint64_t off = 0;
        if (!right.empty()) {
            bool ok = false;
            std::string r = trim(right);
            if (r.rfind("0x", 0) != 0 && r.rfind("0X", 0) != 0) r = "0x" + r;
            off = parseNum(r, ok);
            if (!ok) return 0;
        }
        bool ok = false;
        if (left == "base") {
            addr = ctx.base + off;
        } else if (!left.empty() && (isdigit((unsigned char)left[0]))) {
            addr = parseNum(left, ok) + off;
            if (!ok) return 0;
        } else {
            addr = ctx.moduleBase + off;  // ten module: da resolve san trong ctx
        }
    }

    // cac phan con lai: doc con tro + offset
    for (size_t i = 1; i < parts.size(); ++i) {
        std::string p = trim(parts[i]);
        if (p.empty()) continue;
        if (p[0] != '0') p = "0x" + p;
        bool ok = false;
        uint64_t off = parseNum(p, ok);
        if (!ok) return 0;
        uint64_t ptr = ctx.mem->rdPtr(addr);
        if (!ptr) return 0;
        addr = ptr + off;
    }
    return addr;
}

Vec3 readVec3(Memory& mem, uint64_t addr) {
    Vec3 v;
    if (!addr || !mem.read(addr, &v, sizeof(v))) return {};
    return v;
}

Vec3 readVec3At(Memory& mem, uint64_t base, uint32_t offset) {
    return readVec3(mem, base + offset);
}

// ---------------------------------------------------------------- config
bool Config::load(const std::string& path) {
    std::ifstream f(path);
    if (!f) return false;
    std::stringstream ss;
    ss << f.rdbuf();
    parse(ss.str());
    return true;
}

void Config::parse(const std::string& text) {
    std::istringstream in(text);
    std::string line, section;
    while (std::getline(in, line)) {
        line = trim(line);
        if (line.empty() || line[0] == '#' || line[0] == ';') continue;
        if (line[0] == '[' && line.back() == ']') {
            section = trim(line.substr(1, line.size() - 2));
            continue;
        }
        size_t eq = line.find('=');
        if (eq == std::string::npos) continue;
        std::string k = trim(line.substr(0, eq));
        std::string v = trim(line.substr(eq + 1));
        if (k.empty()) continue;
        if (!section.empty()) k = section + "." + k;
        kv_[k] = v;
    }
}

std::string Config::str(const std::string& key, const std::string& def) const {
    auto it = kv_.find(key);
    return it == kv_.end() ? def : it->second;
}

int Config::i(const std::string& key, int def) const {
    auto it = kv_.find(key);
    if (it == kv_.end()) return def;
    return (int)strtol(it->second.c_str(), nullptr, 0);
}

float Config::f(const std::string& key, float def) const {
    auto it = kv_.find(key);
    if (it == kv_.end()) return def;
    return strtof(it->second.c_str(), nullptr);
}

bool Config::b(const std::string& key, bool def) const {
    auto it = kv_.find(key);
    if (it == kv_.end()) return def;
    std::string v = it->second;
    for (auto& c : v) c = (char)tolower(c);
    if (v == "1" || v == "true" || v == "yes" || v == "on") return true;
    if (v == "0" || v == "false" || v == "no" || v == "off") return false;
    return def;
}

std::string Config::serialize() const {
    std::ostringstream os;
    std::string cur;
    for (const auto& kv : kv_) {
        size_t dot = kv.first.find('.');
        std::string sec = dot == std::string::npos ? "" : kv.first.substr(0, dot);
        std::string key = dot == std::string::npos ? kv.first : kv.first.substr(dot + 1);
        if (sec != cur) {
            if (!cur.empty() || !os.str().empty()) os << "\n";
            if (!sec.empty()) os << "[" << sec << "]\n";
            cur = sec;
        }
        os << key << " = " << kv.second << "\n";
    }
    return os.str();
}

void Config::dump() const {
    for (const auto& kv : kv_) printf("%s = %s\n", kv.first.c_str(), kv.second.c_str());
}

}  // namespace ds
