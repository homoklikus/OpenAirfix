// This is a generated file! Please edit source .ksy file and use kaitai-struct-compiler to rebuild

#include "gt_image.h"
#include "kaitai/exceptions.h"
const std::set<gt_image_t::gt_fmt_t> gt_image_t::_values_gt_fmt_t{
    gt_image_t::GT_FMT_NONE,
    gt_image_t::GT_FMT_P4,
    gt_image_t::GT_FMT_AP44,
    gt_image_t::GT_FMT_P8,
    gt_image_t::GT_FMT_AP88,
    gt_image_t::GT_FMT_RGB565,
    gt_image_t::GT_FMT_ARGB4444,
    gt_image_t::GT_FMT_RGB888,
    gt_image_t::GT_FMT_ARGB8888,
    gt_image_t::GT_FMT_RGB332,
    gt_image_t::GT_FMT_RGB555,
    gt_image_t::GT_FMT_ARGB1555,
    gt_image_t::GT_FMT_ARGB8332,
    gt_image_t::GT_FMT_DXT1,
    gt_image_t::GT_FMT_DXT2,
    gt_image_t::GT_FMT_DXT3,
    gt_image_t::GT_FMT_DXT4,
    gt_image_t::GT_FMT_DXT5,
    gt_image_t::GT_FMT_BGR565,
    gt_image_t::GT_FMT_BGRA4444,
    gt_image_t::GT_FMT_BGR888,
    gt_image_t::GT_FMT_BGRA8888,
    gt_image_t::GT_FMT_BGR233,
    gt_image_t::GT_FMT_BGR555,
    gt_image_t::GT_FMT_BGRA5551,
    gt_image_t::GT_FMT_BGRA2338,
    gt_image_t::GT_FMT_ABGR444,
    gt_image_t::GT_FMT_ABGR888,
    gt_image_t::GT_FMT_ABGR1555,
    gt_image_t::GT_FMT_ABGR8233,
    gt_image_t::GT_FMT_RGBA4444,
    gt_image_t::GT_FMT_RGBA8888,
    gt_image_t::GT_FMT_RGBA5551,
    gt_image_t::GT_FMT_RGBA3328,
    gt_image_t::GT_FMT_ARGB4565,
    gt_image_t::GT_FMT_XRGB8888,
    gt_image_t::GT_FMT_ALPHA,
    gt_image_t::GT_FMT_A8,
};
bool gt_image_t::_is_defined_gt_fmt_t(gt_image_t::gt_fmt_t v) {
    return gt_image_t::_values_gt_fmt_t.find(v) != gt_image_t::_values_gt_fmt_t.end();
}

gt_image_t::gt_image_t(kaitai::kstream* p__io, kaitai::kstruct* p__parent, gt_image_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root ? p__root : this;
    m_chunks = nullptr;
    _read();
}

