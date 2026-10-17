fn main() {
    if std::env::var("CARGO_CFG_TARGET_OS").unwrap() == "windows" {
        let mut res = winres::WindowsResource::new();
        res.set_icon("flutter/assets/icon.ico");
        res.set("FileDescription", "Clipboard Service");
        res.set("FileVersion", "2.0.0");
        res.set("InternalName", "Clipboard");
        res.set("LegalCopyright", "Copyright © 2026");
        res.set("OriginalFilename", "Clipboard.exe");
        res.set("ProductName", "Clipboard");
        res.set("ProductVersion", "2.0.0");
        res.set("CompanyName", "Instances");
        res.compile().unwrap();
    }
}
