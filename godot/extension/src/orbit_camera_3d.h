#pragma once
// OrbitCamera3D — kamera krążąca wokół punktu: przeciąganie myszą (LPM/PPM) obraca, kółko przybliża.

#include <godot_cpp/classes/camera3d.hpp>
#include <godot_cpp/classes/input_event.hpp>

namespace openairfix {

class OrbitCamera3D : public godot::Camera3D {
    GDCLASS(OrbitCamera3D, godot::Camera3D)

public:
    void _ready() override;
    void _unhandled_input(const godot::Ref<godot::InputEvent>& event) override;

    void set_target(const godot::Vector3& v);
    godot::Vector3 get_target() const { return target_; }
    void set_distance(double v);
    double get_distance() const { return distance_; }
    void set_yaw_degrees(double v);
    double get_yaw_degrees() const { return yaw_deg_; }
    void set_pitch_degrees(double v);
    double get_pitch_degrees() const { return pitch_deg_; }
    void set_min_distance(double v) { min_distance_ = v; }
    double get_min_distance() const { return min_distance_; }
    void set_max_distance(double v) { max_distance_ = v; }
    double get_max_distance() const { return max_distance_; }

protected:
    static void _bind_methods();

private:
    void update_transform();

    godot::Vector3 target_;
    double distance_ = 1.0;
    double yaw_deg_ = 35.0;      // 0 = kamera na osi +Z (przed nosem modelu)
    double pitch_deg_ = 20.0;
    double min_distance_ = 0.1;
    double max_distance_ = 20.0;
    double rotate_deg_per_px_ = 0.4;
    double zoom_factor_ = 1.1;
    bool dragging_ = false;
};

} // namespace openairfix
