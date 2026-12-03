// This is a generated file! Please edit source .ksy file and use kaitai-struct-compiler to rebuild

#include "up_package.h"
#include "kaitai/exceptions.h"

up_package_t::up_package_t(kaitai::kstream* p__io, kaitai::kstruct* p__parent, up_package_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root ? p__root : this;
    m_header = nullptr;
    m_dirs = nullptr;
    f_dirs = false;
    _read();
}

void up_package_t::_read() {
    m_header = std::unique_ptr<header_t>(new header_t(m__io, this, m__root));
}

up_package_t::~up_package_t() {
    _clean_up();
}

void up_package_t::_clean_up() {
    if (f_dirs) {
    }
}

up_package_t::header_t::header_t(kaitai::kstream* p__io, up_package_t* p__parent, up_package_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_dirs = nullptr;
    m_strings = nullptr;
    m_files = nullptr;
    _read();
}

void up_package_t::header_t::_read() {
    m_magic = m__io->read_bytes(4);
    if (!(m_magic == std::string("\x55\x44\x53\x50", 4))) {
        throw kaitai::validation_not_equal_error<std::string>(std::string("\x55\x44\x53\x50", 4), m_magic, m__io, std::string("/types/header/seq/0"));
    }
    m_version = m__io->read_u4le();
    m_dirs = std::unique_ptr<block_t>(new block_t(m__io, this, m__root));
    m_strings = std::unique_ptr<block_t>(new block_t(m__io, this, m__root));
    m_files = std::unique_ptr<block_t>(new block_t(m__io, this, m__root));
}

up_package_t::header_t::~header_t() {
    _clean_up();
}

void up_package_t::header_t::_clean_up() {
}

up_package_t::header_t::block_t::block_t(kaitai::kstream* p__io, up_package_t::header_t* p__parent, up_package_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_data = nullptr;
    m__io__raw_data = nullptr;
    f_data = false;
    _read();
}

void up_package_t::header_t::block_t::_read() {
    m_size = m__io->read_u4le();
    m_pos = m__io->read_u4le();
}

up_package_t::header_t::block_t::~block_t() {
    _clean_up();
}

void up_package_t::header_t::block_t::_clean_up() {
    if (f_data) {
    }
}

up_package_t::header_t::empty_t* up_package_t::header_t::block_t::data() {
    if (f_data)
        return m_data.get();
    f_data = true;
    std::streampos _pos = m__io->pos();
    m__io->seek(pos());
    m__raw_data = m__io->read_bytes(size());
    m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
    m_data = std::unique_ptr<empty_t>(new empty_t(m__io__raw_data.get(), this, m__root));
    m__io->seek(_pos);
    return m_data.get();
}

