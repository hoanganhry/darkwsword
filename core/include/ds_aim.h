// DarkSword core - aimbot solver + ESP layout (toan hoc thuan, test duoc)
#pragma once
#include <cstdint>
#include <vector>

#include "ds_entities.h"
#include "ds_math.h"

namespace ds {

struct AimConfig {
    float fov = 12.f;          // ban kinh FOV (do) quanh tam ngam
    float smooth = 6.f;        // 1 = bam ngay, cang lon cang muot
    float max_dist = 350.f;
    float prediction = 0.f;    // 0..2 - he so bu truoc (nhan voi thoi gian bay dan)
    float bullet_speed = 900.f;
    int bone = 0;              // 0 = dau, 1 = than
    bool visible_only = false;
    bool humanize = true;      // them rung nhe de giong nguoi
    bool silent = false;       // true = ghi goc vao memory thay vi keo tay
    float humanize_amount = 0.35f;
};

struct AimResult {
    bool active = false;
    uint64_t target = 0;
    Vec2 screen{};             // diem ngam tren man hinh
    float d_yaw = 0.f;
    float d_pitch = 0.f;
    float angle_to_target = 0.f;
};

// Chon muc tieu gan tam ngam nhat trong FOV, tra ve goc can xoay (da lam muot)
class Aimbot {
  public:
    AimResult solve(const std::vector<Entity>& list, const Vec3& camPos, const Vec3& camForward,
                    const Vec2& crosshair, const AimConfig& cfg, float dt, float screenW,
                    float screenH, const Mat4* viewProj = nullptr);

    void reset() { acc_valid_ = false; }

  private:
    bool acc_valid_ = false;
    float acc_yaw_ = 0.f, acc_pitch_ = 0.f;
    float noise_t_ = 0.f;
};

// ---------------------------------------------------------------- ESP
struct EspBox {
    Vec2 top{};      // goc tren-trai cua box
    float w = 0.f;
    float h = 0.f;
    bool visible = false;
};

// Tinh box tu 2 diem world (dau + chan). Tra ve false neu nam sau camera.
bool computeBox(const Mat4& viewProj, const Vec3& head, const Vec3& feet, float screenW,
                float screenH, EspBox& box);

// Box theo chieu cao nguoi (fallback khi khong co bone dau chuan)
bool computeBoxByHeight(const Mat4& viewProj, const Vec3& feet, float height, float screenW,
                        float screenH, EspBox& box);

}  // namespace ds
