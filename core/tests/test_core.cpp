// Unit test cho core (chay tren may, khong can thiet bi)
#include <cassert>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <vector>

#include "../include/ds_aim.h"
#include "../include/ds_chain.h"
#include "../include/ds_entities.h"
#include "../include/ds_math.h"
#include "../include/ds_memory.h"

using namespace ds;

static int g_fail = 0;
#define CHECK(cond, msg)                                    \
    do {                                                    \
        if (!(cond)) {                                      \
            printf("  [FAIL] %s\n", msg);                   \
            ++g_fail;                                        \
        } else {                                            \
            printf("  [ok]   %s\n", msg);                   \
        }                                                    \
    } while (0)

class BufferMemory : public Memory {
  public:
    explicit BufferMemory(size_t n) : buf_(n, 0) {}
    bool read(uint64_t a, void* o, size_t n) override {
        if (a + n > buf_.size()) return false;
        memcpy(o, buf_.data() + a, n);
        return true;
    }
    bool write(uint64_t a, const void* i, size_t n) override {
        if (a + n > buf_.size()) return false;
        memcpy(buf_.data() + a, i, n);
        return true;
    }
    std::vector<Region> regions() override { return {{0, buf_.size(), true, true, false}}; }
    uint8_t* at(uint64_t a) { return buf_.data() + a; }
    template <typename T>
    void put(uint64_t a, T v) { memcpy(buf_.data() + a, &v, sizeof(T)); }

  private:
    std::vector<uint8_t> buf_;
};

static void test_math() {
    printf("math\n");
    const float W = 1920, H = 1080;
    Vec3 eye{0, 0, 0};
    Vec3 fwd{0, 0, 1};
    Vec3 up{0, 1, 0};
    Mat4 view = lookAt(eye, fwd, up);
    Mat4 proj = perspective(60.f, W / H, 0.1f, 1000.f);
    Mat4 vp = Mat4::multiply(proj, view);
    CHECK(vp.sane(), "view-proj hop le");

    Vec2 c;
    CHECK(worldToScreen(vp, Vec3{0, 0, 10}, W, H, c), "diem truoc camera chieu duoc");
    CHECK(std::fabs(c.x - W / 2) < 1.f && std::fabs(c.y - H / 2) < 1.f, "tam man hinh map dung");

    Vec2 left;
    worldToScreen(vp, Vec3{-5, 0, 10}, W, H, left);
    CHECK(left.x < W / 2, "vat ben trai nam nua trai man hinh");

    Vec2 behind;
    CHECK(!worldToScreen(vp, Vec3{0, 0, -10}, W, H, behind), "vat sau lung bi loai");

    EspBox box;
    CHECK(computeBox(vp, Vec3{0, 1.8f, 10}, Vec3{0, 0, 10}, W, H, box), "tinh duoc box");
    CHECK(box.h > 10 && box.w > 5, "box co kich thuoc hop ly");
    CHECK(box.top.y < H / 2, "dinh box nam tren chan");

    float yaw, pitch;
    anglesFromDelta(Vec3{0, 0, 0}, Vec3{1, 0, 1}, yaw, pitch);
    CHECK(std::fabs(yaw - 45.f) < 0.01f, "goc yaw dung");
    CHECK(std::fabs(pitch) < 0.01f, "goc pitch dung");
    CHECK(std::fabs(normalizeAngle(350.f) - (-10.f)) < 0.001f, "chuan hoa goc");
}

static void test_aim() {
    printf("aim\n");
    AimConfig cfg;
    cfg.fov = 20.f;
    cfg.smooth = 1.f;
    cfg.humanize = false;

    std::vector<Entity> list;
    Entity near_, far_;
    near_.valid = true;
    near_.dead = false;
    near_.addr = 0x1000;
    near_.dist = 20.f;
    near_.pos = Vec3{0, 0, 20};
    near_.head = Vec3{0.2f, 1.6f, 20};
    far_.valid = true;
    far_.dead = false;
    far_.addr = 0x2000;
    far_.dist = 20.f;
    far_.pos = Vec3{8, 0, 20};
    far_.head = Vec3{8, 1.6f, 20};
    list = {far_, near_};

    Aimbot bot;
    Vec3 cam{0, 1.6f, 0}, fwd{0, 0, 1};
    AimResult r = bot.solve(list, cam, fwd, Vec2{960, 540}, cfg, 1.f / 60.f, 1920, 1080, nullptr);
    CHECK(r.active, "tim thay muc tieu");
    CHECK(r.target == 0x1000, "chon muc tieu gan tam ngam hon");
    CHECK(std::fabs(r.d_yaw) < 5.f, "delta yaw nho");

    cfg.fov = 1.f;
    Aimbot bot2;
    AimResult r2 = bot2.solve(list, cam, Vec3{0, 0, -1}, Vec2{960, 540}, cfg, 1.f / 60.f, 1920, 1080,
                              nullptr);
    CHECK(!r2.active, "muc tieu ngoai FOV bi bo qua");

    // muc tieu da chet khong duoc chon
    for (auto& e : list) e.dead = true;
    Aimbot bot3;
    CHECK(!bot3.solve(list, cam, fwd, Vec2{960, 540}, cfg, 1.f / 60.f, 1920, 1080, nullptr).active,
          "bo qua muc tieu da chet");
}

