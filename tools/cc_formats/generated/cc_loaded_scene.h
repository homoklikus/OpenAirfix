#pragma once

// This is a generated file! Please edit source .ksy file and use kaitai-struct-compiler to rebuild

class cc_loaded_scene_t;

#include "kaitai/kaitaistruct.h"
#include <stdint.h>
#include <memory>
#include <vector>
#include <set>

#if KAITAI_STRUCT_VERSION < 11000L
#error "Incompatible Kaitai Struct C++/STL API: version 0.11 or later is required"
#endif

class cc_loaded_scene_t : public kaitai::kstruct {

public:
    class cc_bsp_node_t;
    class cc_bsp_node_poly_t;
    class cc_bsp_tree_t;
    class cc_color_flt_t;
    class cc_coord_3d_t;
    class cc_coord_3d_but_three_times_t;
    class cc_coord_3d_wrapped_t;
    class cc_fog_t;
    class cc_lens_flare_t;
    class cc_light_t;
    class cc_light__coord_and_two_floats_t;
    class cc_light__set_lightmap_t;
    class cc_light__set_lightmap_new_t;
    class cc_material_t;
    class cc_material__a_char_a_bool_and_an_int_t;
    class cc_material__an_int_and_three_floats_t;
    class cc_material__an_int_and_two_floats_t;
    class cc_material__set_env_map_t;
    class cc_material__set_texture_t;
    class cc_material__set_texture_2_t;
    class cc_material__single_bool_t;
    class cc_material__some_colors_and_a_float_t;
    class cc_mesh_t;
    class cc_name_t;
    class cc_null_1_t;
    class cc_null_2_t;
    class cc_null_2__data_t;
    class cc_object_t;
    class cc_object__bool_1_t;
    class cc_object__bool_2_t;
    class cc_object__some_bsp_t;
    class cc_object__some_int_t;
    class cc_object__some_int_2_t;
    class cc_poly_paint_t;
    class cc_polygon_t;
    class cc_polygon__a_bool_and_two_floats_t;
    class cc_polygon__bool_3_t;
    class cc_polygon__mapping_coord_t;
    class cc_room_t;
    class cc_string_t;
    class cc_vertex_t;
    class chunk_t;
    class root_t;
    class root_blueprints_t;
    class root_instances_t;
    class root_materials_t;
    class root_rooms_t;
    class vampire_mode_t;

