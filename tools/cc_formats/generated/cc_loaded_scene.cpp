// This is a generated file! Please edit source .ksy file and use kaitai-struct-compiler to rebuild

#include "cc_loaded_scene.h"
#include "kaitai/exceptions.h"

cc_loaded_scene_t::cc_loaded_scene_t(kaitai::kstream* p__io, kaitai::kstruct* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root ? p__root : this;
    m_root = nullptr;
    _read();
}

void cc_loaded_scene_t::_read() {
    m_magic = m__io->read_bytes(8);
    if (!(m_magic == std::string("\x43\x63\x46\x66\x01\x29\x09\x98", 8))) {
        throw kaitai::validation_not_equal_error<std::string>(std::string("\x43\x63\x46\x66\x01\x29\x09\x98", 8), m_magic, m__io, std::string("/seq/0"));
    }
    m_root = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
}

cc_loaded_scene_t::~cc_loaded_scene_t() {
    _clean_up();
}

void cc_loaded_scene_t::_clean_up() {
}

cc_loaded_scene_t::cc_bsp_node_t::cc_bsp_node_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_node_1 = nullptr;
    m_node_2 = nullptr;
    m_coord_1 = nullptr;
    m_coord_2 = nullptr;
    m_poly_nodes = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_bsp_node_t::_read() {
    m_has_node_1 = m__io->read_u4le();
    n_node_1 = true;
    if (has_node_1() != 0) {
        n_node_1 = false;
        m_node_1 = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    }
    m_has_node_2 = m__io->read_u4le();
    n_node_2 = true;
    if (has_node_2() != 0) {
        n_node_2 = false;
        m_node_2 = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    }
    m_coord_1 = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_coord_2 = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_poly_nodes = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_poly_nodes->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::cc_bsp_node_t::~cc_bsp_node_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_bsp_node_t::_clean_up() {
    if (!n_node_1) {
    }
    if (!n_node_2) {
    }
}

cc_loaded_scene_t::cc_bsp_node_poly_t::cc_bsp_node_poly_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_coords = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_bsp_node_poly_t::_read() {
    m_coords = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    const int l_coords = 5;
    for (int i = 0; i < l_coords; i++) {
        m_coords->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
    }
    m_int_1 = m__io->read_u4le();
    m_int_2 = m__io->read_u4le();
}

cc_loaded_scene_t::cc_bsp_node_poly_t::~cc_bsp_node_poly_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_bsp_node_poly_t::_clean_up() {
}

cc_loaded_scene_t::cc_bsp_tree_t::cc_bsp_tree_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_nodes = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_bsp_tree_t::_read() {
    m_nodes = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_nodes->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::cc_bsp_tree_t::~cc_bsp_tree_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_bsp_tree_t::_clean_up() {
}

cc_loaded_scene_t::cc_color_flt_t::cc_color_flt_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_color_flt_t::_read() {
    m_red = m__io->read_f4le();
    m_green = m__io->read_f4le();
    m_blue = m__io->read_f4le();
}

cc_loaded_scene_t::cc_color_flt_t::~cc_color_flt_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_color_flt_t::_clean_up() {
}

cc_loaded_scene_t::cc_coord_3d_t::cc_coord_3d_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_coord_3d_t::_read() {
    m_x = m__io->read_f4le();
    m_y = m__io->read_f4le();
    m_z = m__io->read_f4le();
}

cc_loaded_scene_t::cc_coord_3d_t::~cc_coord_3d_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_coord_3d_t::_clean_up() {
}

cc_loaded_scene_t::cc_coord_3d_but_three_times_t::cc_coord_3d_but_three_times_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_coords = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_coord_3d_but_three_times_t::_read() {
    m_coords = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    const int l_coords = 3;
    for (int i = 0; i < l_coords; i++) {
        m_coords->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
    }
}

cc_loaded_scene_t::cc_coord_3d_but_three_times_t::~cc_coord_3d_but_three_times_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_coord_3d_but_three_times_t::_clean_up() {
}

cc_loaded_scene_t::cc_coord_3d_wrapped_t::cc_coord_3d_wrapped_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_data = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_coord_3d_wrapped_t::_read() {
    m_data = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
}

cc_loaded_scene_t::cc_coord_3d_wrapped_t::~cc_coord_3d_wrapped_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_coord_3d_wrapped_t::_clean_up() {
}

cc_loaded_scene_t::cc_fog_t::cc_fog_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_color = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_fog_t::_read() {
    m_fog_bool = m__io->read_u4le();
    m_float_1 = m__io->read_f4le();
    m_float_2 = m__io->read_f4le();
    m_color = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
}

cc_loaded_scene_t::cc_fog_t::~cc_fog_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_fog_t::_clean_up() {
}

cc_loaded_scene_t::cc_lens_flare_t::cc_lens_flare_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_texture_name_1 = nullptr;
    m_texture_name_2 = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_lens_flare_t::_read() {
    m_float_1 = m__io->read_f4le();
    m_float_2 = m__io->read_f4le();
    m_float_3 = m__io->read_f4le();
    m_float_4 = m__io->read_f4le();
    n_texture_name_1 = true;
    if (!(_io()->is_eof())) {
        n_texture_name_1 = false;
        m_texture_name_1 = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    }
    n_texture_name_2 = true;
    if (!(_io()->is_eof())) {
        n_texture_name_2 = false;
        m_texture_name_2 = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    }
}

cc_loaded_scene_t::cc_lens_flare_t::~cc_lens_flare_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_lens_flare_t::_clean_up() {
    if (!n_texture_name_1) {
    }
    if (!n_texture_name_2) {
    }
}

cc_loaded_scene_t::cc_light_t::cc_light_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_name = nullptr;
    m_coord = nullptr;
    m_rotation_maybe = nullptr;
    m_chunks = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_light_t::_read() {
    m_name = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_something = m__io->read_u4le();
    m_room_reference = m__io->read_u4le();
    m_some_int = m__io->read_u4le();
    m_coord = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_float_1 = m__io->read_f4le();
    m_rotation_maybe = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_chunks = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_chunks->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::cc_light_t::~cc_light_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_light_t::_clean_up() {
}

cc_loaded_scene_t::cc_light__coord_and_two_floats_t::cc_light__coord_and_two_floats_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_coord = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_light__coord_and_two_floats_t::_read() {
    m_coord = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_float_1 = m__io->read_f4le();
    m_float_2 = m__io->read_f4le();
}

cc_loaded_scene_t::cc_light__coord_and_two_floats_t::~cc_light__coord_and_two_floats_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_light__coord_and_two_floats_t::_clean_up() {
}

cc_loaded_scene_t::cc_light__set_lightmap_t::cc_light__set_lightmap_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_color = nullptr;
    m_texture_name = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_light__set_lightmap_t::_read() {
    m_float_1 = m__io->read_f4le();
    m_color = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_float_2 = m__io->read_f4le();
    m_float_3 = m__io->read_f4le();
    n_texture_name = true;
    if (!(_io()->is_eof())) {
        n_texture_name = false;
        m_texture_name = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    }
}

cc_loaded_scene_t::cc_light__set_lightmap_t::~cc_light__set_lightmap_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_light__set_lightmap_t::_clean_up() {
    if (!n_texture_name) {
    }
}

cc_loaded_scene_t::cc_light__set_lightmap_new_t::cc_light__set_lightmap_new_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_color = nullptr;
    m_texture_name = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_light__set_lightmap_new_t::_read() {
    m_bool_v = m__io->read_u1();
    m_float_1 = m__io->read_f4le();
    m_color = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_float_2 = m__io->read_f4le();
    m_float_3 = m__io->read_f4le();
    n_texture_name = true;
    if (!(_io()->is_eof())) {
        n_texture_name = false;
        m_texture_name = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    }
}

cc_loaded_scene_t::cc_light__set_lightmap_new_t::~cc_light__set_lightmap_new_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_light__set_lightmap_new_t::_clean_up() {
    if (!n_texture_name) {
    }
}

cc_loaded_scene_t::cc_material_t::cc_material_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_name = nullptr;
    m_chunks = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_material_t::_read() {
    m_name = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_some_int = m__io->read_u4le();
    m_chunks = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_chunks->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::cc_material_t::~cc_material_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_material_t::_clean_up() {
}

cc_loaded_scene_t::cc_material__a_char_a_bool_and_an_int_t::cc_material__a_char_a_bool_and_an_int_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_material__a_char_a_bool_and_an_int_t::_read() {
    m_char_v = m__io->read_u1();
    m_bool_char = m__io->read_u1();
    m_int_v = m__io->read_u4le();
}

cc_loaded_scene_t::cc_material__a_char_a_bool_and_an_int_t::~cc_material__a_char_a_bool_and_an_int_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_material__a_char_a_bool_and_an_int_t::_clean_up() {
}

cc_loaded_scene_t::cc_material__an_int_and_three_floats_t::cc_material__an_int_and_three_floats_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_material__an_int_and_three_floats_t::_read() {
    m_int_v = m__io->read_u4le();
    m_float_1 = m__io->read_f4le();
    m_float_2 = m__io->read_f4le();
    m_float_3 = m__io->read_f4le();
}

cc_loaded_scene_t::cc_material__an_int_and_three_floats_t::~cc_material__an_int_and_three_floats_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_material__an_int_and_three_floats_t::_clean_up() {
}

cc_loaded_scene_t::cc_material__an_int_and_two_floats_t::cc_material__an_int_and_two_floats_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_material__an_int_and_two_floats_t::_read() {
    m_int_v = m__io->read_u4le();
    m_float_1 = m__io->read_f4le();
    m_float_2 = m__io->read_f4le();
}

cc_loaded_scene_t::cc_material__an_int_and_two_floats_t::~cc_material__an_int_and_two_floats_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_material__an_int_and_two_floats_t::_clean_up() {
}

cc_loaded_scene_t::cc_material__set_env_map_t::cc_material__set_env_map_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_name = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_material__set_env_map_t::_read() {
    m_name = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
}

cc_loaded_scene_t::cc_material__set_env_map_t::~cc_material__set_env_map_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_material__set_env_map_t::_clean_up() {
}

cc_loaded_scene_t::cc_material__set_texture_t::cc_material__set_texture_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_name = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_material__set_texture_t::_read() {
    m_name = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
}

cc_loaded_scene_t::cc_material__set_texture_t::~cc_material__set_texture_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_material__set_texture_t::_clean_up() {
}

cc_loaded_scene_t::cc_material__set_texture_2_t::cc_material__set_texture_2_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_name = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_material__set_texture_2_t::_read() {
    m_name = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
}

cc_loaded_scene_t::cc_material__set_texture_2_t::~cc_material__set_texture_2_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_material__set_texture_2_t::_clean_up() {
}

cc_loaded_scene_t::cc_material__single_bool_t::cc_material__single_bool_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_material__single_bool_t::_read() {
    m_bool_char = m__io->read_u1();
}

cc_loaded_scene_t::cc_material__single_bool_t::~cc_material__single_bool_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_material__single_bool_t::_clean_up() {
}

cc_loaded_scene_t::cc_material__some_colors_and_a_float_t::cc_material__some_colors_and_a_float_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_color_1 = nullptr;
    m_color_2 = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_material__some_colors_and_a_float_t::_read() {
    m_color_1 = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_color_2 = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_float_v = m__io->read_f4le();
}

cc_loaded_scene_t::cc_material__some_colors_and_a_float_t::~cc_material__some_colors_and_a_float_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_material__some_colors_and_a_float_t::_clean_up() {
}

cc_loaded_scene_t::cc_mesh_t::cc_mesh_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_name = nullptr;
    m_coord = nullptr;
    m_something = nullptr;
    m_chunks = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_mesh_t::_read() {
    m_name = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_int_v = m__io->read_u4le();
    m_bool_1 = m__io->read_u1();
    m_bool_2 = m__io->read_u1();
    m_int_2 = m__io->read_u4le();
    m_coord = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_float_v = m__io->read_f4le();
    m_something = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_chunks = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_chunks->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::cc_mesh_t::~cc_mesh_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_mesh_t::_clean_up() {
}

cc_loaded_scene_t::cc_name_t::cc_name_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_prefix = nullptr;
    m_name = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_name_t::_read() {
    m_prefix = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_name = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
}

cc_loaded_scene_t::cc_name_t::~cc_name_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_name_t::_clean_up() {
}

cc_loaded_scene_t::cc_null_1_t::cc_null_1_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_name = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_null_1_t::_read() {
    m_name = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
}

cc_loaded_scene_t::cc_null_1_t::~cc_null_1_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_null_1_t::_clean_up() {
}

cc_loaded_scene_t::cc_null_2_t::cc_null_2_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_name = nullptr;
    m_coord = nullptr;
    m_unknown_chunk = nullptr;
    m_chunks = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_null_2_t::_read() {
    m_name = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_world_maybe = m__io->read_u4le();
    m_room = m__io->read_u4le();
    m_some_address = m__io->read_u4le();
    m_coord = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_float_v = m__io->read_f4le();
    m_unknown_chunk = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_chunks = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_chunks->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::cc_null_2_t::~cc_null_2_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_null_2_t::_clean_up() {
}

cc_loaded_scene_t::cc_null_2__data_t::cc_null_2__data_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_null_2__data_t::_read() {
    m_size = m__io->read_u4le();
    m_data = m__io->read_bytes(size());
}

cc_loaded_scene_t::cc_null_2__data_t::~cc_null_2__data_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_null_2__data_t::_clean_up() {
}

cc_loaded_scene_t::cc_object_t::cc_object_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_name = nullptr;
    m_coord = nullptr;
    m_unknown_chunk = nullptr;
    m_chunks = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_object_t::_read() {
    m_name = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_world_maybe = m__io->read_u4le();
    m_mesh = m__io->read_u4le();
    m_room = m__io->read_u4le();
    m_some_address = m__io->read_u4le();
    m_some_bool = m__io->read_u1();
    m_portal_type = m__io->read_s4le();
    m_portal_room = m__io->read_u4le();
    m_coord = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_float_v = m__io->read_f4le();
    m_unknown_chunk = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_chunks = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_chunks->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::cc_object_t::~cc_object_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_object_t::_clean_up() {
}

cc_loaded_scene_t::cc_object__bool_1_t::cc_object__bool_1_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_object__bool_1_t::_read() {
    m_bool_v = m__io->read_u4le();
}

cc_loaded_scene_t::cc_object__bool_1_t::~cc_object__bool_1_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_object__bool_1_t::_clean_up() {
}

cc_loaded_scene_t::cc_object__bool_2_t::cc_object__bool_2_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_object__bool_2_t::_read() {
    m_bool_v = m__io->read_u4le();
}

cc_loaded_scene_t::cc_object__bool_2_t::~cc_object__bool_2_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_object__bool_2_t::_clean_up() {
}

cc_loaded_scene_t::cc_object__some_bsp_t::cc_object__some_bsp_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_chunks = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_object__some_bsp_t::_read() {
    m_chunks = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_chunks->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::cc_object__some_bsp_t::~cc_object__some_bsp_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_object__some_bsp_t::_clean_up() {
}

cc_loaded_scene_t::cc_object__some_int_t::cc_object__some_int_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_object__some_int_t::_read() {
    m_int_v = m__io->read_u4le();
}

cc_loaded_scene_t::cc_object__some_int_t::~cc_object__some_int_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_object__some_int_t::_clean_up() {
}

cc_loaded_scene_t::cc_object__some_int_2_t::cc_object__some_int_2_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_object__some_int_2_t::_read() {
    m_int_v = m__io->read_u4le();
}

cc_loaded_scene_t::cc_object__some_int_2_t::~cc_object__some_int_2_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_object__some_int_2_t::_clean_up() {
}
const std::set<cc_loaded_scene_t::cc_poly_paint_t::color_type_t> cc_loaded_scene_t::cc_poly_paint_t::_values_color_type_t{
    cc_loaded_scene_t::cc_poly_paint_t::COLOR_TYPE_CC_POLY_PAINT_FLAT,
    cc_loaded_scene_t::cc_poly_paint_t::COLOR_TYPE_CC_POLY_PAINT_TRI,
    cc_loaded_scene_t::cc_poly_paint_t::COLOR_TYPE_CC_POLY_PAINT_TRI_F,
};
bool cc_loaded_scene_t::cc_poly_paint_t::_is_defined_color_type_t(cc_loaded_scene_t::cc_poly_paint_t::color_type_t v) {
    return cc_loaded_scene_t::cc_poly_paint_t::_values_color_type_t.find(v) != cc_loaded_scene_t::cc_poly_paint_t::_values_color_type_t.end();
}

cc_loaded_scene_t::cc_poly_paint_t::cc_poly_paint_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_colors = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_poly_paint_t::_read() {
    m_color_type = static_cast<cc_loaded_scene_t::cc_poly_paint_t::color_type_t>(m__io->read_u4le());
    m_colors = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    const int l_colors = ((color_type() == cc_loaded_scene_t::cc_poly_paint_t::COLOR_TYPE_CC_POLY_PAINT_FLAT) ? (1) : (((color_type() == cc_loaded_scene_t::cc_poly_paint_t::COLOR_TYPE_CC_POLY_PAINT_TRI) ? (3) : (((color_type() == cc_loaded_scene_t::cc_poly_paint_t::COLOR_TYPE_CC_POLY_PAINT_TRI_F) ? (4) : (-1))))));
    for (int i = 0; i < l_colors; i++) {
        m_colors->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
    }
}

cc_loaded_scene_t::cc_poly_paint_t::~cc_poly_paint_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_poly_paint_t::_clean_up() {
}

cc_loaded_scene_t::cc_polygon_t::cc_polygon_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_chunks = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_polygon_t::_read() {
    m_unknwon_int_1 = m__io->read_u4le();
    m_unknwon_int_2 = m__io->read_u4le();
    m_unknwon_int_3 = m__io->read_u4le();
    m_material_reference = m__io->read_u4le();
    m_chunks = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_chunks->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::cc_polygon_t::~cc_polygon_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_polygon_t::_clean_up() {
}

cc_loaded_scene_t::cc_polygon__a_bool_and_two_floats_t::cc_polygon__a_bool_and_two_floats_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_polygon__a_bool_and_two_floats_t::_read() {
    m_bool_v = m__io->read_u4le();
    m_float_1 = m__io->read_f4le();
    m_float_2 = m__io->read_f4le();
}

cc_loaded_scene_t::cc_polygon__a_bool_and_two_floats_t::~cc_polygon__a_bool_and_two_floats_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_polygon__a_bool_and_two_floats_t::_clean_up() {
}

cc_loaded_scene_t::cc_polygon__bool_3_t::cc_polygon__bool_3_t(kaitai::kstream* p__io, kaitai::kstruct* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_polygon__bool_3_t::_read() {
    m_char_v = m__io->read_u1();
}

cc_loaded_scene_t::cc_polygon__bool_3_t::~cc_polygon__bool_3_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_polygon__bool_3_t::_clean_up() {
}

cc_loaded_scene_t::cc_polygon__mapping_coord_t::cc_polygon__mapping_coord_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_polygon__mapping_coord_t::_read() {
    m_coord_1_float_1 = m__io->read_f4le();
    m_coord_1_float_2 = m__io->read_f4le();
    m_coord_2_float_1 = m__io->read_f4le();
    m_coord_2_float_2 = m__io->read_f4le();
    m_coord_3_float_1 = m__io->read_f4le();
    m_coord_3_float_2 = m__io->read_f4le();
}

cc_loaded_scene_t::cc_polygon__mapping_coord_t::~cc_polygon__mapping_coord_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_polygon__mapping_coord_t::_clean_up() {
}

cc_loaded_scene_t::cc_room_t::cc_room_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_name = nullptr;
    m_chunks = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_room_t::_read() {
    m_name = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_room_pointer = m__io->read_u4le();
    m_chunks = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_chunks->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::cc_room_t::~cc_room_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_room_t::_clean_up() {
}

cc_loaded_scene_t::cc_string_t::cc_string_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::cc_string_t::_read() {
    m_len = m__io->read_u4le();
    m_value = kaitai::kstream::bytes_to_str(kaitai::kstream::bytes_terminate(m__io->read_bytes(len()), 0, false), "ASCII");
}

cc_loaded_scene_t::cc_string_t::~cc_string_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_string_t::_clean_up() {
}

cc_loaded_scene_t::cc_vertex_t::cc_vertex_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_chunk = nullptr;
    m_chunks = nullptr;
    _read();
}

void cc_loaded_scene_t::cc_vertex_t::_read() {
    m_chunk = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_chunks = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_chunks->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::cc_vertex_t::~cc_vertex_t() {
    _clean_up();
}

void cc_loaded_scene_t::cc_vertex_t::_clean_up() {
}
const std::set<cc_loaded_scene_t::chunk_t::chunk_type_t> cc_loaded_scene_t::chunk_t::_values_chunk_type_t{
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_ROOT,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_ROOT_ROOMS,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_ROOM,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_FOG,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_STATIC_BSP,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_PORTAL_BSP,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_ROOT_MATERIALS,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__SET_TEXTURE,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__SET_TEXTURE_2,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__SET_ENV_MAP,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__SOME_COLORS_AND_A_FLOAT,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__A_CHAR_A_BOOL_AND_AN_INT,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__SINGLE_BOOL,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__AN_INT_AND_TWO_FLOATS,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__AN_INT_AND_THREE_FLOATS,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_ROOT_BLUEPRINTS,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MESH,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_VERTEX,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_POLYGON,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_NULL_1,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_ROOT_INSTANCES,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_OBJECT,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_OBJECT__SOME_BSP,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_NULL_2,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_NULL_2__DATA,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_LIGHT,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_LIGHT__SET_LIGHTMAP,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_LIGHT__SET_LIGHTMAP_NEW,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_LENS_FLARE,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_LIGHT__COORD_AND_TWO_FLOATS,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_OBJECT__SOME_INT,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_OBJECT__SOME_INT_2,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_NAME,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_NAME__STRING,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_COLOR_FLT,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_COORD_3D,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_COORD_3D_BUT_THREE_TIMES,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_POLYGON__MAPPING_COORD,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_COORD_3D_WRAPPED,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_POLY_PAINT,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_VAMPIRE_MODE,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_OBJECT__BOOL_1,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_OBJECT__BOOL_2,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_POLYGON__BOOL_3,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_BSP_NODE,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_BSP_NODE_POLY,
    cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_POLYGON__A_BOOL_AND_TWO_FLOATS,
};
bool cc_loaded_scene_t::chunk_t::_is_defined_chunk_type_t(cc_loaded_scene_t::chunk_t::chunk_type_t v) {
    return cc_loaded_scene_t::chunk_t::_values_chunk_type_t.find(v) != cc_loaded_scene_t::chunk_t::_values_chunk_type_t.end();
}

cc_loaded_scene_t::chunk_t::chunk_t(kaitai::kstream* p__io, kaitai::kstruct* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m__io__raw_data = nullptr;
    _read();
}

void cc_loaded_scene_t::chunk_t::_read() {
    m_type = static_cast<cc_loaded_scene_t::chunk_t::chunk_type_t>(m__io->read_u2le());
    m_size = m__io->read_u4le();
    n_data = true;
    switch (type()) {
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_BSP_NODE: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_bsp_node_t>(new cc_bsp_node_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_BSP_NODE_POLY: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_bsp_node_poly_t>(new cc_bsp_node_poly_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_COLOR_FLT: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_color_flt_t>(new cc_color_flt_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_COORD_3D: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_coord_3d_t>(new cc_coord_3d_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_COORD_3D_BUT_THREE_TIMES: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_coord_3d_but_three_times_t>(new cc_coord_3d_but_three_times_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_COORD_3D_WRAPPED: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_coord_3d_wrapped_t>(new cc_coord_3d_wrapped_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_FOG: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_fog_t>(new cc_fog_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_LENS_FLARE: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_lens_flare_t>(new cc_lens_flare_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_LIGHT: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_light_t>(new cc_light_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_LIGHT__COORD_AND_TWO_FLOATS: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_light__coord_and_two_floats_t>(new cc_light__coord_and_two_floats_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_LIGHT__SET_LIGHTMAP: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_light__set_lightmap_t>(new cc_light__set_lightmap_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_LIGHT__SET_LIGHTMAP_NEW: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_light__set_lightmap_new_t>(new cc_light__set_lightmap_new_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_material_t>(new cc_material_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__A_CHAR_A_BOOL_AND_AN_INT: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_material__a_char_a_bool_and_an_int_t>(new cc_material__a_char_a_bool_and_an_int_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__AN_INT_AND_THREE_FLOATS: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_material__an_int_and_three_floats_t>(new cc_material__an_int_and_three_floats_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__AN_INT_AND_TWO_FLOATS: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_material__an_int_and_two_floats_t>(new cc_material__an_int_and_two_floats_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__SET_ENV_MAP: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_material__set_env_map_t>(new cc_material__set_env_map_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__SET_TEXTURE: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_material__set_texture_t>(new cc_material__set_texture_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__SET_TEXTURE_2: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_material__set_texture_2_t>(new cc_material__set_texture_2_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__SINGLE_BOOL: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_material__single_bool_t>(new cc_material__single_bool_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MATERIAL__SOME_COLORS_AND_A_FLOAT: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_material__some_colors_and_a_float_t>(new cc_material__some_colors_and_a_float_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_MESH: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_mesh_t>(new cc_mesh_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_NAME: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_name_t>(new cc_name_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_NAME__STRING: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_string_t>(new cc_string_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_NULL_1: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_null_1_t>(new cc_null_1_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_NULL_2: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_null_2_t>(new cc_null_2_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_NULL_2__DATA: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_null_2__data_t>(new cc_null_2__data_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_OBJECT: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_object_t>(new cc_object_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_OBJECT__BOOL_1: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_object__bool_1_t>(new cc_object__bool_1_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_OBJECT__BOOL_2: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_object__bool_2_t>(new cc_object__bool_2_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_OBJECT__SOME_BSP: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_object__some_bsp_t>(new cc_object__some_bsp_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_OBJECT__SOME_INT: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_object__some_int_t>(new cc_object__some_int_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_OBJECT__SOME_INT_2: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_object__some_int_2_t>(new cc_object__some_int_2_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_POLY_PAINT: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_poly_paint_t>(new cc_poly_paint_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_POLYGON: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_polygon_t>(new cc_polygon_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_POLYGON__A_BOOL_AND_TWO_FLOATS: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_polygon__a_bool_and_two_floats_t>(new cc_polygon__a_bool_and_two_floats_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_POLYGON__MAPPING_COORD: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_polygon__mapping_coord_t>(new cc_polygon__mapping_coord_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_ROOM: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_room_t>(new cc_room_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_CC_VERTEX: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_vertex_t>(new cc_vertex_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_PORTAL_BSP: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_bsp_tree_t>(new cc_bsp_tree_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_ROOT: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<root_t>(new root_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_ROOT_BLUEPRINTS: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<root_blueprints_t>(new root_blueprints_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_ROOT_INSTANCES: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<root_instances_t>(new root_instances_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_ROOT_MATERIALS: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<root_materials_t>(new root_materials_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_ROOT_ROOMS: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<root_rooms_t>(new root_rooms_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_STATIC_BSP: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<cc_bsp_tree_t>(new cc_bsp_tree_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    case cc_loaded_scene_t::chunk_t::CHUNK_TYPE_VAMPIRE_MODE: {
        n_data = false;
        m__raw_data = m__io->read_bytes(size() - 6);
        m__io__raw_data = std::unique_ptr<kaitai::kstream>(new kaitai::kstream(m__raw_data));
        m_data = std::unique_ptr<vampire_mode_t>(new vampire_mode_t(m__io__raw_data.get(), this, m__root));
        break;
    }
    default: {
        m__raw_data = m__io->read_bytes(size() - 6);
        break;
    }
    }
}

cc_loaded_scene_t::chunk_t::~chunk_t() {
    _clean_up();
}

void cc_loaded_scene_t::chunk_t::_clean_up() {
    if (!n_data) {
    }
}

cc_loaded_scene_t::root_t::root_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_chunks = nullptr;
    _read();
}

void cc_loaded_scene_t::root_t::_read() {
    m_chunks = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_chunks->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::root_t::~root_t() {
    _clean_up();
}

void cc_loaded_scene_t::root_t::_clean_up() {
}

cc_loaded_scene_t::root_blueprints_t::root_blueprints_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_chunks = nullptr;
    _read();
}

void cc_loaded_scene_t::root_blueprints_t::_read() {
    m_chunks = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_chunks->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::root_blueprints_t::~root_blueprints_t() {
    _clean_up();
}

void cc_loaded_scene_t::root_blueprints_t::_clean_up() {
}

cc_loaded_scene_t::root_instances_t::root_instances_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_chunks = nullptr;
    _read();
}

void cc_loaded_scene_t::root_instances_t::_read() {
    m_chunks = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_chunks->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::root_instances_t::~root_instances_t() {
    _clean_up();
}

void cc_loaded_scene_t::root_instances_t::_clean_up() {
}

cc_loaded_scene_t::root_materials_t::root_materials_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_materials = nullptr;
    _read();
}

void cc_loaded_scene_t::root_materials_t::_read() {
    m_materials = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_materials->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::root_materials_t::~root_materials_t() {
    _clean_up();
}

void cc_loaded_scene_t::root_materials_t::_clean_up() {
}

cc_loaded_scene_t::root_rooms_t::root_rooms_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    m_world = nullptr;
    m_rooms = nullptr;
    _read();
}

void cc_loaded_scene_t::root_rooms_t::_read() {
    m_world = std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root));
    m_rooms = std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>>(new std::vector<std::unique_ptr<chunk_t>>());
    {
        int i = 0;
        while (!m__io->is_eof()) {
            m_rooms->push_back(std::move(std::unique_ptr<chunk_t>(new chunk_t(m__io, this, m__root))));
            i++;
        }
    }
}

cc_loaded_scene_t::root_rooms_t::~root_rooms_t() {
    _clean_up();
}

void cc_loaded_scene_t::root_rooms_t::_clean_up() {
}

cc_loaded_scene_t::vampire_mode_t::vampire_mode_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent, cc_loaded_scene_t* p__root) : kaitai::kstruct(p__io) {
    m__parent = p__parent;
    m__root = p__root;
    _read();
}

void cc_loaded_scene_t::vampire_mode_t::_read() {
    m_value = m__io->read_u4le();
}

cc_loaded_scene_t::vampire_mode_t::~vampire_mode_t() {
    _clean_up();
}

void cc_loaded_scene_t::vampire_mode_t::_clean_up() {
}
