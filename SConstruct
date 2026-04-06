# SConstruct for daggerworld GDExtension
import os
import glob

godot_cpp_path = os.environ.get("GODOT_CPP_PATH", "../godot-cpp")

env = SConscript(os.path.join(godot_cpp_path, "SConstruct"))

env.Append(CPPPATH=[
    os.path.join(godot_cpp_path, "include"),
    os.path.join(godot_cpp_path, "gen", "include"),
])

libs = glob.glob(os.path.join(godot_cpp_path, "bin", "libgodot-cpp*.lib"))
if not libs:
    raise Exception("godot-cpp static library not found — build godot-cpp first")
env.Append(LIBS=[env.File(libs[0])])

sources = [
    "src/register_types.cpp",
    "src/world_generator.cpp",
]

output_dir = "godot_project/addons/daggerworld/bin"
lib_filename = "daggerworld{}.dll".format(env["suffix"])

library = env.SharedLibrary(
    target=env.File(os.path.join(output_dir, lib_filename)),
    source=sources,
)

Default(library)