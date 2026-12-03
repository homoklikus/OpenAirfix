#include <gdextension_interface.h>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

#include "oa_aircraft.h"
#include "oa_mission.h"
#include "orbit_camera_3d.h"

using namespace godot;

namespace {

void initialize_openairfix(ModuleInitializationLevel level) {
    if (level != MODULE_INITIALIZATION_LEVEL_SCENE) return;
    GDREGISTER_CLASS(openairfix::OrbitCamera3D);
    GDREGISTER_CLASS(openairfix::OaAircraft);
    GDREGISTER_CLASS(openairfix::OaMission);
}

void uninitialize_openairfix(ModuleInitializationLevel) {}

} // namespace

extern "C" GDExtensionBool GDE_EXPORT openairfix_library_init(GDExtensionInterfaceGetProcAddress get_proc_address,
                                                              GDExtensionClassLibraryPtr library,
                                                              GDExtensionInitialization* initialization) {
    GDExtensionBinding::InitObject init(get_proc_address, library, initialization);
    init.register_initializer(initialize_openairfix);
    init.register_terminator(uninitialize_openairfix);
    init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return init.init();
}
