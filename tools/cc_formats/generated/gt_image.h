#pragma once

// This is a generated file! Please edit source .ksy file and use kaitai-struct-compiler to rebuild

class gt_image_t;

#include "kaitai/kaitaistruct.h"
#include <stdint.h>
#include <memory>
#include <set>
#include <vector>

#if KAITAI_STRUCT_VERSION < 11000L
#error "Incompatible Kaitai Struct C++/STL API: version 0.11 or later is required"
#endif

class gt_image_t : public kaitai::kstruct {

public:
    class chunk_t;
    class imag_t;

    enum gt_fmt_t {
        GT_FMT_NONE = 0,
        GT_FMT_P4 = 1,
        GT_FMT_AP44 = 2,
        GT_FMT_P8 = 3,
        GT_FMT_AP88 = 4,
        GT_FMT_RGB565 = 5,
        GT_FMT_ARGB4444 = 6,
        GT_FMT_RGB888 = 7,
        GT_FMT_ARGB8888 = 8,
        GT_FMT_RGB332 = 9,
        GT_FMT_RGB555 = 10,
        GT_FMT_ARGB1555 = 11,
        GT_FMT_ARGB8332 = 12,
        GT_FMT_DXT1 = 13,
        GT_FMT_DXT2 = 15,
        GT_FMT_DXT3 = 16,
        GT_FMT_DXT4 = 17,
        GT_FMT_DXT5 = 18,
        GT_FMT_BGR565 = 19,
        GT_FMT_BGRA4444 = 20,
        GT_FMT_BGR888 = 21,
        GT_FMT_BGRA8888 = 22,
        GT_FMT_BGR233 = 23,
        GT_FMT_BGR555 = 24,
        GT_FMT_BGRA5551 = 25,
        GT_FMT_BGRA2338 = 26,
        GT_FMT_ABGR444 = 27,
        GT_FMT_ABGR888 = 28,
        GT_FMT_ABGR1555 = 29,
        GT_FMT_ABGR8233 = 31,
        GT_FMT_RGBA4444 = 32,
        GT_FMT_RGBA8888 = 33,
        GT_FMT_RGBA5551 = 34,
        GT_FMT_RGBA3328 = 35,
        GT_FMT_ARGB4565 = 36,
        GT_FMT_XRGB8888 = 37,
        GT_FMT_ALPHA = 38,
        GT_FMT_A8 = 39
    };
    static bool _is_defined_gt_fmt_t(gt_fmt_t v);

private:
    static const std::set<gt_fmt_t> _values_gt_fmt_t;

public:

    gt_image_t(kaitai::kstream* p__io, kaitai::kstruct* p__parent = nullptr, gt_image_t* p__root = nullptr);

private:
    void _read();
    void _clean_up();

public:
    ~gt_image_t();

    class chunk_t : public kaitai::kstruct {

    public:

        chunk_t(kaitai::kstream* p__io, gt_image_t* p__parent = nullptr, gt_image_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~chunk_t();

    private:
        std::string m_tag;
        uint32_t m_size;
        std::unique_ptr<imag_t> m_data;
        bool n_data;

    public:
        bool _is_null_data() { data(); return n_data; };

    private:
        gt_image_t* m__root;
        gt_image_t* m__parent;
        std::string m__raw_data;
        std::unique_ptr<kaitai::kstream> m__io__raw_data;

    public:
        std::string tag() const { return m_tag; }
        uint32_t size() const { return m_size; }
        imag_t* data() const { return m_data.get(); }
        gt_image_t* _root() const { return m__root; }
        gt_image_t* _parent() const { return m__parent; }
        std::string _raw_data() const { return m__raw_data; }
        kaitai::kstream* _io__raw_data() const { return m__io__raw_data.get(); }
    };

    class imag_t : public kaitai::kstruct {

    public:
        class format_info_t;
        class mipmap_level_t;

        imag_t(kaitai::kstream* p__io, gt_image_t::chunk_t* p__parent = nullptr, gt_image_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~imag_t();

        class format_info_t : public kaitai::kstruct {

        public:

            format_info_t(gt_fmt_t p_format, kaitai::kstream* p__io, gt_image_t::imag_t* p__parent = nullptr, gt_image_t* p__root = nullptr);

        private:
            void _read();
            void _clean_up();

        public:
            ~format_info_t();

        private:
            bool f_pixel_size;
            int32_t m_pixel_size;

        public:
            int32_t pixel_size();

        private:
            gt_fmt_t m_format;
            gt_image_t* m__root;
            gt_image_t::imag_t* m__parent;

        public:
            gt_fmt_t format() const { return m_format; }
            gt_image_t* _root() const { return m__root; }
            gt_image_t::imag_t* _parent() const { return m__parent; }
        };

        class mipmap_level_t : public kaitai::kstruct {

        public:

            mipmap_level_t(uint32_t p_level, kaitai::kstream* p__io, gt_image_t::imag_t* p__parent = nullptr, gt_image_t* p__root = nullptr);

        private:
            void _read();
            void _clean_up();

        public:
            ~mipmap_level_t();

        private:
            bool f_height;
            int32_t m_height;

        public:
            int32_t height();

        private:
            bool f_size;
            int32_t m_size;

        public:
            int32_t size();

        private:
            bool f_width;
            int32_t m_width;

        public:
            int32_t width();

        private:
            std::string m_data;
            uint32_t m_level;
            gt_image_t* m__root;
            gt_image_t::imag_t* m__parent;

        public:
            std::string data() const { return m_data; }
            uint32_t level() const { return m_level; }
            gt_image_t* _root() const { return m__root; }
            gt_image_t::imag_t* _parent() const { return m__parent; }
        };

    private:
        bool f_format_info;
        std::unique_ptr<format_info_t> m_format_info;

    public:
        format_info_t* format_info();

    private:
        gt_fmt_t m_format;
        uint32_t m_width;
        uint32_t m_height;
        uint32_t m_palette_size;
        uint32_t m_mipmap_levels;
        std::unique_ptr<std::vector<uint32_t>> m_palette;
        std::unique_ptr<std::vector<std::unique_ptr<mipmap_level_t>>> m_mipmaps;
        gt_image_t* m__root;
        gt_image_t::chunk_t* m__parent;

    public:
        gt_fmt_t format() const { return m_format; }
        uint32_t width() const { return m_width; }
        uint32_t height() const { return m_height; }
        uint32_t palette_size() const { return m_palette_size; }
        uint32_t mipmap_levels() const { return m_mipmap_levels; }
        std::vector<uint32_t>* palette() const { return m_palette.get(); }
        std::vector<std::unique_ptr<mipmap_level_t>>* mipmaps() const { return m_mipmaps.get(); }
        gt_image_t* _root() const { return m__root; }
        gt_image_t::chunk_t* _parent() const { return m__parent; }
    };

private:
    std::string m_magic;
    uint32_t m_version;
    std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_chunks;
    gt_image_t* m__root;
    kaitai::kstruct* m__parent;

public:
    std::string magic() const { return m_magic; }
    uint32_t version() const { return m_version; }
    std::vector<std::unique_ptr<chunk_t>>* chunks() const { return m_chunks.get(); }
    gt_image_t* _root() const { return m__root; }
    kaitai::kstruct* _parent() const { return m__parent; }
};