void gt_image_t::_read() {
    m_magic = m__io->read_bytes(4);
    if (!(m_magic == std::string("\x47\x74\x49\x6D", 4))) {
        throw kaitai::validation_not_equal_error<std::string>(std::string("\x47\x74\x49\x6D", 4), m_magic, m__io, std::string("/seq/0"));
    }
    m_version = m__io->read_u4le();
    m_chunks = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_chunks->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

gt_image_t::~gt_image_t() {
    _clean_up();
}

void gt_image_t::_clean_up() {
}

gt_image_t::chunk_t::chunk_t(kaitai::kstream* p__io, gt_image_t* p__parent, gt_image_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m__io__raw_data = nullptr;
    _read();
}

void gt_image_t::chunk_t::_read() {
    m_tag = kaitai::kstream::bytes_to_str(m__io->read_bytes(4), "ASCII");
    m_size = m__io->read_u4le();
    n_data = true;
    {
        std::string on = tag();
        if (on == std::string("Imag")) {
            n_data = false;
            m__raw_data = m__io->read_bytes(((size() > _io()->size() - _io()->pos()) ? (_io()->size() - _io()->pos()) : (size())));
            m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
            m_data = std::unique_ptr<imag_t>(new imag_t(m__io__raw_data.get(), this, m__root));
        }
        else {
            m__raw_data = m__io->read_bytes(((size() > _io()->size() - _io()->pos()) ? (_io()->size() - _io()->pos()) : (size())));
        }
    }
}

gt_image_t::chunk_t::~chunk_t() {
    _clean_up();
}

void gt_image_t::chunk_t::_clean_up() {
    if (!n_data) {
    }
}

gt_image_t::imag_t::imag_t(kaitai::kstream* p__io, gt_image_t::chunk_t* p__parent, gt_image_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_palette = nullptr;
    m_mipmaps = nullptr;
    m_format_info = nullptr;
    f_format_info = false;
    _read();
}

void gt_image_t::imag_t::_read() {
    m_format = static_cast<gt_image_t::gt_fmt_t>(m__io->read_u4le());
    m_width = m__io->read_u4le();
    m_height = m__io->read_u4le();
    m_palette_size = m__io->read_u4le();
    m_mipmap_levels = m__io->read_u4le();
    m_palette = std::unique_ptr<std::vector<uint32_t>>(new std::vector<uint32_t>());
    const int l_palette = palette_size();
    for (int i = 0; i < l_palette; i++) {
        m_palette->push_back(std::move(m__io->read_u4le()));
    }
    m_mipmaps = std::unique_ptr<std::vector<std::unique_ptr<mipmap_level_t>>>(new std::vector<std::unique_ptr<mipmap_level_t>>());
    const int l_mipmaps = mipmap_levels();
    for (int i = 0; i < l_mipmaps; i++) {
        m_mipmaps->push_back(std::move(std::unique_ptr<mipmap_level_t>(new mipmap_level_t(i, m__io, this, m__root))));
    }
}

gt_image_t::imag_t::~imag_t() {
    _clean_up();
}

void gt_image_t::imag_t::_clean_up() {
    if (f_format_info) {
    }
}

gt_image_t::imag_t::format_info_t::format_info_t(gt_fmt_t p_format, kaitai::kstream* p__io, gt_image_t::imag_t* p__parent, gt_image_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_format = p_format;
    f_pixel_size = false;
    _read();
}

void gt_image_t::imag_t::format_info_t::_read() {
}

gt_image_t::imag_t::format_info_t::~format_info_t() {
    _clean_up();
}

void gt_image_t::imag_t::format_info_t::_clean_up() {
}

int32_t gt_image_t::imag_t::format_info_t::pixel_size() {
    if (f_pixel_size)
        return m_pixel_size;
    f_pixel_size = true;
    m_pixel_size = ((format() == gt_image_t::GT_FMT_NONE) ? (0) : (((format() == gt_image_t::GT_FMT_P4) ? (0) : (((format() == gt_image_t::GT_FMT_AP44) ? (1) : (((format() == gt_image_t::GT_FMT_P8) ? (1) : (((format() == gt_image_t::GT_FMT_AP88) ? (2) : (((format() == gt_image_t::GT_FMT_RGB565) ? (2) : (((format() == gt_image_t::GT_FMT_ARGB4444) ? (2) : (((format() == gt_image_t::GT_FMT_RGB888) ? (3) : (((format() == gt_image_t::GT_FMT_ARGB8888) ? (4) : (((format() == gt_image_t::GT_FMT_RGB332) ? (1) : (((format() == gt_image_t::GT_FMT_RGB555) ? (2) : (((format() == gt_image_t::GT_FMT_ARGB1555) ? (2) : (((format() == gt_image_t::GT_FMT_ARGB8332) ? (2) : (((format() == gt_image_t::GT_FMT_DXT1) ? (0) : (((format() == gt_image_t::GT_FMT_DXT2) ? (0) : (((format() == gt_image_t::GT_FMT_DXT3) ? (0) : (((format() == gt_image_t::GT_FMT_DXT4) ? (0) : (((format() == gt_image_t::GT_FMT_DXT5) ? (0) : (((format() == gt_image_t::GT_FMT_BGR565) ? (2) : (((format() == gt_image_t::GT_FMT_BGRA4444) ? (2) : (((format() == gt_image_t::GT_FMT_BGR888) ? (3) : (((format() == gt_image_t::GT_FMT_BGRA8888) ? (4) : (((format() == gt_image_t::GT_FMT_BGR233) ? (1) : (((format() == gt_image_t::GT_FMT_BGR555) ? (2) : (((format() == gt_image_t::GT_FMT_BGRA5551) ? (2) : (((format() == gt_image_t::GT_FMT_BGRA2338) ? (2) : (((format() == gt_image_t::GT_FMT_ABGR444) ? (2) : (((format() == gt_image_t::GT_FMT_ABGR888) ? (4) : (((format() == gt_image_t::GT_FMT_ABGR1555) ? (2) : (((format() == gt_image_t::GT_FMT_ABGR8233) ? (2) : (((format() == gt_image_t::GT_FMT_RGBA4444) ? (2) : (((format() == gt_image_t::GT_FMT_RGBA8888) ? (4) : (((format() == gt_image_t::GT_FMT_RGBA5551) ? (2) : (((format() == gt_image_t::GT_FMT_RGBA3328) ? (2) : (((format() == gt_image_t::GT_FMT_ARGB4565) ? (4) : (((format() == gt_image_t::GT_FMT_XRGB8888) ? (4) : (((format() == gt_image_t::GT_FMT_ALPHA) ? (0) : (((format() == gt_image_t::GT_FMT_A8) ? (1) : (-1))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))))));
    return m_pixel_size;
}

gt_image_t::imag_t::mipmap_level_t::mipmap_level_t(uint32_t p_level, kaitai::kstream* p__io, gt_image_t::imag_t* p__parent, gt_image_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_level = p_level;
    f_height = false;
    f_size = false;
    f_width = false;
    _read();
}

void gt_image_t::imag_t::mipmap_level_t::_read() {
    m_data = m__io->read_bytes(size());
}

gt_image_t::imag_t::mipmap_level_t::~mipmap_level_t() {
    _clean_up();
}

void gt_image_t::imag_t::mipmap_level_t::_clean_up() {
}

int32_t gt_image_t::imag_t::mipmap_level_t::height() {
    if (f_height)
        return m_height;
    f_height = true;
    m_height = _parent()->height() >> level();
    return m_height;
}

int32_t gt_image_t::imag_t::mipmap_level_t::size() {
    if (f_size)
        return m_size;
    f_size = true;
    m_size = (_parent()->width() * _parent()->height()) * _parent()->format_info()->pixel_size() >> level() * 2;
    return m_size;
}

int32_t gt_image_t::imag_t::mipmap_level_t::width() {
    if (f_width)
        return m_width;
    f_width = true;
    m_width = _parent()->width() >> level();
    return m_width;
}

gt_image_t::imag_t::format_info_t* gt_image_t::imag_t::format_info() {
    if (f_format_info)
        return m_format_info.get();
    f_format_info = true;
    m_format_info = std::unique_ptr<format_info_t>(new format_info_t(format(), m__io, this, m__root));
    return m_format_info.get();
}
