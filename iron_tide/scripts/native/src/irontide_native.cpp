// IronTideNative - Zero-dependency C++20 GDExtension for Iron Tide RTS (Godot 4.7.2 x86_64)
// Accelerates hot data-parallel gameplay kernels with bit-exact GDScript parity.

#include "gdextension_interface.h"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>

namespace {

// Godot 4.7.2 x86_64 (float_64 build configuration) exact opaque ABI storage sizes.
struct alignas(8) GdStringName { uint8_t data[8]; };
struct alignas(8) GdString { uint8_t data[8]; };
struct alignas(8) GdArray { uint8_t data[8]; };
struct alignas(8) GdPackedArray { uint8_t data[16]; };
struct alignas(8) GdVariant { uint8_t data[24]; };
struct GdVec2 { float x; float y; };

struct Api {
    GDExtensionInterfaceGetProcAddress get_proc = nullptr;
    GDExtensionClassLibraryPtr library = nullptr;

    GDExtensionInterfaceStringNameNewWithUtf8Chars sn_new = nullptr;
    GDExtensionInterfaceVariantNewNil var_nil = nullptr;
    GDExtensionInterfaceVariantGetPtrConstructor get_ctor = nullptr;
    GDExtensionInterfaceVariantGetPtrDestructor get_dtor = nullptr;
    GDExtensionInterfaceVariantGetPtrBuiltinMethod get_builtin = nullptr;
    GDExtensionInterfaceGetVariantFromTypeConstructor var_from_type = nullptr;
    GDExtensionInterfaceGetVariantToTypeConstructor var_to_type = nullptr;

    GDExtensionInterfacePackedByteArrayOperatorIndex pba_idx = nullptr;
    GDExtensionInterfacePackedByteArrayOperatorIndexConst pba_idx_c = nullptr;
    GDExtensionInterfacePackedInt32ArrayOperatorIndex pi32_idx = nullptr;
    GDExtensionInterfacePackedInt32ArrayOperatorIndexConst pi32_idx_c = nullptr;
    GDExtensionInterfacePackedFloat32ArrayOperatorIndex pf32_idx = nullptr;
    GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst pf32_idx_c = nullptr;
    GDExtensionInterfacePackedFloat64ArrayOperatorIndexConst pf64_idx_c = nullptr;
    GDExtensionInterfacePackedVector2ArrayOperatorIndexConst pv2_idx_c = nullptr;

    GDExtensionInterfaceClassdbRegisterExtensionClass4 reg_class = nullptr;
    GDExtensionInterfaceClassdbRegisterExtensionClassMethod reg_method = nullptr;
    GDExtensionInterfaceClassdbConstructObject2 construct_obj = nullptr;
    GDExtensionInterfaceObjectSetInstance set_inst = nullptr;

    // Builtin constructors / destructors / methods
    GDExtensionPtrDestructor sn_dtor = nullptr;
    GDExtensionPtrConstructor str_ctor_def = nullptr;
    GDExtensionPtrDestructor str_dtor = nullptr;

    GDExtensionPtrConstructor arr_ctor_def = nullptr;
    GDExtensionPtrDestructor arr_dtor = nullptr;
    GDExtensionPtrBuiltInMethod arr_push_back = nullptr;

    GDExtensionPtrConstructor pba_ctor_def = nullptr;
    GDExtensionPtrDestructor pba_dtor = nullptr;
    GDExtensionPtrBuiltInMethod pba_size = nullptr;
    GDExtensionPtrBuiltInMethod pba_resize = nullptr;

    GDExtensionPtrConstructor pi32_ctor_def = nullptr;
    GDExtensionPtrDestructor pi32_dtor = nullptr;
    GDExtensionPtrBuiltInMethod pi32_size = nullptr;
    GDExtensionPtrBuiltInMethod pi32_resize = nullptr;

    GDExtensionPtrBuiltInMethod pf32_size = nullptr;
    GDExtensionPtrBuiltInMethod pf64_size = nullptr;
    GDExtensionPtrBuiltInMethod pv2_size = nullptr;

    GDExtensionVariantFromTypeConstructorFunc from_bool = nullptr;
    GDExtensionVariantFromTypeConstructorFunc from_int = nullptr;
    GDExtensionVariantFromTypeConstructorFunc from_arr = nullptr;
    GDExtensionVariantFromTypeConstructorFunc from_pba = nullptr;
    GDExtensionVariantFromTypeConstructorFunc from_pi32 = nullptr;

    GDExtensionTypeFromVariantConstructorFunc to_bool = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_int = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_float = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_pba = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_pi32 = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_pf32 = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_pf64 = nullptr;
    GDExtensionTypeFromVariantConstructorFunc to_pv2 = nullptr;

