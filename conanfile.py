import os

from conan import ConanFile
from conan.api.conan_api import ConanAPI
from conan.tools.build import check_min_cppstd
from conan.tools.cmake import CMake, CMakeToolchain
from conan.tools.layout import basic_layout
from conan.tools.microsoft import is_msvc


class InfClassRecipe(ConanFile):
    settings = "os", "compiler", "build_type", "arch"
    generators = "CMakeDeps"

    options = {
        "with_geolocation": [True, False],
        "with_lua": [True, False],
    }

    default_options = {
        "with_geolocation": True,
        "with_lua": True,
    }

    def requirements(self):
        self.requires("zlib/1.4")
        self.requires("libcurl/8.23.0")
        self.requires("libpng/1.6.59")
        self.requires("sqlite3/3.54.1")
        icu_options = {"data_packaging": "static"}
        if self.settings.os == "Windows":
            del icu_options["data_packaging"]
        self.requires("icu/79.1", options=icu_options)
        self.requires("openssl/3.6.5")
        self.requires("libsodium/1.0.22")

        if self.options.with_geolocation:
            self.requires("libmaxminddb/1.12.2")

    def build_requirements(self):
        self.tool_requires("cmake/4.4.2")
        """
        cpython_options = {
            # https://github.com/conan-io/conan-center-index/blob/15bb0e6e7412633a3efb5240e15e3c730fb8be60/recipes/cpython/all/conanfile.py#L173-L176
            "shared": True,
            "with_bz2": False,
            "with_gdbm": False,
            "with_nis": False,
            "with_sqlite3": False,
            "with_tkinter": False,
            "with_curses": False,
            "with_lzma": False,
        }
        if is_msvc(self):
            # This needs refinement, but digging into Conan is super annoying
            # Passing a option that doesn't exist leads to an error
            # https://github.com/conan-io/conan-center-index/blob/15bb0e6e7412633a3efb5240e15e3c730fb8be60/recipes/cpython/all/conanfile.py#L82-L88
            del cpython_options["with_curses"]
            del cpython_options["with_gdbm"]
            del cpython_options["with_nis"]
        self.tool_requires("cpython/3.12.7", options=cpython_options)
        """
        # There seems to be some issues while building CPython on Windows
        self.tool_requires("ninja/1.13.2")

    def generate(self):
        tc = CMakeToolchain(self, generator="Ninja")

        tc.variables["_USING_CONAN"] = True
        if is_msvc(self):
            tc.variables["_MSVC_STATIC_CRT"] = (
                self.settings_build.compiler.runtime == "static"
            )

        tc.cache_variables["USE_LUA"] = self.options.with_lua
        tc.cache_variables["GEOLOCATION"] = self.options.with_geolocation
        tc.cache_variables["sodium_USE_STATIC_LIBS"] = not self.dependencies["libsodium"].options.shared

        tc.generate()

    def layout(self):
        # Don't use cmake_layout because its behavior depends on platform
        basic_layout(self)

    def validate(self):
        check_min_cppstd(self, 20)

    def build(self):
        cmake = CMake(self)
        cmake.configure()
        cmake.build()
