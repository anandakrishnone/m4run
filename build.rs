use std::env;
use std::path::PathBuf;
use std::process::Command;

fn main() {
    println!("cargo:rerun-if-changed=src/macos_native.m");

    let out_dir = PathBuf::from(env::var("OUT_DIR").expect("OUT_DIR not set"));
    let obj_path = out_dir.join("macos_native.o");
    let lib_path = out_dir.join("libm4native.a");

    let status = Command::new("clang")
        .args([
            "-c",
            "-O3",
            "-fobjc-arc",
            "-Wall",
            "-Wextra",
            "src/macos_native.m",
            "-o",
        ])
        .arg(&obj_path)
        .status()
        .expect("Failed to invoke clang for src/macos_native.m");
    assert!(status.success(), "clang failed compiling src/macos_native.m");

    let ar_status = Command::new("ar")
        .args(["rcs"])
        .arg(&lib_path)
        .arg(&obj_path)
        .status()
        .expect("Failed to invoke ar");
    assert!(ar_status.success(), "ar failed creating libm4native.a");

    println!("cargo:rustc-link-search=native={}", out_dir.display());
    println!("cargo:rustc-link-lib=static=m4native");
    println!("cargo:rustc-link-lib=framework=IOKit");
    println!("cargo:rustc-link-lib=framework=CoreFoundation");
    println!("cargo:rustc-link-lib=framework=Foundation");
}