    GDExtensionInterfaceVariantDestroy var_destroy = nullptr;
} G;

static GdStringName make_sn(const char *s) {
    GdStringName sn{};
    G.sn_new(&sn, s);
    return sn;
}

static void free_sn(GdStringName &sn) {
    if (G.sn_dtor) G.sn_dtor(&sn);
}

static int64_t packed_len(GDExtensionPtrBuiltInMethod fn, const void *arr) {
    int64_t sz = 0;
    fn(const_cast<void *>(arr), nullptr, &sz, 0);
    return sz;
}

static void packed_resize(GDExtensionPtrBuiltInMethod fn, void *arr, int64_t n) {
    int64_t ret = 0;
    const void *args[1] = { &n };
    fn(arr, args, &ret, 1);
}

static void arr_push_var(GdArray &arr, const GdVariant &v) {
    const void *args[1] = { &v };
    G.arr_push_back(&arr, args, nullptr, 1);
}

// ---------- Core Math Helpers (exact GDScript parity) ----------

static inline int32_t gd_floori(double v) { return static_cast<int32_t>(std::floor(v)); }
static inline int32_t gd_ceili(double v) { return static_cast<int32_t>(std::ceil(v)); }
static inline int32_t gd_clampi(int32_t v, int32_t lo, int32_t hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

// ============================================================================
// 1. fog_raster_discs(width: int, cell_size: float, points: PackedVector2Array,
//                     radii: PackedFloat64Array, base_mask: PackedByteArray) -> PackedByteArray
// ============================================================================
static void impl_fog_raster_discs(int64_t width_in, double cell_sz,
                                  const GdPackedArray *points_arr,
                                  const GdPackedArray *radii_arr,
                                  const GdPackedArray *base_arr,
                                  GdPackedArray *out_arr) {
    int32_t width = static_cast<int32_t>(width_in);
    int64_t total = static_cast<int64_t>(width) * static_cast<int64_t>(width);
    if (width <= 0 || cell_sz <= 0.0) {
        packed_resize(G.pba_resize, out_arr, 0);
        return;
    }
    packed_resize(G.pba_resize, out_arr, total);
    uint8_t *dst = G.pba_idx(out_arr, 0);
    int64_t base_n = packed_len(G.pba_size, base_arr);
    if (base_n == total) {
        const uint8_t *src = G.pba_idx_c(base_arr, 0);
        std::memcpy(dst, src, static_cast<size_t>(total));
    } else {
        std::memset(dst, 0, static_cast<size_t>(total));
    }

    int64_t n_pts = packed_len(G.pv2_size, points_arr);
    int64_t n_rad = packed_len(G.pf64_size, radii_arr);
    int64_t count = n_pts < n_rad ? n_pts : n_rad;
    if (count <= 0) return;

    const GdVec2 *pts = reinterpret_cast<const GdVec2 *>(G.pv2_idx_c(points_arr, 0));
    const double *rads = G.pf64_idx_c(radii_arr, 0);
    const double inv_c = 1.0 / cell_sz;
    const int32_t max_idx = width - 1;

    for (int64_t i = 0; i < count; ++i) {
        const double px = static_cast<double>(pts[i].x);
        const double py = static_cast<double>(pts[i].y);
        const double radius = rads[i];
        if (radius < 0.0) continue;
        int32_t lo_x = std::max<int32_t>(0, gd_floori((px - radius) * inv_c));
        int32_t hi_x = std::min<int32_t>(max_idx, gd_floori((px + radius) * inv_c));
        int32_t lo_y = std::max<int32_t>(0, gd_floori((py - radius) * inv_c));
        int32_t hi_y = std::min<int32_t>(max_idx, gd_floori((py + radius) * inv_c));
        if (hi_x < lo_x || hi_y < lo_y) continue;

        const double r2 = radius * radius;
        const int32_t cy = gd_floori(py * inv_c);
        double y0 = static_cast<double>(lo_y) * cell_sz;
        for (int32_t y = lo_y; y <= hi_y; ++y) {
            uint8_t *row_ptr = dst + static_cast<int64_t>(y) * width;
            if (y == cy) {
                std::memset(row_ptr + lo_x, 1, static_cast<size_t>(hi_x - lo_x + 1));
                y0 += cell_sz;
                continue;
            }
            const double dy = (y < cy) ? (py - (y0 + cell_sz)) : (y0 - py);
            y0 += cell_sz;
            const double span2 = r2 - dy * dy;
            if (span2 < 0.0) continue;
            const double span = std::sqrt(span2);
            const int32_t left = std::max<int32_t>(lo_x, gd_ceili((px - span) * inv_c) - 1);
            const int32_t right = std::min<int32_t>(hi_x, gd_floori((px + span) * inv_c));
            if (left <= right) {
                std::memset(row_ptr + left, 1, static_cast<size_t>(right - left + 1));
            }
        }
    }
}

// ============================================================================
// 2. fog_or_mask(dst: PackedByteArray, mask: PackedByteArray) -> PackedByteArray
// ============================================================================
static void impl_fog_or_mask(const GdPackedArray *a_arr, const GdPackedArray *b_arr, GdPackedArray *out_arr) {
    int64_t na = packed_len(G.pba_size, a_arr);
    int64_t nb = packed_len(G.pba_size, b_arr);
    int64_t n = na;
    packed_resize(G.pba_resize, out_arr, n);
    if (n <= 0) return;
    const uint8_t *pa = G.pba_idx_c(a_arr, 0);
    uint8_t *po = G.pba_idx(out_arr, 0);
    if (nb != n) {
        std::memcpy(po, pa, static_cast<size_t>(n));
        return;
    }
    const uint8_t *pb = G.pba_idx_c(b_arr, 0);
    int64_t i = 0;
    for (; i + 8 <= n; i += 8) {
        uint64_t va, vb;
        std::memcpy(&va, pa + i, 8);
        std::memcpy(&vb, pb + i, 8);
        uint64_t vo = va | vb;
        std::memcpy(po + i, &vo, 8);
    }
    for (; i < n; ++i) {
        po[i] = static_cast<uint8_t>(pa[i] | pb[i]);
    }
}

// ============================================================================
// 3. fog_raster_vacated(width: int, cell_size: float, old_xyr: PackedFloat32Array,
//                       cur_xyr: PackedFloat32Array) -> PackedInt32Array
// ============================================================================
static std::vector<uint8_t> g_vac_seen;
static std::vector<int32_t> g_vac_out;

static void impl_fog_raster_vacated(int64_t width_in, double cell_sz,
                                    const GdPackedArray *old_arr,
                                    const GdPackedArray *cur_arr,
                                    GdPackedArray *out_arr) {
    int32_t width = static_cast<int32_t>(width_in);
    int64_t total = static_cast<int64_t>(width) * static_cast<int64_t>(width);
    int64_t n_old = packed_len(G.pf64_size, old_arr) / 3;
    int64_t n_cur = packed_len(G.pf64_size, cur_arr) / 3;
    if (width <= 0 || cell_sz <= 0.0 || n_old <= 0) {
        packed_resize(G.pi32_resize, out_arr, 0);
        return;
    }
    if (static_cast<int64_t>(g_vac_seen.size()) < total) {
        g_vac_seen.assign(static_cast<size_t>(total), 0);
    }
    g_vac_out.clear();

    const double *old_p = G.pf64_idx_c(old_arr, 0);
    const double *cur_p = (n_cur > 0) ? G.pf64_idx_c(cur_arr, 0) : nullptr;
    const double inv_c = 1.0 / cell_sz;
    const int32_t max_idx = width - 1;
    uint8_t *seen = g_vac_seen.data();

    for (int64_t ji = 0; ji < n_old; ++ji) {
        const double px = old_p[ji * 3 + 0];
        const double py = old_p[ji * 3 + 1];
        const double radius = old_p[ji * 3 + 2];
        bool has_cur = false;
        double ax = 0.0, ay = 0.0, r = 0.0;
        if (ji < n_cur && cur_p != nullptr) {
            r = cur_p[ji * 3 + 2];
            if (r >= 0.0) {
                has_cur = true;
                ax = cur_p[ji * 3 + 0];
                ay = cur_p[ji * 3 + 1];
                if (radius >= 0.0 && r >= radius) {
                    const double ddx = px - ax;
                    const double ddy = py - ay;
                    const double dr = r - radius;
                    if (ddx * ddx + ddy * ddy <= dr * dr) continue;
                }
            }
        }
        const double radius_sq = radius * radius;
        const double cur_sq = r * r;
        const int32_t lo_x = std::max<int32_t>(0, gd_floori((px - radius) * inv_c));
        const int32_t hi_x = std::min<int32_t>(max_idx, gd_floori((px + radius) * inv_c));
        const int32_t lo_y = std::max<int32_t>(0, gd_floori((py - radius) * inv_c));
        const int32_t hi_y = std::min<int32_t>(max_idx, gd_floori((py + radius) * inv_c));
        if (hi_x < lo_x || hi_y < lo_y) continue;

        const int32_t cy = gd_floori(py * inv_c);
        const int32_t acy = has_cur ? gd_floori(ay * inv_c) : -1;
        double y0 = static_cast<double>(lo_y) * cell_sz;
        int32_t row = lo_y * width;
        for (int32_t y = lo_y; y <= hi_y; ++y) {
            const double y1 = y0 + cell_sz;
            const double dy = (y == cy) ? 0.0 : ((y < cy) ? (py - y1) : (y0 - py));
            const double span2 = radius_sq - dy * dy;
            if (span2 < 0.0) {
                y0 = y1;
                row += width;
                continue;
            }
            int32_t left, end;
            if (y == cy) {
                left = lo_x;
                end = hi_x + 1;
            } else {
                const double span = std::sqrt(span2);
                left = std::max<int32_t>(lo_x, gd_ceili((px - span) * inv_c) - 1);
                end = std::min<int32_t>(hi_x, gd_floori((px + span) * inv_c)) + 1;
            }
            if (left >= end) {
                y0 = y1;
                row += width;
                continue;
            }
            int32_t skip_left = end;
            int32_t skip_end = end;
            if (has_cur) {
                const double off_y = (y == acy) ? 0.0 : ((y < acy) ? (ay - y1) : (y0 - ay));
                const double ov2 = cur_sq - off_y * off_y;
                if (ov2 >= 0.0) {
                    const double ov = std::sqrt(ov2);
                    skip_left = gd_clampi(gd_ceili((ax - ov) * inv_c) - 1, left, end);
                    skip_end = gd_clampi(gd_floori((ax + ov) * inv_c) + 1, left, end);
                }
            }
            if (skip_end <= skip_left) {
                for (int32_t x = left; x < end; ++x) {
                    int32_t idx = row + x;
                    if (!seen[idx]) {
                        seen[idx] = 1;
                        g_vac_out.push_back(idx);
                    }
                }
            } else if (skip_left != left || skip_end != end) {
                for (int32_t x = left; x < skip_left; ++x) {
                    int32_t idx = row + x;
                    if (!seen[idx]) {
                        seen[idx] = 1;
                        g_vac_out.push_back(idx);
                    }
                }
                for (int32_t x = skip_end; x < end; ++x) {
                    int32_t idx = row + x;
                    if (!seen[idx]) {
                        seen[idx] = 1;
                        g_vac_out.push_back(idx);
                    }
                }
            }
            y0 = y1;
            row += width;
        }
    }

    const int64_t out_n = static_cast<int64_t>(g_vac_out.size());
    packed_resize(G.pi32_resize, out_arr, out_n);
    if (out_n > 0) {
        int32_t *dst = G.pi32_idx(out_arr, 0);
        std::memcpy(dst, g_vac_out.data(), static_cast<size_t>(out_n) * sizeof(int32_t));
        for (int32_t idx : g_vac_out) {
            seen[idx] = 0;
        }
    }
}

// ============================================================================
// 4. fog_sync_rgba(vis_now, exp_now, prev_vis, prev_exp, rgba_in,
//                  explored_alpha: int, initial: bool) -> Array
//    Returns [changed: bool, rgba_out: PackedByteArray,
//             start_fade: PackedInt32Array, clear_fade: PackedInt32Array,
//             check_explored: PackedInt32Array]
// ============================================================================
static void impl_fog_sync_rgba(const GdPackedArray *vis_arr,
                               const GdPackedArray *exp_arr,
                               const GdPackedArray *pvis_arr,
                               const GdPackedArray *pexp_arr,
                               const GdPackedArray *rgba_in,
                               int64_t exp_alpha_in,
                               bool initial,
                               GdArray *ret_arr) {
    const int64_t n = packed_len(G.pba_size, vis_arr);
    const uint8_t exp_alpha = static_cast<uint8_t>(exp_alpha_in & 0xFF);
    const uint8_t *vnow = (n > 0) ? G.pba_idx_c(vis_arr, 0) : nullptr;
    const uint8_t *enow = (n > 0) ? G.pba_idx_c(exp_arr, 0) : nullptr;

    if (!initial && n > 0 &&
        packed_len(G.pba_size, pvis_arr) == n &&
        packed_len(G.pba_size, pexp_arr) == n) {
        const uint8_t *pv = G.pba_idx_c(pvis_arr, 0);
        const uint8_t *pe = G.pba_idx_c(pexp_arr, 0);
        if (std::memcmp(vnow, pv, static_cast<size_t>(n)) == 0 &&
            std::memcmp(enow, pe, static_cast<size_t>(n)) == 0) {
            GDExtensionBool ch = 0;
            GdVariant v{};
            G.from_bool(&v, &ch);
            arr_push_var(*ret_arr, v);
            G.var_destroy(&v);
            return;
        }
    }

    GdPackedArray rgba_out{};
    G.pba_ctor_def(&rgba_out, nullptr);
    packed_resize(G.pba_resize, &rgba_out, n * 4);
    uint8_t *dst = (n > 0) ? G.pba_idx(&rgba_out, 0) : nullptr;
    if (!initial && packed_len(G.pba_size, rgba_in) == n * 4 && n > 0) {
        std::memcpy(dst, G.pba_idx_c(rgba_in, 0), static_cast<size_t>(n * 4));
    } else if (n > 0) {
        std::memset(dst, 0, static_cast<size_t>(n * 4));
    }

    std::vector<int32_t> start_fade;
    std::vector<int32_t> clear_fade;
    std::vector<int32_t> check_exp;

    if (initial) {
        for (int64_t i = 0; i < n; ++i) {
            if (vnow[i] != 0) {
                dst[(i << 2) | 3] = 0;
                clear_fade.push_back(static_cast<int32_t>(i));
            } else if (enow[i] != 0) {
                dst[(i << 2) | 3] = exp_alpha;
            } else {
                dst[(i << 2) | 3] = 255;
                clear_fade.push_back(static_cast<int32_t>(i));
            }
        }
    } else {
        const uint8_t *pv = G.pba_idx_c(pvis_arr, 0);
        const uint8_t *pe = G.pba_idx_c(pexp_arr, 0);
        for (int64_t i = 0; i < n; ++i) {
            const uint8_t cv = vnow[i];
            const uint8_t ce = enow[i];
            if (cv == pv[i] && ce == pe[i]) continue;
            if (cv != 0) {
                dst[(i << 2) | 3] = 0;
                clear_fade.push_back(static_cast<int32_t>(i));
            } else if (ce != 0) {
                if (pv[i] != 0) {
                    dst[(i << 2) | 3] = 0;
                    start_fade.push_back(static_cast<int32_t>(i));
                } else {
                    // Only write explored alpha if not currently fading (checked by caller if fading non-empty)
                    check_exp.push_back(static_cast<int32_t>(i));
                }
            } else {
                dst[(i << 2) | 3] = 255;
                clear_fade.push_back(static_cast<int32_t>(i));
            }
        }
    }

    auto push_i32_vec = [&](const std::vector<int32_t> &vec) {
        GdPackedArray pa{};
        G.pi32_ctor_def(&pa, nullptr);
        packed_resize(G.pi32_resize, &pa, static_cast<int64_t>(vec.size()));
        if (!vec.empty()) {
            std::memcpy(G.pi32_idx(&pa, 0), vec.data(), vec.size() * sizeof(int32_t));
        }
        GdVariant vv{};
        G.from_pi32(&vv, &pa);
        arr_push_var(*ret_arr, vv);
        G.var_destroy(&vv);
        G.pi32_dtor(&pa);
    };

    GDExtensionBool ch = 1;
    GdVariant v_ch{};
    G.from_bool(&v_ch, &ch);
    arr_push_var(*ret_arr, v_ch);
    G.var_destroy(&v_ch);

    GdVariant v_rgba{};
    G.from_pba(&v_rgba, &rgba_out);
    arr_push_var(*ret_arr, v_rgba);
    G.var_destroy(&v_rgba);
    G.pba_dtor(&rgba_out);

    push_i32_vec(start_fade);
    push_i32_vec(clear_fade);
    push_i32_vec(check_exp);
}

// ============================================================================
// 5. path_line_walkable_flat(ax, ay, bx, by, cell, cols, rows, grid) -> bool
// ============================================================================
static bool impl_path_line_walkable_flat(double ax, double ay, double bx, double by,
                                         double cell, int64_t cols_in, int64_t rows_in,
                                         const GdPackedArray *grid_arr) {
    const int32_t cols = static_cast<int32_t>(cols_in);
    const int32_t rows = static_cast<int32_t>(rows_in);
    const int64_t gsize = packed_len(G.pf32_size, grid_arr);
    if (cols <= 0 || rows <= 0 || cell <= 0.0 || gsize < static_cast<int64_t>(cols) * rows) {
        return false;
    }
    const float *grid = G.pf32_idx_c(grid_arr, 0);
    const double inv_cell = 1.0 / cell;
    int32_t x = gd_clampi(gd_floori(ax * inv_cell), 0, cols - 1);
    int32_t y = gd_clampi(gd_floori(ay * inv_cell), 0, rows - 1);
    const int32_t gx = gd_clampi(gd_floori(bx * inv_cell), 0, cols - 1);
    const int32_t gy = gd_clampi(gd_floori(by * inv_cell), 0, rows - 1);
    int32_t index = y * cols + x;
    if (grid[index] < 0.0f) return false;
    if (x == gx && y == gy) return true;
    if (grid[gy * cols + gx] < 0.0f) return false;

    const double d_x = bx - ax;
    const double d_y = by - ay;
    const int32_t sx = (gx > x) ? 1 : ((gx < x) ? -1 : 0);
    const int32_t sy = (gy > y) ? 1 : ((gy < y) ? -1 : 0);
    const int32_t row_step = sy * cols;
    const double inf = 1e300;
    double tx = inf, ty = inf, dx = inf, dy = inf;
    if (sx != 0) {
        dx = cell / std::fabs(d_x);
        const double edge = static_cast<double>(x + (sx > 0 ? 1 : 0)) * cell;
        tx = (edge - ax) / d_x;
    }
    if (sy != 0) {
        dy = cell / std::fabs(d_y);
        const double edge = static_cast<double>(y + (sy > 0 ? 1 : 0)) * cell;
        ty = (edge - ay) / d_y;
    }
    while (x != gx || y != gy) {
        if (x == gx) tx = inf;
        if (y == gy) ty = inf;
        if (std::fabs(tx - ty) < 0.000001) {
            if (grid[index + sx] < 0.0f || grid[index + row_step] < 0.0f) return false;
            x += sx;
            y += sy;
            index += sx + row_step;
            tx += dx;
            ty += dy;
        } else if (tx < ty) {
            x += sx;
            index += sx;
            tx += dx;
        } else {
            y += sy;
            index += row_step;
            ty += dy;
        }
        if (x < 0 || y < 0 || x >= cols || y >= rows) return false;
        if (grid[index] < 0.0f) return false;
    }
    return true;
}

// ============================================================================
// 6. Spatial Unit Grid for Ultra-Fast Local Avoidance & Contact Filtering
//    spatial_sync_units(pos_xy: PackedFloat32Array, radii: PackedFloat32Array,
//                       slots: PackedInt32Array, teams: PackedInt32Array,
//                       layers: PackedInt32Array, flags: PackedInt32Array) -> void
//    flags: bit 0 = is_air, bit 1 = is_naval
// ============================================================================
static constexpr int32_t SP_CELL_SHIFT = 6; // 64 px
static constexpr int32_t SP_SIDE = 128;
static constexpr int32_t SP_SIZE = SP_SIDE * SP_SIDE;

struct SpatialGrid {
    int32_t count = 0;
    float max_radius = 0.0f;
    std::vector<float> px;
    std::vector<float> py;
    std::vector<float> rad;
    std::vector<int32_t> slot;
    std::vector<int32_t> team;
    std::vector<int32_t> layer;
    std::vector<int32_t> flags;
    std::vector<int32_t> head;    // size SP_SIZE, -1 = empty
    std::vector<int32_t> prev;    // doubly-linked prev per unit
    std::vector<int32_t> next;    // doubly-linked next per unit
    std::vector<int32_t> cell_of; // cell index [0..SP_SIZE-1], or -1 if in overflow
    std::vector<int32_t> overflow; // out-of-grid units

    SpatialGrid() : head(SP_SIZE, -1) {}
} G_SPATIAL;

static inline int32_t sp_cell_for(float x, float y) {
    if (!std::isfinite(x) || !std::isfinite(y)) return -1;
    const double fx = std::floor(static_cast<double>(x));
    const double fy = std::floor(static_cast<double>(y));
    if (fx < 0.0 || fy < 0.0 || fx >= static_cast<double>(SP_SIDE << SP_CELL_SHIFT) || fy >= static_cast<double>(SP_SIDE << SP_CELL_SHIFT)) {
        return -1;
    }
    const int32_t cx = static_cast<int32_t>(fx) >> SP_CELL_SHIFT;
    const int32_t cy = static_cast<int32_t>(fy) >> SP_CELL_SHIFT;
    if (cx >= 0 && cy >= 0 && cx < SP_SIDE && cy < SP_SIDE) {
        return (cy << 7) + cx;
    }
    return -1;
}

static void impl_spatial_sync_units(const GdPackedArray *pos_arr,
                                    const GdPackedArray *rad_arr,
                                    const GdPackedArray *slot_arr,
                                    const GdPackedArray *team_arr,
                                    const GdPackedArray *layer_arr,
                                    const GdPackedArray *flag_arr) {
    const int32_t n = static_cast<int32_t>(packed_len(G.pf32_size, rad_arr));
    G_SPATIAL.count = 0;
    G_SPATIAL.max_radius = 0.0f;
    std::fill(G_SPATIAL.head.begin(), G_SPATIAL.head.end(), -1);
    G_SPATIAL.overflow.clear();
    if (n <= 0) return;
    if (packed_len(G.pf32_size, pos_arr) < static_cast<int64_t>(n) * 2 ||
        packed_len(G.pi32_size, slot_arr) < n ||
        packed_len(G.pi32_size, team_arr) < n ||
        packed_len(G.pi32_size, layer_arr) < n ||
        packed_len(G.pi32_size, flag_arr) < n) {
        return;
    }
    G_SPATIAL.count = n;

    G_SPATIAL.px.resize(n);
    G_SPATIAL.py.resize(n);
    G_SPATIAL.rad.resize(n);
    G_SPATIAL.slot.resize(n);
    G_SPATIAL.team.resize(n);
    G_SPATIAL.layer.resize(n);
    G_SPATIAL.flags.resize(n);
    G_SPATIAL.prev.resize(n);
    G_SPATIAL.next.resize(n);
    G_SPATIAL.cell_of.resize(n);

    const float *pos = G.pf32_idx_c(pos_arr, 0);
    const float *rads = G.pf32_idx_c(rad_arr, 0);
    const int32_t *slots = G.pi32_idx_c(slot_arr, 0);
    const int32_t *teams = G.pi32_idx_c(team_arr, 0);
    const int32_t *layers = G.pi32_idx_c(layer_arr, 0);
    const int32_t *fl = G.pi32_idx_c(flag_arr, 0);

    float mr = 0.0f;
    for (int32_t i = 0; i < n; ++i) {
        const float x = pos[i * 2 + 0];
        const float y = pos[i * 2 + 1];
        const float r = rads[i];
        G_SPATIAL.px[i] = x;
        G_SPATIAL.py[i] = y;
        G_SPATIAL.rad[i] = r;
        G_SPATIAL.slot[i] = slots[i];
        G_SPATIAL.team[i] = teams[i];
        G_SPATIAL.layer[i] = layers[i];
        G_SPATIAL.flags[i] = fl[i];
        if (r > mr) mr = r;

        const int32_t cell = sp_cell_for(x, y);
        G_SPATIAL.cell_of[i] = cell;
        if (cell >= 0) {
            const int32_t old_head = G_SPATIAL.head[cell];
            G_SPATIAL.prev[i] = -1;
            G_SPATIAL.next[i] = old_head;
            if (old_head >= 0) G_SPATIAL.prev[old_head] = i;
            G_SPATIAL.head[cell] = i;
        } else {
            G_SPATIAL.prev[i] = -1;
            G_SPATIAL.next[i] = -1;
            G_SPATIAL.overflow.push_back(i);
        }
    }
    G_SPATIAL.max_radius = mr;
}

static void impl_spatial_update_unit(int64_t idx_in, double px_in, double py_in, int64_t layer_in) {
    const int32_t idx = static_cast<int32_t>(idx_in);
    if (idx < 0 || idx >= G_SPATIAL.count) return;
    const float x = static_cast<float>(px_in);
    const float y = static_cast<float>(py_in);
    G_SPATIAL.px[idx] = x;
    G_SPATIAL.py[idx] = y;
    G_SPATIAL.layer[idx] = static_cast<int32_t>(layer_in);
    const int32_t new_cell = sp_cell_for(x, y);
    const int32_t old_cell = G_SPATIAL.cell_of[idx];
    if (new_cell == old_cell) return;
    if (old_cell >= 0) {
        const int32_t p = G_SPATIAL.prev[idx];
        const int32_t n = G_SPATIAL.next[idx];
        if (p >= 0) G_SPATIAL.next[p] = n;
        else G_SPATIAL.head[old_cell] = n;
        if (n >= 0) G_SPATIAL.prev[n] = p;
        G_SPATIAL.prev[idx] = -1;
        G_SPATIAL.next[idx] = -1;
    } else {
        auto &ov = G_SPATIAL.overflow;
        for (size_t k = 0; k < ov.size(); ++k) {
            if (ov[k] == idx) {
                ov[k] = ov.back();
                ov.pop_back();
                break;
            }
        }
    }
    G_SPATIAL.cell_of[idx] = new_cell;
    if (new_cell >= 0) {
        const int32_t old_head = G_SPATIAL.head[new_cell];
        G_SPATIAL.prev[idx] = -1;
        G_SPATIAL.next[idx] = old_head;
        if (old_head >= 0) G_SPATIAL.prev[old_head] = idx;
        G_SPATIAL.head[new_cell] = idx;
    } else {
        G_SPATIAL.overflow.push_back(idx);
    }
}

// spatial_query_avoidance(self_idx: int, px: float, py: float, dir_x: float, dir_y: float,
//                         actor_radius: float, look: float, check_lane: bool,
//                         qmask: int, owner_slot: int, owner_team: int, domain_flags: int) -> PackedInt32Array
// Returns packed unit indices matching _exact_avoidance_contacts criteria (same team/slot, layer, domain, clearance or lane).
static void impl_spatial_query_avoidance(int64_t self_idx_in, double px_in, double py_in,
                                         double dx_in, double dy_in, double actor_rad_in,
                                         double look_in, bool check_lane,
                                         int64_t qmask_in, int64_t owner_slot_in,
                                         int64_t owner_team_in, int64_t domain_flags_in,
                                         GdPackedArray *out_arr) {
    if (G_SPATIAL.count <= 0 || !std::isfinite(px_in) || !std::isfinite(py_in) || !std::isfinite(dx_in) || !std::isfinite(dy_in) || !std::isfinite(actor_rad_in) || !std::isfinite(look_in)) {
        packed_resize(G.pi32_resize, out_arr, 0);
        return;
    }
    const int32_t self_idx = static_cast<int32_t>(self_idx_in);
    const float px = static_cast<float>(px_in);
    const float py = static_cast<float>(py_in);
    const float dir_x = static_cast<float>(dx_in);
    const float dir_y = static_cast<float>(dy_in);
    const float actor_rad = static_cast<float>(actor_rad_in);
    const float look = static_cast<float>(look_in);
    const int32_t qmask = static_cast<int32_t>(qmask_in);
    const int32_t owner_slot = static_cast<int32_t>(owner_slot_in);
    const int32_t owner_team = static_cast<int32_t>(owner_team_in);
    const int32_t dom = static_cast<int32_t>(domain_flags_in);

    const float reach = actor_rad + G_SPATIAL.max_radius + 4.0f;
    const float lane_look = check_lane ? look : 0.0f;
    float min_x = px - reach, max_x = px + reach;
    float min_y = py - reach, max_y = py + reach;
    if (lane_look > 0.0f) {
        const float ex = px + dir_x * lane_look;
        const float ey = py + dir_y * lane_look;
        if (ex - reach < min_x) min_x = ex - reach;
        if (ex + reach > max_x) max_x = ex + reach;
        if (ey - reach < min_y) min_y = ey - reach;
        if (ey + reach > max_y) max_y = ey + reach;
    }
    const int32_t x0 = std::max<int32_t>(0, static_cast<int32_t>(std::clamp<double>(std::floor(min_x), 0.0, static_cast<double>((SP_SIDE << SP_CELL_SHIFT) - 1))) >> SP_CELL_SHIFT);
    const int32_t x1 = std::min<int32_t>(SP_SIDE - 1, static_cast<int32_t>(std::clamp<double>(std::floor(max_x), -64.0, static_cast<double>((SP_SIDE << SP_CELL_SHIFT) - 1))) >> SP_CELL_SHIFT);
    const int32_t y0 = std::max<int32_t>(0, static_cast<int32_t>(std::clamp<double>(std::floor(min_y), 0.0, static_cast<double>((SP_SIDE << SP_CELL_SHIFT) - 1))) >> SP_CELL_SHIFT);
    const int32_t y1 = std::min<int32_t>(SP_SIDE - 1, static_cast<int32_t>(std::clamp<double>(std::floor(max_y), -64.0, static_cast<double>((SP_SIDE << SP_CELL_SHIFT) - 1))) >> SP_CELL_SHIFT);

    static std::vector<int32_t> hits;
    hits.clear();

    auto test_unit = [&](int32_t idx) {
        if (idx == self_idx) return;
        if ((G_SPATIAL.layer[idx] & qmask) == 0) return;
        if ((G_SPATIAL.flags[idx] & 3) != dom) return;
        const int32_t o_slot = G_SPATIAL.slot[idx];
        if (o_slot != owner_slot && (owner_team < 0 || G_SPATIAL.team[idx] != owner_team)) return;
        const float off_x = G_SPATIAL.px[idx] - px;
        const float off_y = G_SPATIAL.py[idx] - py;
        const float clearance = actor_rad + G_SPATIAL.rad[idx] + 4.0f;
        const float dist2 = off_x * off_x + off_y * off_y;
        const bool clear_hit = dist2 < clearance * clearance;
        if (check_lane) {
            const float along = off_x * dir_x + off_y * dir_y;
            bool in_lane = false;
            if (along > 0.0f && along < look) {
                const float lateral = std::fabs(off_x * dir_y - off_y * dir_x);
                in_lane = lateral < clearance;
            }
            if (!clear_hit && !in_lane) return;
        } else {
            if (!clear_hit) return;
        }
        hits.push_back(idx);
    };

    for (int32_t cy = y0; cy <= y1; ++cy) {
        const int32_t row = cy << 7;
        for (int32_t cx = x0; cx <= x1; ++cx) {
            for (int32_t idx = G_SPATIAL.head[row + cx]; idx >= 0; idx = G_SPATIAL.next[idx]) {
                test_unit(idx);
            }
        }
    }
    for (int32_t idx : G_SPATIAL.overflow) {
        test_unit(idx);
    }

    if (hits.size() > 1) {
        std::sort(hits.begin(), hits.end());
    }
    const int64_t hn = static_cast<int64_t>(hits.size());
    packed_resize(G.pi32_resize, out_arr, hn);
    if (hn > 0) {
        std::memcpy(G.pi32_idx(out_arr, 0), hits.data(), static_cast<size_t>(hn) * sizeof(int32_t));
    }
}

static void impl_spatial_query_congestion(int64_t self_idx_in, double ox_in, double oy_in,
                                          double dx_in, double dy_in, double u_rad_in,
                                          int64_t owner_slot_in, int64_t owner_team_in,
                                          GdPackedArray *out_arr) {
    if (G_SPATIAL.count <= 0 || !std::isfinite(ox_in) || !std::isfinite(oy_in) || !std::isfinite(dx_in) || !std::isfinite(dy_in) || !std::isfinite(u_rad_in)) {
        packed_resize(G.pi32_resize, out_arr, 0);
        return;
    }
    const int32_t self_idx = static_cast<int32_t>(self_idx_in);
    const float ox = static_cast<float>(ox_in);
    const float oy = static_cast<float>(oy_in);
    const float dx = static_cast<float>(dx_in);
    const float dy = static_cast<float>(dy_in);
    const float u_rad = static_cast<float>(u_rad_in);
    const int32_t owner_slot = static_cast<int32_t>(owner_slot_in);
    const int32_t owner_team = static_cast<int32_t>(owner_team_in);

    const float reach = u_rad + G_SPATIAL.max_radius + 8.0f;
    const int32_t x0 = std::max<int32_t>(0, static_cast<int32_t>(std::floor(ox - reach)) >> SP_CELL_SHIFT);
    const int32_t x1 = std::min<int32_t>(SP_SIDE - 1, static_cast<int32_t>(std::floor(ox + reach)) >> SP_CELL_SHIFT);
    const int32_t y0 = std::max<int32_t>(0, static_cast<int32_t>(std::floor(oy - reach)) >> SP_CELL_SHIFT);
    const int32_t y1 = std::min<int32_t>(SP_SIDE - 1, static_cast<int32_t>(std::floor(oy + reach)) >> SP_CELL_SHIFT);

    static std::vector<int32_t> hits;
    hits.clear();

    auto test_unit = [&](int32_t idx) {
        if (idx == self_idx) return;
        if ((G_SPATIAL.layer[idx] & 1) == 0) return;
        if ((G_SPATIAL.flags[idx] & 3) != 0) return; // ground only: not air, not naval
        const int32_t o_slot = G_SPATIAL.slot[idx];
        if (o_slot != owner_slot && (owner_team < 0 || G_SPATIAL.team[idx] != owner_team)) return;
        const float off_x = G_SPATIAL.px[idx] - ox;
        const float off_y = G_SPATIAL.py[idx] - oy;
        if (off_x * dx + off_y * dy <= 0.0f) return;
        const float lim = u_rad + G_SPATIAL.rad[idx] + 8.0f;
        if (off_x * off_x + off_y * off_y >= lim * lim) return;
        hits.push_back(idx);
    };

    for (int32_t cy = y0; cy <= y1; ++cy) {
        const int32_t row = cy << 7;
        for (int32_t cx = x0; cx <= x1; ++cx) {
            for (int32_t idx = G_SPATIAL.head[row + cx]; idx >= 0; idx = G_SPATIAL.next[idx]) {
                test_unit(idx);
            }
        }
    }
    for (int32_t idx : G_SPATIAL.overflow) {
        test_unit(idx);
    }

    const int64_t hn = static_cast<int64_t>(hits.size());
    packed_resize(G.pi32_resize, out_arr, hn);
    if (hn > 0) {
        std::memcpy(G.pi32_idx(out_arr, 0), hits.data(), static_cast<size_t>(hn) * sizeof(int32_t));
    }
}

// ============================================================================
// 7. Building Spatial Grid & Unified Enemy Target Broad-Phase + Fog Pre-Filter
// ============================================================================
static constexpr int32_t BSP_CELL_SHIFT = 8; // 256 px
static constexpr int32_t BSP_SIDE = 32;      // covers up to 8192 px
static constexpr int32_t BSP_SIZE = BSP_SIDE * BSP_SIDE;

struct BuildingSpatialGrid {
    int32_t count = 0;
    float max_fp = 0.0f;
    std::vector<float> px;
    std::vector<float> py;
    std::vector<float> fp;
    std::vector<int32_t> slot;
    std::vector<int32_t> team;
    std::vector<int32_t> flags; // bit0=is_wall, bit1=has_fog_override
    std::vector<int32_t> head;
    std::vector<int32_t> next;
    std::vector<int32_t> overflow;

    BuildingSpatialGrid() : head(BSP_SIZE, -1) {}
} G_BLDG_SPATIAL;

static void impl_spatial_sync_buildings(const GdPackedArray *pos_arr,
                                        const GdPackedArray *fp_arr,
                                        const GdPackedArray *slot_arr,
                                        const GdPackedArray *team_arr,
                                        const GdPackedArray *flag_arr) {
    const int32_t n = static_cast<int32_t>(packed_len(G.pf32_size, fp_arr));
    G_BLDG_SPATIAL.count = 0;
    G_BLDG_SPATIAL.max_fp = 0.0f;
    std::fill(G_BLDG_SPATIAL.head.begin(), G_BLDG_SPATIAL.head.end(), -1);
    G_BLDG_SPATIAL.overflow.clear();
    if (n <= 0) return;
    if (packed_len(G.pf32_size, pos_arr) < static_cast<int64_t>(n) * 2 ||
        packed_len(G.pi32_size, slot_arr) < n ||
        packed_len(G.pi32_size, team_arr) < n ||
        packed_len(G.pi32_size, flag_arr) < n) {
        return;
    }
    G_BLDG_SPATIAL.count = n;
    G_BLDG_SPATIAL.px.resize(n);
    G_BLDG_SPATIAL.py.resize(n);
    G_BLDG_SPATIAL.fp.resize(n);
    G_BLDG_SPATIAL.slot.resize(n);
    G_BLDG_SPATIAL.team.resize(n);
    G_BLDG_SPATIAL.flags.resize(n);
    G_BLDG_SPATIAL.next.resize(n);

    const float *pos = G.pf32_idx_c(pos_arr, 0);
    const float *fps = G.pf32_idx_c(fp_arr, 0);
    const int32_t *slots = G.pi32_idx_c(slot_arr, 0);
    const int32_t *teams = G.pi32_idx_c(team_arr, 0);
    const int32_t *fl = G.pi32_idx_c(flag_arr, 0);

    float mfp = 0.0f;
    for (int32_t i = 0; i < n; ++i) {
        const float x = pos[i * 2 + 0];
        const float y = pos[i * 2 + 1];
        const float r = fps[i];
        G_BLDG_SPATIAL.px[i] = x;
        G_BLDG_SPATIAL.py[i] = y;
        G_BLDG_SPATIAL.fp[i] = r;
        G_BLDG_SPATIAL.slot[i] = slots[i];
        G_BLDG_SPATIAL.team[i] = teams[i];
        G_BLDG_SPATIAL.flags[i] = fl[i];
        if (r > mfp) mfp = r;
        if (std::isfinite(x) && std::isfinite(y) && x >= 0.0f && y >= 0.0f) {
            const int32_t cx = static_cast<int32_t>(std::floor(x)) >> BSP_CELL_SHIFT;
            const int32_t cy = static_cast<int32_t>(std::floor(y)) >> BSP_CELL_SHIFT;
            if (cx >= 0 && cy >= 0 && cx < BSP_SIDE && cy < BSP_SIDE) {
                const int32_t cell = (cy << 5) + cx;
                G_BLDG_SPATIAL.next[i] = G_BLDG_SPATIAL.head[cell];
                G_BLDG_SPATIAL.head[cell] = i;
                continue;
            }
        }
        G_BLDG_SPATIAL.next[i] = -1;
        G_BLDG_SPATIAL.overflow.push_back(i);
    }
    G_BLDG_SPATIAL.max_fp = mfp;
}

// Returns packed indices: >= 0 is unit index in G_SPATIAL, < 0 is (~bldg_idx) in G_BLDG_SPATIAL.
static void impl_spatial_query_enemies(double ox_in, double oy_in, double u_range_in, double b_range_in,
                                       int64_t my_slot_in, int64_t my_team_in,
                                       bool skip_bldg, bool skip_walls, bool reject_air,
                                       const GdPackedArray *vis_arr, int64_t fog_w_in,
                                       double inv_cell_in, double map_sz_in,
                                       GdPackedArray *out_arr) {
    if (!std::isfinite(ox_in) || !std::isfinite(oy_in) || !std::isfinite(u_range_in) || !std::isfinite(b_range_in)) {
        packed_resize(G.pi32_resize, out_arr, 0);
        return;
    }
    const float ox = static_cast<float>(ox_in);
    const float oy = static_cast<float>(oy_in);
    const float u_range = static_cast<float>(u_range_in);
    const float u_range2 = u_range * u_range;
    const float b_range = static_cast<float>(b_range_in);
    const int32_t my_slot = static_cast<int32_t>(my_slot_in);
    const int32_t my_team = static_cast<int32_t>(my_team_in);
    const int32_t fog_w = static_cast<int32_t>(fog_w_in);
    const int64_t vis_len = packed_len(G.pba_size, vis_arr);
    const bool has_fog = (fog_w > 0 && vis_len >= static_cast<int64_t>(fog_w) * fog_w);
    const uint8_t *vis = has_fog ? G.pba_idx_c(vis_arr, 0) : nullptr;
    const float inv_cell = static_cast<float>(inv_cell_in);
    const float map_sz = static_cast<float>(map_sz_in);

    auto fog_visible = [&](float x, float y) -> bool {
        if (!has_fog) return true;
        if (x < 0.0f || y < 0.0f || x >= map_sz || y >= map_sz) return false;
        const int32_t cx = static_cast<int32_t>(x * inv_cell);
        const int32_t cy = static_cast<int32_t>(y * inv_cell);
        if (cx < 0 || cy < 0 || cx >= fog_w || cy >= fog_w) return false;
        return vis[cy * fog_w + cx] != 0;
    };

    static std::vector<int32_t> u_hits;
    static std::vector<int32_t> b_hits;
    u_hits.clear();
    b_hits.clear();

    if (G_SPATIAL.count > 0 && u_range > 0.0f) {
        const int32_t x0 = std::max<int32_t>(0, static_cast<int32_t>(std::clamp<double>(std::floor(ox - u_range), 0.0, static_cast<double>((SP_SIDE << SP_CELL_SHIFT) - 1))) >> SP_CELL_SHIFT);
        const int32_t x1 = std::min<int32_t>(SP_SIDE - 1, static_cast<int32_t>(std::clamp<double>(std::floor(ox + u_range), -64.0, static_cast<double>((SP_SIDE << SP_CELL_SHIFT) - 1))) >> SP_CELL_SHIFT);
        const int32_t y0 = std::max<int32_t>(0, static_cast<int32_t>(std::clamp<double>(std::floor(oy - u_range), 0.0, static_cast<double>((SP_SIDE << SP_CELL_SHIFT) - 1))) >> SP_CELL_SHIFT);
        const int32_t y1 = std::min<int32_t>(SP_SIDE - 1, static_cast<int32_t>(std::clamp<double>(std::floor(oy + u_range), -64.0, static_cast<double>((SP_SIDE << SP_CELL_SHIFT) - 1))) >> SP_CELL_SHIFT);

        auto test_u = [&](int32_t idx) {
            const int32_t fl = G_SPATIAL.flags[idx];
            if ((fl & 4) != 0) return; // neutral
            if (reject_air && (fl & 1) != 0) return;
            const int32_t o_slot = G_SPATIAL.slot[idx];
            if (o_slot == my_slot) return;
            if (my_team >= 0 && G_SPATIAL.team[idx] == my_team) return;
            const float x = G_SPATIAL.px[idx];
            const float y = G_SPATIAL.py[idx];
            const float dx = x - ox;
            const float dy = y - oy;
            if (dx * dx + dy * dy > u_range2) return;
            if ((fl & 8) == 0 && !fog_visible(x, y)) return;
            u_hits.push_back(idx);
        };
        for (int32_t cy = y0; cy <= y1; ++cy) {
            const int32_t row = cy << 7;
            for (int32_t cx = x0; cx <= x1; ++cx) {
                for (int32_t idx = G_SPATIAL.head[row + cx]; idx >= 0; idx = G_SPATIAL.next[idx]) {
                    test_u(idx);
                }
            }
        }
        for (int32_t idx : G_SPATIAL.overflow) test_u(idx);
        if (u_hits.size() > 1) std::sort(u_hits.begin(), u_hits.end());
    }

    if (!skip_bldg && G_BLDG_SPATIAL.count > 0 && b_range > 0.0f) {
        const float reach = b_range + G_BLDG_SPATIAL.max_fp;
        const int32_t x0 = std::max<int32_t>(0, static_cast<int32_t>(std::clamp<double>(std::floor(ox - reach), 0.0, static_cast<double>((BSP_SIDE << BSP_CELL_SHIFT) - 1))) >> BSP_CELL_SHIFT);
        const int32_t x1 = std::min<int32_t>(BSP_SIDE - 1, static_cast<int32_t>(std::clamp<double>(std::floor(ox + reach), -256.0, static_cast<double>((BSP_SIDE << BSP_CELL_SHIFT) - 1))) >> BSP_CELL_SHIFT);
        const int32_t y0 = std::max<int32_t>(0, static_cast<int32_t>(std::clamp<double>(std::floor(oy - reach), 0.0, static_cast<double>((BSP_SIDE << BSP_CELL_SHIFT) - 1))) >> BSP_CELL_SHIFT);
        const int32_t y1 = std::min<int32_t>(BSP_SIDE - 1, static_cast<int32_t>(std::clamp<double>(std::floor(oy + reach), -256.0, static_cast<double>((BSP_SIDE << BSP_CELL_SHIFT) - 1))) >> BSP_CELL_SHIFT);

        auto test_b = [&](int32_t idx) {
            const int32_t fl = G_BLDG_SPATIAL.flags[idx];
            if (skip_walls && (fl & 1) != 0) return;
            const int32_t o_slot = G_BLDG_SPATIAL.slot[idx];
            if (o_slot == my_slot) return;
            if (my_team >= 0 && G_BLDG_SPATIAL.team[idx] == my_team) return;
            const float x = G_BLDG_SPATIAL.px[idx];
            const float y = G_BLDG_SPATIAL.py[idx];
            const float dx = x - ox;
            const float dy = y - oy;
            const float lim = b_range + G_BLDG_SPATIAL.fp[idx];
            if (dx * dx + dy * dy > lim * lim) return;
            if ((fl & 2) == 0 && !fog_visible(x, y)) return;
            b_hits.push_back(idx);
        };
        for (int32_t cy = y0; cy <= y1; ++cy) {
            const int32_t row = cy << 5;
            for (int32_t cx = x0; cx <= x1; ++cx) {
                for (int32_t idx = G_BLDG_SPATIAL.head[row + cx]; idx >= 0; idx = G_BLDG_SPATIAL.next[idx]) {
                    test_b(idx);
                }
            }
        }
        for (int32_t idx : G_BLDG_SPATIAL.overflow) test_b(idx);
        if (b_hits.size() > 1) std::sort(b_hits.begin(), b_hits.end());
    }

    const int64_t un = static_cast<int64_t>(u_hits.size());
    const int64_t bn = static_cast<int64_t>(b_hits.size());
    const int64_t tot = un + bn;
    packed_resize(G.pi32_resize, out_arr, tot);
    if (tot > 0) {
        int32_t *dst = G.pi32_idx(out_arr, 0);
        if (un > 0) std::memcpy(dst, u_hits.data(), static_cast<size_t>(un) * sizeof(int32_t));
        for (int64_t i = 0; i < bn; ++i) {
            dst[un + i] = ~b_hits[i];
        }
    }
}

// ============================================================================
// GDExtension Method Binding Glue (both ptrcall and Variant call_func!)
// ============================================================================

static void call_fog_raster_discs(void *, GDExtensionClassInstancePtr,
                                  const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                                  GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err) {
    if (argc != 5) { r_err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int64_t width = 0; double cell = 0.0;
    GdPackedArray pts{}, rads{}, base{}, out{};
    G.to_int(&width, const_cast<GDExtensionVariantPtr>(args[0]));
    G.to_float(&cell, const_cast<GDExtensionVariantPtr>(args[1]));
    G.to_pv2(&pts, const_cast<GDExtensionVariantPtr>(args[2]));
    G.to_pf64(&rads, const_cast<GDExtensionVariantPtr>(args[3]));
    G.to_pba(&base, const_cast<GDExtensionVariantPtr>(args[4]));
    G.pba_ctor_def(&out, nullptr);
    impl_fog_raster_discs(width, cell, &pts, &rads, &base, &out);
    G.from_pba(r_ret, &out);
    G.pba_dtor(&out); G.pba_dtor(&base);
    G.get_dtor(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY)(&rads);
    G.get_dtor(GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY)(&pts);
    r_err->error = GDEXTENSION_CALL_OK;
}
static void ptrcall_fog_raster_discs(void *, GDExtensionClassInstancePtr,
                                     const GDExtensionConstTypePtr *args, GDExtensionTypePtr r_ret) {
    impl_fog_raster_discs(*static_cast<const int64_t *>(args[0]),
                          *static_cast<const double *>(args[1]),
                          static_cast<const GdPackedArray *>(args[2]),
                          static_cast<const GdPackedArray *>(args[3]),
                          static_cast<const GdPackedArray *>(args[4]),
                          static_cast<GdPackedArray *>(r_ret));
}

static void call_fog_or_mask(void *, GDExtensionClassInstancePtr,
                             const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                             GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err) {
    if (argc != 2) { r_err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    GdPackedArray a{}, b{}, out{};
    G.to_pba(&a, const_cast<GDExtensionVariantPtr>(args[0]));
    G.to_pba(&b, const_cast<GDExtensionVariantPtr>(args[1]));
    G.pba_ctor_def(&out, nullptr);
    impl_fog_or_mask(&a, &b, &out);
    G.from_pba(r_ret, &out);
    G.pba_dtor(&out); G.pba_dtor(&b); G.pba_dtor(&a);
    r_err->error = GDEXTENSION_CALL_OK;
}
static void ptrcall_fog_or_mask(void *, GDExtensionClassInstancePtr,
                                const GDExtensionConstTypePtr *args, GDExtensionTypePtr r_ret) {
    impl_fog_or_mask(static_cast<const GdPackedArray *>(args[0]),
                     static_cast<const GdPackedArray *>(args[1]),
                     static_cast<GdPackedArray *>(r_ret));
}

static void call_fog_raster_vacated(void *, GDExtensionClassInstancePtr,
                                    const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                                    GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err) {
    if (argc != 4) { r_err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int64_t width = 0; double cell = 0.0;
    GdPackedArray old_a{}, cur_a{}, out{};
    G.to_int(&width, const_cast<GDExtensionVariantPtr>(args[0]));
    G.to_float(&cell, const_cast<GDExtensionVariantPtr>(args[1]));
    G.to_pf64(&old_a, const_cast<GDExtensionVariantPtr>(args[2]));
    G.to_pf64(&cur_a, const_cast<GDExtensionVariantPtr>(args[3]));
    G.pi32_ctor_def(&out, nullptr);
    impl_fog_raster_vacated(width, cell, &old_a, &cur_a, &out);
    G.from_pi32(r_ret, &out);
    G.pi32_dtor(&out);
    auto d64 = G.get_dtor(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY);
    d64(&cur_a); d64(&old_a);
    r_err->error = GDEXTENSION_CALL_OK;
}
static void ptrcall_fog_raster_vacated(void *, GDExtensionClassInstancePtr,
                                       const GDExtensionConstTypePtr *args, GDExtensionTypePtr r_ret) {
    impl_fog_raster_vacated(*static_cast<const int64_t *>(args[0]),
                            *static_cast<const double *>(args[1]),
                            static_cast<const GdPackedArray *>(args[2]),
                            static_cast<const GdPackedArray *>(args[3]),
                            static_cast<GdPackedArray *>(r_ret));
}

static void call_fog_sync_rgba(void *, GDExtensionClassInstancePtr,
                               const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                               GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err) {
    if (argc != 7) { r_err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    GdPackedArray vn{}, en{}, pv{}, pe{}, rg{};
    int64_t ea = 0; GDExtensionBool init = 0;
    G.to_pba(&vn, const_cast<GDExtensionVariantPtr>(args[0]));
    G.to_pba(&en, const_cast<GDExtensionVariantPtr>(args[1]));
    G.to_pba(&pv, const_cast<GDExtensionVariantPtr>(args[2]));
    G.to_pba(&pe, const_cast<GDExtensionVariantPtr>(args[3]));
    G.to_pba(&rg, const_cast<GDExtensionVariantPtr>(args[4]));
    G.to_int(&ea, const_cast<GDExtensionVariantPtr>(args[5]));
    G.to_bool(&init, const_cast<GDExtensionVariantPtr>(args[6]));
    GdArray ret{};
    G.arr_ctor_def(&ret, nullptr);
    impl_fog_sync_rgba(&vn, &en, &pv, &pe, &rg, ea, init != 0, &ret);
    G.from_arr(r_ret, &ret);
    G.arr_dtor(&ret);
    G.pba_dtor(&rg); G.pba_dtor(&pe); G.pba_dtor(&pv); G.pba_dtor(&en); G.pba_dtor(&vn);
    r_err->error = GDEXTENSION_CALL_OK;
}
static void ptrcall_fog_sync_rgba(void *, GDExtensionClassInstancePtr,
                                  const GDExtensionConstTypePtr *args, GDExtensionTypePtr r_ret) {
    impl_fog_sync_rgba(static_cast<const GdPackedArray *>(args[0]),
                       static_cast<const GdPackedArray *>(args[1]),
                       static_cast<const GdPackedArray *>(args[2]),
                       static_cast<const GdPackedArray *>(args[3]),
                       static_cast<const GdPackedArray *>(args[4]),
                       *static_cast<const int64_t *>(args[5]),
                       *static_cast<const uint8_t *>(args[6]) != 0,
                       static_cast<GdArray *>(r_ret));
}

static void call_path_line_walkable_flat(void *, GDExtensionClassInstancePtr,
                                         const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                                         GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err) {
    if (argc != 8) { r_err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    double ax = 0, ay = 0, bx = 0, by = 0, cell = 0;
    int64_t cols = 0, rows = 0;
    GdPackedArray grid{};
    G.to_float(&ax, const_cast<GDExtensionVariantPtr>(args[0]));
    G.to_float(&ay, const_cast<GDExtensionVariantPtr>(args[1]));
    G.to_float(&bx, const_cast<GDExtensionVariantPtr>(args[2]));
    G.to_float(&by, const_cast<GDExtensionVariantPtr>(args[3]));
    G.to_float(&cell, const_cast<GDExtensionVariantPtr>(args[4]));
    G.to_int(&cols, const_cast<GDExtensionVariantPtr>(args[5]));
    G.to_int(&rows, const_cast<GDExtensionVariantPtr>(args[6]));
    G.to_pf32(&grid, const_cast<GDExtensionVariantPtr>(args[7]));
    GDExtensionBool ok = impl_path_line_walkable_flat(ax, ay, bx, by, cell, cols, rows, &grid) ? 1 : 0;
    G.from_bool(r_ret, &ok);
    G.get_dtor(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY)(&grid);
    r_err->error = GDEXTENSION_CALL_OK;
}
static void ptrcall_path_line_walkable_flat(void *, GDExtensionClassInstancePtr,
                                            const GDExtensionConstTypePtr *args, GDExtensionTypePtr r_ret) {
    bool ok = impl_path_line_walkable_flat(*static_cast<const double *>(args[0]),
                                           *static_cast<const double *>(args[1]),
                                           *static_cast<const double *>(args[2]),
                                           *static_cast<const double *>(args[3]),
                                           *static_cast<const double *>(args[4]),
                                           *static_cast<const int64_t *>(args[5]),
                                           *static_cast<const int64_t *>(args[6]),
                                           static_cast<const GdPackedArray *>(args[7]));
    *static_cast<uint8_t *>(r_ret) = ok ? 1 : 0;
}

static void call_spatial_sync_units(void *, GDExtensionClassInstancePtr,
                                    const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                                    GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err) {
    if (argc != 6) { r_err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    GdPackedArray pos{}, rad{}, sl{}, tm{}, lay{}, fl{};
    G.to_pf32(&pos, const_cast<GDExtensionVariantPtr>(args[0]));
    G.to_pf32(&rad, const_cast<GDExtensionVariantPtr>(args[1]));
    G.to_pi32(&sl, const_cast<GDExtensionVariantPtr>(args[2]));
    G.to_pi32(&tm, const_cast<GDExtensionVariantPtr>(args[3]));
    G.to_pi32(&lay, const_cast<GDExtensionVariantPtr>(args[4]));
    G.to_pi32(&fl, const_cast<GDExtensionVariantPtr>(args[5]));
    impl_spatial_sync_units(&pos, &rad, &sl, &tm, &lay, &fl);
    if (r_ret != nullptr) G.var_nil(r_ret);
    auto df32 = G.get_dtor(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);
    df32(&rad); df32(&pos);
    G.pi32_dtor(&fl); G.pi32_dtor(&lay); G.pi32_dtor(&tm); G.pi32_dtor(&sl);
    r_err->error = GDEXTENSION_CALL_OK;
}
static void ptrcall_spatial_sync_units(void *, GDExtensionClassInstancePtr,
                                       const GDExtensionConstTypePtr *args, GDExtensionTypePtr) {
    impl_spatial_sync_units(static_cast<const GdPackedArray *>(args[0]),
                            static_cast<const GdPackedArray *>(args[1]),
                            static_cast<const GdPackedArray *>(args[2]),
                            static_cast<const GdPackedArray *>(args[3]),
                            static_cast<const GdPackedArray *>(args[4]),
                            static_cast<const GdPackedArray *>(args[5]));
}

static void call_spatial_query_avoidance(void *, GDExtensionClassInstancePtr,
                                         const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                                         GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err) {
    if (argc != 12) { r_err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int64_t self_idx = 0, qmask = 0, oslot = 0, oteam = 0, dom = 0;
    double px = 0, py = 0, dx = 0, dy = 0, rad = 0, look = 0;
    GDExtensionBool check_lane = 0;
    G.to_int(&self_idx, const_cast<GDExtensionVariantPtr>(args[0]));
    G.to_float(&px, const_cast<GDExtensionVariantPtr>(args[1]));
    G.to_float(&py, const_cast<GDExtensionVariantPtr>(args[2]));
    G.to_float(&dx, const_cast<GDExtensionVariantPtr>(args[3]));
    G.to_float(&dy, const_cast<GDExtensionVariantPtr>(args[4]));
    G.to_float(&rad, const_cast<GDExtensionVariantPtr>(args[5]));
    G.to_float(&look, const_cast<GDExtensionVariantPtr>(args[6]));
    G.to_bool(&check_lane, const_cast<GDExtensionVariantPtr>(args[7]));
    G.to_int(&qmask, const_cast<GDExtensionVariantPtr>(args[8]));
    G.to_int(&oslot, const_cast<GDExtensionVariantPtr>(args[9]));
    G.to_int(&oteam, const_cast<GDExtensionVariantPtr>(args[10]));
    G.to_int(&dom, const_cast<GDExtensionVariantPtr>(args[11]));
    GdPackedArray out{};
    G.pi32_ctor_def(&out, nullptr);
    impl_spatial_query_avoidance(self_idx, px, py, dx, dy, rad, look, check_lane != 0,
                                 qmask, oslot, oteam, dom, &out);
    G.from_pi32(r_ret, &out);
    G.pi32_dtor(&out);
    r_err->error = GDEXTENSION_CALL_OK;
}
static void ptrcall_spatial_query_avoidance(void *, GDExtensionClassInstancePtr,
                                            const GDExtensionConstTypePtr *args, GDExtensionTypePtr r_ret) {
    impl_spatial_query_avoidance(*static_cast<const int64_t *>(args[0]),
                                 *static_cast<const double *>(args[1]),
                                 *static_cast<const double *>(args[2]),
                                 *static_cast<const double *>(args[3]),
                                 *static_cast<const double *>(args[4]),
                                 *static_cast<const double *>(args[5]),
                                 *static_cast<const double *>(args[6]),
                                 *static_cast<const uint8_t *>(args[7]) != 0,
                                 *static_cast<const int64_t *>(args[8]),
                                 *static_cast<const int64_t *>(args[9]),
                                 *static_cast<const int64_t *>(args[10]),
                                 *static_cast<const int64_t *>(args[11]),
                                 static_cast<GdPackedArray *>(r_ret));
}

static void call_spatial_update_unit(void *, GDExtensionClassInstancePtr,
                                     const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                                     GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err) {
    if (argc != 4) { r_err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int64_t idx = 0, layer = 0;
    double px = 0.0, py = 0.0;
    G.to_int(&idx, const_cast<GDExtensionVariantPtr>(args[0]));
    G.to_float(&px, const_cast<GDExtensionVariantPtr>(args[1]));
    G.to_float(&py, const_cast<GDExtensionVariantPtr>(args[2]));
    G.to_int(&layer, const_cast<GDExtensionVariantPtr>(args[3]));
    impl_spatial_update_unit(idx, px, py, layer);
    if (r_ret != nullptr) G.var_nil(r_ret);
    r_err->error = GDEXTENSION_CALL_OK;
}
static void ptrcall_spatial_update_unit(void *, GDExtensionClassInstancePtr,
                                        const GDExtensionConstTypePtr *args, GDExtensionTypePtr) {
    impl_spatial_update_unit(*static_cast<const int64_t *>(args[0]),
                             *static_cast<const double *>(args[1]),
                             *static_cast<const double *>(args[2]),
                             *static_cast<const int64_t *>(args[3]));
}

static void call_spatial_query_congestion(void *, GDExtensionClassInstancePtr,
                                          const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                                          GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err) {
    if (argc != 8) { r_err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    int64_t self_idx = 0, oslot = 0, oteam = -1;
    double ox = 0.0, oy = 0.0, dx = 0.0, dy = 0.0, urad = 0.0;
    G.to_int(&self_idx, const_cast<GDExtensionVariantPtr>(args[0]));
    G.to_float(&ox, const_cast<GDExtensionVariantPtr>(args[1]));
    G.to_float(&oy, const_cast<GDExtensionVariantPtr>(args[2]));
    G.to_float(&dx, const_cast<GDExtensionVariantPtr>(args[3]));
    G.to_float(&dy, const_cast<GDExtensionVariantPtr>(args[4]));
    G.to_float(&urad, const_cast<GDExtensionVariantPtr>(args[5]));
    G.to_int(&oslot, const_cast<GDExtensionVariantPtr>(args[6]));
    G.to_int(&oteam, const_cast<GDExtensionVariantPtr>(args[7]));
    GdPackedArray out{};
    G.pi32_ctor_def(&out, nullptr);
    impl_spatial_query_congestion(self_idx, ox, oy, dx, dy, urad, oslot, oteam, &out);
    G.from_pi32(r_ret, &out);
    G.pi32_dtor(&out);
    r_err->error = GDEXTENSION_CALL_OK;
}
static void ptrcall_spatial_query_congestion(void *, GDExtensionClassInstancePtr,
                                             const GDExtensionConstTypePtr *args, GDExtensionTypePtr r_ret) {
    impl_spatial_query_congestion(*static_cast<const int64_t *>(args[0]),
                                  *static_cast<const double *>(args[1]),
                                  *static_cast<const double *>(args[2]),
                                  *static_cast<const double *>(args[3]),
                                  *static_cast<const double *>(args[4]),
                                  *static_cast<const double *>(args[5]),
                                  *static_cast<const int64_t *>(args[6]),
                                  *static_cast<const int64_t *>(args[7]),
                                  static_cast<GdPackedArray *>(r_ret));
}

static void call_spatial_sync_buildings(void *, GDExtensionClassInstancePtr,
                                        const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                                        GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err) {
    if (argc != 5) { r_err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    GdPackedArray pos{}, fp{}, sl{}, tm{}, fl{};
    G.to_pf32(&pos, const_cast<GDExtensionVariantPtr>(args[0]));
    G.to_pf32(&fp, const_cast<GDExtensionVariantPtr>(args[1]));
    G.to_pi32(&sl, const_cast<GDExtensionVariantPtr>(args[2]));
    G.to_pi32(&tm, const_cast<GDExtensionVariantPtr>(args[3]));
    G.to_pi32(&fl, const_cast<GDExtensionVariantPtr>(args[4]));
    impl_spatial_sync_buildings(&pos, &fp, &sl, &tm, &fl);
    if (r_ret != nullptr) G.var_nil(r_ret);
    auto df32 = G.get_dtor(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);
    df32(&fp); df32(&pos);
    G.pi32_dtor(&fl); G.pi32_dtor(&tm); G.pi32_dtor(&sl);
    r_err->error = GDEXTENSION_CALL_OK;
}
static void ptrcall_spatial_sync_buildings(void *, GDExtensionClassInstancePtr,
                                           const GDExtensionConstTypePtr *args, GDExtensionTypePtr) {
    impl_spatial_sync_buildings(static_cast<const GdPackedArray *>(args[0]),
                                static_cast<const GdPackedArray *>(args[1]),
                                static_cast<const GdPackedArray *>(args[2]),
                                static_cast<const GdPackedArray *>(args[3]),
                                static_cast<const GdPackedArray *>(args[4]));
}

static void call_spatial_query_enemies(void *, GDExtensionClassInstancePtr,
                                       const GDExtensionConstVariantPtr *args, GDExtensionInt argc,
                                       GDExtensionVariantPtr r_ret, GDExtensionCallError *r_err) {
    if (argc != 13) { r_err->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; return; }
    double ox = 0.0, oy = 0.0, ur = 0.0, br = 0.0, invc = 0.0, mapsz = 0.0;
    int64_t mslot = 0, mteam = -1, fogw = 0;
    GDExtensionBool sb = 0, sw = 0, ra = 0;
    GdPackedArray vis{}, out{};
    G.to_float(&ox, const_cast<GDExtensionVariantPtr>(args[0]));
    G.to_float(&oy, const_cast<GDExtensionVariantPtr>(args[1]));
    G.to_float(&ur, const_cast<GDExtensionVariantPtr>(args[2]));
    G.to_float(&br, const_cast<GDExtensionVariantPtr>(args[3]));
    G.to_int(&mslot, const_cast<GDExtensionVariantPtr>(args[4]));
    G.to_int(&mteam, const_cast<GDExtensionVariantPtr>(args[5]));
    G.to_bool(&sb, const_cast<GDExtensionVariantPtr>(args[6]));
    G.to_bool(&sw, const_cast<GDExtensionVariantPtr>(args[7]));
    G.to_bool(&ra, const_cast<GDExtensionVariantPtr>(args[8]));
    G.to_pba(&vis, const_cast<GDExtensionVariantPtr>(args[9]));
    G.to_int(&fogw, const_cast<GDExtensionVariantPtr>(args[10]));
    G.to_float(&invc, const_cast<GDExtensionVariantPtr>(args[11]));
    G.to_float(&mapsz, const_cast<GDExtensionVariantPtr>(args[12]));
    G.pi32_ctor_def(&out, nullptr);
    impl_spatial_query_enemies(ox, oy, ur, br, mslot, mteam, sb != 0, sw != 0, ra != 0, &vis, fogw, invc, mapsz, &out);
    G.from_pi32(r_ret, &out);
    G.pi32_dtor(&out);
    G.pba_dtor(&vis);
    r_err->error = GDEXTENSION_CALL_OK;
}
static void ptrcall_spatial_query_enemies(void *, GDExtensionClassInstancePtr,
                                          const GDExtensionConstTypePtr *args, GDExtensionTypePtr r_ret) {
    impl_spatial_query_enemies(*static_cast<const double *>(args[0]),
                               *static_cast<const double *>(args[1]),
                               *static_cast<const double *>(args[2]),
                               *static_cast<const double *>(args[3]),
                               *static_cast<const int64_t *>(args[4]),
                               *static_cast<const int64_t *>(args[5]),
                               *static_cast<const uint8_t *>(args[6]) != 0,
                               *static_cast<const uint8_t *>(args[7]) != 0,
                               *static_cast<const uint8_t *>(args[8]) != 0,
                               static_cast<const GdPackedArray *>(args[9]),
                               *static_cast<const int64_t *>(args[10]),
                               *static_cast<const double *>(args[11]),
                               *static_cast<const double *>(args[12]),
                               static_cast<GdPackedArray *>(r_ret));
}

static void bind_static(const GdStringName &cls, const char *name,
                        GDExtensionClassMethodCall cf, GDExtensionClassMethodPtrCall pf,
                        bool has_ret, GDExtensionVariantType ret_type,
                        const std::vector<GDExtensionVariantType> &arg_types) {
    GdStringName mname = make_sn(name);
    GdStringName empty_sn = make_sn("");
    GdString empty_str{};
    G.str_ctor_def(&empty_str, nullptr);

    GDExtensionPropertyInfo ret_info{};
    ret_info.type = ret_type;
    ret_info.name = &empty_sn;
    ret_info.class_name = &empty_sn;
    ret_info.hint = 0;
    ret_info.hint_string = &empty_str;
    ret_info.usage = 0;

    std::vector<GDExtensionPropertyInfo> ainfo(arg_types.size());
    std::vector<GDExtensionClassMethodArgumentMetadata> ameta(arg_types.size(), GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE);
    std::vector<GdStringName> anames(arg_types.size());
    for (size_t i = 0; i < arg_types.size(); ++i) {
        char buf[16];
        buf[0] = 'a'; buf[1] = static_cast<char>('0' + (i / 10)); buf[2] = static_cast<char>('0' + (i % 10)); buf[3] = '\0';
        anames[i] = make_sn(buf);
        ainfo[i].type = arg_types[i];
        ainfo[i].name = &anames[i];
        ainfo[i].class_name = &empty_sn;
        ainfo[i].hint = 0;
        ainfo[i].hint_string = &empty_str;
        ainfo[i].usage = 0;
    }

    GDExtensionClassMethodInfo mi{};
    mi.name = &mname;
    mi.method_userdata = nullptr;
    mi.call_func = cf;
    mi.ptrcall_func = pf;
    mi.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL;
    mi.has_return_value = has_ret ? 1 : 0;
    mi.return_value_info = has_ret ? &ret_info : nullptr;
    mi.return_value_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
    mi.argument_count = static_cast<uint32_t>(arg_types.size());
    mi.arguments_info = arg_types.empty() ? nullptr : ainfo.data();
    mi.arguments_metadata = arg_types.empty() ? nullptr : ameta.data();
    mi.default_argument_count = 0;
    mi.default_arguments = nullptr;

    G.reg_method(G.library, &cls, &mi);

    for (auto &an : anames) free_sn(an);
    G.str_dtor(&empty_str);
    free_sn(empty_sn);
    free_sn(mname);
}

static GDExtensionObjectPtr create_dummy(void *, GDExtensionBool) {
    GdStringName parent = make_sn("Object");
    GDExtensionObjectPtr obj = G.construct_obj(&parent);
    GdStringName cls = make_sn("IronTideNative");
    G.set_inst(obj, &cls, reinterpret_cast<GDExtensionClassInstancePtr>(1));
    free_sn(cls);
    free_sn(parent);
    return obj;
}

static void free_dummy(void *, GDExtensionClassInstancePtr) {}

static void initialize_level(void *, GDExtensionInitializationLevel level) {
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;

    GdStringName sn_size = make_sn("size");
    GdStringName sn_resize = make_sn("resize");
    GdStringName sn_push = make_sn("push_back");

    G.sn_dtor = G.get_dtor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
    G.str_ctor_def = G.get_ctor(GDEXTENSION_VARIANT_TYPE_STRING, 0);
    G.str_dtor = G.get_dtor(GDEXTENSION_VARIANT_TYPE_STRING);

    G.arr_ctor_def = G.get_ctor(GDEXTENSION_VARIANT_TYPE_ARRAY, 0);
    G.arr_dtor = G.get_dtor(GDEXTENSION_VARIANT_TYPE_ARRAY);
    G.arr_push_back = G.get_builtin(GDEXTENSION_VARIANT_TYPE_ARRAY, &sn_push, 3316032543LL);

    G.pba_ctor_def = G.get_ctor(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, 0);
    G.pba_dtor = G.get_dtor(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
    G.pba_size = G.get_builtin(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, &sn_size, 3173160232LL);
    G.pba_resize = G.get_builtin(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, &sn_resize, 848867239LL);

    G.pi32_ctor_def = G.get_ctor(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY, 0);
    G.pi32_dtor = G.get_dtor(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY);
    G.pi32_size = G.get_builtin(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY, &sn_size, 3173160232LL);
    G.pi32_resize = G.get_builtin(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY, &sn_resize, 848867239LL);

    G.pf32_size = G.get_builtin(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY, &sn_size, 3173160232LL);
    G.pf64_size = G.get_builtin(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY, &sn_size, 3173160232LL);
    G.pv2_size = G.get_builtin(GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY, &sn_size, 3173160232LL);

    G.from_bool = G.var_from_type(GDEXTENSION_VARIANT_TYPE_BOOL);
    G.from_int = G.var_from_type(GDEXTENSION_VARIANT_TYPE_INT);
    G.from_arr = G.var_from_type(GDEXTENSION_VARIANT_TYPE_ARRAY);
    G.from_pba = G.var_from_type(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
    G.from_pi32 = G.var_from_type(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY);

    G.to_bool = G.var_to_type(GDEXTENSION_VARIANT_TYPE_BOOL);
    G.to_int = G.var_to_type(GDEXTENSION_VARIANT_TYPE_INT);
    G.to_float = G.var_to_type(GDEXTENSION_VARIANT_TYPE_FLOAT);
    G.to_pba = G.var_to_type(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
    G.to_pi32 = G.var_to_type(GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY);
    G.to_pf32 = G.var_to_type(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);
    G.to_pf64 = G.var_to_type(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY);
    G.to_pv2 = G.var_to_type(GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY);

    free_sn(sn_push);
    free_sn(sn_resize);
    free_sn(sn_size);

    GdStringName cls = make_sn("IronTideNative");
    GdStringName parent = make_sn("Object");
    GDExtensionClassCreationInfo4 info{};
    info.is_virtual = 0;
    info.is_abstract = 0;
    info.is_exposed = 1;
    info.is_runtime = 0;
    info.create_instance_func = create_dummy;
    info.free_instance_func = free_dummy;
    G.reg_class(G.library, &cls, &parent, &info);

    bind_static(cls, "fog_raster_discs", call_fog_raster_discs, ptrcall_fog_raster_discs,
                true, GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY,
                {GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_FLOAT,
                 GDEXTENSION_VARIANT_TYPE_PACKED_VECTOR2_ARRAY, GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY,
                 GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY});

    bind_static(cls, "fog_or_mask", call_fog_or_mask, ptrcall_fog_or_mask,
                true, GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY,
                {GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY});

    bind_static(cls, "fog_raster_vacated", call_fog_raster_vacated, ptrcall_fog_raster_vacated,
                true, GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY,
                {GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_FLOAT,
                 GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY, GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY});

    bind_static(cls, "fog_sync_rgba", call_fog_sync_rgba, ptrcall_fog_sync_rgba,
                true, GDEXTENSION_VARIANT_TYPE_ARRAY,
                {GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY,
                 GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY,
                 GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, GDEXTENSION_VARIANT_TYPE_INT,
                 GDEXTENSION_VARIANT_TYPE_BOOL});

    bind_static(cls, "path_line_walkable_flat", call_path_line_walkable_flat, ptrcall_path_line_walkable_flat,
                true, GDEXTENSION_VARIANT_TYPE_BOOL,
                {GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_FLOAT,
                 GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_FLOAT,
                 GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_INT,
                 GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY});

    bind_static(cls, "spatial_sync_units", call_spatial_sync_units, ptrcall_spatial_sync_units,
                false, GDEXTENSION_VARIANT_TYPE_NIL,
                {GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY, GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY,
                 GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY, GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY,
                 GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY, GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY});

    bind_static(cls, "spatial_query_avoidance", call_spatial_query_avoidance, ptrcall_spatial_query_avoidance,
                true, GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY,
                {GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_FLOAT,
                 GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_FLOAT,
                 GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_BOOL, GDEXTENSION_VARIANT_TYPE_INT,
                 GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_INT});

    bind_static(cls, "spatial_update_unit", call_spatial_update_unit, ptrcall_spatial_update_unit,
                false, GDEXTENSION_VARIANT_TYPE_NIL,
                {GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_FLOAT,
                 GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_INT});

    bind_static(cls, "spatial_query_congestion", call_spatial_query_congestion, ptrcall_spatial_query_congestion,
                true, GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY,
                {GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_FLOAT,
                 GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_FLOAT,
                 GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_INT});

    bind_static(cls, "spatial_sync_buildings", call_spatial_sync_buildings, ptrcall_spatial_sync_buildings,
                false, GDEXTENSION_VARIANT_TYPE_NIL,
                {GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY, GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY,
                 GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY, GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY,
                 GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY});

    bind_static(cls, "spatial_query_enemies", call_spatial_query_enemies, ptrcall_spatial_query_enemies,
                true, GDEXTENSION_VARIANT_TYPE_PACKED_INT32_ARRAY,
                {GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_FLOAT,
                 GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_INT, GDEXTENSION_VARIANT_TYPE_INT,
                 GDEXTENSION_VARIANT_TYPE_BOOL, GDEXTENSION_VARIANT_TYPE_BOOL, GDEXTENSION_VARIANT_TYPE_BOOL,
                 GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, GDEXTENSION_VARIANT_TYPE_INT,
                 GDEXTENSION_VARIANT_TYPE_FLOAT, GDEXTENSION_VARIANT_TYPE_FLOAT});

    free_sn(parent);
    free_sn(cls);
}

static void deinitialize_level(void *, GDExtensionInitializationLevel) {}

} // namespace

extern "C" {
__declspec(dllexport) GDExtensionBool irontide_native_init(
    GDExtensionInterfaceGetProcAddress p_get_proc_address,
    GDExtensionClassLibraryPtr p_library,
    GDExtensionInitialization *r_initialization) {

    G.get_proc = p_get_proc_address;
    G.library = p_library;

    #define LOAD_PROC(field, type, name) G.field = reinterpret_cast<type>(p_get_proc_address(name))
    LOAD_PROC(sn_new, GDExtensionInterfaceStringNameNewWithUtf8Chars, "string_name_new_with_utf8_chars");
    LOAD_PROC(var_nil, GDExtensionInterfaceVariantNewNil, "variant_new_nil");
    LOAD_PROC(var_destroy, GDExtensionInterfaceVariantDestroy, "variant_destroy");
    LOAD_PROC(get_ctor, GDExtensionInterfaceVariantGetPtrConstructor, "variant_get_ptr_constructor");
    LOAD_PROC(get_dtor, GDExtensionInterfaceVariantGetPtrDestructor, "variant_get_ptr_destructor");
    LOAD_PROC(get_builtin, GDExtensionInterfaceVariantGetPtrBuiltinMethod, "variant_get_ptr_builtin_method");
    LOAD_PROC(var_from_type, GDExtensionInterfaceGetVariantFromTypeConstructor, "get_variant_from_type_constructor");
    LOAD_PROC(var_to_type, GDExtensionInterfaceGetVariantToTypeConstructor, "get_variant_to_type_constructor");

    LOAD_PROC(pba_idx, GDExtensionInterfacePackedByteArrayOperatorIndex, "packed_byte_array_operator_index");
    LOAD_PROC(pba_idx_c, GDExtensionInterfacePackedByteArrayOperatorIndexConst, "packed_byte_array_operator_index_const");
    LOAD_PROC(pi32_idx, GDExtensionInterfacePackedInt32ArrayOperatorIndex, "packed_int32_array_operator_index");
    LOAD_PROC(pi32_idx_c, GDExtensionInterfacePackedInt32ArrayOperatorIndexConst, "packed_int32_array_operator_index_const");
    LOAD_PROC(pf32_idx, GDExtensionInterfacePackedFloat32ArrayOperatorIndex, "packed_float32_array_operator_index");
    LOAD_PROC(pf32_idx_c, GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst, "packed_float32_array_operator_index_const");
    LOAD_PROC(pf64_idx_c, GDExtensionInterfacePackedFloat64ArrayOperatorIndexConst, "packed_float64_array_operator_index_const");
    LOAD_PROC(pv2_idx_c, GDExtensionInterfacePackedVector2ArrayOperatorIndexConst, "packed_vector2_array_operator_index_const");

    LOAD_PROC(reg_class, GDExtensionInterfaceClassdbRegisterExtensionClass4, "classdb_register_extension_class4");
    LOAD_PROC(reg_method, GDExtensionInterfaceClassdbRegisterExtensionClassMethod, "classdb_register_extension_class_method");
    LOAD_PROC(construct_obj, GDExtensionInterfaceClassdbConstructObject2, "classdb_construct_object2");
    LOAD_PROC(set_inst, GDExtensionInterfaceObjectSetInstance, "object_set_instance");
    #undef LOAD_PROC

    r_initialization->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    r_initialization->userdata = nullptr;
    r_initialization->initialize = initialize_level;
    r_initialization->deinitialize = deinitialize_level;
    return 1;
}
}
