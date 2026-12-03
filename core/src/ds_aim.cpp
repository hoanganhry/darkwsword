#include "ds_aim.h"

#include <algorithm>
#include <cmath>

namespace ds {

namespace {
// nhieu deterministic (khong can rand(), van "giong nguoi", lap lai duoc de test)
float wobble(float t, float seed) {
    return std::sin(t * 7.13f + seed * 3.71f) * 0.6f + std::sin(t * 2.31f + seed * 1.17f) * 0.4f;
}
}  // namespace

AimResult Aimbot::solve(const std::vector<Entity>& list, const Vec3& camPos,
                        const Vec3& camForward, const Vec2& crosshair, const AimConfig& cfg,
                        float dt, float screenW, float screenH, const Mat4* viewProj) {
    AimResult res;
    if (list.empty() || dt <= 0.f) return res;

    // 1) chon muc tieu: goc lech nho nhat trong FOV, uu tien gan
    float best = cfg.fov;
    const Entity* pick = nullptr;
    for (const auto& e : list) {
        if (!e.valid || e.dead) continue;
        if (e.dist > cfg.max_dist || e.dist < 0.3f) continue;
        Vec3 aim = (cfg.bone == 0) ? e.head : Vec3{e.pos.x, e.pos.y + 1.1f, e.pos.z};
        float ang = angleBetween(camForward, aim - camPos);
        if (ang > best) continue;
        best = ang;
        pick = &e;
    }
    if (!pick) {
        acc_valid_ = false;
        return res;
    }

    Vec3 aim = (cfg.bone == 0) ? pick->head : Vec3{pick->pos.x, pick->pos.y + 1.1f, pick->pos.z};

    // 2) bu truoc (target dang chay)
    if (cfg.prediction > 0.f && cfg.bullet_speed > 1.f) {
        float t = pick->dist / cfg.bullet_speed * cfg.prediction;
        Vec3 v = pick->vel;
        if (v.valid() && (fabsf(v.x) + fabsf(v.y) + fabsf(v.z)) < 60.f) aim = aim + v * t;
    }

    // 3) goc dich
    float yaw = 0.f, pitch = 0.f;
    anglesFromDelta(camPos, aim, yaw, pitch);
    float cyaw = 0.f, cpitch = 0.f;
    anglesFromDelta(camPos, camPos + camForward, cyaw, cpitch);

    float dYaw = normalizeAngle(yaw - cyaw);
    float dPitch = normalizeAngle(pitch - cpitch);

    // 4) lam muot (exponential smoothing, dt-aware)
    noise_t_ += dt;
    if (!acc_valid_) {
        acc_yaw_ = 0.f;
        acc_pitch_ = 0.f;
        acc_valid_ = true;
    }
    float k = std::min(1.f, std::max(0.01f, 1.f / std::max(1.f, cfg.smooth)));
    float ky = 1.f - std::pow(1.f - k, dt * 60.f);
    acc_yaw_ += dYaw * ky;
    acc_pitch_ += dPitch * ky;

    if (cfg.humanize) {
        float amp = cfg.humanize_amount * (1.f + best / std::max(1.f, cfg.fov));
        acc_yaw_ += wobble(noise_t_, 1.7f) * amp * 0.25f;
        acc_pitch_ += wobble(noise_t_, 4.3f) * amp * 0.18f;
    }

    res.active = true;
    res.target = pick->addr;
    res.d_yaw = acc_yaw_;
    res.d_pitch = acc_pitch_;
    res.angle_to_target = best;

    // 5) diem ngam tren man hinh
    if (viewProj) {
        Vec2 p;
        if (worldToScreen(*viewProj, aim, screenW, screenH, p)) res.screen = p;
        else res.screen = crosshair;
    } else {
        // khong co matrix: uoc luong theo goc + fov man hinh
        float px = std::tan(dYaw * 3.14159265f / 180.f) / std::tan(45.f * 3.14159265f / 180.f);
        float py = std::tan(dPitch * 3.14159265f / 180.f) / std::tan(45.f * 3.14159265f / 180.f);
        res.screen = {crosshair.x + px * screenW * 0.5f, crosshair.y - py * screenH * 0.5f};
    }
    return res;
}

// ---------------------------------------------------------------- ESP
bool computeBox(const Mat4& vp, const Vec3& head, const Vec3& feet, float sw, float sh,
                EspBox& box) {
    Vec2 hs, fs;
    if (!worldToScreen(vp, head, sw, sh, hs)) return false;
    if (!worldToScreen(vp, feet, sw, sh, fs)) return false;
    float h = fs.y - hs.y;
    if (h < 2.f || h > sh * 1.5f) return false;
    float w = h * 0.52f;  // ti le nguoi ~ 1:1.9
    box.h = h;
    box.w = w;
    box.top = {fs.x - w * 0.5f, hs.y};
    box.visible = true;
    return true;
}

bool computeBoxByHeight(const Mat4& vp, const Vec3& feet, float height, float sw, float sh,
                        EspBox& box) {
    Vec3 head = feet;
    head.y += height;
    return computeBox(vp, head, feet, sw, sh, box);
}

}  // namespace ds