    cc_loaded_scene_t(kaitai::kstream* p__io, kaitai::kstruct* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

private:
    void _read();
    void _clean_up();

public:
    ~cc_loaded_scene_t();

    class cc_bsp_node_t : public kaitai::kstruct {

    public:

        cc_bsp_node_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_bsp_node_t();

    private:
        uint32_t m_has_node_1;
        std::unique_ptr<chunk_t> m_node_1;
        bool n_node_1;

    public:
        bool _is_null_node_1() { node_1(); return n_node_1; };

    private:
        uint32_t m_has_node_2;
        std::unique_ptr<chunk_t> m_node_2;
        bool n_node_2;

    public:
        bool _is_null_node_2() { node_2(); return n_node_2; };

    private:
        std::unique_ptr<chunk_t> m_coord_1;
        std::unique_ptr<chunk_t> m_coord_2;
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_poly_nodes;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint32_t has_node_1() const { return m_has_node_1; }
        chunk_t* node_1() const { return m_node_1.get(); }
        uint32_t has_node_2() const { return m_has_node_2; }
        chunk_t* node_2() const { return m_node_2.get(); }
        chunk_t* coord_1() const { return m_coord_1.get(); }
        chunk_t* coord_2() const { return m_coord_2.get(); }
        std::vector<std::unique_ptr<chunk_t>>* poly_nodes() const { return m_poly_nodes.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_bsp_node_poly_t : public kaitai::kstruct {

    public:

        cc_bsp_node_poly_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_bsp_node_poly_t();

    private:
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_coords;
        uint32_t m_int_1;
        uint32_t m_int_2;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        std::vector<std::unique_ptr<chunk_t>>* coords() const { return m_coords.get(); }
        uint32_t int_1() const { return m_int_1; }
        uint32_t int_2() const { return m_int_2; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_bsp_tree_t : public kaitai::kstruct {

    public:

        cc_bsp_tree_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_bsp_tree_t();

    private:
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_nodes;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        std::vector<std::unique_ptr<chunk_t>>* nodes() const { return m_nodes.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_color_flt_t : public kaitai::kstruct {

    public:

        cc_color_flt_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_color_flt_t();

    private:
        float m_red;
        float m_green;
        float m_blue;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        float red() const { return m_red; }
        float green() const { return m_green; }
        float blue() const { return m_blue; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_coord_3d_t : public kaitai::kstruct {

    public:

        cc_coord_3d_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_coord_3d_t();

    private:
        float m_x;
        float m_y;
        float m_z;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        float x() const { return m_x; }
        float y() const { return m_y; }
        float z() const { return m_z; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_coord_3d_but_three_times_t : public kaitai::kstruct {

    public:

        cc_coord_3d_but_three_times_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_coord_3d_but_three_times_t();

    private:
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_coords;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        std::vector<std::unique_ptr<chunk_t>>* coords() const { return m_coords.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_coord_3d_wrapped_t : public kaitai::kstruct {

    public:

        cc_coord_3d_wrapped_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_coord_3d_wrapped_t();

    private:
        std::unique_ptr<chunk_t> m_data;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* data() const { return m_data.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_fog_t : public kaitai::kstruct {

    public:

        cc_fog_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_fog_t();

    private:
        uint32_t m_fog_bool;
        float m_float_1;
        float m_float_2;
        std::unique_ptr<chunk_t> m_color;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint32_t fog_bool() const { return m_fog_bool; }
        float float_1() const { return m_float_1; }
        float float_2() const { return m_float_2; }
        chunk_t* color() const { return m_color.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_lens_flare_t : public kaitai::kstruct {

    public:

        cc_lens_flare_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_lens_flare_t();

    private:
        float m_float_1;
        float m_float_2;
        float m_float_3;
        float m_float_4;
        std::unique_ptr<chunk_t> m_texture_name_1;
        bool n_texture_name_1;

    public:
        bool _is_null_texture_name_1() { texture_name_1(); return n_texture_name_1; };

    private:
        std::unique_ptr<chunk_t> m_texture_name_2;
        bool n_texture_name_2;

    public:
        bool _is_null_texture_name_2() { texture_name_2(); return n_texture_name_2; };

    private:
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        float float_1() const { return m_float_1; }
        float float_2() const { return m_float_2; }
        float float_3() const { return m_float_3; }
        float float_4() const { return m_float_4; }
        chunk_t* texture_name_1() const { return m_texture_name_1.get(); }
        chunk_t* texture_name_2() const { return m_texture_name_2.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_light_t : public kaitai::kstruct {

    public:

        cc_light_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_light_t();

    private:
        std::unique_ptr<chunk_t> m_name;
        uint32_t m_something;
        uint32_t m_room_reference;
        uint32_t m_some_int;
        std::unique_ptr<chunk_t> m_coord;
        float m_float_1;
        std::unique_ptr<chunk_t> m_rotation_maybe;
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_chunks;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* name() const { return m_name.get(); }
        uint32_t something() const { return m_something; }
        uint32_t room_reference() const { return m_room_reference; }
        uint32_t some_int() const { return m_some_int; }
        chunk_t* coord() const { return m_coord.get(); }
        float float_1() const { return m_float_1; }
        chunk_t* rotation_maybe() const { return m_rotation_maybe.get(); }
        std::vector<std::unique_ptr<chunk_t>>* chunks() const { return m_chunks.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_light__coord_and_two_floats_t : public kaitai::kstruct {

    public:

        cc_light__coord_and_two_floats_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_light__coord_and_two_floats_t();

    private:
        std::unique_ptr<chunk_t> m_coord;
        float m_float_1;
        float m_float_2;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* coord() const { return m_coord.get(); }
        float float_1() const { return m_float_1; }
        float float_2() const { return m_float_2; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_light__set_lightmap_t : public kaitai::kstruct {

    public:

        cc_light__set_lightmap_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_light__set_lightmap_t();

    private:
        float m_float_1;
        std::unique_ptr<chunk_t> m_color;
        float m_float_2;
        float m_float_3;
        std::unique_ptr<chunk_t> m_texture_name;
        bool n_texture_name;

    public:
        bool _is_null_texture_name() { texture_name(); return n_texture_name; };

    private:
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        float float_1() const { return m_float_1; }
        chunk_t* color() const { return m_color.get(); }
        float float_2() const { return m_float_2; }
        float float_3() const { return m_float_3; }
        chunk_t* texture_name() const { return m_texture_name.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_light__set_lightmap_new_t : public kaitai::kstruct {

    public:

        cc_light__set_lightmap_new_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_light__set_lightmap_new_t();

    private:
        uint8_t m_bool_v;
        float m_float_1;
        std::unique_ptr<chunk_t> m_color;
        float m_float_2;
        float m_float_3;
        std::unique_ptr<chunk_t> m_texture_name;
        bool n_texture_name;

    public:
        bool _is_null_texture_name() { texture_name(); return n_texture_name; };

    private:
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint8_t bool_v() const { return m_bool_v; }
        float float_1() const { return m_float_1; }
        chunk_t* color() const { return m_color.get(); }
        float float_2() const { return m_float_2; }
        float float_3() const { return m_float_3; }
        chunk_t* texture_name() const { return m_texture_name.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_material_t : public kaitai::kstruct {

    public:

        cc_material_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_material_t();

    private:
        std::unique_ptr<chunk_t> m_name;
        uint32_t m_some_int;
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_chunks;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* name() const { return m_name.get(); }
        uint32_t some_int() const { return m_some_int; }
        std::vector<std::unique_ptr<chunk_t>>* chunks() const { return m_chunks.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_material__a_char_a_bool_and_an_int_t : public kaitai::kstruct {

    public:

        cc_material__a_char_a_bool_and_an_int_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_material__a_char_a_bool_and_an_int_t();

    private:
        uint8_t m_char_v;
        uint8_t m_bool_char;
        uint32_t m_int_v;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint8_t char_v() const { return m_char_v; }
        uint8_t bool_char() const { return m_bool_char; }
        uint32_t int_v() const { return m_int_v; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_material__an_int_and_three_floats_t : public kaitai::kstruct {

    public:

        cc_material__an_int_and_three_floats_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_material__an_int_and_three_floats_t();

    private:
        uint32_t m_int_v;
        float m_float_1;
        float m_float_2;
        float m_float_3;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint32_t int_v() const { return m_int_v; }
        float float_1() const { return m_float_1; }
        float float_2() const { return m_float_2; }
        float float_3() const { return m_float_3; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_material__an_int_and_two_floats_t : public kaitai::kstruct {

    public:

        cc_material__an_int_and_two_floats_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_material__an_int_and_two_floats_t();

    private:
        uint32_t m_int_v;
        float m_float_1;
        float m_float_2;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint32_t int_v() const { return m_int_v; }
        float float_1() const { return m_float_1; }
        float float_2() const { return m_float_2; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_material__set_env_map_t : public kaitai::kstruct {

    public:

        cc_material__set_env_map_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_material__set_env_map_t();

    private:
        std::unique_ptr<chunk_t> m_name;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* name() const { return m_name.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_material__set_texture_t : public kaitai::kstruct {

    public:

        cc_material__set_texture_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_material__set_texture_t();

    private:
        std::unique_ptr<chunk_t> m_name;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* name() const { return m_name.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_material__set_texture_2_t : public kaitai::kstruct {

    public:

        cc_material__set_texture_2_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_material__set_texture_2_t();

    private:
        std::unique_ptr<chunk_t> m_name;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* name() const { return m_name.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_material__single_bool_t : public kaitai::kstruct {

    public:

        cc_material__single_bool_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_material__single_bool_t();

    private:
        uint8_t m_bool_char;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint8_t bool_char() const { return m_bool_char; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_material__some_colors_and_a_float_t : public kaitai::kstruct {

    public:

        cc_material__some_colors_and_a_float_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_material__some_colors_and_a_float_t();

    private:
        std::unique_ptr<chunk_t> m_color_1;
        std::unique_ptr<chunk_t> m_color_2;
        float m_float_v;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* color_1() const { return m_color_1.get(); }
        chunk_t* color_2() const { return m_color_2.get(); }
        float float_v() const { return m_float_v; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_mesh_t : public kaitai::kstruct {

    public:

        cc_mesh_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_mesh_t();

    private:
        std::unique_ptr<chunk_t> m_name;
        uint32_t m_int_v;
        uint8_t m_bool_1;
        uint8_t m_bool_2;
        uint32_t m_int_2;
        std::unique_ptr<chunk_t> m_coord;
        float m_float_v;
        std::unique_ptr<chunk_t> m_something;
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_chunks;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* name() const { return m_name.get(); }
        uint32_t int_v() const { return m_int_v; }
        uint8_t bool_1() const { return m_bool_1; }
        uint8_t bool_2() const { return m_bool_2; }
        uint32_t int_2() const { return m_int_2; }
        chunk_t* coord() const { return m_coord.get(); }
        float float_v() const { return m_float_v; }
        chunk_t* something() const { return m_something.get(); }
        std::vector<std::unique_ptr<chunk_t>>* chunks() const { return m_chunks.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_name_t : public kaitai::kstruct {

    public:

        cc_name_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_name_t();

    private:
        std::unique_ptr<chunk_t> m_prefix;
        std::unique_ptr<chunk_t> m_name;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* prefix() const { return m_prefix.get(); }
        chunk_t* name() const { return m_name.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_null_1_t : public kaitai::kstruct {

    public:

        cc_null_1_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_null_1_t();

    private:
        std::unique_ptr<chunk_t> m_name;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* name() const { return m_name.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_null_2_t : public kaitai::kstruct {

    public:

        cc_null_2_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_null_2_t();

    private:
        std::unique_ptr<chunk_t> m_name;
        uint32_t m_world_maybe;
        uint32_t m_room;
        uint32_t m_some_address;
        std::unique_ptr<chunk_t> m_coord;
        float m_float_v;
        std::unique_ptr<chunk_t> m_unknown_chunk;
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_chunks;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* name() const { return m_name.get(); }
        uint32_t world_maybe() const { return m_world_maybe; }
        uint32_t room() const { return m_room; }
        uint32_t some_address() const { return m_some_address; }
        chunk_t* coord() const { return m_coord.get(); }
        float float_v() const { return m_float_v; }
        chunk_t* unknown_chunk() const { return m_unknown_chunk.get(); }
        std::vector<std::unique_ptr<chunk_t>>* chunks() const { return m_chunks.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_null_2__data_t : public kaitai::kstruct {

    public:

        cc_null_2__data_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_null_2__data_t();

    private:
        uint32_t m_size;
        std::string m_data;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint32_t size() const { return m_size; }
        std::string data() const { return m_data; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_object_t : public kaitai::kstruct {

    public:

        cc_object_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_object_t();

    private:
        std::unique_ptr<chunk_t> m_name;
        uint32_t m_world_maybe;
        uint32_t m_mesh;
        uint32_t m_room;
        uint32_t m_some_address;
        uint8_t m_some_bool;
        int32_t m_portal_type;
        uint32_t m_portal_room;
        std::unique_ptr<chunk_t> m_coord;
        float m_float_v;
        std::unique_ptr<chunk_t> m_unknown_chunk;
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_chunks;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* name() const { return m_name.get(); }
        uint32_t world_maybe() const { return m_world_maybe; }
        uint32_t mesh() const { return m_mesh; }
        uint32_t room() const { return m_room; }
        uint32_t some_address() const { return m_some_address; }
        uint8_t some_bool() const { return m_some_bool; }
        int32_t portal_type() const { return m_portal_type; }
        uint32_t portal_room() const { return m_portal_room; }
        chunk_t* coord() const { return m_coord.get(); }
        float float_v() const { return m_float_v; }
        chunk_t* unknown_chunk() const { return m_unknown_chunk.get(); }
        std::vector<std::unique_ptr<chunk_t>>* chunks() const { return m_chunks.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_object__bool_1_t : public kaitai::kstruct {

    public:

        cc_object__bool_1_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_object__bool_1_t();

    private:
        uint32_t m_bool_v;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint32_t bool_v() const { return m_bool_v; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_object__bool_2_t : public kaitai::kstruct {

    public:

        cc_object__bool_2_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_object__bool_2_t();

    private:
        uint32_t m_bool_v;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint32_t bool_v() const { return m_bool_v; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_object__some_bsp_t : public kaitai::kstruct {

    public:

        cc_object__some_bsp_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_object__some_bsp_t();

    private:
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_chunks;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        std::vector<std::unique_ptr<chunk_t>>* chunks() const { return m_chunks.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_object__some_int_t : public kaitai::kstruct {

    public:

        cc_object__some_int_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_object__some_int_t();

    private:
        uint32_t m_int_v;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint32_t int_v() const { return m_int_v; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_object__some_int_2_t : public kaitai::kstruct {

    public:

        cc_object__some_int_2_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_object__some_int_2_t();

    private:
        uint32_t m_int_v;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint32_t int_v() const { return m_int_v; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_poly_paint_t : public kaitai::kstruct {

    public:

        enum color_type_t {
            COLOR_TYPE_CC_POLY_PAINT_FLAT = 1,
            COLOR_TYPE_CC_POLY_PAINT_TRI = 3,
            COLOR_TYPE_CC_POLY_PAINT_TRI_F = 4
        };
        static bool _is_defined_color_type_t(color_type_t v);

    private:
        static const std::set<color_type_t> _values_color_type_t;

    public:

        cc_poly_paint_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_poly_paint_t();

    private:
        color_type_t m_color_type;
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_colors;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        color_type_t color_type() const { return m_color_type; }
        std::vector<std::unique_ptr<chunk_t>>* colors() const { return m_colors.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_polygon_t : public kaitai::kstruct {

    public:

        cc_polygon_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_polygon_t();

    private:
        uint32_t m_unknwon_int_1;
        uint32_t m_unknwon_int_2;
        uint32_t m_unknwon_int_3;
        uint32_t m_material_reference;
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_chunks;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint32_t unknwon_int_1() const { return m_unknwon_int_1; }
        uint32_t unknwon_int_2() const { return m_unknwon_int_2; }
        uint32_t unknwon_int_3() const { return m_unknwon_int_3; }
        uint32_t material_reference() const { return m_material_reference; }
        std::vector<std::unique_ptr<chunk_t>>* chunks() const { return m_chunks.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_polygon__a_bool_and_two_floats_t : public kaitai::kstruct {

    public:

        cc_polygon__a_bool_and_two_floats_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_polygon__a_bool_and_two_floats_t();

    private:
        uint32_t m_bool_v;
        float m_float_1;
        float m_float_2;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint32_t bool_v() const { return m_bool_v; }
        float float_1() const { return m_float_1; }
        float float_2() const { return m_float_2; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_polygon__bool_3_t : public kaitai::kstruct {

    public:

        cc_polygon__bool_3_t(kaitai::kstream* p__io, kaitai::kstruct* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_polygon__bool_3_t();

    private:
        uint8_t m_char_v;
        cc_loaded_scene_t* m__root;
        kaitai::kstruct* m__parent;

    public:
        uint8_t char_v() const { return m_char_v; }
        cc_loaded_scene_t* _root() const { return m__root; }
        kaitai::kstruct* _parent() const { return m__parent; }
    };

    class cc_polygon__mapping_coord_t : public kaitai::kstruct {

    public:

        cc_polygon__mapping_coord_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_polygon__mapping_coord_t();

    private:
        float m_coord_1_float_1;
        float m_coord_1_float_2;
        float m_coord_2_float_1;
        float m_coord_2_float_2;
        float m_coord_3_float_1;
        float m_coord_3_float_2;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        float coord_1_float_1() const { return m_coord_1_float_1; }
        float coord_1_float_2() const { return m_coord_1_float_2; }
        float coord_2_float_1() const { return m_coord_2_float_1; }
        float coord_2_float_2() const { return m_coord_2_float_2; }
        float coord_3_float_1() const { return m_coord_3_float_1; }
        float coord_3_float_2() const { return m_coord_3_float_2; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_room_t : public kaitai::kstruct {

    public:

        cc_room_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_room_t();

    private:
        std::unique_ptr<chunk_t> m_name;
        uint32_t m_room_pointer;
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_chunks;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* name() const { return m_name.get(); }
        uint32_t room_pointer() const { return m_room_pointer; }
        std::vector<std::unique_ptr<chunk_t>>* chunks() const { return m_chunks.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_string_t : public kaitai::kstruct {

    public:

        cc_string_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_string_t();

    private:
        uint32_t m_len;
        std::string m_value;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint32_t len() const { return m_len; }
        std::string value() const { return m_value; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class cc_vertex_t : public kaitai::kstruct {

    public:

        cc_vertex_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~cc_vertex_t();

    private:
        std::unique_ptr<chunk_t> m_chunk;
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_chunks;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* chunk() const { return m_chunk.get(); }
        std::vector<std::unique_ptr<chunk_t>>* chunks() const { return m_chunks.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class chunk_t : public kaitai::kstruct {

    public:

        enum chunk_type_t {
            CHUNK_TYPE_ROOT = 1,
            CHUNK_TYPE_ROOT_ROOMS = 4096,
            CHUNK_TYPE_CC_ROOM = 4352,
            CHUNK_TYPE_CC_FOG = 4353,
            CHUNK_TYPE_STATIC_BSP = 4608,
            CHUNK_TYPE_PORTAL_BSP = 4609,
            CHUNK_TYPE_ROOT_MATERIALS = 8192,
            CHUNK_TYPE_CC_MATERIAL = 8448,
            CHUNK_TYPE_CC_MATERIAL__SET_TEXTURE = 8464,
            CHUNK_TYPE_CC_MATERIAL__SET_TEXTURE_2 = 8465,
            CHUNK_TYPE_CC_MATERIAL__SET_ENV_MAP = 8480,
            CHUNK_TYPE_CC_MATERIAL__SOME_COLORS_AND_A_FLOAT = 8512,
            CHUNK_TYPE_CC_MATERIAL__A_CHAR_A_BOOL_AND_AN_INT = 8528,
            CHUNK_TYPE_CC_MATERIAL__SINGLE_BOOL = 8529,
            CHUNK_TYPE_CC_MATERIAL__AN_INT_AND_TWO_FLOATS = 8530,
            CHUNK_TYPE_CC_MATERIAL__AN_INT_AND_THREE_FLOATS = 8531,
            CHUNK_TYPE_ROOT_BLUEPRINTS = 12288,
            CHUNK_TYPE_CC_MESH = 12544,
            CHUNK_TYPE_CC_VERTEX = 12560,
            CHUNK_TYPE_CC_POLYGON = 12576,
            CHUNK_TYPE_CC_NULL_1 = 12800,
            CHUNK_TYPE_ROOT_INSTANCES = 16384,
            CHUNK_TYPE_CC_OBJECT = 16640,
            CHUNK_TYPE_CC_OBJECT__SOME_BSP = 16641,
            CHUNK_TYPE_CC_NULL_2 = 16896,
            CHUNK_TYPE_CC_NULL_2__DATA = 16912,
            CHUNK_TYPE_CC_LIGHT = 17152,
            CHUNK_TYPE_CC_LIGHT__SET_LIGHTMAP = 17168,
            CHUNK_TYPE_CC_LIGHT__SET_LIGHTMAP_NEW = 17169,
            CHUNK_TYPE_CC_LENS_FLARE = 17184,
            CHUNK_TYPE_CC_LIGHT__COORD_AND_TWO_FLOATS = 17200,
            CHUNK_TYPE_CC_OBJECT__SOME_INT = 17664,
            CHUNK_TYPE_CC_OBJECT__SOME_INT_2 = 17665,
            CHUNK_TYPE_CC_NAME = 61456,
            CHUNK_TYPE_CC_NAME__STRING = 61472,
            CHUNK_TYPE_CC_COLOR_FLT = 61488,
            CHUNK_TYPE_CC_COORD_3D = 61504,
            CHUNK_TYPE_CC_COORD_3D_BUT_THREE_TIMES = 61520,
            CHUNK_TYPE_CC_POLYGON__MAPPING_COORD = 61536,
            CHUNK_TYPE_CC_COORD_3D_WRAPPED = 61552,
            CHUNK_TYPE_CC_POLY_PAINT = 61584,
            CHUNK_TYPE_VAMPIRE_MODE = 61600,
            CHUNK_TYPE_CC_OBJECT__BOOL_1 = 61616,
            CHUNK_TYPE_CC_OBJECT__BOOL_2 = 61617,
            CHUNK_TYPE_CC_POLYGON__BOOL_3 = 61618,
            CHUNK_TYPE_CC_BSP_NODE = 61632,
            CHUNK_TYPE_CC_BSP_NODE_POLY = 61633,
            CHUNK_TYPE_CC_POLYGON__A_BOOL_AND_TWO_FLOATS = 61648
        };
        static bool _is_defined_chunk_type_t(chunk_type_t v);

    private:
        static const std::set<chunk_type_t> _values_chunk_type_t;

    public:

        chunk_t(kaitai::kstream* p__io, kaitai::kstruct* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~chunk_t();

    private:
        chunk_type_t m_type;
        uint32_t m_size;
        std::unique_ptr<kaitai::kstruct> m_data;
        bool n_data;

    public:
        bool _is_null_data() { data(); return n_data; };

    private:
        cc_loaded_scene_t* m__root;
        kaitai::kstruct* m__parent;
        std::string m__raw_data;
        std::unique_ptr<kaitai::kstream> m__io__raw_data;

    public:
        chunk_type_t type() const { return m_type; }
        uint32_t size() const { return m_size; }
        kaitai::kstruct* data() const { return m_data.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        kaitai::kstruct* _parent() const { return m__parent; }
        std::string _raw_data() const { return m__raw_data; }
        kaitai::kstream* _io__raw_data() const { return m__io__raw_data.get(); }
    };

    class root_t : public kaitai::kstruct {

    public:

        root_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~root_t();

    private:
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_chunks;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        std::vector<std::unique_ptr<chunk_t>>* chunks() const { return m_chunks.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class root_blueprints_t : public kaitai::kstruct {

    public:

        root_blueprints_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~root_blueprints_t();

    private:
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_chunks;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        std::vector<std::unique_ptr<chunk_t>>* chunks() const { return m_chunks.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class root_instances_t : public kaitai::kstruct {

    public:

        root_instances_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~root_instances_t();

    private:
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_chunks;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        std::vector<std::unique_ptr<chunk_t>>* chunks() const { return m_chunks.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class root_materials_t : public kaitai::kstruct {

    public:

        root_materials_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~root_materials_t();

    private:
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_materials;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        std::vector<std::unique_ptr<chunk_t>>* materials() const { return m_materials.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class root_rooms_t : public kaitai::kstruct {

    public:

        root_rooms_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~root_rooms_t();

    private:
        std::unique_ptr<chunk_t> m_world;
        std::unique_ptr<std::vector<std::unique_ptr<chunk_t>>> m_rooms;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        chunk_t* world() const { return m_world.get(); }
        std::vector<std::unique_ptr<chunk_t>>* rooms() const { return m_rooms.get(); }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

    class vampire_mode_t : public kaitai::kstruct {

    public:

        vampire_mode_t(kaitai::kstream* p__io, cc_loaded_scene_t::chunk_t* p__parent = nullptr, cc_loaded_scene_t* p__root = nullptr);

    private:
        void _read();
        void _clean_up();

    public:
        ~vampire_mode_t();

    private:
        uint32_t m_value;
        cc_loaded_scene_t* m__root;
        cc_loaded_scene_t::chunk_t* m__parent;

    public:
        uint32_t value() const { return m_value; }
        cc_loaded_scene_t* _root() const { return m__root; }
        cc_loaded_scene_t::chunk_t* _parent() const { return m__parent; }
    };

private:
    std::string m_magic;
    std::unique_ptr<chunk_t> m_root;
    cc_loaded_scene_t* m__root;
    kaitai::kstruct* m__parent;

public:
    std::string magic() const { return m_magic; }
    chunk_t* root() const { return m_root.get(); }
    cc_loaded_scene_t* _root() const { return m__root; }
    kaitai::kstruct* _parent() const { return m__parent; }
};
