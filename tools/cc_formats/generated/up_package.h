#pragma once

// This is a generated file! Please edit source .ksy file and use kaitai-struct-compiler to rebuild

class up_package_t;

#include "kaitai/kaitaistruct.h"
#include <stdint.h>
#include <memory>
#include <vector>

#if KAITAI_STRUCT_VERSION < 11000L
#error "Incompatible Kaitai Struct C++/STL API: version 0.11 or later is required"
#endif

class up_package_t : public kaitai::kstruct {

public:
    class header_t;
    class up_hash_entry_t;

    up_package_t(kaitai::kstream* p__io, kaitai::kstruct* p__parent = nullptr, up_package_t* p__root = nullptr);

private:
    void _read();
    void _clean_up();

public:
    ~up_package_t();

    class header_t : public kaitai::kstruct {

    public:
        class block_t;
        class empty_t;

        header_t(kaitai::kstream* p__io, up_package_t* p__parent = nullptr, up_package_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~header_t();

        class block_t : public kaitai::kstruct {

        public:

            block_t(kaitai::kstream* p__io, up_package_t::header_t* p__parent = nullptr, up_package_t* p__root = nullptr);

        private:
            void _read();
            void _clean_up();

        public:
            ~block_t();

        private:
            bool f_data;
            std::unique_ptr<empty_t> m_data;

        public:
            empty_t* data();

        private:
            uint32_t m_size;
            uint32_t m_pos;
            up_package_t* m__root;
            up_package_t::header_t* m__parent;
            std::string m__raw_data;
            std::unique_ptr<kaitai::kstream> m__io__raw_data;

        public:
            uint32_t size() const { return m_size; }
            uint32_t pos() const { return m_pos; }
            up_package_t* _root() const { return m__root; }
            up_package_t::header_t* _parent() const { return m__parent; }
            std::string _raw_data() const { return m__raw_data; }
            kaitai::kstream* _io__raw_data() const { return m__io__raw_data.get(); }
        };

        class empty_t : public kaitai::kstruct {

        public:

            empty_t(kaitai::kstream* p__io, up_package_t::header_t::block_t* p__parent = nullptr, up_package_t* p__root = nullptr);

        private:
            void _read();
            void _clean_up();

        public:
            ~empty_t();

        private:
            up_package_t* m__root;
            up_package_t::header_t::block_t* m__parent;

        public:
            up_package_t* _root() const { return m__root; }
            up_package_t::header_t::block_t* _parent() const { return m__parent; }
        };

    private:
        std::string m_magic;
        uint32_t m_version;
        std::unique_ptr<block_t> m_dirs;
        std::unique_ptr<block_t> m_strings;
        std::unique_ptr<block_t> m_files;
        up_package_t* m__root;
        up_package_t* m__parent;

    public:
        std::string magic() const { return m_magic; }
        uint32_t version() const { return m_version; }
        block_t* dirs() const { return m_dirs.get(); }
        block_t* strings() const { return m_strings.get(); }
        block_t* files() const { return m_files.get(); }
        up_package_t* _root() const { return m__root; }
        up_package_t* _parent() const { return m__parent; }
    };

    class up_hash_entry_t : public kaitai::kstruct {

    public:
        class dir_t;
        class file_t;
        class string_t;

        up_hash_entry_t(kaitai::kstream* p__io, kaitai::kstruct* p__parent = nullptr, up_package_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~up_hash_entry_t();

        class dir_t : public kaitai::kstruct {

        public:

            dir_t(kaitai::kstream* p__io, up_package_t* p__parent = nullptr, up_package_t* p__root = nullptr);

        private:
            void _read();
            void _clean_up();

        public:
            ~dir_t();

        private:
            bool f_files;
            std::unique_ptr<std::vector<std::unique_ptr<file_t>>> m_files;

        public:
            std::vector<std::unique_ptr<file_t>>* files();

        private:
            bool f_path;
            std::string m_path;

        public:
            std::string path();

        private:
            std::unique_ptr<up_hash_entry_t> m_entry;
            up_package_t* m__root;
            up_package_t* m__parent;

        public:
            up_hash_entry_t* entry() const { return m_entry.get(); }
            up_package_t* _root() const { return m__root; }
            up_package_t* _parent() const { return m__parent; }
        };

        class file_t : public kaitai::kstruct {

        public:

            file_t(kaitai::kstream* p__io, up_package_t::up_hash_entry_t::dir_t* p__parent = nullptr, up_package_t* p__root = nullptr);

        private:
            void _read();
            void _clean_up();

        public:
            ~file_t();

        private:
            bool f_data;
            std::string m_data;

        public:
            std::string data();

        private:
            bool f_path;
            std::string m_path;

        public:
            std::string path();

        private:
            std::unique_ptr<up_hash_entry_t> m_entry;
            up_package_t* m__root;
            up_package_t::up_hash_entry_t::dir_t* m__parent;

        public:
            up_hash_entry_t* entry() const { return m_entry.get(); }
            up_package_t* _root() const { return m__root; }
            up_package_t::up_hash_entry_t::dir_t* _parent() const { return m__parent; }
        };

        class string_t : public kaitai::kstruct {

        public:

            string_t(kaitai::kstream* p__io, up_package_t::up_hash_entry_t* p__parent = nullptr, up_package_t* p__root = nullptr);

        private:
            void _read();
            void _clean_up();

        public:
            ~string_t();

        private:
            bool f_value;
            std::string m_value;

        public:
            std::string value();

        private:
            uint32_t m_offset;
            up_package_t* m__root;
            up_package_t::up_hash_entry_t* m__parent;

        public:
            uint32_t offset() const { return m_offset; }
            up_package_t* _root() const { return m__root; }
            up_package_t::up_hash_entry_t* _parent() const { return m__parent; }
        };

    private:
        uint32_t m_name_hash;
        std::unique_ptr<string_t> m_name;
        uint32_t m_is_compressed;
        uint32_t m_size;
        uint32_t m_size_compressed;
        uint32_t m_offset;
        up_package_t* m__root;
        kaitai::kstruct* m__parent;

    public:
        uint32_t name_hash() const { return m_name_hash; }
        string_t* name() const { return m_name.get(); }
        uint32_t is_compressed() const { return m_is_compressed; }
        uint32_t size() const { return m_size; }
        uint32_t size_compressed() const { return m_size_compressed; }
        uint32_t offset() const { return m_offset; }
        up_package_t* _root() const { return m__root; }
        kaitai::kstruct* _parent() const { return m__parent; }
    };

private:
    bool f_dirs;
    std::unique_ptr<std::vector<std::unique_ptr<up_hash_entry_t::dir_t>>> m_dirs;

public:
    std::vector<std::unique_ptr<up_hash_entry_t::dir_t>>* dirs();

private:
    std::unique_ptr<header_t> m_header;
    up_package_t* m__root;
    kaitai::kstruct* m__parent;

public:
    header_t* header() const { return m_header.get(); }
    up_package_t* _root() const { return m__root; }
    kaitai::kstruct* _parent() const { return m__parent; }
};
