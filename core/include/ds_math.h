// DarkSword core - math (Vec2/Vec3/Mat4, world-to-screen)
#pragma once
#include <cmath>
#include <cstdint>

namespace ds {

struct Vec2 {
    float x = 0, y = 0;
    Vec2() = default;
    Vec2(float x_, float y_) : x(x_), y(y_) {}
    Vec2 operator+(const Vec2& o) const { return {x + o.x, y + o.y}; }
    Vec2 operator-(const Vec2& o) const { return {x - o.x, y - o.y}; }
    Vec2 operator*(float s) const { return {x * s, y * s}; }
    float len() const { return std::sqrt(x * x + y * y); }
};

struct Vec3 {
    float x = 0, y = 0, z = 0;
    Vec3() = default;
    Vec3(float x_, float y_, float z_) : x(x_), y(y_), z(z_) {}
    Vec3 operator+(const Vec3& o) const { return {x + o.x, y + o.y, z + o.z}; }
    Vec3 operator-(const Vec3& o) const { return {x - o.x, y - o.y, z - o.z}; }
    Vec3 operator*(float s) const { return {x * s, y * s, z * s}; }
    float dot(const Vec3& o) const { return x * o.x + y * o.y + z * o.z; }
    float len() const { return std::sqrt(dot(*this)); }
    Vec3 normalized() const {
        float l = len();
        return l > 1e-6f ? Vec3{x / l, y / l, z / l} : Vec3{};
    }
    bool valid() const {
        return std::isfinite(x) && std::isfinite(y) && std::isfinite(z) &&
               std::fabs(x) < 1e6f && std::fabs(y) < 1e6f && std::fabs(z) < 1e6f;
    }
};

// column-major 4x4, giong Unity (m[col*4+row])
struct Mat4 {
    float m[16] = {1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1};

    static Mat4 multiply(const Mat4& a, const Mat4& b) {
        Mat4 r;
        for (int c = 0; c < 4; ++c)
            for (int row = 0; row < 4; ++row) {
                float s = 0;
                for (int k = 0; k < 4; ++k) s += a.m[k * 4 + row] * b.m[c * 4 + k];
                r.m[c * 4 + row] = s;
            }
        return r;
    }

    Vec3 transformPoint(const Vec3& p) const {
        float x = m[0] * p.x + m[4] * p.y + m[8] * p.z + m[12];
        float y = m[1] * p.x + m[5] * p.y + m[9] * p.z + m[13];
        float z = m[2] * p.x + m[6] * p.y + m[10] * p.z + m[14];
        float w = m[3] * p.x + m[7] * p.y + m[11] * p.z + m[15];
        if (std::fabs(w) > 1e-6f) {
            x /= w;
            y /= w;
            z /= w;
        }
        return {x, y, z};
    }

    // hop le de dung cho ESP khong (tranh matrix rac lam ban do)
    bool sane() const {
        for (float v : m)
            if (!std::isfinite(v) || std::fabs(v) > 1e6f) return false;
        return true;
    }
};

// Projection theo kieu Unity: fov doc, aspect, near/far
inline Mat4 perspective(float fovDeg, float aspect, float znear, float zfar) {
    Mat4 p;
    const float d2r = 3.14159265358979f / 180.0f;
    float cot = 1.0f / std::tan(fovDeg * d2r * 0.5f);
    for (float& v : p.m) v = 0;
    p.m[0] = cot / aspect;
    p.m[5] = cot;
    p.m[10] = -(zfar + znear) / (zfar - znear);
    p.m[11] = -1.0f;
    p.m[14] = -(2.0f * zfar * znear) / (zfar - znear);
    return p;
}

// Look-at view matrix - camera space kieu OpenGL (nhin xuong -Z),
// ghep voi perspective() ben tren cho ra clip.w > 0 o phia truoc camera.
// (Unity camera cung dung quy uoc nay khi nhan projection * worldToCameraMatrix)
inline Mat4 lookAt(const Vec3& eye, const Vec3& forward, const Vec3& up) {
    Vec3 f = forward.normalized();
    Vec3 r = Vec3{up.y * f.z - up.z * f.y, up.z * f.x - up.x * f.z, up.x * f.y - up.y * f.x}.normalized();
    Vec3 u = {f.y * r.z - f.z * r.y, f.z * r.x - f.x * r.z, f.x * r.y - f.y * r.x};
    Mat4 v;
    v.m[0] = r.x; v.m[4] = r.y; v.m[8]  = r.z;
    v.m[1] = u.x; v.m[5] = u.y; v.m[9]  = u.z;
    v.m[2] = -f.x; v.m[6] = -f.y; v.m[10] = -f.z;
    v.m[12] = -r.dot(eye);
    v.m[13] = -u.dot(eye);
    v.m[14] = f.dot(eye);
    return v;
}

inline bool worldToScreen(const Mat4& vp, const Vec3& world, float screenW, float screenH,
                          Vec2& out) {
    float w = vp.m[3] * world.x + vp.m[7] * world.y + vp.m[11] * world.z + vp.m[15];
    if (w < 0.001f) return false;
    float x = vp.m[0] * world.x + vp.m[4] * world.y + vp.m[8] * world.z + vp.m[12];
    float y = vp.m[1] * world.x + vp.m[5] * world.y + vp.m[9] * world.z + vp.m[13];
    float inv = 1.0f / w;
    out.x = (x * inv * 0.5f + 0.5f) * screenW;
    out.y = (1.0f - (y * inv * 0.5f + 0.5f)) * screenH;  // Unity: goc trai-duoi -> doi sang goc trai-tren
    return true;
}

// Goc nhin tu 2 diem (dung cho aim khi khong doc duoc matrix camera)
inline void anglesFromDelta(const Vec3& from, const Vec3& to, float& yaw, float& pitch) {
    Vec3 d = to - from;
    float horiz = std::sqrt(d.x * d.x + d.z * d.z);
    yaw = std::atan2(d.x, d.z) * 57.2957795f;
    pitch = std::atan2(d.y, horiz) * 57.2957795f;
}

inline float normalizeAngle(float a) {
    while (a > 180.0f) a -= 360.0f;
    while (a < -180.0f) a += 360.0f;
    return a;
}

// khoang cach goc (do) giua 2 huong - dung de check FOV
inline float angleBetween(const Vec3& dir, const Vec3& other) {
    Vec3 a = dir.normalized(), b = other.normalized();
    float d = a.dot(b);
    if (d > 1.0f) d = 1.0f;
    if (d < -1.0f) d = -1.0f;
    return std::acos(d) * 57.2957795f;
}

}  // namespace ds