static void test_chain() {
    printf("chain\n");
    BufferMemory mem(0x10000);
    ChainContext ctx;
    ctx.mem = &mem;
    ctx.moduleBase = 0x1000;

    // base+0x100 -> [0x1010] -> 0x2000 ; [0x2000+0x18] = 0x3000
    mem.put<uint64_t>(0x1110, 0x2000);
    mem.put<uint64_t>(0x110, 0x2000);
    mem.put<uint64_t>(0x1010, 0x2000);

    // "A]0x18": doc con tro tai A roi cong 0x18 -> dia chi cuoi (khong deref lan cuoi)
    uint64_t a = resolveChain("UnityFramework+0x110]0x18", ctx);
    CHECK(a == 0x2018, "chain module+offset]offset dung");

    uint64_t b = resolveChain("0x110]0x18", ctx);
    CHECK(b == 0x2018, "chain dia chi tuyet doi dung");

    ctx.base = 0x1000;
    uint64_t c = resolveChain("base+0x10]0x10", ctx);
    CHECK(c == 0x2010, "chain base+offset dung");

    // 2 tang: [A] -> 0x2000 ; [0x2000+0x8] = 0x3000 ; +0x20
    mem.put<uint64_t>(0x2008, 0x3000);
    uint64_t d = resolveChain("UnityFramework+0x110]0x8]0x20", ctx);
    CHECK(d == 0x3020, "chain 2 tang dung");
}

static void test_entity() {
    printf("entity\n");
    BufferMemory mem(0x20000);
    EntityLayout lay;
    lay.transform_off = 0x100;
    lay.transform_is_go = 1;
    lay.dead_off = 0x7C;
    lay.hp_off = 0x150;
    lay.hp_max_off = 0x154;
    lay.team_off = 0x160;
    lay.name_off = 0x170;
    lay.tf_position = 0x90;

    uint64_t ent = 0x1000;
    mem.put<uint64_t>(ent + 0x100, 0x4000);        // GameObject
    mem.put<uint64_t>(0x4000 + 0x10, 0x5000);      // Transform
    Vec3 pos{1.f, 2.f, 3.f};
    mem.write(0x5000 + 0x90, &pos, sizeof(pos));
    mem.put<uint8_t>(ent + 0x7C, 0);
    mem.put<int32_t>(ent + 0x150, 80);
    mem.put<int32_t>(ent + 0x154, 100);
    mem.put<int32_t>(ent + 0x160, 3);

    // IL2CPP string "abc"
    uint64_t str = 0x6000;
    mem.put<int32_t>(str + 0x10, 3);
    const uint16_t chars[3] = {'a', 'b', 'c'};
    mem.write(str + 0x14, chars, sizeof(chars));
    mem.put<uint64_t>(ent + 0x170, str);

    EntityReader rd(mem, lay);
    Entity e;
    CHECK(rd.readEntity(ent, Vec3{0, 0, 0}, e), "doc entity thanh cong");
    CHECK(std::fabs(e.pos.x - 1) < 0.001 && std::fabs(e.pos.z - 3) < 0.001, "vi tri dung");
    CHECK(e.hp == 80 && e.hp_max == 100, "hp dung");
    CHECK(std::fabs(e.hp_pct - 0.8f) < 0.001f, "ti le hp dung");
    CHECK(e.team == 3, "team dung");
    CHECK(e.name == "abc", "doc ten IL2CPP string dung");
    CHECK(std::fabs(e.head.y - (3 + 1.55f)) < 0.001f || e.head.y > e.pos.y, "dau nam tren chan");
}

static void test_config() {
    printf("config\n");
    Config c;
    c.parse("# comment\n[layout]\ntransform_off = 0x100\nhp_off=0x150\nhead_height = 1.7\n"
            "hp_is_byte = false\n[aim]\nfov=12.5\n");
    CHECK(c.i("layout.transform_off") == 0x100, "doc offset hex");
    CHECK(c.f("aim.fov") == 12.5f, "doc float");
    CHECK(c.b("layout.hp_is_byte", true) == false, "doc bool");

    // serialize -> parse phai giu nguyen gia tri
    std::string txt = c.serialize();
    Config d;
    d.parse(txt);
    CHECK(d.i("layout.transform_off") == 0x100, "serialize giu offset");
    CHECK(d.i("layout.hp_off") == 0x150, "serialize giu hp_off");
    CHECK(d.f("aim.fov") == 12.5f, "serialize giu float");
    CHECK(d.b("layout.hp_is_byte", true) == false, "serialize giu bool");

    // merge: sua key cua UI khong duoc lam mat [layout]/[camera]
    Config m;
    m.parse("[layout]\nhp_off = 0x150\n[camera]\nvp_chain = UnityFramework+0x10]0x20\n"
            "[esp]\nenabled = 1\n");
    m.set("esp.enabled", "0");
    m.set("aim.fov", "7.5");
    Config n;
    n.parse(m.serialize());
    CHECK(n.i("layout.hp_off") == 0x150, "merge giu layout.hp_off");
    CHECK(n.str("camera.vp_chain") == "UnityFramework+0x10]0x20", "merge giu camera chain");
    CHECK(n.i("esp.enabled") == 0, "merge cap nhat esp.enabled");
    CHECK(n.f("aim.fov") == 7.5f, "merge them aim.fov");
}

int main() {
    printf("== DarkSword core tests ==\n");
    test_math();
    test_aim();
    test_chain();
    test_entity();
    test_config();
    if (g_fail) {
        printf("\n%d TEST FAIL\n", g_fail);
        return 1;
    }
    printf("\nALL PASS\n");
    return 0;
}