up_package_t::header_t::empty_t::empty_t(kaitai::kstream* p__io, up_package_t::header_t::block_t* p__parent, up_package_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void up_package_t::header_t::empty_t::_read() {
}

up_package_t::header_t::empty_t::~empty_t() {
    _clean_up();
}

void up_package_t::header_t::empty_t::_clean_up() {
}

up_package_t::up_hash_entry_t::up_hash_entry_t(kaitai::kstream* p__io, kaitai::kstruct* p__parent, up_package_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_name = nullptr;
    _read();
}

void up_package_t::up_hash_entry_t::_read() {
    m_name_hash = m__io->read_u4le();
    m_name = std::unique_ptr<string_t>(new string_t(m__io, this, m__root));
    m_is_compressed = m__io->read_u4le();
    m_size = m__io->read_u4le();
    m_size_compressed = m__io->read_u4le();
    m_offset = m__io->read_u4le();
}

up_package_t::up_hash_entry_t::~up_hash_entry_t() {
    _clean_up();
}

void up_package_t::up_hash_entry_t::_clean_up() {
}

up_package_t::up_hash_entry_t::dir_t::dir_t(kaitai::kstream* p__io, up_package_t* p__parent, up_package_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_entry = nullptr;
    m_files = nullptr;
    f_files = false;
    f_path = false;
    _read();
}

void up_package_t::up_hash_entry_t::dir_t::_read() {
    m_entry = std::unique_ptr<up_hash_entry_t>(new up_hash_entry_t(m__io, this, m__root));
}

up_package_t::up_hash_entry_t::dir_t::~dir_t() {
    _clean_up();
}

void up_package_t::up_hash_entry_t::dir_t::_clean_up() {
    if (f_files) {
    }
}

std::vector<std::unique_ptr<up_package_t::up_hash_entry_t::file_t>>* up_package_t::up_hash_entry_t::dir_t::files() {
    if (f_files)
        return m_files.get();
    f_files = true;
    kaitai::kstream *io = static_cast<up_package_t::header_t::empty_t*>(_root()->header()->files()->data())->_io();
    std::streampos _pos = io->pos();
    io->seek(entry()->offset());
    m_files = std::unique_ptr<std::vector<std::unique_ptr<file_t>>>(new std::vector<std::unique_ptr<file_t>>());
    const int l_files = entry()->size_compressed();
    for (int i = 0; i < l_files; i++) {
        m_files->push_back(std::move(std::unique_ptr<file_t>(new file_t(io, this, m__root))));
    }
    io->seek(_pos);
    return m_files.get();
}

std::string up_package_t::up_hash_entry_t::dir_t::path() {
    if (f_path)
        return m_path;
    f_path = true;
    m_path = entry()->name()->value();
    return m_path;
}

up_package_t::up_hash_entry_t::file_t::file_t(kaitai::kstream* p__io, up_package_t::up_hash_entry_t::dir_t* p__parent, up_package_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_entry = nullptr;
    f_data = false;
    f_path = false;
    _read();
}

void up_package_t::up_hash_entry_t::file_t::_read() {
    m_entry = std::unique_ptr<up_hash_entry_t>(new up_hash_entry_t(m__io, this, m__root));
}

up_package_t::up_hash_entry_t::file_t::~file_t() {
    _clean_up();
}

void up_package_t::up_hash_entry_t::file_t::_clean_up() {
    if (f_data) {
    }
}

std::string up_package_t::up_hash_entry_t::file_t::data() {
    if (f_data)
        return m_data;
    f_data = true;
    kaitai::kstream *io = _root()->_io();
    std::streampos _pos = io->pos();
    io->seek(entry()->offset());
    m_data = io->read_bytes(entry()->size_compressed());
    io->seek(_pos);
    return m_data;
}

std::string up_package_t::up_hash_entry_t::file_t::path() {
    if (f_path)
        return m_path;
    f_path = true;
    m_path = (_parent()->entry()->name()->value() + std::string("\\")) + entry()->name()->value();
    return m_path;
}

up_package_t::up_hash_entry_t::string_t::string_t(kaitai::kstream* p__io, up_package_t::up_hash_entry_t* p__parent, up_package_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    f_value = false;
    _read();
}

void up_package_t::up_hash_entry_t::string_t::_read() {
    m_offset = m__io->read_u4le();
}

up_package_t::up_hash_entry_t::string_t::~string_t() {
    _clean_up();
}

void up_package_t::up_hash_entry_t::string_t::_clean_up() {
    if (f_value) {
    }
}

std::string up_package_t::up_hash_entry_t::string_t::value() {
    if (f_value)
        return m_value;
    f_value = true;
    kaitai::kstream *io = static_cast<up_package_t::header_t::empty_t*>(_root()->header()->strings()->data())->_io();
    std::streampos _pos = io->pos();
    io->seek(offset());
    m_value = kaitai::kstream::bytes_to_str(io->read_bytes_term(0, false, true, true), "ASCII");
    io->seek(_pos);
    return m_value;
}

std::vector<std::unique_ptr<up_package_t::up_hash_entry_t::dir_t>>* up_package_t::dirs() {
    if (f_dirs)
        return m_dirs.get();
    f_dirs = true;
    kaitai::kstream *io = header()->dirs()->data()->_io();
    m_dirs = std::unique_ptr<std::vector<std::unique_ptr<up_hash_entry_t::dir_t>>>(new std::vector<std::unique_ptr<up_hash_entry_t::dir_t>>());
    {
        int i = 0;
        while (!io->is_eof()) {
            m_dirs->push_back(std::move(std::unique_ptr<up_hash_entry_t::dir_t>(new up_hash_entry_t::dir_t(io, this, m__root))));
            i++;
        }
    }
    return m_dirs.get();
}
