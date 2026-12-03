#include "orbit_camera_3d.h"

#include <algorithm>
#include <cmath>

#include <godot_cpp/classes/input_event_mouse_button.hpp>
#include <godot_cpp/classes/input_event_mouse_motion.hpp>
#include <godot_cpp/core/class_db.hpp>

using namespace godot;

namespace openairfix {

void OrbitCamera3D::_bind_methods() {
    ClassDB::bind_method(D_METHOD("set_target", "target"), &OrbitCamera3D::set_target);
    ClassDB::bind_method(D_METHOD("get_target"), &OrbitCamera3D::get_target);
    ClassDB::bind_method(D_METHOD("set_distance", "distance"), &OrbitCamera3D::set_distance);
    ClassDB::bind_method(D_METHOD("get_distance"), &OrbitCamera3D::get_distance);
    ClassDB::bind_method(D_METHOD("set_yaw_degrees", "degrees"), &OrbitCamera3D::set_yaw_degrees);
    ClassDB::bind_method(D_METHOD("get_yaw_degrees"), &OrbitCamera3D::get_yaw_degrees);
    ClassDB::bind_method(D_METHOD("set_pitch_degrees", "degrees"), &OrbitCamera3D::set_pitch_degrees);
    ClassDB::bind_method(D_METHOD("get_pitch_degrees"), &OrbitCamera3D::get_pitch_degrees);
    ClassDB::bind_method(D_METHOD("set_min_distance", "distance"), &OrbitCamera3D::set_min_distance);
    ClassDB::bind_method(D_METHOD("get_min_distance"), &OrbitCamera3D::get_min_distance);
    ClassDB::bind_method(D_METHOD("set_max_distance", "distance"), &OrbitCamera3D::set_max_distance);
    ClassDB::bind_method(D_METHOD("get_max_distance"), &OrbitCamera3D::get_max_distance);

    ADD_PROPERTY(PropertyInfo(Variant::VECTOR3, "target"), "set_target", "get_target");
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "distance", PROPERTY_HINT_RANGE, "0.01,100,0.01"), "set_distance", "get_distance");
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "yaw_degrees", PROPERTY_HINT_RANGE, "-360,360,0.1"), "set_yaw_degrees", "get_yaw_degrees");
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "pitch_degrees", PROPERTY_HINT_RANGE, "-89,89,0.1"), "set_pitch_degrees", "get_pitch_degrees");
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "min_distance"), "set_min_distance", "get_min_distance");
    ADD_PROPERTY(PropertyInfo(Variant::FLOAT, "max_distance"), "set_max_distance", "get_max_distance");
}

void OrbitCamera3D::_ready() { update_transform(); }

void OrbitCamera3D::set_target(const Vector3& v) { target_ = v; update_transform(); }
void OrbitCamera3D::set_distance(double v) { distance_ = v; update_transform(); }
void OrbitCamera3D::set_yaw_degrees(double v) { yaw_deg_ = v; update_transform(); }
void OrbitCamera3D::set_pitch_degrees(double v) { pitch_deg_ = std::clamp(v, -89.0, 89.0); update_transform(); }

void OrbitCamera3D::_unhandled_input(const Ref<InputEvent>& event) {
    if (const auto* mb = Object::cast_to<InputEventMouseButton>(event.ptr())) {
        switch (mb->get_button_index()) {
        case MOUSE_BUTTON_LEFT:
        case MOUSE_BUTTON_RIGHT:
            dragging_ = mb->is_pressed();
            break;
        case MOUSE_BUTTON_WHEEL_UP:
            if (mb->is_pressed()) set_distance(std::max(min_distance_, distance_ / zoom_factor_));
            break;
        case MOUSE_BUTTON_WHEEL_DOWN:
            if (mb->is_pressed()) set_distance(std::min(max_distance_, distance_ * zoom_factor_));
            break;
        default:
            break;
        }
    } else if (const auto* mm = Object::cast_to<InputEventMouseMotion>(event.ptr())) {
        if (dragging_) {
            const Vector2 rel = mm->get_relative();
            yaw_deg_ -= rel.x * rotate_deg_per_px_;
            set_pitch_degrees(pitch_deg_ + rel.y * rotate_deg_per_px_);
        }
    }
}

void OrbitCamera3D::update_transform() {
    if (!is_inside_tree()) return;
    const double y = yaw_deg_ * Math_PI / 180.0, p = pitch_deg_ * Math_PI / 180.0;
    const Vector3 offset(distance_ * std::cos(p) * std::sin(y), distance_ * std::sin(p), distance_ * std::cos(p) * std::cos(y));
    look_at_from_position(target_ + offset, target_, Vector3(0, 1, 0));
}

} // namespace openairfix
