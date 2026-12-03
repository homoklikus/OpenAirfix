#include "openairfix/formats/gt_image.hpp"

#include <stdexcept>

#include <kaitai/kaitaistream.h>
#include "gt_image.h"

namespace oa::formats {
namespace {

template <typename F>
void for_each_imag(std::span<const uint8_t> data, F&& fn) {
    std::string buf(reinterpret_cast<const char*>(data.data()), data.size());
    kaitai::kstream ks(buf);
    gt_image_t gti(&ks);
    for (const auto& ch : *gti.chunks()) {
        if (ch->tag() != "Imag") continue;
        fn(static_cast<gt_image_t::imag_t*>(ch->data()));
    }
}

} // namespace

std::vector<GtImageInfo> gti_list_images(std::span<const uint8_t> data) {
    std::vector<GtImageInfo> out;
    for_each_imag(data, [&](gt_image_t::imag_t* im) {
        out.push_back({static_cast<uint32_t>(im->format()), im->width(), im->height(),
                       im->palette_size(), im->mipmap_levels()});
    });
    return out;
}

RgbaImage gti_decode(std::span<const uint8_t> data, GtiVariant variant) {
    RgbaImage best;
    int best_rank = 0;  // 2 = argb8888, 1 = rgb888
    for_each_imag(data, [&](gt_image_t::imag_t* im) {
        const auto fmt = im->format();
        const bool alpha = fmt == gt_image_t::GT_FMT_ARGB8888, opaque = fmt == gt_image_t::GT_FMT_RGB888;
        if (!alpha && !opaque) return;
        const int rank = (variant == GtiVariant::PreferAlpha) == alpha ? 2 : 1;
        if (rank <= best_rank || im->mipmaps()->empty()) return;
        const uint32_t w = im->width(), h = im->height();
        const std::string px = im->mipmaps()->at(0)->data();
        const size_t bpp = alpha ? 4 : 3;
        if (px.size() < size_t(w) * h * bpp) throw std::runtime_error("gti: za mało danych pikseli");
        RgbaImage img;
        img.width = w; img.height = h;
        img.source_format = alpha ? "argb8888" : "rgb888";
        img.rgba.resize(size_t(w) * h * 4);
        for (size_t i = 0; i < size_t(w) * h; ++i) {
            const auto* s = reinterpret_cast<const uint8_t*>(px.data()) + i * bpp;
            uint8_t* d = img.rgba.data() + i * 4;
            if (bpp == 4) { d[0] = s[2]; d[1] = s[1]; d[2] = s[0]; d[3] = s[3]; }  // argb8888: bajty B,G,R,A
            else          { d[0] = s[0]; d[1] = s[1]; d[2] = s[2]; d[3] = 255;  }  // rgb888 (Airfix): bajty R,G,B
            if (d[3] != 255) { img.has_alpha = true; if (d[3] != 0) img.alpha_binary = false; }
        }
        best = std::move(img);
        best_rank = rank;
    });
    if (best_rank == 0) throw std::runtime_error("gti: brak wariantu truecolor (rgb888/argb8888)");
    return best;
}

} // namespace oa::formats
